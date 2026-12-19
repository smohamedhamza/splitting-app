import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/expense.dart';
import '../models/group_member.dart';
import '../models/split_group.dart';
import '../providers/app_provider.dart';
import '../services/settlement_engine.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/add_budget_sheet.dart';
import '../widgets/add_expense_sheet.dart';
import '../widgets/glass_card.dart';
import '../widgets/member_avatar.dart';

class GroupDetailScreen extends StatefulWidget {
  final String? groupId;
  final SplitGroup? demoSandboxGroup;

  const GroupDetailScreen({
    super.key,
    this.groupId,
    this.demoSandboxGroup,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  SplitGroup? _sandboxGroup;

  bool get _isSandbox => widget.demoSandboxGroup != null;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _sandboxGroup = widget.demoSandboxGroup;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openAddExpense(SplitGroup group,
      {TransactionKind kind = TransactionKind.expense}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddExpenseSheet(
        group: group,
        initialKind: kind,
        onCustomSave: _isSandbox
            ? (exp) async {
                setState(() {
                  _sandboxGroup = _sandboxGroup!.copyWith(
                    expenses: [exp, ..._sandboxGroup!.expenses],
                  );
                });
              }
            : null,
      ),
    );
  }

  void _openEditExpense(SplitGroup group, Expense expense) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddExpenseSheet(
        group: group,
        existingExpense: expense,
        onCustomSave: _isSandbox
            ? (updated) async {
                setState(() {
                  _sandboxGroup = _sandboxGroup!.copyWith(
                    expenses: _sandboxGroup!.expenses
                        .map((e) => e.id == updated.id ? updated : e)
                        .toList(),
                  );
                });
              }
            : null,
      ),
    );
  }

  void _openAddBudget(SplitGroup group) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddBudgetSheet(
        group: group,
        onCustomSave: _isSandbox
            ? (item) async {
                setState(() {
                  _sandboxGroup = _sandboxGroup!.copyWith(
                    budgetItems: [..._sandboxGroup!.budgetItems, item],
                  );
                });
              }
            : null,
      ),
    );
  }

  void _showManageMembersSheet(SplitGroup group) {
    final addCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final currentGroup = _isSandbox
                ? _sandboxGroup!
                : (context.read<AppProvider>().getGroupById(group.id) ?? group);
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
                    'Manage Group Members',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: addCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Add friend name (app not required)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          final name = addCtrl.text.trim();
                          if (name.isEmpty) return;
                          final colorIdx = currentGroup.members.length %
                              AppProvider.avatarColors.length;
                          final member = GroupMember(
                            id: 'mem_${DateTime.now().microsecondsSinceEpoch}',
                            name: name,
                            username: name
                                .toLowerCase()
                                .replaceAll(RegExp(r'\s+'), ''),
                            avatarColorValue: AppProvider.avatarColors[colorIdx],
                          );
                          if (_isSandbox) {
                            setState(() {
                              _sandboxGroup = _sandboxGroup!.copyWith(
                                members: [..._sandboxGroup!.members, member],
                              );
                            });
                          } else {
                            await context
                                .read<AppProvider>()
                                .addMemberToGroup(group.id, member);
                          }
                          addCtrl.clear();
                          setSheetState(() {});
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: currentGroup.members.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final m = currentGroup.members[i];
                        return GlassCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              MemberAvatar(
                                name: m.name,
                                colorValue: m.avatarColorValue,
                                size: 34,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (m.username.isNotEmpty)
                                      Text(
                                        '@${m.username}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.secondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (!_isSandbox &&
                                  m.id !=
                                      ctx.read<AppProvider>().profile?.id)
                                IconButton(
                                  tooltip: 'That\'s Me (Claim)',
                                  icon: const Icon(Icons.person_pin_rounded,
                                      size: 18, color: AppTheme.success),
                                  onPressed: () async {
                                    await ctx
                                        .read<AppProvider>()
                                        .claimMemberAsMe(group.id, m.id);
                                    setSheetState(() {});
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              'Linked "${m.name}" to your profile!'),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              IconButton(
                                tooltip: 'Edit Name',
                                icon: const Icon(Icons.edit_outlined,
                                    size: 18, color: AppTheme.primaryLight),
                                onPressed: () async {
                                  final editCtrl =
                                      TextEditingController(text: m.name);
                                  final newName = await showDialog<String>(
                                    context: ctx,
                                    builder: (dCtx) => AlertDialog(
                                      backgroundColor:
                                          AppTheme.cardDarkElevated,
                                      title: const Text('Edit Member Name'),
                                      content: TextField(
                                        controller: editCtrl,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                            labelText: 'Name'),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(dCtx),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                              dCtx, editCtrl.text.trim()),
                                          child: const Text('Save'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (newName != null && newName.isNotEmpty) {
                                    if (_isSandbox) {
                                      setState(() {
                                        _sandboxGroup = _sandboxGroup!.copyWith(
                                          members: _sandboxGroup!.members
                                              .map((x) => x.id == m.id
                                                  ? x.copyWith(name: newName)
                                                  : x)
                                              .toList(),
                                        );
                                      });
                                    } else if (ctx.mounted) {
                                      await ctx
                                          .read<AppProvider>()
                                          .renameMemberInGroup(
                                              group.id, m.id, newName);
                                    }
                                    setSheetState(() {});
                                  }
                                },
                              ),
                              if (currentGroup.members.length > 1)
                                IconButton(
                                  tooltip: 'Remove Member',
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 18, color: AppTheme.danger),
                                  onPressed: () async {
                                    if (_isSandbox) {
                                      setState(() {
                                        _sandboxGroup = _sandboxGroup!.copyWith(
                                          members: _sandboxGroup!.members
                                              .where((x) => x.id != m.id)
                                              .toList(),
                                        );
                                      });
                                    } else {
                                      await ctx
                                          .read<AppProvider>()
                                          .removeMemberFromGroup(
                                              group.id, m.id);
                                    }
                                    setSheetState(() {});
                                  },
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDeleteGroup(SplitGroup group) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDarkElevated,
        title: const Text('Delete Group?'),
        content: Text(
          'Delete "${group.name}"? This removes it from your phone and updates your Overall Balance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () async {
              await context.read<AppProvider>().deleteGroup(group.id);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showShareSyncSheet(SplitGroup group) {
    final provider = context.read<AppProvider>();
    final syncCode = SyncService.exportGroupCode(group);

    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Share & Sync Group',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Group Invite Code: ${group.inviteCode}',
              style: const TextStyle(
                color: AppTheme.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AppTheme.cardDarkElevated,
                child: Icon(Icons.copy_rounded, color: AppTheme.primaryLight),
              ),
              title: const Text('Copy Instant Sync Code (WhatsApp)'),
              subtitle: const Text(
                'Send to friends so they can import all latest expenses offline',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              onTap: () {
                Clipboard.setData(ClipboardData(text: syncCode));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Group sync code copied!')),
                );
              },
            ),
            if (provider.syncConfig.isConfigured)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.cardDarkElevated,
                  child: Icon(Icons.cloud_sync_rounded,
                      color: AppTheme.success),
                ),
                title: const Text('Sync with Cloud Now'),
                subtitle: const Text(
                  'Push & pull latest updates with group members',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final res = await provider.syncGroupNow(group.id);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.message)),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showAddPartialPaymentDialog(SplitGroup group, Expense expense) {
    final amtCtrl = TextEditingController(
      text: expense.remainingToPay > 0
          ? expense.remainingToPay.toStringAsFixed(0)
          : '',
    );
    final myId = context.read<AppProvider>().profile?.id;
    String payerId = group.members.any((m) => m.id == myId)
        ? myId!
        : group.members.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.cardDarkElevated,
          title: Text('Add Payment to ${expense.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Remaining: ${AppTheme.formatMoney(expense.remainingToPay, symbol: group.currencySymbol)}',
                style: const TextStyle(color: AppTheme.warning, fontSize: 13),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: payerId,
                dropdownColor: AppTheme.cardDarkElevated,
                decoration: const InputDecoration(labelText: 'Who Paid?'),
                items: group.members
                    .map(
                      (m) => DropdownMenuItem(
                        value: m.id,
                        child: Text(m.id == myId ? '${m.name} (You)' : m.name),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => payerId = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (${group.currencySymbol})',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final val = double.tryParse(amtCtrl.text.trim()) ?? 0;
                if (val <= 0) return;
                await context.read<AppProvider>().addPaymentToExistingExpense(
                      groupId: group.id,
                      expenseId: expense.id,
                      payerMemberId: payerId,
                      amount: val,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Add Payment'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final group =
        _isSandbox ? _sandboxGroup : provider.getGroupById(widget.groupId!);

    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Group')),
        body: const Center(child: Text('Group not found')),
      );
    }

    final summary = SettlementEngine.calculate(group);
    final myId = provider.profile?.id;
    final myBalance = summary.memberBalances.firstWhere(
      (b) => b.member.id == myId,
      orElse: () => summary.memberBalances.first,
    );
    final sym = group.currencySymbol;
    final budgetProgress = summary.totalEstimatedBudget > 0
        ? (summary.totalSpentSoFar / summary.totalEstimatedBudget).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(group.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _isSandbox
                        ? 'Demo Sandbox · Not saved to your groups'
                        : '${group.members.length} friends · Code ${group.inviteCode}',
                    style: TextStyle(
                      fontSize: 12,
                      color: _isSandbox ? AppTheme.warning : AppTheme.textMuted,
                      fontWeight: _isSandbox ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!_isSandbox)
            IconButton(
              tooltip: 'Share / Sync Group',
              onPressed: () => _showShareSyncSheet(group),
              icon: const Icon(Icons.ios_share_rounded),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'manage_members') {
                _showManageMembersSheet(group);
              } else if (v == 'delete') {
                _confirmDeleteGroup(group);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'manage_members',
                child: Row(
                  children: [
                    Icon(Icons.manage_accounts_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Manage Members'),
                  ],
                ),
              ),
              if (!_isSandbox)
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded,
                          size: 18, color: AppTheme.danger),
                      SizedBox(width: 8),
                      Text('Delete Group',
                          style: TextStyle(color: AppTheme.danger)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: GlassCard(
              gradient: AppTheme.heroGradient,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatCol(
                          label: 'Spent So Far',
                          value: AppTheme.formatMoney(summary.totalSpentSoFar,
                              symbol: sym),
                          color: Colors.white,
                        ),
                      ),
                      Expanded(
                        child: _StatCol(
                          label: 'Est. Budget',
                          value: AppTheme.formatMoney(
                              summary.totalEstimatedBudget,
                              symbol: sym),
                          color: AppTheme.secondary,
                        ),
                      ),
                      Expanded(
                        child: _StatCol(
                          label: 'Your Net',
                          value: AppTheme.formatMoney(myBalance.netBalance,
                              symbol: sym),
                          color: myBalance.netBalance >= 0
                              ? AppTheme.success
                              : AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                  if (summary.totalEstimatedBudget > 0) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: budgetProgress,
                        minHeight: 7,
                        backgroundColor: AppTheme.inputBg,
                        valueColor: AlwaysStoppedAnimation(
                          budgetProgress > 0.9
                              ? AppTheme.warning
                              : AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _openAddExpense(group),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Expense'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.secondary,
                            side: const BorderSide(color: AppTheme.borderSubtle),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _openAddExpense(group,
                              kind: TransactionKind.transfer),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: const Text('Paid Friend'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          TabBar(
            controller: _tabController,
            indicatorColor: AppTheme.primary,
            labelColor: Colors.white,
            unselectedLabelColor: AppTheme.textMuted,
            tabs: const [
              Tab(text: 'Expenses So Far'),
              Tab(text: 'Est. Budget'),
              Tab(text: 'Settle Up'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _ExpensesTab(
                  group: group,
                  myId: myId,
                  onAddPayment: (exp) =>
                      _showAddPartialPaymentDialog(group, exp),
                  onEdit: (exp) => _openEditExpense(group, exp),
                  onDelete: (expId) {
                    if (_isSandbox) {
                      setState(() {
                        _sandboxGroup = _sandboxGroup!.copyWith(
                          expenses: _sandboxGroup!.expenses
                              .where((e) => e.id != expId)
                              .toList(),
                        );
                      });
                    } else {
                      provider.deleteExpense(group.id, expId);
                    }
                  },
                ),
                _EstimatedBudgetTab(
                  group: group,
                  summary: summary,
                  onAddBudgetItem: () => _openAddBudget(group),
                  onDeleteBudgetItem: (id) {
                    if (_isSandbox) {
                      setState(() {
                        _sandboxGroup = _sandboxGroup!.copyWith(
                          budgetItems: _sandboxGroup!.budgetItems
                              .where((b) => b.id != id)
                              .toList(),
                        );
                      });
                    } else {
                      provider.deleteBudgetItem(group.id, id);
                    }
                  },
                ),
                _SettleUpTab(
                  group: group,
                  summary: summary,
                  myId: myId,
                  onMarkSettled: (instr) async {
                    final now = DateTime.now();
                    final stl = Expense(
                      id: 'stl_${now.microsecondsSinceEpoch}',
                      title: 'Settlement',
                      category: 'Transfer',
                      kind: TransactionKind.transfer,
                      payers: [
                        PayerEntry(
                          memberId: instr.fromMember.id,
                          amount: instr.amount,
                        ),
                      ],
                      recipientMemberId: instr.toMember.id,
                      involvedMemberIds: [
                        instr.fromMember.id,
                        instr.toMember.id,
                      ],
                      createdByMemberId: myId ?? instr.fromMember.id,
                      createdAt: now,
                      updatedAt: now,
                    );
                    if (_isSandbox) {
                      setState(() {
                        _sandboxGroup = _sandboxGroup!.copyWith(
                          expenses: [stl, ..._sandboxGroup!.expenses],
                        );
                      });
                    } else {
                      await provider.addExpense(group.id, stl);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCol({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _ExpensesTab extends StatelessWidget {
  final SplitGroup group;
  final String? myId;
  final void Function(Expense) onAddPayment;
  final void Function(Expense) onEdit;
  final void Function(String) onDelete;

  const _ExpensesTab({
    required this.group,
    required this.myId,
    required this.onAddPayment,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (group.expenses.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No expenses yet.\nTap "Add Expense" or "Paid Friend" above to start!',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ),
      );
    }

    final membersById = {for (final m in group.members) m.id: m};
    final sym = group.currencySymbol;
    final sortedExpenses = List<Expense>.from(group.expenses)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: sortedExpenses.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final exp = sortedExpenses[i];
        final isTransfer = exp.kind == TransactionKind.transfer;
        final payerSummary = exp.payers.map((p) {
          final m = membersById[p.memberId];
          final name = m?.id == myId ? 'You' : (m?.name ?? 'Someone');
          return '$name ${AppTheme.formatMoney(p.amount, symbol: sym)}';
        }).join(' + ');

        final recipientName = exp.recipientMemberId != null
            ? (membersById[exp.recipientMemberId]?.name ?? 'Friend')
            : '';

        return GlassCard(
          onTap: () => onEdit(exp),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (isTransfer ? AppTheme.secondary : AppTheme.primary)
                          .withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isTransfer
                          ? Icons.swap_horiz_rounded
                          : Icons.receipt_long_rounded,
                      color: isTransfer
                          ? AppTheme.secondary
                          : AppTheme.primaryLight,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTransfer
                              ? '${membersById[exp.payers.first.memberId]?.name ?? 'Friend'} → $recipientName'
                              : exp.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isTransfer
                              ? (exp.title.isNotEmpty
                                  ? exp.title
                                  : 'Peer transfer')
                              : 'Paid by $payerSummary',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppTheme.formatMoney(exp.totalPaid, symbol: sym),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isTransfer ? AppTheme.secondary : Colors.white,
                        ),
                      ),
                      Text(
                        DateFormat('dd MMM · hh:mm a').format(exp.createdAt),
                        style: const TextStyle(
                            fontSize: 11, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded,
                        size: 18, color: AppTheme.textMuted),
                    onSelected: (v) {
                      if (v == 'edit') {
                        onEdit(exp);
                      } else if (v == 'delete') {
                        onDelete(exp.id);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 18, color: AppTheme.danger),
                            SizedBox(width: 8),
                            Text('Delete',
                                style: TextStyle(color: AppTheme.danger)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (exp.isPartiallyPaid) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppTheme.warning.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded,
                          color: AppTheme.warning, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Partial: ${AppTheme.formatMoney(exp.totalPaid, symbol: sym)} / ${AppTheme.formatMoney(exp.expectedTotalAmount!, symbol: sym)} (${AppTheme.formatMoney(exp.remainingToPay, symbol: sym)} left)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => onAddPayment(exp),
                        child: const Text('+ Pay Rest'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _EstimatedBudgetTab extends StatelessWidget {
  final SplitGroup group;
  final GroupSummary summary;
  final VoidCallback onAddBudgetItem;
  final void Function(String) onDeleteBudgetItem;

  const _EstimatedBudgetTab({
    required this.group,
    required this.summary,
    required this.onAddBudgetItem,
    required this.onDeleteBudgetItem,
  });

  @override
  Widget build(BuildContext context) {
    final sym = group.currencySymbol;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          gradient: AppTheme.heroGradient,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Budget Overview',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onAddBudgetItem,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Item'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _StatCol(
                      label: 'Total Estimated',
                      value: AppTheme.formatMoney(
                          summary.totalEstimatedBudget,
                          symbol: sym),
                      color: AppTheme.secondary,
                    ),
                  ),
                  Expanded(
                    child: _StatCol(
                      label: 'Remaining Budget',
                      value: AppTheme.formatMoney(summary.remainingBudget,
                          symbol: sym),
                      color: AppTheme.warning,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Planned Items',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        if (group.budgetItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No estimated items yet. Add full room cost, travel, or food estimates.',
              style: TextStyle(color: AppTheme.textMuted),
            ),
          )
        else
          ...group.budgetItems.map((item) {
            final perPerson = item.involvedMemberIds.isNotEmpty
                ? item.estimatedAmount / item.involvedMemberIds.length
                : item.estimatedAmount;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.category} · ~${AppTheme.formatMoney(perPerson, symbol: sym)}/person',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      AppTheme.formatMoney(item.estimatedAmount, symbol: sym),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.secondary,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          size: 18, color: AppTheme.textMuted),
                      onPressed: () => onDeleteBudgetItem(item.id),
                    ),
                  ],
                ),
              ),
            );
          }),
        if (summary.totalEstimatedBudget > 0) ...[
          const SizedBox(height: 12),
          const Text(
            'Estimated Share Per Person',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ...summary.memberBalances.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    MemberAvatar(
                      name: b.member.name,
                      colorValue: b.member.avatarColorValue,
                      size: 34,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        b.member.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      'Est. ${AppTheme.formatMoney(b.estimatedShare, symbol: sym)}',
                      style: const TextStyle(
                        color: AppTheme.primaryLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SettleUpTab extends StatelessWidget {
  final SplitGroup group;
  final GroupSummary summary;
  final String? myId;
  final Future<void> Function(SettlementInstruction) onMarkSettled;

  const _SettleUpTab({
    required this.group,
    required this.summary,
    required this.myId,
    required this.onMarkSettled,
  });

  @override
  Widget build(BuildContext context) {
    final sym = group.currencySymbol;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Who Pays Whom (Simplified)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        if (summary.settlements.isEmpty)
          GlassCard(
            child: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: AppTheme.success),
                SizedBox(width: 10),
                Text(
                  'Everyone is all settled up!',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          )
        else
          ...summary.settlements.map((s) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                borderColor: AppTheme.primary.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    MemberAvatar(
                      name: s.fromMember.name,
                      colorValue: s.fromMember.avatarColorValue,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                  fontSize: 14, color: Colors.white),
                              children: [
                                TextSpan(
                                  text: s.fromMember.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                const TextSpan(
                                  text: ' pays ',
                                  style: TextStyle(color: AppTheme.textMuted),
                                ),
                                TextSpan(
                                  text: s.toMember.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppTheme.formatMoney(s.amount, symbol: sym),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => onMarkSettled(s),
                      child: const Text('Mark Paid'),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 16),
        const Text(
          'Individual Breakdown',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        ...summary.memberBalances.map((b) {
          final isPositive = b.netBalance >= 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  MemberAvatar(
                    name: b.member.name,
                    colorValue: b.member.avatarColorValue,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.member.id == myId
                              ? '${b.member.name} (You)'
                              : b.member.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Paid: ${AppTheme.formatMoney(b.netPaidOut, symbol: sym)} · Share: ${AppTheme.formatMoney(b.expenseShare, symbol: sym)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppTheme.formatMoney(b.netBalance, symbol: sym),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isPositive
                              ? AppTheme.success
                              : AppTheme.danger,
                        ),
                      ),
                      Text(
                        isPositive ? 'gets back' : 'owes',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
