import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/body_hash.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/domain/transaction_mutation_service.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_parser/wally_parser.dart';

class _NewerParser implements MessageParser {
  @override
  int get version => const MtnMomoParser().version + 1;

  @override
  Provider get provider => Provider.mtnMomo;

  @override
  bool accepts(String sender) => true;

  @override
  ParseResult parse(String sender, String body, int receivedAt) => Parsed(
    ParsedTransaction(
      type: TransactionType.transferOut,
      amountPesewas: 500,
      counterpartyName: 'SOMEBODY',
      providerTxnId: '90000000009',
      occurredAt: receivedAt,
    ),
  );
}

void main() {
  const body = 'New wording for GHS 5.00 to SOMEBODY.';
  const receivedAt = 1790083065000;
  late WallyDatabase db;
  late TransactionMutationService service;

  setUp(() async {
    db = WallyDatabase.inMemory();
    service = TransactionMutationService(db);
    await db.rawMessageDao.insertRaw(
      RawMessagesCompanion.insert(
        id: 'raw',
        sender: 'MobileMoney',
        body: body,
        bodyHash: BodyHash.of(body),
        receivedAt: receivedAt,
        parseStatus: ParseStatus.unrecognised,
        parserVersion: 1,
      ),
    );
  });

  tearDown(() => db.close());

  Future<RecordMessageUndoToken> record() => service.recordMessage(
    rawId: 'raw',
    amountPesewas: 500,
    direction: Direction.outflow,
    categoryId: DefaultCategoryIds.airtimeData,
    occurredAtUtcMs: receivedAt,
  );

  Future<List<Transaction>> active() async =>
      (await db.select(db.transactions).get())
          .where((t) => t.deletedAt == null)
          .toList();

  Future<RawMessage> raw() async => (await db.rawMessageDao.findById('raw'))!;

  test('recording a message takes it out of Unrecognised', () async {
    final token = await record();
    final txn = (await active()).single;
    expect(txn.id, token.txnId);
    expect(txn.amountPesewas, 500);
    expect(txn.provider, 'MTN_MOMO');
    expect(txn.source, TxnSource.manual);
    expect(txn.userEdited, isTrue);
    expect(txn.note, isNull);
    expect((await raw()).parseStatus, ParseStatus.parsed);
    expect((await raw()).transactionId, txn.id);
  });

  test('a recorded message is never counted twice', () async {
    await record();
    final newer = IngestionPipeline(
      db: db,
      registry: ParserRegistry([_NewerParser()]),
    );
    expect(await newer.reparseUnrecognised(), 0);
    expect(
      await newer.ingest(
        const IncomingSms(
          sender: 'MobileMoney',
          body: body,
          receivedAtUtcMs: receivedAt,
          source: TxnSource.smsBackfill,
        ),
      ),
      IngestOutcome.duplicateRaw,
    );
    expect(await active(), hasLength(1));
  });

  test('a message read while the form was open is not recorded', () async {
    await IngestionPipeline(
      db: db,
      registry: ParserRegistry([_NewerParser()]),
    ).reparseUnrecognised();
    await expectLater(record(), throwsA(isA<MessageAlreadyReadException>()));
    expect(await active(), hasLength(1));
  });

  test('undo puts the message back and removes the entry', () async {
    final token = await record();
    expect(await SortService(db).undo(token), UndoResult.applied);
    expect(await active(), isEmpty);
    expect((await raw()).parseStatus, ParseStatus.unrecognised);
    expect((await raw()).transactionId, isNull);

    // It can be recorded again afterwards.
    await record();
    expect(await active(), hasLength(1));
  });

  test('undo does nothing once the entry was edited', () async {
    final token = await record();
    await SortService(
      db,
      nowUtcMs: () => receivedAt + 999999999,
    ).recategorise(token.txnId, DefaultCategoryIds.shopping);
    expect(await SortService(db).undo(token), UndoResult.stale);
    expect(await active(), hasLength(1));
    expect((await raw()).parseStatus, ParseStatus.parsed);
  });
}
