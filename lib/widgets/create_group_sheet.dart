import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/group_member.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({super.key});

  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _quickFriendCtrl = TextEditingController();
  String _emoji = '✈️';
  String _currency = '₹';
  final Set<String> _selectedFriendIds = {};
  final List<GroupMember> _inlineMembers = [];

  static const _emojis = ['✈️', '🏖️', '🏠', '🍕', '🚗', '🎉', '🏔️', '🎮'];
  static const _currencies = ['₹', '\$', '€', '£'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _quickFriendCtrl.dispose();
    super.dispose();
  }

  void _addInlineFriend() {
    final name = _quickFriendCtrl.text.trim();
    if (name.isEmpty) return;
    final colorIdx =
        (_inlineMembers.length + 1) % AppProvider.avatarColors.length;
    setState(() {
      _inlineMembers.add(
        GroupMember(
          id: 'mem_${DateTime.now().microsecondsSinceEpoch}_${_inlineMembers.length}',
          name: name,
          username: name.toLowerCase().replaceAll(RegExp(r'\s+'), ''),
          avatarColorValue: AppProvider.avatarColors[colorIdx],
        ),
      );
      _quickFriendCtrl.clear();
    });
  }

  Future<void> _create() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }

    final provider = context.read<AppProvider>();
    final selectedFromFriends = provider.friends
        .where((f) => _selectedFriendIds.contains(f.id))
        .map(
          (f) => GroupMember(
            id: f.id,
            name: f.name,
            username: f.username,
            email: f.email,
            avatarColorValue: f.avatarColorValue,
          ),
        )
        .toList();

    final group = await provider.createGroup(
      name: _nameCtrl.text,
      description: _descCtrl.text,
      emoji: _emoji,
      currencySymbol: _currency,
      additionalMembers: [...selectedFromFriends, ..._inlineMembers],
    );

    if (mounted) {
      Navigator.pop(context, group);
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = context.watch<AppProvider>().friends;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
            const SizedBox(height: 16),
            const Text(
              'Create Group',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _emojis.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final e = _emojis[i];
                  final selected = e == _emoji;
                  return GestureDetector(
                    onTap: () => setState(() => _emoji = e),
                    child: Container(
                      width: 44,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primary.withValues(alpha: 0.25)
                            : AppTheme.inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? AppTheme.primary
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(e, style: const TextStyle(fontSize: 20)),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Group Name',
                hintText: 'e.g. Goa Trip, Flatmates',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description (Optional)',
                      hintText: 'e.g. Weekend villa & travel',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButtonHideUnderline(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.inputBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: DropdownButton<String>(
                      value: _currency,
                      dropdownColor: AppTheme.cardDarkElevated,
                      items: _currencies
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _currency = v);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Add Friends to Group',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            if (friends.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: friends.map((f) {
                  final selected = _selectedFriendIds.contains(f.id);
                  return FilterChip(
                    label: Text(f.name),
                    selected: selected,
                    selectedColor: AppTheme.primary.withValues(alpha: 0.25),
                    checkmarkColor: AppTheme.primaryLight,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedFriendIds.add(f.id);
                        } else {
                          _selectedFriendIds.remove(f.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickFriendCtrl,
                    textCapitalization: TextCapitalization.words,
                    onSubmitted: (_) => _addInlineFriend(),
                    decoration: const InputDecoration(
                      hintText: 'Quick-add friend name (e.g. Prashant)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.cardDarkElevated,
                  ),
                  onPressed: _addInlineFriend,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ),
            if (_inlineMembers.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _inlineMembers
                    .map(
                      (m) => Chip(
                        label: Text(m.name),
                        onDeleted: () => setState(
                          () => _inlineMembers.removeWhere((x) => x.id == m.id),
                        ),
                      ),
                    )
                    .toList(),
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
                onPressed: _create,
                child: const Text(
                  'Create Group',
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
