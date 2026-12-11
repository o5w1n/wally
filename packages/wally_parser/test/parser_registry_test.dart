import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

class _FakeMtnParser implements MessageParser {
  _FakeMtnParser({this.version = 1});

  @override
  Provider get provider => Provider.mtnMomo;

  @override
  final int version;

  @override
  bool accepts(String sender) => sender.toLowerCase() == 'mobilemoney';

  @override
  ParseResult parse(String sender, String body, int receivedAt) =>
      const Unrecognised();
}

class _CatchAllParser implements MessageParser {
  @override
  Provider get provider => Provider.mtnMomo;

  @override
  int get version => 2;

  @override
  bool accepts(String sender) => true;

  @override
  ParseResult parse(String sender, String body, int receivedAt) =>
      const Unrecognised();
}

void main() {
  group('ParserRegistry', () {
    test('picks the matching parser case-insensitively', () {
      final fakeParser = _FakeMtnParser();
      final registry = ParserRegistry([fakeParser]);

      expect(registry.parserFor('MobileMoney'), same(fakeParser));
      expect(registry.parserFor('MOBILEMONEY'), same(fakeParser));
    });

    test('returns null when no parser accepts sender', () {
      final registry = ParserRegistry([_FakeMtnParser()]);

      expect(registry.parserFor('Telecel'), isNull);
    });

    test('returns the first matching parser when multiple accept sender', () {
      final first = _FakeMtnParser(version: 1);
      final second = _CatchAllParser();
      final registry = ParserRegistry([first, second]);

      expect(registry.parserFor('MobileMoney'), same(first));
    });

    test('ParserRegistry.mtnMomo registers built-in MtnMomoParser', () {
      final registry = ParserRegistry.mtnMomo();

      expect(registry.parserFor('MobileMoney'), isA<MtnMomoParser>());
      expect(registry.parserFor('mobilemoney'), isA<MtnMomoParser>());
      expect(registry.parserFor('Telecel'), isNull);
    });
  });

  group('Models', () {
    test('TransactionType maps to expected Direction', () {
      expect(TransactionType.transferIn.direction, Direction.inflow);
      expect(TransactionType.bankTransferIn.direction, Direction.inflow);
      expect(TransactionType.interest.direction, Direction.inflow);
      expect(TransactionType.transferOut.direction, Direction.outflow);
      expect(TransactionType.bankTransferOut.direction, Direction.outflow);
      expect(TransactionType.airtimeData.direction, Direction.outflow);
      expect(TransactionType.billPayment.direction, Direction.outflow);
      expect(TransactionType.cashOut.direction, Direction.outflow);
    });

    test(
      'ParsedTransaction supports value equality and privacy-safe toString',
      () {
        const txnA = ParsedTransaction(
          type: TransactionType.transferOut,
          amountPesewas: 4000,
          feePesewas: 0,
          taxPesewas: 0,
          balanceAfterPesewas: 80153,
          counterpartyName: 'KOFI ADJEI MENSAH',
          counterpartyId: '0244000000',
          reference: 'Secret Food Ref',
          providerTxnId: '90007948831',
          occurredAt: 1700000000000,
        );
        const txnB = ParsedTransaction(
          type: TransactionType.transferOut,
          amountPesewas: 4000,
          feePesewas: 0,
          taxPesewas: 0,
          balanceAfterPesewas: 80153,
          counterpartyName: 'KOFI ADJEI MENSAH',
          counterpartyId: '0244000000',
          reference: 'Secret Food Ref',
          providerTxnId: '90007948831',
          occurredAt: 1700000000000,
        );
        const txnDifferent = ParsedTransaction(
          type: TransactionType.transferOut,
          amountPesewas: 4001,
          occurredAt: 1700000000000,
        );

        expect(txnA, equals(txnB));
        expect(txnA.hashCode, equals(txnB.hashCode));
        expect(txnA, isNot(equals(txnDifferent)));
        expect(txnA.direction, Direction.outflow);

        final rendered = txnA.toString();
        expect(rendered, isNot(contains('KOFI ADJEI MENSAH')));
        expect(rendered, isNot(contains('0244000000')));
        expect(rendered, isNot(contains('Secret Food Ref')));
        expect(rendered, isNot(contains('90007948831')));
        expect(rendered, isNot(contains('4000')));
        expect(rendered, isNot(contains('80153')));
      },
    );

    test('ParseResult variants support value equality', () {
      const txn = ParsedTransaction(
        type: TransactionType.transferIn,
        amountPesewas: 5000,
        occurredAt: 1700000000000,
      );
      const parsed1 = Parsed(txn);
      const parsed2 = Parsed(
        ParsedTransaction(
          type: TransactionType.transferIn,
          amountPesewas: 5000,
          occurredAt: 1700000000000,
        ),
      );
      expect(parsed1, equals(parsed2));
      expect(parsed1.hashCode, equals(parsed2.hashCode));

      const notTxn1 = NotATransaction('otp_or_pin');
      const notTxn2 = NotATransaction('otp_or_pin');
      const notTxn3 = NotATransaction('promo');
      expect(notTxn1, equals(notTxn2));
      expect(notTxn1.hashCode, equals(notTxn2.hashCode));
      expect(notTxn1, isNot(equals(notTxn3)));

      const unrec1 = Unrecognised();
      // ignore: prefer_const_constructors
      final unrec2 = Unrecognised();
      expect(unrec1, equals(unrec2));
      expect(unrec1.hashCode, equals(unrec2.hashCode));
    });
  });
}
