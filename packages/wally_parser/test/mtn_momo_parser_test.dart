import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

import 'support/fixture_loader.dart';

String _enumToSnakeCase(String enumName) {
  return enumName.replaceAllMapped(
    RegExp(r'([A-Z])'),
    (match) => '_${match.group(1)!.toLowerCase()}',
  );
}

void main() {
  final fixtures = loadMomoFixtures();
  final parser = MtnMomoParser();

  group('MtnMomoParser metadata and sender matching', () {
    test('reports expected provider and version', () {
      expect(parser.provider, Provider.mtnMomo);
      expect(parser.version, 2);
    });

    test('accepts MobileMoney case-insensitively and rejects others', () {
      expect(parser.accepts('MobileMoney'), isTrue);
      expect(parser.accepts('mobilemoney'), isTrue);
      expect(parser.accepts('MOBILEMONEY'), isTrue);
      expect(parser.accepts('Telecel'), isFalse);
      expect(parser.accepts(''), isFalse);

      final registry = ParserRegistry([parser]);
      expect(registry.parserFor('MobileMoney'), same(parser));
      expect(registry.parserFor('Telecel'), isNull);
    });
  });

  group('Quail + 2026 MTN MoMo fixtures', () {
    test('contains all 105 fixtures (and at least 50)', () {
      expect(fixtures.length, greaterThanOrEqualTo(50));
      expect(fixtures.length, 105);
    });

    test('fixture folders match expected TransactionType or unrecognised', () {
      for (final fixture in fixtures) {
        final expectedFolder = switch (fixture.expected) {
          Parsed(txn: final txn) => _enumToSnakeCase(txn.type.name),
          Unrecognised() => 'unrecognised',
          NotATransaction() => 'not_a_transaction',
        };
        expect(
          fixture.folderName,
          expectedFolder,
          reason: 'fixture ${fixture.relativePath}',
        );
      }
    });

    for (final fixture in fixtures) {
      test('parses ${fixture.relativePath}', () {
        final actual = parser.parse(
          fixture.sender,
          fixture.body,
          fixture.receivedAt,
        );
        expect(
          actual,
          equals(fixture.expected),
          reason: 'fixture ${fixture.relativePath}',
        );
        if (actual is Parsed && fixture.expectedDirection != null) {
          expect(
            actual.txn.direction,
            fixture.expectedDirection,
            reason: 'fixture ${fixture.relativePath}',
          );
        }
      });
    }
  });

  group('MtnMomoParser template quirks and edge cases', () {
    const fallbackTimestamp = 1790000000000;

    test('handles space before period after Current Balance in RECEIVED', () {
      const sms =
          'Payment received for GHS 25.00 from AMA MENSAH '
          'Current Balance: GHS 100.00 . Available Balance: GHS 100.00. '
          'Reference: Lunch. Transaction ID: 12345678901. '
          'TRANSACTION FEE: 0.00';

      final result = parser.parse('MobileMoney', sms, fallbackTimestamp);
      expect(
        result,
        const Parsed(
          ParsedTransaction(
            type: TransactionType.transferIn,
            amountPesewas: 2500,
            feePesewas: 0,
            taxPesewas: null,
            balanceAfterPesewas: 10000,
            counterpartyName: 'AMA MENSAH',
            counterpartyId: null,
            reference: 'Lunch',
            providerTxnId: '12345678901',
            occurredAt: fallbackTimestamp,
          ),
        ),
      );
    });

    test('handles missing period before Available Balance in CASH_OUT', () {
      const sms =
          'Cash Out made for GHS 50.00 to AGENT ONE. '
          'Current Balance: GHS 200.00 Available Balance: GHS 200.00. '
          'Transaction ID: 12345678902. '
          'Fee charged: GHS 0.50 TAX charged: GHS 0.00.';

      final result = parser.parse('MobileMoney', sms, fallbackTimestamp);
      expect(
        result,
        const Parsed(
          ParsedTransaction(
            type: TransactionType.cashOut,
            amountPesewas: 5000,
            feePesewas: 50,
            taxPesewas: 0,
            balanceAfterPesewas: 20000,
            counterpartyName: 'AGENT ONE',
            counterpartyId: null,
            reference: null,
            providerTxnId: '12345678902',
            occurredAt: fallbackTimestamp,
          ),
        ),
      );
    });

    test('maps hyphen reference ("-") to null across templates', () {
      const receivedSms =
          'Payment received for GHS 10.00 from KOFI BOATENG '
          'Current Balance: GHS 50.00 . Available Balance: GHS 50.00. '
          'Reference: -. Transaction ID: 12345678903. '
          'TRANSACTION FEE: 0.00';
      const billSms =
          'Your payment of GHS 15.00 to ECG PREPAID has been completed at '
          '2026-10-08 22:57:45. Reference: -. Your new balance: GHS 35.00. '
          'Fee was GHS 0.00 Tax was GHS 0.00. '
          'Financial Transaction Id: 12345678904. External Transaction Id: -.';
      const paymentMadeSms =
          'Payment made for GHS 20.00 to AMA SERWAA. '
          'Current Balance: GHS 15.00. Available Balance: GHS 15.00. '
          'Reference: -. Transaction ID: 12345678905. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

      expect(
        (parser.parse(
          'MobileMoney',
          receivedSms,
          fallbackTimestamp,
        ) as Parsed).txn.reference,
        isNull,
      );
      expect(
        (parser.parse(
          'MobileMoney',
          billSms,
          fallbackTimestamp,
        ) as Parsed).txn.reference,
        isNull,
      );
      expect(
        (parser.parse(
          'MobileMoney',
          paymentMadeSms,
          fallbackTimestamp,
        ) as Parsed).txn.reference,
        isNull,
      );
    });

    test('parses BILL_PAYMENT completed timestamp in UTC (Africa/Accra)', () {
      const sms =
          'Your payment of GHS 1,692.27 to Bills.INV has been completed at '
          '2026-10-08 22:57:45. Reference: Acme Ltd. '
          'Your new balance: GHS 177.23. Fee was GHS 0.00 Tax was GHS 0.00. '
          'Financial Transaction Id: 91323392227. External Transaction Id: -.';

      final expectedUtcMs = DateTime.utc(
        2026,
        10,
        8,
        22,
        57,
        45,
      ).millisecondsSinceEpoch;
      final result =
          parser.parse('MobileMoney', sms, fallbackTimestamp) as Parsed;

      expect(result.txn.occurredAt, expectedUtcMs);
      expect(result.txn.occurredAt, isNot(fallbackTimestamp));
    });

    test('normalizes line breaks and doubled spaces identically', () {
      const singleLine =
          'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
          'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
          'Reference: Food. Transaction ID: 90007948831. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';
      const messyWhitespace =
          '  Payment made  for GHS 40.00\nto  KOFI  ADJEI\r\nMENSAH.  '
          'Current Balance:   GHS 801.53.\nAvailable Balance: GHS 801.53.  '
          'Reference:\tFood.  Transaction ID: 90007948831.\n'
          'Fee charged: GHS 0.00   TAX charged: GHS 0.00.  ';

      expect(
        parser.parse('MobileMoney', messyWhitespace, fallbackTimestamp),
        equals(parser.parse('MobileMoney', singleLine, fallbackTimestamp)),
      );
    });

    test('returns Unrecognised for truncated bodies without partial parse', () {
      expect(
        parser.parse(
          'MobileMoney',
          'Payment made for GHS 50.00 to',
          fallbackTimestamp,
        ),
        const Unrecognised(),
      );
    });

    test('returns Unrecognised for invalid calendar date in BILL_PAYMENT', () {
      const sms =
          'Your payment of GHS 50.00 to ECG PREPAID has been completed at '
          '2026-13-45 10:00:00. Reference: Meter. '
          'Your new balance: GHS 150.00. Fee was GHS 0.00 Tax was GHS 0.00. '
          'Financial Transaction Id: 91323392299. External Transaction Id: -.';

      expect(
        parser.parse('MobileMoney', sms, fallbackTimestamp),
        const Unrecognised(),
      );
    });

    test('returns Unrecognised instead of throwing on overflowing amount', () {
      const sms =
          'Payment made for GHS 99999999999999999999.00 to KOFI MENSAH. '
          'Current Balance: GHS 100.00. Available Balance: GHS 100.00. '
          'Reference: Test. Transaction ID: 90007948899. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

      expect(
        parser.parse('MobileMoney', sms, fallbackTimestamp),
        const Unrecognised(),
      );
    });

    test('strips 2026 MoMo app promo footer on Payment received and Cash Out', () {
      const receivedWithFooter =
          'Payment received for GHS 15.00 from AMA MENSAH '
          'Current Balance: GHS 115.00 . Available Balance: GHS 115.00. '
          'Reference: Lunch. Transaction ID: 12345678903. '
          'TRANSACTION FEE: 0.00 Download the MoMo App for a Faster & Easier Experience. '
          'Click here: https://mtnmymomo.onelink.me/XJOt/MoMo';
      const cashOutWithFooter =
          'Cash Out made for GHS 50.00 to AGENT ONE. '
          'Current Balance: GHS 65.00 Available Balance: GHS 65.00. '
          'Transaction ID: 12345678904. '
          'Fee charged: GHS0.50 Tax charged: 0. '
          'Download the MoMo App for a Faster & Easier Experience. '
          'Click here: https://mtnmymomo.onelink.me/XJOt/MoMo';

      final rec = parser.parse('MobileMoney', receivedWithFooter, fallbackTimestamp);
      expect(rec, isA<Parsed>());
      expect((rec as Parsed).txn.amountPesewas, 1500);

      final cash = parser.parse('MobileMoney', cashOutWithFooter, fallbackTimestamp);
      expect(cash, isA<Parsed>());
      expect((cash as Parsed).txn.type, TransactionType.cashOut);
      expect(cash.txn.feePesewas, 50);
      expect(cash.txn.taxPesewas, 0);
    });
  });
}
