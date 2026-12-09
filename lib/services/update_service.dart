import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';

class AppUpdateInfo {
  final bool isUpdateAvailable;
  final String currentVersion;
  final String latestVersion;
  final String releaseNotes;
  final String downloadUrl;
  final String releaseUrl;
  final String? errorMessage;

  const AppUpdateInfo({
    required this.isUpdateAvailable,
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.releaseUrl,
    this.errorMessage,
  });
}

class UpdateService {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  static const String _githubOwner = 'smohamedhamza';
  static const String _githubRepo = 'splitting-app';

  static const String _apiUrl =
      'https://api.github.com/repos/$_githubOwner/$_githubRepo/releases/latest';
  static const String _fallbackDownloadUrl =
      'https://github.com/$_githubOwner/$_githubRepo/releases/latest/download/Splitty.apk';
  static const String _fallbackReleaseUrl =
      'https://github.com/$_githubOwner/$_githubRepo/releases/latest';

  bool _hasCheckedOnStartup = false;

  Future<AppUpdateInfo?> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version.trim();
      final currentBuild = packageInfo.buildNumber.trim();
      final fullCurrent = currentBuild.isNotEmpty
          ? '$currentVersion+$currentBuild'
          : currentVersion;

      final response = await http
          .get(
            Uri.parse(_apiUrl),
            headers: {
              'Accept': 'application/vnd.github.v3+json',
              'User-Agent': 'Splitty-App',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        return AppUpdateInfo(
          isUpdateAvailable: false,
          currentVersion: fullCurrent,
          latestVersion: fullCurrent,
          releaseNotes: '',
          downloadUrl: _fallbackDownloadUrl,
          releaseUrl: _fallbackReleaseUrl,
          errorMessage: response.statusCode == 404
              ? 'No published release found (or repo is private)'
              : 'GitHub returned HTTP ${response.statusCode}',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String? ?? '').trim();
      final cleanTag = rawTag.replaceAll(RegExp(r'^[vV]'), '');
      final releaseNotes = (data['body'] as String? ?? '').trim();
      final releaseUrl = data['html_url'] as String? ?? _fallbackReleaseUrl;

      String downloadUrl = _fallbackDownloadUrl;
      final assets = data['assets'] as List<dynamic>? ?? [];
      for (final asset in assets) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('.apk')) {
          downloadUrl =
              asset['browser_download_url'] as String? ?? _fallbackDownloadUrl;
          break;
        }
      }

      final available =
          cleanTag.isNotEmpty && _isVersionGreater(cleanTag, fullCurrent);

      return AppUpdateInfo(
        isUpdateAvailable: available,
        currentVersion: fullCurrent,
        latestVersion: cleanTag.isNotEmpty ? cleanTag : fullCurrent,
        releaseNotes: releaseNotes.isNotEmpty
            ? releaseNotes
            : 'New improvements and bug fixes are ready.',
        downloadUrl: downloadUrl,
        releaseUrl: releaseUrl,
      );
    } catch (e) {
      return AppUpdateInfo(
        isUpdateAvailable: false,
        currentVersion: '',
        latestVersion: '',
        releaseNotes: '',
        downloadUrl: _fallbackDownloadUrl,
        releaseUrl: _fallbackReleaseUrl,
        errorMessage: 'Network error: $e',
      );
    }
  }

  /// Compares versions formatted as `major.minor.patch` or `major.minor.patch+build`.
  static bool _isVersionGreater(String latest, String current) {
    final latestParts = latest.split('+');
    final currentParts = current.split('+');

    final latestSemver =
        latestParts[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final currentSemver =
        currentParts[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();

    for (var i = 0; i < 3; i++) {
      final l = i < latestSemver.length ? latestSemver[i] : 0;
      final c = i < currentSemver.length ? currentSemver[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }

    final latestBuild =
        latestParts.length > 1 ? (int.tryParse(latestParts[1]) ?? 0) : 0;
    final currentBuild =
        currentParts.length > 1 ? (int.tryParse(currentParts[1]) ?? 0) : 0;
    return latestBuild > currentBuild;
  }

  Future<void> checkAndShowPromptOnStartup(BuildContext context) async {
    if (_hasCheckedOnStartup) return;
    _hasCheckedOnStartup = true;

    await Future.delayed(const Duration(seconds: 2));
    if (!context.mounted) return;

    final info = await checkForUpdate();
    if (info != null && info.isUpdateAvailable && context.mounted) {
      showUpdateDialog(context, info);
    }
  }

  void showUpdateDialog(BuildContext context, AppUpdateInfo info) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDarkElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.system_update_rounded,
                color: AppTheme.primaryLight,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Update Available',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.success.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'v${info.currentVersion}  →  v${info.latestVersion}',
                  style: const TextStyle(
                    color: AppTheme.success,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'What\'s New',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                info.releaseNotes,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Later'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: () async {
              Navigator.pop(ctx);
              final uri = Uri.parse(info.downloadUrl);
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Update Now'),
          ),
        ],
      ),
    );
  }
}
