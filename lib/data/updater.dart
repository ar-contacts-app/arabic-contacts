import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The app's own version. Keep in sync with pubspec.yaml.
const appVersion = '1.0.10';

const releasesApi =
    'https://api.github.com/repos/ar-contacts-app/arabic-contacts/releases/latest';

/// Compares dotted versions such as `1.0.2` and `v1.2.0`.
/// Returns -1 when [a] is older, 0 when equal, 1 when newer.
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    return clean
        .split('.')
        .map((s) => int.tryParse(RegExp(r'^\d+').stringMatch(s) ?? '') ?? 0)
        .toList();
  }

  final x = parts(a);
  final y = parts(b);
  final n = x.length > y.length ? x.length : y.length;
  for (var i = 0; i < n; i++) {
    final l = i < x.length ? x[i] : 0;
    final r = i < y.length ? y[i] : 0;
    if (l != r) return l < r ? -1 : 1;
  }
  return 0;
}

/// One published app version, with the download link of its APK if present.
class Release {
  final String version;
  final String? apkUrl;
  const Release(this.version, this.apkUrl);
}

/// Reads the newest public release from the release page JSON.
Release? parseRelease(String json) {
  try {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final tag = (map['tag_name'] as String?)?.trim();
    if (tag == null || tag.isEmpty) return null;
    String? url;
    final assets = map['assets'];
    if (assets is List) {
      for (final a in assets) {
        if (a is Map &&
            (a['name'] as String?)?.toLowerCase().endsWith('.apk') == true) {
          url = a['browser_download_url'] as String?;
          if (url != null && url.isNotEmpty) break;
          url = null;
        }
      }
    }
    return Release(tag.replaceFirst(RegExp(r'^[vV]'), ''), url);
  } catch (_) {
    return null;
  }
}

/// Reads the newest release. Returns null when the device is offline or the
/// response cannot be used.
Future<Release?> fetchLatestRelease(
    {Duration timeout = const Duration(seconds: 15)}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.getUrl(Uri.parse(releasesApi));
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    req.headers.set(HttpHeaders.userAgentHeader, 'arabic-contacts/$appVersion');
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) {
      await res.drain<void>();
      return null;
    }
    final body = await res.transform(utf8.decoder).join();
    return parseRelease(body);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

const _installChannel = MethodChannel('com.ahib.arabic_contacts/install');

/// Downloads the APK into the app cache. [onProgress] receives 0..1.
Future<File> downloadApk(String url,
    {void Function(double)? onProgress,
    Duration timeout = const Duration(minutes: 5)}) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, 'arabic-contacts-$appVersion.apk'));
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'arabic-contacts/$appVersion');
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final total = res.contentLength;
    final sink = file.openWrite();
    var got = 0;
    await for (final chunk in res) {
      sink.add(chunk);
      got += chunk.length;
      if (total > 0 && onProgress != null) onProgress(got / total);
    }
    await sink.flush();
    await sink.close();
    return file;
  } finally {
    client.close(force: true);
  }
}

/// Hands the downloaded APK to Android's installer.
/// Returns `installed`, `needPermission` or `error`.
Future<String> installApk(String path) async {
  try {
    final r =
        await _installChannel.invokeMethod<String>('installApk', {'path': path});
    return r ?? 'error';
  } catch (_) {
    return 'error';
  }
}
