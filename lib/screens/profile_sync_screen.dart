import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/local_storage_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/member_avatar.dart';

class ProfileSyncScreen extends StatefulWidget {
  const ProfileSyncScreen({super.key});

  @override
  State<ProfileSyncScreen> createState() => _ProfileSyncScreenState();
}

class _ProfileSyncScreenState extends State<ProfileSyncScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _usernameCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _supabaseUrlCtrl;
  late TextEditingController _supabaseKeyCtrl;
  bool _autoSync = false;

  static const _sqlSnippet = '''create table if not exists splitty_users (
  username text primary key,
  name text not null,
  email text default '',
  updated_at timestamptz default now()
);

create table if not exists splitty_groups (
  invite_code text primary key,
  payload jsonb not null,
  version int default 1,
  updated_at timestamptz default now()
);

create table if not exists splitty_friend_requests (
  id text primary key,
  from_name text not null,
  from_username text not null,
  from_email text default '',
  to_username text not null,
  status text default 'pending',
  created_at timestamptz default now()
);''';

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _nameCtrl = TextEditingController(text: provider.profile?.name ?? '');
    _usernameCtrl =
        TextEditingController(text: provider.profile?.username ?? '');
    _emailCtrl = TextEditingController(text: provider.profile?.email ?? '');
    _supabaseUrlCtrl =
        TextEditingController(text: provider.syncConfig.supabaseUrl);
    _supabaseKeyCtrl =
        TextEditingController(text: provider.syncConfig.supabaseAnonKey);
    _autoSync = provider.syncConfig.autoSyncEnabled;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _supabaseUrlCtrl.dispose();
    _supabaseKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    await context.read<AppProvider>().saveProfile(
          name: _nameCtrl.text,
          username: _usernameCtrl.text,
          email: _emailCtrl.text,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile saved locally')),
      );
    }
  }

  Future<void> _saveSyncConfig() async {
    await context.read<AppProvider>().updateSyncConfig(
          SyncConfig(
            supabaseUrl: _supabaseUrlCtrl.text.trim(),
            supabaseAnonKey: _supabaseKeyCtrl.text.trim(),
            autoSyncEnabled: _autoSync,
          ),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cloud sync settings saved')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppProvider>().profile;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Sync')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassCard(
            gradient: AppTheme.heroGradient,
            child: Row(
              children: [
                MemberAvatar(
                  name: profile?.name ?? 'Me',
                  colorValue: profile?.avatarColorValue ?? 0xFF6366F1,
                  size: 52,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.name ?? 'User',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '@${profile?.username ?? 'username'}',
                        style: const TextStyle(color: AppTheme.secondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Identity',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _usernameCtrl,
                  decoration: const InputDecoration(labelText: 'Username'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(labelText: 'Gmail ID'),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveProfile,
                    child: const Text('Save Profile'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!kIsWeb)
            GlassCard(
              child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AppTheme.cardDarkElevated,
                child: Icon(Icons.system_update_rounded,
                    color: AppTheme.primaryLight),
              ),
              title: const Text('Check for App Updates'),
              subtitle: const Text(
                'Checks GitHub Releases for newer APK versions',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final info = await UpdateService().checkForUpdate();
                if (!context.mounted) return;
                    if (info == null || info.errorMessage != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            info?.errorMessage ?? 'Could not check updates',
                          ),
                        ),
                      );
                    } else if (info.isUpdateAvailable) {
                      UpdateService().showUpdateDialog(context, info);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'You are on the latest version (v${info.currentVersion})'),
                        ),
                      );
                    }
                  },
                ),
              ),
          const SizedBox(height: 16),
          GlassCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: AppTheme.cardDarkElevated,
                child: Icon(Icons.storage_rounded, color: AppTheme.secondary),
              ),
              title: const Text('Reload Local Cache'),
              subtitle: const Text(
                'Check phone storage for any saved groups & friends',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              trailing: const Icon(Icons.refresh_rounded),
              onTap: () async {
                final provider = context.read<AppProvider>();
                await provider.loadFromStorage();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Loaded ${provider.groups.length} group(s) and ${provider.friends.length} friend(s) from local cache',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 12),
              leading: const CircleAvatar(
                backgroundColor: AppTheme.cardDarkElevated,
                child: Icon(Icons.phonelink_setup_rounded,
                    color: AppTheme.textMuted),
              ),
              title: const Text(
                'Switching Phones? (Backup & Restore)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Only needed when moving all data to a new phone',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              children: [
                const Text(
                  'Copy your full SPLB1 backup code on your old phone, then paste it under Restore on your new phone.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final code = context
                              .read<AppProvider>()
                              .exportFullBackup();
                          Clipboard.setData(ClipboardData(text: code));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Full backup code copied!')),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy Backup'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          final ctrl = TextEditingController();
                          showDialog(
                            context: context,
                            builder: (dCtx) => AlertDialog(
                              backgroundColor: AppTheme.cardDarkElevated,
                              title: const Text('Restore Backup'),
                              content: TextField(
                                controller: ctrl,
                                maxLines: 3,
                                minLines: 1,
                                decoration: const InputDecoration(
                                  hintText: 'Paste SPLB1:... backup code',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () async {
                                    final ok = await context
                                        .read<AppProvider>()
                                        .importFullBackup(ctrl.text);
                                    if (dCtx.mounted) Navigator.pop(dCtx);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(ok
                                              ? 'All data restored!'
                                              : 'Invalid backup code'),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Restore'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.restore_rounded, size: 16),
                        label: const Text('Restore'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
