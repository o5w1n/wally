import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

import 'support/fixture_loader.dart';

void main() {
  final fixtures = loadMomoFixtures();
  final parser = MtnMomoParser();
  final redactor = AlertRedactor();

  group('AlertRedactor fixture invariants', () {
    test('vocabulary matches all words extracted from read fixtures', () {
      final wordPattern = RegExp(r'\p{L}+', unicode: true);
      final extracted = <String>{
        'airtime',
        'bank',
        'bills',
        'bundle',
        'interest',
        'inv',
        'mmibkpush',
        'mtn',
        'payments',
      };

      for (final fixture in fixtures) {
        if (fixture.expected case Parsed(:final txn)) {
          var cleaned = fixture.body;
          final counterpartyName = txn.counterpartyName;
          if (counterpartyName != null && counterpartyName.isNotEmpty) {
            cleaned = cleaned.replaceFirst(counterpartyName, ' ');
          }
          final reference = txn.reference;
          if (reference != null && reference.isNotEmpty) {
            cleaned = cleaned.replaceFirst(reference, ' ');
          }
          for (final match in wordPattern.allMatches(cleaned)) {
            extracted.add(match.group(0)!.toLowerCase());
          }
        } else if (fixture.expected is Reversal) {
          for (final match in wordPattern.allMatches(fixture.body)) {
            extracted.add(match.group(0)!.toLowerCase());
          }
        }
      }

      expect(redactor.vocabulary, equals(extracted));
      expect(redactor.vocabulary, equals(kMomoVocabulary));
      expect(redactor.vocabulary.length, 80);
    });

    test('preserves GHS amounts and timestamps and masks long numbers across all 112 fixtures', () {
      final amountPattern = RegExp(r'GHS [\d,]+\.\d{2}');
      final timestampPattern = RegExp(r'\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}');
      final longNumberPattern = RegExp(r'(?<![\d.,])\d{6,}(?![\d.,])');

      for (final fixture in fixtures) {
        final original = fixture.body;
        final redacted = redactor.redact(original);

        expect(
          redacted.length,
          original.length,
          reason: 'length changed for ${fixture.relativePath}',
        );

        final originalAmounts = amountPattern
            .allMatches(original)
            .map((m) => m.group(0)!)
            .toList();
        final redactedAmounts = amountPattern
            .allMatches(redacted)
            .map((m) => m.group(0)!)
            .toList();
        expect(
          redactedAmounts,
          equals(originalAmounts),
          reason: 'amounts changed for ${fixture.relativePath}',
        );

        final originalTimestamps = timestampPattern
            .allMatches(original)
            .map((m) => m.group(0)!)
            .toList();
        final redactedTimestamps = timestampPattern
            .allMatches(redacted)
            .map((m) => m.group(0)!)
            .toList();
        expect(
          redactedTimestamps,
          equals(originalTimestamps),
          reason: 'timestamps changed for ${fixture.relativePath}',
        );

        for (final match in longNumberPattern.allMatches(original)) {
          final originalNumber = match.group(0)!;
          final maskedSpan = redacted.substring(match.start, match.end);
          expect(
            maskedSpan,
            isNot(equals(originalNumber)),
            reason: 'long number unchanged in ${fixture.relativePath}',
          );
          expect(
            redacted,
            isNot(contains(originalNumber)),
            reason:
                'long number still present in redacted ${fixture.relativePath}',
          );
        }
      }
    });

    test('redact-then-parse parity holds across all 108 Parsed fixtures', () {
      var parsedCount = 0;
      for (final fixture in fixtures) {
        if (fixture.expected case Parsed(txn: final expectedTxn)) {
          parsedCount++;
          final redacted = redactor.redact(fixture.body);
          final actual = parser.parse('MobileMoney', redacted, 1700000000000);

          expect(
            actual,
            isA<Parsed>(),
            reason: 'failed to parse redacted ${fixture.relativePath}',
          );
          final actualTxn = (actual as Parsed).txn;
          expect(
            actualTxn.type,
            expectedTxn.type,
            reason: 'type mismatch for ${fixture.relativePath}',
          );
          expect(
            actualTxn.direction,
            expectedTxn.direction,
            reason: 'direction mismatch for ${fixture.relativePath}',
          );
          expect(
            actualTxn.amountPesewas,
            expectedTxn.amountPesewas,
            reason: 'amountPesewas mismatch for ${fixture.relativePath}',
          );
          expect(
            actualTxn.feePesewas,
            expectedTxn.feePesewas,
            reason: 'feePesewas mismatch for ${fixture.relativePath}',
          );
          expect(
            actualTxn.taxPesewas,
            expectedTxn.taxPesewas,
            reason: 'taxPesewas mismatch for ${fixture.relativePath}',
          );
          expect(
            actualTxn.balanceAfterPesewas,
            expectedTxn.balanceAfterPesewas,
            reason: 'balanceAfterPesewas mismatch for ${fixture.relativePath}',
          );
        }
      }
      expect(parsedCount, 108);
    });
  });

  group('AlertRedactor edge cases and hiddenRanges', () {
    test(
      'redacts mixed-case, accented names, phones, and tracks hiddenRanges',
      () {
        const original =
            'Payment made for GHS 40.00 to Émile Kofi-Mensah '
            '(0244123456, 233551234567). Ref: Lunch!\nNext line.';
        const expectedText =
            'Payment made for GHS 40.00 to xxxxx xxxx-xxxxxx '
            '(0000000000, 233000000000). xxx: xxxxx!\nxxxx xxxx.';

        final result = redactor.redactWithRanges(original);
        expect(result.text, expectedText);
        expect(redactor.redact(original), expectedText);

        final redactedSlices = result.hiddenRanges
            .map((r) => r.slice(result.text))
            .toList();
        expect(redactedSlices, <String>[
          'xxxxx',
          'xxxx',
          'xxxxxx',
          '0000000000',
          '233000000000',
          'xxx',
          'xxxxx',
          'xxxx',
          'xxxx',
        ]);

        final originalSlices = result.hiddenRanges
            .map((r) => r.slice(original))
            .toList();
        expect(originalSlices, <String>[
          'Émile',
          'Kofi',
          'Mensah',
          '0244123456',
          '233551234567',
          'Ref',
          'Lunch',
          'Next',
          'line',
        ]);
      },
    );

    test('handles comma-prefixed long numbers and all-zero numbers', () {
      const original =
          'Payment made for GHS 100000.00 to 123,1012926924756. '
          'ID: 000000 and 233000000000. Balance: GHS 100000.50.';
      const expected =
          'Payment made for GHS 100000.00 to 123,0000000000000. '
          'ID: 011111 xxx 233111111111. Balance: GHS 100000.50.';

      expect(redactor.redact(original), expected);
    });

    test('masks phone numbers written with separators', () {
      const cases = {
        'to 024 412 3456.': 'to 000 000 0000.',
        'to 024-412-3456,': 'to 000-000-0000,',
        'to 024.412.3456.': 'to 000.000.0000.',
        'to (024) 412 3456': 'to (000) 000 0000',
        'to +233 24 412 3456': 'to +233 00 000 0000',
        'to +233 (0)24 412 3456': 'to +233 (0)00 000 0000',
        'to 0 2 4 4 1 2 3 4 5 6': 'to 0 0 0 0 0 0 0 0 0 0',
        'to 024 412 3456 GHS 50.00': 'to 000 000 0000 GHS 50.00',
      };
      for (final MapEntry(key: original, value: expected) in cases.entries) {
        final result = redactor.redactWithRanges(original);
        expect(result.text, expected);
        expect(result.hiddenRanges, hasLength(1), reason: original);
      }
    });

    test('does not mistake amounts, dates or short ids for phone numbers', () {
      const unchanged = [
        'GHS 0.00. 90000 GHS 0.25 9000 1234',
        'Fee GHS 0.25 2026-12-01 10:15:00',
        'at 2026-12-01 10:15:00. Reference: 12345',
        'at 02-12-2026 10:15:00',
        'ID: 02412 GHS 1,024.41',
      ];
      for (final original in unchanged) {
        expect(redactor.redact(original), original);
      }
    });

    test('keeps short numbers like 2026 unmasked', () {
      const original = 'Payment made since 2026 for GHS 10.00. ID: 12345.';
      final result = redactor.redactWithRanges(original);

      expect(result.text, 'Payment made xxxxx 2026 for GHS 10.00. ID: 12345.');
      expect(result.hiddenRanges.map((r) => r.slice(original)), <String>['since']);
    });

    test(
      'extraVocabulary preserves additional non-MTN words case-insensitively',
      () {
        final customRedactor = AlertRedactor(
          extraVocabulary: const {'Telecel', 'CashIn'},
        );

        expect(customRedactor.vocabulary.contains('telecel'), isTrue);
        expect(customRedactor.vocabulary.contains('cashin'), isTrue);
        expect(
          () => customRedactor.vocabulary.add('mutated'),
          throwsUnsupportedError,
        );

        const original = 'Telecel CashIn payment for Alice: GHS 25.00.';
        final result = customRedactor.redactWithRanges(original);
        expect(result.text, 'Telecel CashIn payment for xxxxx: GHS 25.00.');
        expect(result.hiddenRanges.map((r) => r.slice(original)), <String>[
          'Alice',
        ]);
      },
    );

    test('RedactedRange and RedactedAlert value equality and hashCode', () {
      const a = RedactedAlert('Payment xxx', [RedactedRange(8, 11)]);
      final b = RedactedAlert(
        'Payment xxx',
        List.of([const RedactedRange(8, 11)]),
      );
      const c = RedactedAlert('Payment xxx', [RedactedRange(8, 10)]);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });
}
