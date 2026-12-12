import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/member_avatar.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  void _showAddFriendDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDarkElevated,
        title: const Text('Add Friend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Prashant',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: userCtrl,
              decoration: const InputDecoration(
                labelText: 'Username (Sends Friend Request)',
                hintText: 'e.g. @prashant',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Gmail ID (Optional)',
                hintText: 'e.g. prashant@gmail.com',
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
              if (nameCtrl.text.trim().isEmpty) return;
              final provider = context.read<AppProvider>();
              final hasUsername = userCtrl.text.trim().isNotEmpty;
              await provider.addFriend(
                name: nameCtrl.text,
                username: userCtrl.text,
                email: emailCtrl.text,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                if (hasUsername) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        provider.syncConfig.isConfigured
                            ? 'Friend request sent to @${userCtrl.text.trim().replaceAll('@', '')}!'
                            : 'Added locally (enable Cloud Sync to send live requests)',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final friends = provider.friends;
    final requests = provider.incomingRequests;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Friends'),
        actions: [
          IconButton(
            tooltip: 'Refresh Friend Requests',
            onPressed: () async {
              await provider.refreshFriendRequests();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Checked for friend requests')),
                );
              }
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Add Friend',
            onPressed: () => _showAddFriendDialog(context),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
        ],
      ),
      body: (friends.isEmpty && requests.isEmpty)
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.group_add_rounded,
                        size: 54, color: AppTheme.primaryLight),
                    const SizedBox(height: 14),
                    const Text(
                      'No friends added yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Add friends by their @username (sends a friend request) or just by name.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => _showAddFriendDialog(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Your First Friend'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: provider.refreshFriendRequests,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (requests.isNotEmpty) ...[
                    const Text(
                      'Incoming Friend Requests',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.secondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...requests.map(
                      (req) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          padding: const EdgeInsets.all(14),
                          borderColor:
                              AppTheme.secondary.withValues(alpha: 0.45),
                          child: Row(
                            children: [
                              MemberAvatar(
                                name: req.fromName,
                                colorValue: AppTheme.primary.toARGB32(),
                                size: 42,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      req.fromName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '@${req.fromUsername} wants to connect',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Decline',
                                icon: const Icon(Icons.close_rounded,
                                    color: AppTheme.danger),
                                onPressed: () =>
                                    provider.declineFriendRequest(req),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.success,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                ),
                                onPressed: () =>
                                    provider.acceptFriendRequest(req),
                                child: const Text('Accept'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (friends.isNotEmpty) ...[
                    const Text(
                      'Your Friends',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...friends.map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              MemberAvatar(
                                name: f.name,
                                colorValue: f.avatarColorValue,
                                size: 44,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          f.name,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (f.username.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: (f.isLinked
                                                      ? AppTheme.success
                                                      : AppTheme.warning)
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              f.isLinked
                                                  ? 'Connected'
                                                  : 'Requested',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: f.isLinked
                                                    ? AppTheme.success
                                                    : AppTheme.warning,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      f.email.isNotEmpty
                                          ? '${f.handle} · ${f.email}'
                                          : f.handle,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: AppTheme.textMuted, size: 20),
                                onPressed: () => provider.removeFriend(f.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
