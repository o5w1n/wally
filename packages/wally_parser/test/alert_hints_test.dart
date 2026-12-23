import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

import 'support/fixture_loader.dart';

void main() {
  group('AlertHints.of', () {
    test('reads the first amount that is not a balance, fee or tax', () {
      final hints = AlertHints.of(
        'Your new balance: GHS 90.00. Fee was GHS 0.50 Tax was GHS -. '
        'You paid GHS1,250.50 to SOMEBODY.',
      );
      expect(hints.amountPesewas, 125050);
      expect(hints.direction, Direction.outflow);
    });

    test('leaves the amount empty when none is clear', () {
      expect(AlertHints.of('Hello').amountPesewas, isNull);
      expect(
        AlertHints.of('Current Balance: GHS 12.34.').amountPesewas,
        isNull,
      );
      expect(AlertHints.of('You paid GHS 0.00').amountPesewas, isNull);
    });

    test('money received is money in', () {
      expect(
        AlertHints.of('Payment received for GHS 3.00 from JOHN').direction,
        Direction.inflow,
      );
    });

    test('spots airtime and bundles', () {
      expect(AlertHints.of('GHS 3.00 for MTN BUNDLE').isAirtimeOrData, isTrue);
      expect(AlertHints.of('GHS 3.00 to MTN AIRTIME').isAirtimeOrData, isTrue);
      expect(AlertHints.of('GHS 3.00 to KOFI').isAirtimeOrData, isFalse);
    });

    test('agrees with the parser on every real fixture', () {
      for (final fixture in loadMomoFixtures()) {
        final result = const MtnMomoParser().parse(
          'MobileMoney',
          fixture.body,
          0,
        );
        if (result is! Parsed) continue;
        final hints = AlertHints.of(fixture.body);
        expect(
          (hints.amountPesewas, hints.direction),
          (result.txn.amountPesewas, result.txn.direction),
          reason: fixture.relativePath,
        );
      }
    });
  });
}
