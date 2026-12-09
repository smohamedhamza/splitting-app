import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/split_group.dart';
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

  /// Encodes a group into a compact shareable string (GZip + Base64)
  /// for instant offline/WhatsApp sharing between friends.
  static String exportGroupCode(SplitGroup group) {
    final jsonBytes = utf8.encode(jsonEncode(group.toJson()));
    final compressed = gzip.encode(jsonBytes);
    return '$_syncPrefix${base64Url.encode(compressed)}';
  }

  /// Decodes a shareable group sync code back into a [SplitGroup].
  static SplitGroup? importGroupCode(String code) {
    try {
      final trimmed = code.trim();
      if (!trimmed.startsWith(_syncPrefix)) return null;
      final b64 = trimmed.substring(_syncPrefix.length);
      final compressed = base64Url.decode(b64);
      final jsonBytes = gzip.decode(compressed);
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
}
