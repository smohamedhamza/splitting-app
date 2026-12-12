Future<void> downloadAndInstallApk({
  required String url,
  required String version,
  required void Function(double progress, String status) onProgress,
}) async {
  throw UnsupportedError('In-app APK install is only supported on Android.');
}
