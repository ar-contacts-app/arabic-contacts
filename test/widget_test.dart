import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_contacts/ui/contacts_page.dart';

void main() {
  test('Egyptian numbers map to wa.me format', () {
    expect(waNumberForTest('010 1234 5678'), '201012345678');
    expect(waNumberForTest('+20 100 000 0000'), '201000000000');
    expect(waNumberForTest('0020100'), '20100');
  });
}
