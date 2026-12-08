import 'package:flutter_test/flutter_test.dart';
import 'package:josent/features/auth/phone.dart';

void main() {
  test('keeps the local digits, whatever the user types or pastes', () {
    expect(CmPhone.digits('6 77 45 12 89'), '677451289');
    expect(CmPhone.digits('+237 6 77 45 12 89'), '677451289');
    expect(CmPhone.digits('00237677451289'), '677451289');
    expect(CmPhone.digits('6774512899999'), '677451289');
  });

  test('valid numbers have 9 digits and start with 6 or 2', () {
    expect(CmPhone.isValid('677451289'), isTrue);
    expect(CmPhone.isValid('222451289'), isTrue);
    expect(CmPhone.isValid('77451289'), isFalse);
    expect(CmPhone.isValid('777451289'), isFalse);
  });

  test('formats as typed and for display', () {
    expect(CmPhone.format('677451289'), '6 77 45 12 89');
    expect(CmPhone.format('6774'), '6 77 4');
    expect(CmPhone.display('+237677451289'), '+237 6 77 45 12 89');
    expect(CmPhone.display('+33612345678'), '+33612345678');
  });

  test('hints the operator from the prefix', () {
    expect(CmPhone.operator('67'), isNull);
    expect(CmPhone.operator('677'), 'MTN');
    expect(CmPhone.operator('652'), 'MTN');
    expect(CmPhone.operator('699'), 'Orange');
    expect(CmPhone.operator('656'), 'Orange');
    expect(CmPhone.operator('662'), 'Nexttel');
    expect(CmPhone.operator('222'), 'Camtel');
  });
}
