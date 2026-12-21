import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/ui/shared/transaction_row.dart';

void main() {
  test('title-cases all-caps names, short given names included', () {
    expect(displayName('KOFI ADJEI MENSAH'), 'Kofi Adjei Mensah');
    expect(displayName('AMA MENSAH'), 'Ama Mensah');
    expect(displayName('YAW BOATENG'), 'Yaw Boateng');
  });

  test('keeps known acronyms and vowel-less tokens', () {
    expect(displayName('MTN AIRTIME'), 'MTN Airtime');
    expect(displayName('ECG PREPAID'), 'ECG Prepaid');
    expect(displayName('KWAME K. ASANTE'), 'Kwame K. Asante');
  });

  test('leaves mixed-case names untouched', () {
    expect(displayName('McDonald Osei'), 'McDonald Osei');
  });
}
