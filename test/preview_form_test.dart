import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/data/contact.dart';
import 'package:arabic_contacts/ui/contacts_page.dart';
import 'package:arabic_contacts/ui/contact_form_dialog.dart';

void main() {
  testWidgets('form previews', (t) async {
    final fl = FontLoader('Thmanyah')
      ..addFont(
        Future.value(
          ByteData.view(
            File('assets/fonts/ThmanyahSans.otf').readAsBytesSync().buffer,
          ),
        ),
      );
    await fl.load();
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3.0;
    final seed = [
      const Contact(
        id: 1,
        name: 'أحمد محمد الشافعي',
        phone: '010 1234 5678',
        extraPhones: ['011 2222 3333', '012 4444 5555'],
        nationalId: '29801011234567',
        favorite: true,
        createdAt: 1,
      ),
      const Contact(
        id: 2,
        name: 'سارة عبد الرحمن',
        phone: '011 2345 6789',
        favorite: true,
        createdAt: 2,
      ),
      const Contact(
        id: 3,
        name: 'مها إبراهيم سيد',
        phone: '012 3456 7890',
        createdAt: 3,
      ),
    ];
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Thmanyah'),
          builder: (ctx, ch) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(padding: const EdgeInsets.only(top: 26)),
              child: ch!,
            ),
          ),
          home: ContactsPage(seed: seed),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/cf_main.png'));

    // Edit existing contact with 2 extra numbers + ID.
    await t.longPress(find.text('أحمد محمد الشافعي'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/cf_edit.png'));
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();

    // Call chooser.
    final ctx = t.element(find.byType(Scaffold).first);
    showAddContactDialog(ctx);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('addPhone')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('extraPhone0')), '011 5555 6666');
    await t.enterText(
      find.byKey(const Key('nationalId')),
      '298010112345678999',
    );
    await t.pumpAndSettle();
    expect(
      (t.widget(
        find.byKey(const Key('nationalId')),
      ) as TextField).controller!.text.length,
      14,
    );
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/cf_add.png'));

    await t.enterText(find.byKey(const Key('nationalId')), '2980101');
    await t.pumpAndSettle();
    await t.tap(find.text('حفظ على الجهاز'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/cf_err.png'));
  });

  testWidgets('keyboard and chooser previews', (t) async {
    final fl = FontLoader('Thmanyah')
      ..addFont(
        Future.value(
          ByteData.view(
            File('assets/fonts/ThmanyahSans.otf').readAsBytesSync().buffer,
          ),
        ),
      );
    await fl.load();
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3.0;
    final seed = [
      const Contact(
        id: 1,
        name: 'الحاج رشاد مستودع الأنابيب',
        phone: '+201281441554',
        extraPhones: ['28857272768683'],
        favorite: true,
        createdAt: 1,
      ),
      const Contact(
        id: 2,
        name: 'أ. رباب',
        phone: '011 26235029',
        favorite: true,
        createdAt: 2,
      ),
      const Contact(
        id: 3,
        name: 'إبراهيم رشدي',
        phone: '+201113933039',
        createdAt: 3,
      ),
      const Contact(
        id: 4,
        name: 'أحمد',
        phone: '010 1111 2222',
        extraPhones: [
          '011 2222 3333',
          '012 3333 4444',
          '015 4444 5555',
          '010 5555 6666',
        ],
        createdAt: 4,
      ),
    ];
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Thmanyah'),
          builder: (ctx, ch) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(padding: const EdgeInsets.only(top: 26)),
              child: ch!,
            ),
          ),
          home: ContactsPage(seed: seed),
        ),
      ),
    );
    await t.pumpAndSettle();
    // Chooser with 2 numbers.
    await t.tap(find.byKey(const Key('call-1')));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('/tmp/cf_chooser2.png'),
    );
    await t.tap(find.byKey(const Key('chooserCancel')));
    await t.pumpAndSettle();
    // Chooser with 5 numbers (long list).
    await t.tap(find.byKey(const Key('call-4')));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('/tmp/cf_chooser5.png'),
    );
    await t.tap(find.byKey(const Key('chooserCancel')));
    await t.pumpAndSettle();

    // Add sheet with the keyboard open.
    t.view.viewInsets = const FakeViewPadding(bottom: 900);
    final ctx = t.element(find.byType(Scaffold).first);
    showAddContactDialog(ctx);
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/cf_kb_add.png'));
    await t.tap(find.byKey(const Key('addPhone')));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('formScroll')), const Offset(0, -400));
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('/tmp/cf_kb_scrolled.png'),
    );
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    // Edit sheet with the keyboard open.
    await t.longPress(find.text('أحمد').first);
    await t.pumpAndSettle();
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('/tmp/cf_kb_edit.png'),
    );
    t.view.resetViewInsets();
  });

  test('model round trip keeps old single-number rows', () {
    final old = Contact.fromMap({
      'id': 1,
      'name': 'a',
      'phone': '010',
      'photo_path': null,
      'favorite': 0,
      'created_at': 1,
    });
    expect(old.phones, ['010']);
    expect(old.nationalId, '');
    final c = Contact.fromMap(
      const Contact(
        id: 2,
        name: 'b',
        phone: '1',
        extraPhones: ['2', '3'],
        nationalId: '12345678901234',
        createdAt: 2,
      ).toMap(),
    );
    expect(c.phones, ['1', '2', '3']);
    expect(c.nationalId.length, 14);
  });

  test('appVersion matches pubspec', () {
    final v = RegExp(
      r'^version:\s*([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    final src = File('lib/data/updater.dart').readAsStringSync();
    expect(src.contains("appVersion = '$v'"), true);
  });
}
