import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/data/updater.dart';

void main() {
  test('versions compare by number, not by text', () {
    expect(compareVersions('1.0.1', '1.0.2'), -1);
    expect(compareVersions('v1.0.2', '1.0.2'), 0);
    expect(compareVersions('1.2', '1.1.9'), 1);
    expect(compareVersions('2.0.0', '10.0.0'), -1);
    expect(compareVersions('1.0.2+3', '1.0.2'), 0);
  });

  test('release json gives the version and the apk link', () {
    const body = '{"tag_name":"v1.0.3","assets":['
        '{"name":"notes.txt","browser_download_url":"https://x/notes.txt"},'
        '{"name":"app-release.apk","browser_download_url":"https://x/a.apk"}]}';
    final r = parseRelease(body)!;
    expect(r.version, '1.0.3');
    expect(r.apkUrl, 'https://x/a.apk');
    expect(parseRelease('{}'), isNull);
    expect(parseRelease('not json'), isNull);
  });
}
