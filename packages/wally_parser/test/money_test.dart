import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  group('Money.parsePesewas & Money.tryParsePesewas', () {
    test('parses comma-grouped and standard decimal amounts', () {
      expect(Money.parsePesewas('1,250.50'), 125050);
      expect(Money.parsePesewas('1,692.27'), 169227);
      expect(Money.tryParsePesewas('1,250.50'), 125050);
      expect(Money.tryParsePesewas('1,692.27'), 169227);
    });

    test('parses sub-cedi and zero amounts', () {
      expect(Money.parsePesewas('0.53'), 53);
      expect(Money.parsePesewas('0.38'), 38);
      expect(Money.parsePesewas('0.05'), 5);
      expect(Money.parsePesewas('0.00'), 0);
    });

    test('parses whole cedi amounts without decimal point', () {
      expect(Money.parsePesewas('3'), 300);
      expect(Money.parsePesewas('100'), 10000);
    });

    test(
      'parses currency prefixes case-insensitively and single decimal digit',
      () {
        expect(Money.parsePesewas('GHS 45.20'), 4520);
        expect(Money.parsePesewas('GH₵ 1,000.00'), 100000);
        expect(Money.parsePesewas('GHC45.2'), 4520);
        expect(Money.parsePesewas('ghs 45.20'), 4520);
        expect(Money.parsePesewas('  gh₵ 10.5  '), 1050);
        expect(Money.parsePesewas('ghc 12'), 1200);
      },
    );

    test('rejects invalid formats with FormatException and null', () {
      const invalidInputs = <String>[
        '10.555',
        '1.005',
        '-5.00',
        '',
        '   ',
        'GHS',
        'GH₵ ',
        'abc',
        '12.3.4',
        '12 34',
        '12.',
        '.50',
        '35,00',
        '1,23.45',
        ',50',
        '100,',
        '1,2,3',
      ];

      for (final input in invalidInputs) {
        expect(
          () => Money.parsePesewas(input),
          throwsFormatException,
          reason: 'Expected FormatException for invalid money input',
        );
        expect(Money.tryParsePesewas(input), isNull);
      }
    });

    test('enforces 64-bit integer pesewa overflow boundary', () {
      expect(Money.parsePesewas('92233720368547758.07'), 9223372036854775807);
      expect(
        Money.tryParsePesewas('92233720368547758.07'),
        9223372036854775807,
      );

      expect(
        () => Money.parsePesewas('92233720368547758.08'),
        throwsFormatException,
      );
      expect(Money.tryParsePesewas('92233720368547758.08'), isNull);
    });
  });

  group('Money.formatPlain', () {
    test('formats exact pesewas without symbol or separators', () {
      expect(Money.formatPlain(125050), '1250.50');
      expect(Money.formatPlain(1005), '10.05');
      expect(Money.formatPlain(7), '0.07');
      expect(Money.formatPlain(0), '0.00');
      expect(Money.formatPlain(-250), '-2.50');
    });

    test('round-trips through tryParsePesewas', () {
      for (final pesewas in [0, 1, 99, 100, 1005, 125050, 999999999]) {
        expect(Money.tryParsePesewas(Money.formatPlain(pesewas)), pesewas);
      }
    });
  });

  group('Money.formatGhs', () {
    test('formats standard amounts with thousands separators', () {
      expect(Money.formatGhs(125050), 'GH₵1,250.50');
      expect(Money.formatGhs(100000000), 'GH₵1,000,000.00');
      expect(Money.formatGhs(5), 'GH₵0.05');
      expect(Money.formatGhs(0), 'GH₵0.00');
    });

    test('respects trimZeroDecimals', () {
      expect(Money.formatGhs(10000, trimZeroDecimals: true), 'GH₵100');
      expect(Money.formatGhs(10050, trimZeroDecimals: true), 'GH₵100.50');
      expect(Money.formatGhs(0, trimZeroDecimals: true), 'GH₵0');
    });

    test('respects showSign and negative amounts', () {
      expect(Money.formatGhs(-4500), '-GH₵45.00');
      expect(Money.formatGhs(-4500, showSign: true), '-GH₵45.00');
      expect(Money.formatGhs(4500, showSign: true), '+GH₵45.00');
      expect(Money.formatGhs(0, showSign: true), 'GH₵0.00');
      expect(
        Money.formatGhs(-10000, showSign: true, trimZeroDecimals: true),
        '-GH₵100',
      );
    });
  });
}
