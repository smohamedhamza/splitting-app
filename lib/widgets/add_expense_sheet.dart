import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense.dart';
import '../models/split_calculator.dart';
import '../models/split_group.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class AddExpenseSheet extends StatefulWidget {
  final SplitGroup group;
  final TransactionKind initialKind;
  final Expense? existingExpense;
  final Future<void> Function(Expense)? onCustomSave;

  const AddExpenseSheet({
    super.key,
    required this.group,
    this.initialKind = TransactionKind.expense,
    this.existingExpense,
    this.onCustomSave,
  });

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  late TransactionKind _kind;
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _expectedTotalCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _category = 'Stay';
  bool _multiPayerMode = false;
  bool _isPartialBill = false;
  DateTime _selectedDateTime = DateTime.now();
  late String _singlePayerId;
  String? _recipientId;
  SplitType _splitType = SplitType.equal;
  late Set<String> _involvedIds;

  final Map<String, TextEditingController> _multiPayerCtrls = {};
  final Map<String, TextEditingController> _weightCtrls = {};

  static const _categories = [
    'Stay',
    'Food',
    'Travel',
    'Activities',
    'Shopping',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExpense;
    final myId = context.read<AppProvider>().profile?.id;
    final members = widget.group.members;

    _kind = existing?.kind ?? widget.initialKind;
    _singlePayerId = members.any((m) => m.id == myId)
        ? myId!
        : (members.isNotEmpty ? members.first.id : '');
    _recipientId = members.length > 1
        ? members.firstWhere((m) => m.id != _singlePayerId,
            orElse: () => members.first).id
        : null;
    _involvedIds = members.map((m) => m.id).toSet();

    for (final m in members) {
      _multiPayerCtrls[m.id] = TextEditingController();
      _weightCtrls[m.id] = TextEditingController(text: '1');
    }

    if (existing != null) {
      _titleCtrl.text = existing.title;
      _noteCtrl.text = existing.note;
      if (_categories.contains(existing.category)) {
        _category = existing.category;
      }
      _selectedDateTime = existing.createdAt;
      _splitType = existing.splitType;
      _involvedIds = existing.involvedMemberIds.toSet();
      _recipientId = existing.recipientMemberId ?? _recipientId;

      if (existing.expectedTotalAmount != null) {
        _isPartialBill = true;
        _expectedTotalCtrl.text =
            existing.expectedTotalAmount!.toStringAsFixed(0);
      }

      if (existing.payers.length > 1 && existing.kind == TransactionKind.expense) {
        _multiPayerMode = true;
        for (final p in existing.payers) {
          _multiPayerCtrls[p.memberId]?.text = p.amount.toString();
        }
      } else if (existing.payers.isNotEmpty) {
        _singlePayerId = existing.payers.first.memberId;
        _amountCtrl.text = existing.payers.first.amount.toString();
      }

      existing.customWeights.forEach((memberId, weight) {
        _weightCtrls[memberId]?.text = weight.toString();
      });
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _expectedTotalCtrl.dispose();
    _noteCtrl.dispose();
    for (final c in _multiPayerCtrls.values) {
      c.dispose();
    }
    for (final c in _weightCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _computedTotalPaid {
    if (_kind == TransactionKind.expense && _multiPayerMode) {
      double sum = 0;
      for (final c in _multiPayerCtrls.values) {
        sum += double.tryParse(c.text.trim()) ?? 0;
      }
      return sum;
    }
    return double.tryParse(_amountCtrl.text.trim()) ?? 0;
  }

  Map<String, double> get _currentWeights {
    final map = <String, double>{};
    for (final id in _involvedIds) {
      map[id] = double.tryParse(_weightCtrls[id]?.text.trim() ?? '') ?? 0;
    }
    return map;
  }

  Map<String, double> get _previewShares {
    if (_kind == TransactionKind.transfer) return {};
    return SplitCalculator.allocateAmount(
      totalAmount: _computedTotalPaid,
      splitType: _splitType,
      involvedMemberIds: _involvedIds.toList(),
      customWeights: _currentWeights,
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (ctx, child) => Theme(
        data: AppTheme.darkTheme.copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.primary,
            onPrimary: Colors.white,
            surface: AppTheme.cardDarkElevated,
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedDateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDateTime.hour,
          _selectedDateTime.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
      builder: (ctx, child) => Theme(
        data: AppTheme.darkTheme.copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppTheme.secondary,
            onPrimary: Colors.black,
            surface: AppTheme.cardDarkElevated,
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedDateTime = DateTime(
          _selectedDateTime.year,
          _selectedDateTime.month,
          _selectedDateTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    final total = _computedTotalPaid;
    if (total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount greater than 0')),
      );
      return;
    }

    final payers = <PayerEntry>[];
    if (_kind == TransactionKind.expense && _multiPayerMode) {
      _multiPayerCtrls.forEach((memberId, ctrl) {
        final amt = double.tryParse(ctrl.text.trim()) ?? 0;
        if (amt > 0) {
          payers.add(PayerEntry(memberId: memberId, amount: amt));
        }
      });
    } else {
      payers.add(PayerEntry(memberId: _singlePayerId, amount: total));
    }

    if (payers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one payer')),
      );
      return;
    }

    if (_kind == TransactionKind.transfer &&
        (_recipientId == null || _recipientId == _singlePayerId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a different friend as recipient')),
      );
      return;
    }

    if (_kind == TransactionKind.expense && _involvedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one member to split with')),
      );
      return;
    }

    final now = DateTime.now();
    final myId = context.read<AppProvider>().profile?.id ?? _singlePayerId;
    final defaultTitle = _kind == TransactionKind.transfer
        ? 'Transfer to ${widget.group.members.firstWhere((m) => m.id == _recipientId).name}'
        : 'Group Expense';

    final expectedTotal = _isPartialBill
        ? double.tryParse(_expectedTotalCtrl.text.trim())
        : null;

    final existing = widget.existingExpense;
    final expense = Expense(
      id: existing?.id ?? 'exp_${now.microsecondsSinceEpoch}',
      title: _titleCtrl.text.trim().isEmpty ? defaultTitle : _titleCtrl.text.trim(),
      category: _kind == TransactionKind.transfer ? 'Transfer' : _category,
      kind: _kind,
      payers: payers,
      expectedTotalAmount:
          (expectedTotal != null && expectedTotal > total) ? expectedTotal : null,
      recipientMemberId: _kind == TransactionKind.transfer ? _recipientId : null,
      splitType: _splitType,
      involvedMemberIds: _kind == TransactionKind.transfer
          ? [_singlePayerId, _recipientId!]
          : _involvedIds.toList(),
      customWeights: _splitType == SplitType.equal ? {} : _currentWeights,
      note: _noteCtrl.text.trim(),
      createdByMemberId: existing?.createdByMemberId ?? myId,
      createdAt: _selectedDateTime,
      updatedAt: now,
    );

    if (widget.onCustomSave != null) {
      await widget.onCustomSave!(expense);
    } else if (existing != null) {
      await context.read<AppProvider>().updateExpense(widget.group.id, expense);
    } else {
      await context.read<AppProvider>().addExpense(widget.group.id, expense);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final members = widget.group.members;
    final myId = context.read<AppProvider>().profile?.id;
    final sym = widget.group.currencySymbol;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final preview = _previewShares;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<TransactionKind>(
                    segments: const [
                      ButtonSegment(
                        value: TransactionKind.expense,
                        label: Text('Group Expense'),
                        icon: Icon(Icons.receipt_long_rounded, size: 18),
                      ),
                      ButtonSegment(
                        value: TransactionKind.transfer,
                        label: Text('Paid a Friend'),
                        icon: Icon(Icons.swap_horiz_rounded, size: 18),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() => _kind = s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _kind == TransactionKind.transfer
                    ? 'Note / Reason (Optional)'
                    : 'Expense Title',
                hintText: _kind == TransactionKind.transfer
                    ? 'e.g. Room advance pool'
                    : 'e.g. Room Advance, Dinner, Cab',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_month_rounded,
                              size: 18, color: AppTheme.primaryLight),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('dd MMM yyyy')
                                .format(_selectedDateTime),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickTime,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppTheme.inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time_rounded,
                              size: 18, color: AppTheme.secondary),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('hh:mm a').format(_selectedDateTime),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_kind == TransactionKind.expense) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Who Paid?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _multiPayerMode = !_multiPayerMode),
                    icon: Icon(
                      _multiPayerMode ? Icons.person : Icons.group,
                      size: 16,
                    ),
                    label: Text(
                      _multiPayerMode ? 'Single Payer' : 'Multiple Payers',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              if (!_multiPayerMode) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: members.map((m) {
                    final isMe = m.id == myId;
                    final selected = _singlePayerId == m.id;
                    return ChoiceChip(
                      label: Text(isMe ? '${m.name} (You)' : m.name),
                      selected: selected,
                      selectedColor: AppTheme.primary.withValues(alpha: 0.25),
                      onSelected: (_) => setState(() => _singlePayerId = m.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Amount Paid ($sym)',
                    hintText: '0',
                    prefixText: '$sym ',
                  ),
                ),
              ] else ...[
                ...members.map((m) {
                  final isMe = m.id == myId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            isMe ? '${m.name} (You)' : m.name,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _multiPayerCtrls[m.id],
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: '0',
                              prefixText: '$sym ',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                Text(
                  'Total Paid: ${AppTheme.formatMoney(_computedTotalPaid, symbol: sym)}',
                  style: const TextStyle(
                    color: AppTheme.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Partial / Advance Payment',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Track remaining balance when full bill isn\'t paid yet',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                value: _isPartialBill,
                onChanged: (v) => setState(() => _isPartialBill = v),
              ),
              if (_isPartialBill) ...[
                TextField(
                  controller: _expectedTotalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Full Expected Bill Amount ($sym)',
                    hintText: 'e.g. 15000',
                    prefixText: '$sym ',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = _categories[i];
                    return ChoiceChip(
                      label: Text(cat),
                      selected: _category == cat,
                      onSelected: (_) => setState(() => _category = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Split Mode',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: SplitType.values.map((st) {
                  return ChoiceChip(
                    label: Text(st.label),
                    selected: _splitType == st,
                    selectedColor: AppTheme.secondary.withValues(alpha: 0.22),
                    onSelected: (_) => setState(() => _splitType = st),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Split Between',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              ...members.map((m) {
                final involved = _involvedIds.contains(m.id);
                final shareAmt = preview[m.id] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Checkbox(
                        value: involved,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _involvedIds.add(m.id);
                            } else {
                              _involvedIds.remove(m.id);
                            }
                          });
                        },
                      ),
                      Expanded(
                        child: Text(
                          m.id == myId ? '${m.name} (You)' : m.name,
                          style: TextStyle(
                            color: involved ? Colors.white : AppTheme.textMuted,
                          ),
                        ),
                      ),
                      if (involved && _splitType != SplitType.equal)
                        SizedBox(
                          width: 84,
                          child: TextField(
                            controller: _weightCtrls[m.id],
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              isDense: true,
                              suffixText: _splitType == SplitType.percentage
                                  ? '%'
                                  : (_splitType == SplitType.proportional
                                      ? 'x'
                                      : ''),
                              prefixText:
                                  _splitType == SplitType.exact ? sym : '',
                            ),
                          ),
                        ),
                      const SizedBox(width: 10),
                      Text(
                        involved
                            ? AppTheme.formatMoney(shareAmt, symbol: sym)
                            : '-',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryLight,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ] else ...[
              // Peer-to-peer Transfer UI
              const Text(
                'From (Who Paid)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: members.map((m) {
                  return ChoiceChip(
                    label: Text(m.id == myId ? '${m.name} (You)' : m.name),
                    selected: _singlePayerId == m.id,
                    onSelected: (_) => setState(() => _singlePayerId = m.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'To (Who Received)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: members
                    .where((m) => m.id != _singlePayerId)
                    .map((m) {
                  return ChoiceChip(
                    label: Text(m.id == myId ? '${m.name} (You)' : m.name),
                    selected: _recipientId == m.id,
                    selectedColor: AppTheme.secondary.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() => _recipientId = m.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount Paid ($sym)',
                  hintText: 'e.g. 1000',
                  prefixText: '$sym ',
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
                child: Text(
                  widget.existingExpense != null
                      ? 'Save Changes'
                      : (_kind == TransactionKind.transfer
                          ? 'Save Friend Payment'
                          : 'Save Expense'),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
