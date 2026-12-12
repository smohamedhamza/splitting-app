import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<void> downloadAndInstallApk({
  required String url,
  required String version,
  required void Function(double progress, String status) onProgress,
}) async {
  onProgress(0.0, 'Locating storage...');
  final dir = await getTemporaryDirectory();
  final targetFile = File('${dir.path}/splitty_v$version.apk');
  if (await targetFile.exists()) {
    try {
      await targetFile.delete();
    } catch (_) {}
  }

  onProgress(0.0, 'Connecting to GitHub...');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    Uri currentUri = Uri.parse(url);
    HttpClientResponse? response;

    for (var i = 0; i < 5; i++) {
      final request = await client.getUrl(currentUri);
      request.headers.set('User-Agent', 'Splitty-App');
      request.headers.set('Accept', 'application/octet-stream');
      request.followRedirects = false;
      final res = await request.close();
      if (res.statusCode == HttpStatus.movedPermanently ||
          res.statusCode == HttpStatus.movedTemporarily ||
          res.statusCode == HttpStatus.seeOther ||
          res.statusCode == HttpStatus.temporaryRedirect) {
        final loc = res.headers.value(HttpHeaders.locationHeader);
        if (loc != null && loc.isNotEmpty) {
          currentUri = Uri.parse(loc);
          continue;
        }
      }
      if (res.statusCode == HttpStatus.ok) {
        response = res;
        break;
      }
      throw Exception('Server returned HTTP ${res.statusCode}');
    }

    if (response == null) {
      throw Exception('Too many redirects while downloading APK');
    }

    final totalBytes = response.contentLength;
    int received = 0;
    final sink = targetFile.openWrite();

    await for (final chunk in response) {
      sink.add(chunk);
      received += chunk.length;
      if (totalBytes > 0) {
        final pct = (received / totalBytes).clamp(0.0, 1.0);
        final mbRecv = (received / (1024 * 1024)).toStringAsFixed(1);
        final mbTot = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
        onProgress(pct, 'Downloading $mbRecv / $mbTot MB...');
      } else {
        final mbRecv = (received / (1024 * 1024)).toStringAsFixed(1);
        onProgress(0.0, 'Downloading $mbRecv MB...');
      }
    }

    await sink.flush();
    await sink.close();

    onProgress(1.0, 'Opening Android installer...');
    final result = await OpenFilex.open(
      targetFile.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw Exception(result.message);
    }
  } finally {
    client.close(force: true);
  }
}
