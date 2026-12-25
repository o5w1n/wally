import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/body_hash.dart';
import 'package:wally_mobile/domain/categoriser.dart';
import 'package:wally_mobile/domain/dedup_key.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_parser/wally_parser.dart';

class _StubParser implements MessageParser {
  _StubParser({
    required this.version,
    required this.onParse,
  });

  @override
  final int version;

  final ParseResult Function(String sender, String body, int receivedAt) onParse;

  @override
  Provider get provider => Provider.mtnMomo;

  @override
  bool accepts(String sender) => sender.toLowerCase() == 'mobilemoney';

  @override
  ParseResult parse(String sender, String body, int receivedAt) =>
      onParse(sender, body, receivedAt);
}

void main() {
  late WallyDatabase db;
  late int idCounter;
  late int clockMs;

  const sampleTransferOutSms =
      'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
      'Reference: Food. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

  const sampleTransferOutUpdatedSms =
      'Payment made for GHS 45.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 796.53. Available Balance: GHS 796.53. '
      'Reference: Groceries. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.50 TAX charged: GHS 0.00.';

  const sampleUnrecognisedSms =
      'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
      'Reference: Food.';

  String nextId() {
    idCounter += 1;
    return 'id-$idCounter';
  }

  int nowUtcMs() => clockMs;

  setUp(() {
    db = WallyDatabase.inMemory();
    idCounter = 0;
    clockMs = 1790083065000;
  });

  tearDown(() async {
    await db.close();
  });

  group('BodyHash & DedupKey', () {
    test('BodyHash collapses whitespace runs and trims before hashing', () {
      final a = BodyHash.of('  Payment   made\nfor\tGHS 40.00  ');
      final b = BodyHash.of('Payment made for GHS 40.00');
      expect(a, b);
      expect(a, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('DedupKey formats providerTxnId, bodyHash fallback, and manual keys', () {
      const withId = ParsedTransaction(
        type: TransactionType.transferOut,
        amountPesewas: 4000,
        providerTxnId: '90007948831',
        occurredAt: 1790083065000,
      );
      const withoutId = ParsedTransaction(
        type: TransactionType.transferOut,
        amountPesewas: 4000,
        occurredAt: 1790083065000,
      );

      expect(
        DedupKey.forParsed(
          provider: 'MTN_MOMO',
          txn: withId,
          bodyHash: 'abc123',
        ),
        'MTN_MOMO|90007948831',
      );
      expect(
        DedupKey.forParsed(
          provider: 'mtnMomo',
          txn: withoutId,
          bodyHash: 'abc123',
        ),
        'MTN_MOMO|body:abc123',
      );
      expect(DedupKey.forManual('01912345-6789-7abc-8def-0123456789ab'),
          'manual|01912345-6789-7abc-8def-0123456789ab');
    });
  });

  group('Categoriser (FR-10 precedence)', () {
    test('counterpartyId beats counterpartyName beats type defaults', () async {
      final slugToId = await db.categoryDao.slugToIdMap();
      final rules = <CategoryRule>[
        CategoryRule(
          id: 'r-name',
          matchField: MatchField.counterpartyName,
          matchValue: 'kofi   adjei mensah',
          categoryId: DefaultCategoryIds.diningOut,
          createdAt: 1000,
        ),
        CategoryRule(
          id: 'r-id',
          matchField: MatchField.counterpartyId,
          matchValue: '0241234567',
          categoryId: DefaultCategoryIds.familyGifts,
          createdAt: 1001,
        ),
      ];

      // counterpartyId beats counterpartyName
      expect(
        Categoriser.categorise(
          type: TransactionType.transferOut,
          counterpartyId: ' 0241234567 ',
          counterpartyName: 'KOFI ADJEI MENSAH',
          rules: rules,
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.familyGifts,
      );

      // counterpartyName normalised lowercase trimmed match beats type default
      expect(
        Categoriser.categorise(
          type: TransactionType.transferOut,
          counterpartyId: null,
          counterpartyName: '  KOFI   ADJEI\nMENSAH ',
          rules: rules,
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.diningOut,
      );

      // Type defaults
      expect(
        Categoriser.categorise(
          type: TransactionType.airtimeData,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.airtimeData,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.billPayment,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.utilitiesBills,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.cashOut,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.cash,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.transferIn,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.income,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.interest,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.income,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.bankTransferIn,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.transfers,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.bankTransferOut,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.transfers,
      );
      expect(
        Categoriser.categorise(
          type: TransactionType.transferOut,
          rules: const [],
          slugToCategoryId: slugToId,
        ),
        DefaultCategoryIds.notSortedYet,
      );

      final transfersCategory = await (db.select(db.categories)
            ..where((c) => c.id.equals(DefaultCategoryIds.transfers)))
          .getSingle();
      expect(transfersCategory.excludeFromTotals, isTrue);
    });
  });

  group('A clear reference beats an "Always" rule (spec 7.5)', () {
    Future<String> file(
      String? reference, {
      String rule = DefaultCategoryIds.utilitiesBills,
      TransactionType type = TransactionType.transferOut,
    }) async => Categoriser.categorise(
      type: type,
      counterpartyName: 'TELECEL PUSH',
      reference: reference,
      rules: [
        CategoryRule(
          id: 'r',
          matchField: MatchField.counterpartyName,
          matchValue: 'telecel push',
          categoryId: rule,
          createdAt: 1,
        ),
      ],
      slugToCategoryId: await db.categoryDao.slugToIdMap(),
    );

    test('only when it names one spending category', () async {
      expect(await file('Food'), DefaultCategoryIds.foodMarket);
      expect(await file('food/market'), DefaultCategoryIds.foodMarket);
      expect(await file('Electricity'), DefaultCategoryIds.utilitiesBills);
      for (final unclear in [null, '', 'John', 'food and taxi', 'salary']) {
        expect(await file(unclear), DefaultCategoryIds.utilitiesBills);
      }
    });

    test('but not for money in, or a rule into Transfers', () async {
      expect(
        await file('Food', type: TransactionType.transferIn),
        DefaultCategoryIds.utilitiesBills,
      );
      expect(
        await file('Food', rule: DefaultCategoryIds.transfers),
        DefaultCategoryIds.transfers,
      );
    });

    test('a deleted category is not brought back by a reference', () async {
      await db.categoryDao.softDeleteCategory(DefaultCategoryIds.foodMarket, 1);
      expect(await file('Food'), DefaultCategoryIds.utilitiesBills);
    });

    test('ones a rule already misfiled move once, except by hand', () async {
      Future<void> add(String id, String reference, {bool edited = false}) =>
          db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              id: id,
              provider: 'MTN_MOMO',
              dedupKey: id,
              type: const Value(TransactionType.transferOut),
              direction: Direction.outflow,
              amountPesewas: 3600,
              counterpartyName: const Value('TELECEL PUSH'),
              reference: Value(reference),
              occurredAt: 1,
              categoryId: DefaultCategoryIds.utilitiesBills,
              source: TxnSource.smsBackfill,
              userEdited: Value(edited),
              createdAt: 1,
              updatedAt: 1,
            ),
          );
      await add('food', 'Food');
      await add('power', 'Electricity');
      await add('byHand', 'Food', edited: true);
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );
      expect(await pipeline.refileByReference(), 0, reason: 'no rule');

      await db.categoryDao.insertRule(
        CategoryRulesCompanion.insert(
          id: 'r',
          matchField: MatchField.counterpartyName,
          matchValue: 'telecel push',
          categoryId: DefaultCategoryIds.utilitiesBills,
          createdAt: 1,
        ),
      );
      expect(await pipeline.refileByReference(), 1);
      expect(await pipeline.refileByReference(), 0);

      Future<String> at(String id) async =>
          (await db.transactionDao.findById(id))!.categoryId;
      expect(await at('food'), DefaultCategoryIds.foodMarket);
      expect(await at('power'), DefaultCategoryIds.utilitiesBills);
      expect(await at('byHand'), DefaultCategoryIds.utilitiesBills);
    });
  });

  group('IngestionPipeline', () {
    test('1. blank body or non-allowlisted sender throws ArgumentError', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      await expectLater(
        () => pipeline.ingest(
          const IncomingSms(
            sender: 'MobileMoney',
            body: '',
            receivedAtUtcMs: 1790083065000,
            source: TxnSource.smsLive,
          ),
        ),
        throwsArgumentError,
      );

      await expectLater(
        () => pipeline.ingest(
          const IncomingSms(
            sender: 'MobileMoney',
            body: '   \n\t  ',
            receivedAtUtcMs: 1790083065000,
            source: TxnSource.smsLive,
          ),
        ),
        throwsArgumentError,
      );

      await expectLater(
        () => pipeline.ingest(
          const IncomingSms(
            sender: 'RandomSpamSender',
            body: sampleTransferOutSms,
            receivedAtUtcMs: 1790083065000,
            source: TxnSource.smsLive,
          ),
        ),
        throwsArgumentError,
      );

      expect(await db.select(db.rawMessages).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('2. OtpPromoGuard match returns ignoredNonTransaction and writes 0 rows', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final otpOutcome = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: 'Your MoMo OTP is 123456. Do not share with anyone.',
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsLive,
        ),
      );
      final failedOutcome = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: 'Failed to pay GHS 50.00 due to insufficient balance.',
          receivedAtUtcMs: 1790083066000,
          source: TxnSource.smsBackfill,
        ),
      );

      expect(otpOutcome, IngestOutcome.ignoredNonTransaction);
      expect(failedOutcome, IngestOutcome.ignoredNonTransaction);
      expect(await db.select(db.rawMessages).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('3. valid SMS creates 1 raw + 1 txn; whitespace-varied re-ingest with skewed timestamp returns duplicateRaw', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final first = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083065000,
          smsInboxId: 42,
          source: TxnSource.smsLive,
        ),
      );
      expect(first, IngestOutcome.newTransaction);

      final rawRows1 = await db.select(db.rawMessages).get();
      final txnRows1 = await db.select(db.transactions).get();
      expect(rawRows1, hasLength(1));
      expect(txnRows1, hasLength(1));
      expect(rawRows1.single.parseStatus, ParseStatus.parsed);
      expect(rawRows1.single.transactionId, txnRows1.single.id);
      expect(rawRows1.single.smsId, 42);
      expect(txnRows1.single.amountPesewas, 4000);
      expect(txnRows1.single.provider, 'MTN_MOMO');
      expect(txnRows1.single.providerTxnId, '90007948831');
      expect(txnRows1.single.dedupKey, 'MTN_MOMO|90007948831');
      expect(txnRows1.single.categoryId, DefaultCategoryIds.notSortedYet);
      expect(txnRows1.single.source, TxnSource.smsLive);

      final whitespaceVaried =
          '  Payment made  for\nGHS 40.00\tto KOFI ADJEI MENSAH.  '
          'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
          'Reference: Food. Transaction ID: 90007948831. '
          'Fee charged: GHS 0.00 TAX charged: GHS 0.00.\n ';

      final second = await pipeline.ingest(
        IncomingSms(
          sender: 'MobileMoney',
          body: whitespaceVaried,
          receivedAtUtcMs: 1790083199000, // skewed timestamp
          smsInboxId: 99,
          source: TxnSource.smsBackfill,
        ),
      );
      expect(second, IngestOutcome.duplicateRaw);
      final rawRows2 = await db.select(db.rawMessages).get();
      expect(rawRows2, hasLength(1));
      expect(rawRows2.single.smsId, 42);
      expect(rawRows2.single.receivedAt, 1790083065000);
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('3b. inbox duplicate of a live-captured SMS backfills smsId and inbox date', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083080000,
          source: TxnSource.smsLive,
        ),
      );
      final outcome = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083065000,
          smsInboxId: 77,
          source: TxnSource.smsBackfill,
        ),
      );

      expect(outcome, IngestOutcome.duplicateRaw);
      final raw = (await db.select(db.rawMessages).get()).single;
      expect(raw.smsId, 77);
      expect(raw.receivedAt, 1790083065000);
      final txn = (await db.select(db.transactions).get()).single;
      expect(txn.source, TxnSource.smsLive);
    });

    test('4. different normalised body with same providerTxnId returns mergedExisting and updates unedited txn', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final first = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsBackfill,
        ),
      );
      expect(first, IngestOutcome.newTransaction);

      clockMs += 5000;
      final second = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutUpdatedSms,
          receivedAtUtcMs: 1790083070000,
          source: TxnSource.smsLive,
        ),
      );
      expect(second, IngestOutcome.mergedExisting);

      final rawRows = await db.select(db.rawMessages).get();
      final txnRows = await db.select(db.transactions).get();
      expect(rawRows, hasLength(2));
      expect(txnRows, hasLength(1));
      expect(txnRows.single.amountPesewas, 4500);
      expect(txnRows.single.feePesewas, 50);
      expect(txnRows.single.reference, 'Groceries');
      expect(txnRows.single.updatedAt, 1790083070000);
      expect(
        rawRows.every(
          (r) =>
              r.parseStatus == ParseStatus.parsed &&
              r.transactionId == txnRows.single.id,
        ),
        isTrue,
      );
    });

    test('5. userEdited = true keeps categoryId, note, and amountPesewas on mergedExisting', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsBackfill,
        ),
      );

      final inserted = (await db.select(db.transactions).get()).single;
      await (db.update(db.transactions)..where((t) => t.id.equals(inserted.id)))
          .write(
        const TransactionsCompanion(
          categoryId: Value(DefaultCategoryIds.foodMarket),
          note: Value('Kept user note'),
          amountPesewas: Value(4200),
          userEdited: Value(true),
          editedAt: Value(1790083067000),
        ),
      );

      clockMs += 10000;
      final merged = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutUpdatedSms,
          receivedAtUtcMs: 1790083075000,
          source: TxnSource.smsLive,
        ),
      );
      expect(merged, IngestOutcome.mergedExisting);

      final after = (await db.select(db.transactions).get()).single;
      expect(after.categoryId, DefaultCategoryIds.foodMarket);
      expect(after.note, 'Kept user note');
      expect(after.amountPesewas, 4200);
      expect(after.userEdited, isTrue);
    });

    test('airtime alerts stored as Unrecognised by the old parser move to Airtime & Data', () async {
      final oldPipeline = IngestionPipeline(
        db: db,
        registry: ParserRegistry([
          _StubParser(
            version: 3,
            onParse: (_, _, _) => const Unrecognised(),
          ),
        ]),
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );
      await oldPipeline.ingest(
        IncomingSms(
          sender: 'MobileMoney',
          body: File(
            '../../packages/wally_parser/test/fixtures/momo/airtime_data/044.txt',
          ).readAsStringSync().trim(),
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsBackfill,
        ),
      );
      final before = (await db.select(db.rawMessages).get()).single;
      expect(before.parseStatus, ParseStatus.unrecognised);
      expect(before.parserVersion, 3);

      final upgraded = await IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      ).reparseUnrecognised();

      expect(upgraded, 1);
      final txn = (await db.select(db.transactions).get()).single;
      expect(txn.categoryId, DefaultCategoryIds.airtimeData);
      expect(txn.amountPesewas, 300);
      expect(txn.occurredAt, 1790083065000);
      final after = (await db.select(db.rawMessages).get()).single;
      expect(after.parseStatus, ParseStatus.parsed);
      expect(after.transactionId, txn.id);
    });

    group('a reversal', () {
      const payment =
          'Payment for GHS1.00 to MTN BUNDLE .Current Balance: GHS 11.34. '
          'Transaction Id: 90000000005. Fee charged: GHS0.00,Tax Charged 0.';
      final reversal = File(
        '../../packages/wally_parser/test/fixtures/momo/reversal/001.txt',
      ).readAsStringSync();

      IngestionPipeline pipeline([ParserRegistry? registry]) =>
          IngestionPipeline(
            db: db,
            registry: registry,
            nowUtcMs: nowUtcMs,
            nextId: nextId,
          );
      IncomingSms sms(String body, int at) => IncomingSms(
        sender: 'MobileMoney',
        body: body,
        receivedAtUtcMs: at,
        source: TxnSource.smsBackfill,
      );
      Future<List<Transaction>> active() => (db.select(
        db.transactions,
      )..where((t) => t.deletedAt.isNull())).get();

      test('removes the payment it names', () async {
        await pipeline().ingest(sms(payment, 1000));
        expect(await active(), hasLength(1));
        expect(
          await pipeline().ingest(sms(reversal, 2000)),
          IngestOutcome.notATransaction,
        );
        expect(await active(), isEmpty);
      });

      test('with no payment on record adds nothing', () async {
        expect(
          await pipeline().ingest(sms(reversal, 2000)),
          IngestOutcome.notATransaction,
        );
        expect(await db.select(db.transactions).get(), isEmpty);
      });

      test('leaves other amounts and edited payments, and stays visible', () async {
        await pipeline().ingest(
          sms(payment.replaceFirst('GHS1.00', 'GHS2.00'), 1000),
        );
        expect(
          await pipeline().ingest(sms(reversal, 2000)),
          IngestOutcome.unrecognised,
        );
        await db.delete(db.rawMessages).go();
        await db.update(db.transactions).write(
          const TransactionsCompanion(
            amountPesewas: Value(100),
            userEdited: Value(true),
          ),
        );
        expect(
          await pipeline().ingest(sms(reversal, 2000)),
          IngestOutcome.unrecognised,
        );
        expect(await active(), hasLength(1));
      });

      test('is applied after its payment when both are read again', () async {
        final old = pipeline(
          ParserRegistry([
            _StubParser(version: 4, onParse: (_, _, _) => const Unrecognised()),
          ]),
        );
        await old.ingest(sms(payment, 1000));
        await old.ingest(sms(reversal, 2000));
        await pipeline().reparseUnrecognised();
        expect(await db.select(db.transactions).get(), hasLength(1));
        expect(await active(), isEmpty);
      });
    });

    test('messages an older parser could not read are filed after the update', () async {
      final oldPipeline = IngestionPipeline(
        db: db,
        registry: ParserRegistry([
          _StubParser(version: 4, onParse: (_, _, _) => const Unrecognised()),
        ]),
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );
      const expected = {
        'bill_payment/002': DefaultCategoryIds.utilitiesBills,
        'bank_transfer_out/002': DefaultCategoryIds.transfers,
        'cash_in/001': DefaultCategoryIds.cash,
      };
      final bodies = [
        for (final path in expected.keys)
          File(
            '../../packages/wally_parser/test/fixtures/momo/$path.txt',
          ).readAsStringSync(),
        'MoMo wallet limits have been updated. To view your wallet limits '
            'please click here: https://mtn.example/limits',
      ];
      for (final body in bodies) {
        await oldPipeline.ingest(
          IncomingSms(
            sender: 'MobileMoney',
            body: body,
            receivedAtUtcMs: 1790083065000,
            source: TxnSource.smsBackfill,
          ),
        );
      }

      final upgraded = await IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      ).reparseUnrecognised();

      expect(upgraded, 3);
      final txns = await db.select(db.transactions).get();
      expect(
        txns.map((t) => t.categoryId),
        unorderedEquals(expected.values),
      );
      final statuses = (await db.select(db.rawMessages).get()).map(
        (raw) => raw.parseStatus,
      );
      expect(statuses, isNot(contains(ParseStatus.unrecognised)));
      expect(statuses, contains(ParseStatus.notTransaction));
    });

    test('6. unrecognised, notATransaction stub, and reparseUnrecognised upgrade', () async {
      final pipelineV1 = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final unrec = await pipelineV1.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleUnrecognisedSms,
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsLive,
        ),
      );
      expect(unrec, IngestOutcome.unrecognised);

      final rawAfterUnrec = await db.select(db.rawMessages).get();
      expect(rawAfterUnrec, hasLength(1));
      expect(rawAfterUnrec.single.parseStatus, ParseStatus.unrecognised);
      expect(rawAfterUnrec.single.transactionId, isNull);
      expect(await db.select(db.transactions).get(), isEmpty);

      // ParserRegistry stub returning NotATransaction stores notTransaction
      final notTxnPipeline = IngestionPipeline(
        db: db,
        registry: ParserRegistry([
          _StubParser(
            version: 1,
            onParse: (_, _, _) => const NotATransaction('balance_inquiry'),
          ),
        ]),
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final notTxnOutcome = await notTxnPipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: 'Your current wallet balance is GHS 100.00.',
          receivedAtUtcMs: 1790083066000,
          source: TxnSource.smsLive,
        ),
      );
      expect(notTxnOutcome, IngestOutcome.notATransaction);
      final notTxnRaw = await db.rawMessageDao.listByStatus(
        ParseStatus.notTransaction,
      );
      expect(notTxnRaw, hasLength(1));
      expect(notTxnRaw.single.transactionId, isNull);
      expect(await db.select(db.transactions).get(), isEmpty);

      // Same version does not re-parse or upgrade unrecognised row
      expect(await pipelineV1.reparseUnrecognised(), 0);

      // Newer parser version upgrades the unrecognised row
      final upgradedVersion = const MtnMomoParser().version + 1;
      final pipelineV2 = IngestionPipeline(
        db: db,
        registry: ParserRegistry([
          _StubParser(
            version: upgradedVersion,
            onParse: (_, _, receivedAt) => Parsed(
              ParsedTransaction(
                type: TransactionType.transferOut,
                amountPesewas: 4000,
                counterpartyName: 'KOFI ADJEI MENSAH',
                reference: 'Food',
                providerTxnId: 'reparse-90007948831',
                occurredAt: receivedAt,
              ),
            ),
          ),
        ]),
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final upgraded = await pipelineV2.reparseUnrecognised();
      expect(upgraded, 1);

      final txnsAfterUpgrade = await db.select(db.transactions).get();
      expect(txnsAfterUpgrade, hasLength(1));
      expect(txnsAfterUpgrade.single.providerTxnId, 'reparse-90007948831');

      final upgradedRaw =
          (await db.select(db.rawMessages).get()).firstWhere((r) => r.id == rawAfterUnrec.single.id);
      expect(upgradedRaw.parseStatus, ParseStatus.parsed);
      expect(upgradedRaw.parserVersion, upgradedVersion);
      expect(upgradedRaw.transactionId, txnsAfterUpgrade.single.id);
    });

    group('dismissed messages', () {
      const body = 'New wording for GHS 40.00 to KOFI ADJEI MENSAH.';
      const receivedAt = 1790083065000;

      Future<void> dismissOne() => db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-dismissed',
          sender: 'MobileMoney',
          body: body,
          bodyHash: BodyHash.of(body),
          receivedAt: receivedAt,
          parseStatus: ParseStatus.dismissed,
          parserVersion: 1,
        ),
      );

      IngestionPipeline reading(ParseResult Function(int receivedAt) result) =>
          IngestionPipeline(
            db: db,
            registry: ParserRegistry([
              _StubParser(version: 2, onParse: (_, _, at) => result(at)),
            ]),
            nowUtcMs: nowUtcMs,
            nextId: nextId,
          );

      ParseResult parsed(int at) => Parsed(
        ParsedTransaction(
          type: TransactionType.transferOut,
          amountPesewas: 4000,
          counterpartyName: 'KOFI ADJEI MENSAH',
          providerTxnId: '90007948831',
          occurredAt: at,
        ),
      );

      Future<void> logByHand({required int occurredAt, int amount = 4000}) =>
          db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              id: 'by-hand',
              provider: 'MANUAL',
              dedupKey: 'manual|by-hand',
              direction: Direction.outflow,
              amountPesewas: amount,
              occurredAt: occurredAt,
              categoryId: DefaultCategoryIds.foodMarket,
              source: TxnSource.quickLog,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );

      Future<RawMessage> raw() async =>
          (await db.rawMessageDao.findById('raw-dismissed'))!;

      test('join the ledger once the parser can read them', () async {
        await dismissOne();
        expect(await reading(parsed).reparseUnrecognised(), 1);
        expect((await raw()).parseStatus, ParseStatus.parsed);
        expect(await db.select(db.transactions).get(), hasLength(1));
      });

      test('stay dismissed while the parser still cannot read them', () async {
        await dismissOne();
        final pipeline = reading((_) => const Unrecognised());
        expect(await pipeline.reparseUnrecognised(), 0);
        expect((await raw()).parseStatus, ParseStatus.dismissed);
        expect((await raw()).parserVersion, 2);
      });

      test('are not counted again when the user logged them by hand', () async {
        await dismissOne();
        await logByHand(
          occurredAt:
              receivedAt + const Duration(hours: 5).inMilliseconds,
        );
        expect(await reading(parsed).reparseUnrecognised(), 0);
        expect((await raw()).parseStatus, ParseStatus.dismissed);
        expect(await db.select(db.transactions).get(), hasLength(1));
      });

      test('are counted when the hand-logged entry is another payment', () async {
        await dismissOne();
        await logByHand(
          occurredAt: receivedAt + const Duration(days: 3).inMilliseconds,
        );
        expect(await reading(parsed).reparseUnrecognised(), 1);
        expect(await db.select(db.transactions).get(), hasLength(2));
      });
    });

    test('7. case-insensitive sender dedup ("mobilemoney" vs "MobileMoney") and redacted ArgumentError', () async {
      final pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: nowUtcMs,
        nextId: nextId,
      );

      final first = await pipeline.ingest(
        const IncomingSms(
          sender: 'mobilemoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083065000,
          source: TxnSource.smsLive,
        ),
      );
      expect(first, IngestOutcome.newTransaction);

      final second = await pipeline.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: sampleTransferOutSms,
          receivedAtUtcMs: 1790083070000,
          source: TxnSource.smsBackfill,
        ),
      );
      expect(second, IngestOutcome.duplicateRaw);

      final rawRows = await db.select(db.rawMessages).get();
      expect(rawRows, hasLength(1));
      expect(rawRows.single.sender, 'MobileMoney');
      expect(await db.select(db.transactions).get(), hasLength(1));

      // Also verify legacy mixed-case row already in DB matches case-insensitively.
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'legacy-lower',
          sender: 'mobilemoney',
          body: 'Legacy notice',
          bodyHash: BodyHash.of('Legacy notice'),
          receivedAt: 1790083080000,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 1,
        ),
      );
      final legacyLookup = await db.rawMessageDao.findBySenderAndHash(
        'MobileMoney',
        BodyHash.of('Legacy notice'),
      );
      expect(legacyLookup?.id, 'legacy-lower');

      // Non-allowlisted sender ArgumentError must never expose raw address/phone number.
      const privatePhone = '+233244123456';
      await expectLater(
        () => pipeline.ingest(
          const IncomingSms(
            sender: privatePhone,
            body: sampleTransferOutSms,
            receivedAtUtcMs: 1790083090000,
            source: TxnSource.smsLive,
          ),
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.invalidValue, 'invalidValue', '<redacted>')
              .having((e) => e.toString(), 'toString()', isNot(contains(privatePhone))),
        ),
      );
    });
  });
}
