import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/settlement_engine.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/create_group_sheet.dart';
import '../widgets/glass_card.dart';
import 'friends_screen.dart';
import 'group_detail_screen.dart';
import 'profile_sync_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService().checkAndShowPromptOnStartup(context);
    });
  }

  void _openCreateGroup() async {
    final created = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CreateGroupSheet(),
    );
    if (created != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GroupDetailScreen(groupId: created.id),
        ),
      );
    }
  }

  void _showJoinGroupDialog() {
    final codeCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDarkElevated,
        title: const Text('Join or Import Group'),
        content: TextField(
          controller: codeCtrl,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(
            labelText: 'Invite Code or SPL1: Sync Code',
            hintText: 'Paste 6-char code or SPL1:... snapshot',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final res = await context
                  .read<AppProvider>()
                  .joinGroupByCode(codeCtrl.text);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(res.message)),
                );
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      _GroupsTab(
        onCreateGroup: _openCreateGroup,
        onJoinGroup: _showJoinGroupDialog,
      ),
      const FriendsScreen(),
      const ProfileSyncScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.workspaces_outline),
            selectedIcon: Icon(Icons.workspaces_rounded),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Friends',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Profile & Sync',
          ),
        ],
      ),
    );
  }
}

class _GroupsTab extends StatelessWidget {
  final VoidCallback onCreateGroup;
  final VoidCallback onJoinGroup;

  const _GroupsTab({
    required this.onCreateGroup,
    required this.onJoinGroup,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final groups = provider.groups;
    final myId = provider.profile?.id;

    double overallNet = 0;
    for (final g in groups) {
      final summary = SettlementEngine.calculate(g);
      final mine = summary.memberBalances.where((b) => b.member.id == myId);
      if (mine.isNotEmpty) {
        overallNet += mine.first.netBalance;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Splitty'),
        actions: [
          IconButton(
            tooltip: 'Play 5-Friend Demo',
            onPressed: () {
              final demo =
                  context.read<AppProvider>().createDemoSandboxGroup();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroupDetailScreen(demoSandboxGroup: demo),
                ),
              );
            },
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: 'Join / Import Group',
            onPressed: onJoinGroup,
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
          IconButton(
            tooltip: 'New Group',
            onPressed: onCreateGroup,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          GlassCard(
            gradient: AppTheme.heroGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hey ${provider.profile?.name ?? 'there'} 👋',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Overall Balance',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppTheme.formatMoney(overallNet),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: overallNet >= 0
                                ? AppTheme.success
                                : AppTheme.danger,
                          ),
                        ),
                      ],
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: onCreateGroup,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('New Group'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (groups.isEmpty) ...[
            GlassCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Text('🏖️', style: TextStyle(fontSize: 40)),
                  const SizedBox(height: 10),
                  const Text(
                    'No groups yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Create a trip or flatmate group, or load our 5-friend Goa Trip demo to see room advances & settlements in action.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: onCreateGroup,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Create Group'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          final demo = provider.createDemoSandboxGroup();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  GroupDetailScreen(demoSandboxGroup: demo),
                            ),
                          );
                        },
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text('Play 5-Friend Demo'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            const Text(
              'Your Groups',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            ...groups.map((g) {
              final summary = SettlementEngine.calculate(g);
              final myBal = summary.memberBalances
                  .where((b) => b.member.id == myId)
                  .firstOrNull;
              final net = myBal?.netBalance ?? 0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GroupDetailScreen(groupId: g.id),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppTheme.cardDarkElevated,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(g.emoji,
                            style: const TextStyle(fontSize: 24)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${g.members.length} friends · Spent ${AppTheme.formatMoney(summary.totalSpentSoFar, symbol: g.currencySymbol)}',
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
                            AppTheme.formatMoney(net, symbol: g.currencySymbol),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: net >= 0
                                  ? AppTheme.success
                                  : AppTheme.danger,
                            ),
                          ),
                          Text(
                            net >= 0 ? 'gets back' : 'owes',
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
        ],
      ),
    );
  }
}
