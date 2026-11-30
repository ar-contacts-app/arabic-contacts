import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/data/contact.dart';
import 'package:arabic_contacts/main.dart';
import 'package:arabic_contacts/ui/contacts_page.dart';

Contact c(int i, String n, String p, bool f) =>
    Contact(id: i, name: n, phone: p, favorite: f, createdAt: i);

void main() {
  testWidgets('main screen preview', (t) async {
    final fl = FontLoader('Thmanyah')
      ..addFont(Future.value(ByteData.view(File('assets/fonts/ThmanyahSans.otf').readAsBytesSync().buffer)));
    await fl.load();
    t.view.physicalSize = const Size(758, 1516);
    t.view.devicePixelRatio = 1.76;
    final seed = [
      c(1, 'أحمد حسن', '010 1234 5678', true),
      c(2, 'سارة محمود', '011 2345 6789', true),
      c(3, 'مها إبراهيم', '012 3456 7890', false),
      c(4, 'يوسف علي', '015 4567 8901', false),
      c(5, 'هدى سمير', '010 9876 5432', false),
    ];
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Thmanyah'),
      builder: (ctx, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!),
      home: ContactsPage(seed: seed))));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/shot_main.png'));
    await t.tapAt(const Offset(41, 131));
    await t.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('/tmp/shot_sort.png'));
  });
}
