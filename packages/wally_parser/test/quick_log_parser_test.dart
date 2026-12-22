import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  group('QuickLogParser', () {
    group('plan specification cases', () {
      test('parses cash-pool waakye entry when hasCashPool is true', () {
        final draft = QuickLogParser.parse('35 waakye cash', hasCashPool: true);

        expect(draft.amountPesewas, 3500);
        expect(draft.direction, Direction.outflow);
        expect(draft.categorySlug, 'food_market');
        expect(draft.drawFromCashPool, isTrue);
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'waakye cash');
      });

      test('does not draw from cash pool when hasCashPool is false', () {
        final draft = QuickLogParser.parse('35 waakye cash', hasCashPool: false);

        expect(draft.amountPesewas, 3500);
        expect(draft.direction, Direction.outflow);
        expect(draft.categorySlug, 'food_market');
        expect(draft.drawFromCashPool, isFalse);
      });

      test('parses decimal trotro fare', () {
        final draft = QuickLogParser.parse('12.50 trotro');

        expect(draft.amountPesewas, 1250);
        expect(draft.direction, Direction.outflow);
        expect(draft.categorySlug, 'transport_fuel');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'trotro');
      });

      test('parses ECG prepaid utilities purchase', () {
        final draft = QuickLogParser.parse('bought 200 ECG prepaid');

        expect(draft.amountPesewas, 20000);
        expect(draft.direction, Direction.outflow);
        expect(draft.categorySlug, 'utilities_bills');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'bought ECG prepaid');
      });

      test('parses airtime/data bundle purchase', () {
        final draft = QuickLogParser.parse('5 cedis bundle');

        expect(draft.amountPesewas, 500);
        expect(draft.direction, Direction.outflow);
        expect(draft.categorySlug, 'airtime_data');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'cedis bundle');
      });

      test('parses freelance income as inflow', () {
        final draft = QuickLogParser.parse('received 500 freelance');

        expect(draft.direction, Direction.inflow);
        expect(draft.amountPesewas, 50000);
        expect(draft.categorySlug, 'income');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'received freelance');
      });

      test('drops confidence below 0.75 when multiple amounts appear', () {
        final draft = QuickLogParser.parse('paid 240 dinner and 20 parking');

        expect(draft.confidence, lessThan(0.75));
        expect(draft.note, 'paid 240 dinner and 20 parking');
      });

      test('handles missing amount with category match at low confidence', () {
        final draft = QuickLogParser.parse('paid for waakye');

        expect(draft.amountPesewas, isNull);
        expect(draft.confidence, lessThan(0.5));
        expect(draft.categorySlug, 'food_market');
        expect(draft.note, 'paid for waakye');
      });

      test('applies counterparty rules', () {
        final draft = QuickLogParser.parse(
          '45 kofi',
          counterpartyRules: {'kofi': 'family_gifts'},
        );

        expect(draft.amountPesewas, 4500);
        expect(draft.categorySlug, 'family_gifts');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'kofi');
      });

      test('handles empty and whitespace-only input', () {
        for (final input in ['', '   ', '\t\n  ']) {
          final draft = QuickLogParser.parse(input);
          expect(draft.amountPesewas, isNull);
          expect(draft.categorySlug, isNull);
          expect(draft.confidence, 0.0);
          expect(draft.note, '');
          expect(draft.direction, Direction.outflow);
          expect(draft.drawFromCashPool, isFalse);
        }
      });
    });

    group('tokenization and edge cases', () {
      test('does not confuse gob3 or 2x with monetary amounts', () {
        final gob3 = QuickLogParser.parse('15 gob3');
        expect(gob3.amountPesewas, 1500);
        expect(gob3.categorySlug, 'food_market');
        expect(gob3.confidence, greaterThanOrEqualTo(0.85));
        expect(gob3.note, 'gob3');

        final multiplier = QuickLogParser.parse('2x 10 trotro');
        expect(multiplier.amountPesewas, 1000);
        expect(multiplier.categorySlug, 'transport_fuel');
        expect(multiplier.confidence, greaterThanOrEqualTo(0.85));
        expect(multiplier.note, '2x trotro');
      });

      test('supports currency-prefixed amount tokens', () {
        final draft = QuickLogParser.parse('GHS50 bundle');

        expect(draft.amountPesewas, 5000);
        expect(draft.categorySlug, 'airtime_data');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'bundle');
      });

      test('counterpartyRules take precedence over lexicon case-insensitively', () {
        final draft = QuickLogParser.parse(
          '45 KOFI waakye',
          counterpartyRules: {'kofi': 'family_gifts'},
        );

        expect(draft.amountPesewas, 4500);
        expect(draft.categorySlug, 'family_gifts');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
      });

      test('supports multi-word counterparty rules', () {
        final draft = QuickLogParser.parse(
          '100 Mama Ama',
          counterpartyRules: {'mama ama': 'family_gifts'},
        );

        expect(draft.amountPesewas, 10000);
        expect(draft.categorySlug, 'family_gifts');
        expect(draft.confidence, greaterThanOrEqualTo(0.85));
        expect(draft.note, 'Mama Ama');
      });

      test('matches whole word cash only for drawFromCashPool', () {
        final cashew = QuickLogParser.parse('35 cashew', hasCashPool: true);
        expect(cashew.drawFromCashPool, isFalse);

        final upperCash = QuickLogParser.parse(
          '35 waakye CASH',
          hasCashPool: true,
        );
        expect(upperCash.drawFromCashPool, isTrue);
      });

      test('falls back to original trimmed input when removing single amount leaves empty note', () {
        final draft = QuickLogParser.parse('  50  ');

        expect(draft.amountPesewas, 5000);
        expect(draft.categorySlug, isNull);
        expect(draft.confidence, lessThan(0.75));
        expect(draft.note, '50');
      });

      test('keeps confidence below 0.75 when amount has unknown category', () {
        final draft = QuickLogParser.parse('50 misc');

        expect(draft.amountPesewas, 5000);
        expect(draft.categorySlug, isNull);
        expect(draft.confidence, lessThan(0.75));
        expect(draft.note, 'misc');
      });

      test('normalizes whitespace and covers remaining lexicon categories', () {
        final pharmacy = QuickLogParser.parse('  80   pharmacy  ');
        expect(pharmacy.amountPesewas, 8000);
        expect(pharmacy.categorySlug, 'health_pharmacy');
        expect(pharmacy.note, 'pharmacy');

        final rent = QuickLogParser.parse('1500\trent');
        expect(rent.amountPesewas, 150000);
        expect(rent.categorySlug, 'rent_housing');
        expect(rent.note, 'rent');

        final salary = QuickLogParser.parse('3000 salary');
        expect(salary.amountPesewas, 300000);
        expect(salary.direction, Direction.inflow);
        expect(salary.categorySlug, 'income');
      });

      test('strips harmless outer punctuation when probing amount tokens', () {
        for (final entry in [
          '(35.50) waakye',
          'waakye 35.50.',
          '35.50, waakye',
          'waakye 35.50!',
          'waakye 35.50?',
          'waakye 35.50;',
          'waakye 35.50:',
        ]) {
          final draft = QuickLogParser.parse(entry);
          expect(draft.amountPesewas, 3550, reason: entry);
          expect(draft.categorySlug, 'food_market', reason: entry);
          expect(draft.note, 'waakye', reason: entry);
        }

        final leadingDot = QuickLogParser.parse('.50 waakye');
        expect(leadingDot.amountPesewas, isNull);
      });

      test('folds standalone GHS/GH₵/GHC before amount without touching cedis', () {
        final ghs = QuickLogParser.parse('GHS 35 waakye');
        expect(ghs.amountPesewas, 3500);
        expect(ghs.categorySlug, 'food_market');
        expect(ghs.note, 'waakye');

        final cediSymbol = QuickLogParser.parse('GH₵ 12.50 trotro');
        expect(cediSymbol.amountPesewas, 1250);
        expect(cediSymbol.categorySlug, 'transport_fuel');
        expect(cediSymbol.note, 'trotro');

        final ghc = QuickLogParser.parse('ghc 50, bundle');
        expect(ghc.amountPesewas, 5000);
        expect(ghc.categorySlug, 'airtime_data');
        expect(ghc.note, 'bundle');

        final cedis = QuickLogParser.parse('5 cedis bundle');
        expect(cedis.amountPesewas, 500);
        expect(cedis.note, 'cedis bundle');
      });

      test('preserves Unicode letters and digits in boundaries and word tokens', () {
        final unicodeCounterparty = QuickLogParser.parse(
          '50 Kɔfi!',
          counterpartyRules: {'kɔfi': 'family_gifts'},
        );
        expect(unicodeCounterparty.amountPesewas, 5000);
        expect(unicodeCounterparty.categorySlug, 'family_gifts');
        expect(unicodeCounterparty.confidence, 0.95);

        final partialWord = QuickLogParser.parse(
          '50 Kɔfiba',
          counterpartyRules: {'kɔfi': 'family_gifts'},
        );
        expect(partialWord.categorySlug, isNull);
      });

      test('prefers income category for inflow keywords regardless of word order', () {
        final draft = QuickLogParser.parse('35 waakye received');
        expect(draft.amountPesewas, 3500);
        expect(draft.direction, Direction.inflow);
        expect(draft.categorySlug, 'income');
        expect(draft.note, 'waakye received');
      });
    });

    group('QuickLogDraft value semantics and privacy', () {
      test('supports const construction, equality, and hashCode', () {
        const a = QuickLogDraft(
          amountPesewas: 3500,
          direction: Direction.outflow,
          categorySlug: 'food_market',
          note: 'waakye cash',
          drawFromCashPool: true,
          confidence: 0.9,
        );
        const b = QuickLogDraft(
          amountPesewas: 3500,
          direction: Direction.outflow,
          categorySlug: 'food_market',
          note: 'waakye cash',
          drawFromCashPool: true,
          confidence: 0.9,
        );
        const c = QuickLogDraft(
          amountPesewas: 4500,
          direction: Direction.outflow,
          categorySlug: 'food_market',
          note: 'waakye cash',
          drawFromCashPool: true,
          confidence: 0.9,
        );

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
      });

      test('toString omits monetary amount and note text', () {
        const draft = QuickLogDraft(
          amountPesewas: 98765,
          direction: Direction.outflow,
          categorySlug: 'food_market',
          note: 'secret lunch with Kwame',
          drawFromCashPool: false,
          confidence: 0.9,
        );

        final text = draft.toString();
        expect(text, isNot(contains('98765')));
        expect(text, isNot(contains('secret')));
        expect(text, isNot(contains('Kwame')));
        expect(text, contains('food_market'));
      });
    });
  });

  test('reads everyday words people type as a MoMo reference', () {
    for (final (text, slug) in [
      ('Food', 'food_market'),
      ('groceries for home', 'food_market'),
      ('transport', 'transport_fuel'),
      ('electricity', 'utilities_bills'),
      ('hospital bill', 'health_pharmacy'),
      ('birthday gift', 'family_gifts'),
      ('-', null),
    ]) {
      expect(QuickLogParser.parse(text).categorySlug, slug, reason: text);
    }
  });
}
