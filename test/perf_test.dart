import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/data/contact.dart';
import 'package:arabic_contacts/ui/contacts_page.dart';

List<Contact> many(int n) => [
      for (var i = 0; i < n; i++)
        Contact(
          id: i + 1,
          name: 'جهة اتصال رقم $i',
          phone: '010 0000 ${i.toString().padLeft(4, '0')}',
          favorite: i % 9 == 0,
          createdAt: i,
        ),
    ];

Future<void> pumpPage(WidgetTester t, int n) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3.0;
  await t.pumpWidget(MaterialApp(home: ContactsPage(seed: many(n))));
  await t.pump();
}

void main() {
  testWidgets('a 500 contact list only builds what is on screen', (t) async {
    await pumpPage(t, 500);
    final blurs = find.byType(BackdropFilter).evaluate().length;
    debugPrint('PERF blurs=$blurs');
    expect(blurs, 0);
  });

  testWidgets('keystroke cost with 2000 contacts', (t) async {
    final first = Stopwatch()..start();
    await pumpPage(t, 2000);
    first.stop();
    final times = <int>[];
    for (var i = 0; i < 15; i++) {
      final sw = Stopwatch()..start();
      await t.enterText(find.byType(TextField), 'جهة اتصال رقم $i');
      await t.pump();
      sw.stop();
      times.add(sw.elapsedMilliseconds);
    }
    times.sort();
    debugPrint('PERF firstFrameMs=${first.elapsedMilliseconds} '
        'keystrokeMedianMs=${times[7]} min=${times.first} max=${times.last}');
    expect(first.elapsedMilliseconds, lessThan(5000));
  });
}
