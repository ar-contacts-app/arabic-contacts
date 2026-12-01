import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/main.dart';
import 'package:arabic_contacts/ui/contact_form_dialog.dart';

void main() {
  testWidgets('app renders and add dialog types text under ar-EG', (t) async {
    await t.pumpWidget(const ContactsApp());
    await t.pump(const Duration(milliseconds: 300));
    expect(tester(t), isNull);
    showAddContactDialog(t.element(find.byType(Scaffold).first));
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byType(TextField).first, 'اختبار');
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
Object? tester(WidgetTester t) => t.takeException();
