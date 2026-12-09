import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/estimated_budget_item.dart';
import '../models/split_calculator.dart';
import '../models/split_group.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class AddBudgetSheet extends StatefulWidget {
  final SplitGroup group;
  final Future<void> Function(EstimatedBudgetItem)? onCustomSave;

  const AddBudgetSheet({
    super.key,
    required this.group,
    this.onCustomSave,
  });

  @override
  State<AddBudgetSheet> createState() => _AddBudgetSheetState();
}

class _AddBudgetSheetState extends State<AddBudgetSheet> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String _category = 'Stay';
  SplitType _splitType = SplitType.equal;
  late Set<String> _involvedIds;

  static const _categories = ['Stay', 'Travel', 'Food', 'Activities', 'Other'];

  @override
  void initState() {
    super.initState();
    _involvedIds = widget.group.members.map((m) => m.id).toSet();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (_titleCtrl.text.trim().isEmpty || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a title and valid estimated amount')),
      );
      return;
    }

    final item = EstimatedBudgetItem(
      id: 'bdg_${DateTime.now().microsecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      category: _category,
      estimatedAmount: amt,
      splitType: _splitType,
      involvedMemberIds: _involvedIds.toList(),
      createdAt: DateTime.now(),
    );

    if (widget.onCustomSave != null) {
      await widget.onCustomSave!(item);
    } else {
      await context.read<AppProvider>().addBudgetItem(widget.group.id, item);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sym = widget.group.currencySymbol;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
            const Text(
              'Add Estimated Budget Item',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Planned Item',
                hintText: 'e.g. Full Room Cost, Cab, Food',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Estimated Total ($sym)',
                hintText: 'e.g. 15000',
                prefixText: '$sym ',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _categories
                  .map(
                    (c) => ChoiceChip(
                      label: Text(c),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            const Text(
              'Split Estimate Among',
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
              children: widget.group.members.map((m) {
                final selected = _involvedIds.contains(m.id);
                return FilterChip(
                  label: Text(m.name),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _involvedIds.add(m.id);
                      } else {
                        _involvedIds.remove(m.id);
                      }
                    });
                  },
                );
              }).toList(),
            ),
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
                child: const Text(
                  'Add to Estimated Budget',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
