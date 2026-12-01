import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/data/contact.dart';
import 'package:arabic_contacts/ui/contacts_page.dart';
import 'package:arabic_contacts/ui/delete_dialog.dart';
import 'package:arabic_contacts/ui/import_picker.dart';

Contact c(int i, String n, String p, bool f) =>
    Contact(id: i, name: n, phone: p, favorite: f, createdAt: i);

/// Renders the screens at phone size so the layout can be checked by eye.
void main() {
  testWidgets('screens', (t) async {
    final fl = FontLoader('Thmanyah')
      ..addFont(Future.value(ByteData.view(
          File('assets/fonts/ThmanyahSans.otf').readAsBytesSync().buffer)));
    await fl.load();
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3.0;
    final seed = [
      c(1, 'أحمد محمد الشافعي', '010 1234 5678', true),
      c(2, 'سارة عبد الرحمن', '011 2345 6789', true),
      c(3, 'مها إبراهيم سيد', '012 3456 7890', false),
      c(4, 'يوسف علي حسن', '015 4567 8901', false),
      c(5, 'هدى سمير عبد الله', '010 9876 5432', false),
    ];
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Thmanyah'),
        builder: (ctx, ch) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(padding: const EdgeInsets.only(top: 26)),
            child: ch!,
          ),
        ),
        home: ContactsPage(seed: seed),
      ),
    ));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/v103_main.png'));

    // Sort menu expanded.
    await t.tap(find.byKey(const Key('sortButton')));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/v103_sort.png'));
    await t.tap(find.byKey(const Key('sortButton')));
    await t.pumpAndSettle();

    // Edit sheet, opened by long-press.
    await t.longPress(find.text('مها إبراهيم سيد'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/v103_edit.png'));
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();

    // Import picker with two contacts picked.
    final ctx = t.element(find.byType(Scaffold).first);
    showImportPicker(ctx, const [
      DeviceContact('أحمد محمد الشافعي', '010 1234 5678'),
      DeviceContact('بسمة عادل فتحي', '011 5551 2345'),
      DeviceContact('خالد منصور علي', '012 7778 8899'),
      DeviceContact('دعاء سامي رشاد', '015 3334 4455'),
      DeviceContact('رامي عبد الله زكي', '010 2223 3344'),
      DeviceContact('سلمى حسين عمر', '011 6667 7788'),
    ]);
    await t.pumpAndSettle();
    await t.tap(find.text('بسمة عادل فتحي'));
    await t.tap(find.text('خالد منصور علي'));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/v103_picker.png'));
    await t.tap(find.text('استيراد 2 جهة'));
    await t.pumpAndSettle();

    // Delete confirmation.
    showDeleteDialog(ctx, 'مها إبراهيم سيد');
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/v103_delete.png'));
    await t.tap(find.text('إلغاء'));
    await t.pumpAndSettle();
  });
}
