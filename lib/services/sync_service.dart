import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import '../models/friend_request.dart';
import '../models/split_group.dart';
import '../models/user_profile.dart';
import 'local_storage_service.dart';

class SyncResult {
  final bool success;
  final String message;
  final SplitGroup? group;

  const SyncResult({
    required this.success,
    required this.message,
    this.group,
  });
}

class SyncService {
  static const _syncPrefix = 'SPL1:';

  /// Encodes a group into a shareable string (UTF-8 + Base64Url)
  /// that works on both Android and Web/iOS browsers.
  static String exportGroupCode(SplitGroup group) {
    final jsonBytes = utf8.encode(jsonEncode(group.toJson()));
    return '$_syncPrefix${base64Url.encode(jsonBytes)}';
  }

  /// Decodes a shareable group sync code back into a [SplitGroup].
  /// Supports both plain UTF-8 Base64Url and legacy GZip-compressed SPL1 codes.
  static SplitGroup? importGroupCode(String code) {
    try {
      final trimmed = code.trim();
      if (!trimmed.startsWith(_syncPrefix)) return null;
      final b64 = trimmed.substring(_syncPrefix.length).replaceAll(RegExp(r'\s+'), '');
      final rawBytes = base64Url.decode(base64Url.normalize(b64));
      List<int> jsonBytes = rawBytes;
      // GZip magic header is 0x1f, 0x8b
      if (rawBytes.length >= 2 && rawBytes[0] == 0x1f && rawBytes[1] == 0x8b) {
        jsonBytes = GZipDecoder().decodeBytes(rawBytes);
      }
      final map = jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>;
      return SplitGroup.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// Pushes a group snapshot to Supabase REST table `splitty_groups`
  /// keyed by `invite_code`.
  static Future<SyncResult> pushGroupToCloud(
    SplitGroup group,
    SyncConfig config,
  ) async {
    if (!config.isConfigured || !config.autoSyncEnabled) {
      return const SyncResult(
        success: false,
        message: 'Cloud sync not enabled',
      );
    }

    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse('$baseUrl/rest/v1/splitty_groups');
      final response = await http
          .post(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode({
              'invite_code': group.inviteCode,
              'payload': group.toJson(),
              'version': group.version,
              'updated_at': group.updatedAt.toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const SyncResult(
          success: true,
          message: 'Synced to group cloud',
        );
      }
      return SyncResult(
        success: false,
        message: 'Sync error (${response.statusCode})',
      );
    } catch (e) {
      return SyncResult(success: false, message: 'Offline ($e)');
    }
  }

  /// Pulls a group by [inviteCode] from Supabase REST table `splitty_groups`.
  static Future<SyncResult> pullGroupFromCloud(
    String inviteCode,
    SyncConfig config,
  ) async {
    if (!config.isConfigured) {
      return const SyncResult(
        success: false,
        message: 'Cloud sync not configured',
      );
    }

    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final cleanCode = inviteCode.trim().toUpperCase();
      final uri = Uri.parse(
        '$baseUrl/rest/v1/splitty_groups?invite_code=eq.$cleanCode&select=payload',
      );
      final response = await http
          .get(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final list = jsonDecode(response.body) as List<dynamic>;
        if (list.isEmpty) {
          return const SyncResult(
            success: false,
            message: 'Group not found on cloud',
          );
        }
        final payload =
            (list.first as Map<String, dynamic>)['payload'] as Map<String, dynamic>;
        return SyncResult(
          success: true,
          message: 'Group fetched',
          group: SplitGroup.fromJson(payload),
        );
      }
      return SyncResult(
        success: false,
        message: 'Fetch failed (${response.statusCode})',
      );
    } catch (e) {
      return SyncResult(success: false, message: 'Offline ($e)');
    }
  }

  /// Sends a friend request to [splitty_friend_requests] table in Supabase.
  static Future<bool> sendFriendRequest(
    FriendRequest request,
    SyncConfig config,
  ) async {
    if (!config.isConfigured) return false;
    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse('$baseUrl/rest/v1/splitty_friend_requests');
      final response = await http
          .post(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode({
              'id': request.id,
              'from_name': request.fromName,
              'from_username': request.fromUsername.toLowerCase(),
              'from_email': request.fromEmail,
              'to_username': request.toUsername.toLowerCase(),
              'status': request.status.name,
              'created_at': request.createdAt.toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Fetches pending incoming friend requests for [myUsername].
  static Future<List<FriendRequest>> fetchIncomingFriendRequests(
    String myUsername,
    SyncConfig config,
  ) async {
    if (!config.isConfigured || myUsername.trim().isEmpty) return [];
    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final cleanUser =
          Uri.encodeComponent(myUsername.trim().replaceAll('@', '').toLowerCase());
      final uri = Uri.parse(
        '$baseUrl/rest/v1/splitty_friend_requests?to_username=eq.$cleanUser&status=eq.pending&order=created_at.desc',
      );
      final response = await http
          .get(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final list = jsonDecode(response.body) as List<dynamic>;
        return list
            .map((e) => FriendRequest.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  /// Updates a friend request status (`accepted` or `declined`) in Supabase.
  static Future<bool> respondToFriendRequest(
    String requestId,
    FriendRequestStatus status,
    SyncConfig config,
  ) async {
    if (!config.isConfigured) return false;
    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse(
        '$baseUrl/rest/v1/splitty_friend_requests?id=eq.${Uri.encodeComponent(requestId)}',
      );
      final response = await http
          .patch(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'status': status.name}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Registers or updates the user's @username + name in `splitty_users`.
  static Future<bool> upsertUserProfile(
    UserProfile profile,
    SyncConfig config,
  ) async {
    if (!config.isConfigured || profile.username.trim().isEmpty) return false;
    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse('$baseUrl/rest/v1/splitty_users');
      final response = await http
          .post(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode({
              'username': profile.username.trim().toLowerCase(),
              'name': profile.name.trim(),
              'email': profile.email.trim(),
              'updated_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Looks up a user's real name/email by @username from `splitty_users`.
  static Future<Map<String, String>?> lookupUserByUsername(
    String username,
    SyncConfig config,
  ) async {
    final clean = username.trim().replaceAll('@', '').toLowerCase();
    if (!config.isConfigured || clean.isEmpty) return null;
    try {
      final baseUrl = config.supabaseUrl.trim().replaceAll(RegExp(r'/$'), '');
      final uri = Uri.parse(
        '$baseUrl/rest/v1/splitty_users?username=eq.${Uri.encodeComponent(clean)}&select=username,name,email',
      );
      final response = await http
          .get(
            uri,
            headers: {
              'apikey': config.supabaseAnonKey.trim(),
              'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final list = jsonDecode(response.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final row = list.first as Map<String, dynamic>;
          return {
            'username': row['username'] as String? ?? clean,
            'name': row['name'] as String? ?? '',
            'email': row['email'] as String? ?? '',
          };
        }
      }
    } catch (_) {}
    return null;
  }
}
