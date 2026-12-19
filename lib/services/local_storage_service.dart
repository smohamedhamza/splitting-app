import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/friend.dart';
import '../models/friend_request.dart';
import '../models/split_group.dart';
import '../models/user_profile.dart';

class SyncConfig {
  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool autoSyncEnabled;

  const SyncConfig({
    this.supabaseUrl = 'https://okybzsbtvervkbnnfmjg.supabase.co',
    this.supabaseAnonKey =
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9reWJ6c2J0dmVydmtibm5mbWpnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc2NjgzNTUsImV4cCI6MjExMzI0NDM1NX0.IgQU791hEiH5PK6UuN59G6E6ZZC8nnOlWV1qKz4Bgic',
    this.autoSyncEnabled = true,
  });

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  SyncConfig copyWith({
    String? supabaseUrl,
    String? supabaseAnonKey,
    bool? autoSyncEnabled,
  }) {
    return SyncConfig(
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
        'autoSyncEnabled': autoSyncEnabled,
      };

  factory SyncConfig.fromJson(Map<String, dynamic> json) {
    return SyncConfig(
      supabaseUrl: json['supabaseUrl'] as String? ?? '',
      supabaseAnonKey: json['supabaseAnonKey'] as String? ?? '',
      autoSyncEnabled: json['autoSyncEnabled'] as bool? ?? false,
    );
  }
}

class LocalStorageService {
  static const _keyProfile = 'splitty_profile_v1';
  static const _keyFriends = 'splitty_friends_v1';
  static const _keyFriendRequests = 'splitty_friend_requests_v1';
  static const _keyGroups = 'splitty_groups_v1';
  static const _keySyncConfig = 'splitty_sync_config_v1';

  Future<UserProfile?> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyProfile);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProfile, jsonEncode(profile.toJson()));
  }

  Future<List<Friend>> loadFriends() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyFriends);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Friend.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFriends(List<Friend> friends) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyFriends,
      jsonEncode(friends.map((f) => f.toJson()).toList()),
    );
  }

  Future<List<FriendRequest>> loadFriendRequests() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyFriendRequests);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => FriendRequest.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFriendRequests(List<FriendRequest> requests) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyFriendRequests,
      jsonEncode(requests.map((r) => r.toJson()).toList()),
    );
  }

  Future<List<SplitGroup>> loadGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyGroups);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SplitGroup.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveGroups(List<SplitGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyGroups,
      jsonEncode(groups.map((g) => g.toJson()).toList()),
    );
  }

  Future<SyncConfig> loadSyncConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySyncConfig);
    if (raw == null || raw.isEmpty) return const SyncConfig();
    try {
      return SyncConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const SyncConfig();
    }
  }

  Future<void> saveSyncConfig(SyncConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySyncConfig, jsonEncode(config.toJson()));
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyProfile);
    await prefs.remove(_keyFriends);
    await prefs.remove(_keyGroups);
  }
}
