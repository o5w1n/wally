import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/domain/transaction_mutation_service.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  late WallyDatabase db;
  late SortService sortService;
  late TransactionMutationService mutationService;
  var clock = 1790000000000;
  var idCounter = 0;

  setUp(() async {
    clock = 1790000000000;
    idCounter = 0;
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    sortService = SortService(
      db,
      nowUtcMs: () => ++clock,
      generateId: () => 'gen-${++idCounter}',
    );
    mutationService = TransactionMutationService(
      db,
      nowUtcMs: () => ++clock,
      generateId: () => 'txn-${++idCounter}',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertTransferOut({
    required String id,
    required String counterpartyName,
    String? counterpartyId,
    String categoryId = DefaultCategoryIds.notSortedYet,
    bool userEdited = false,
    String? reference,
    TransactionType type = TransactionType.transferOut,
  }) async {
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: Value(type),
        reference: Value(reference),
        direction: Direction.outflow,
        amountPesewas: 4500,
        counterpartyName: Value(counterpartyName),
        counterpartyId: Value(counterpartyId),
        occurredAt: 1790000000000,
        categoryId: categoryId,
        source: TxnSource.smsBackfill,
        userEdited: Value(userEdited),
        createdAt: 1790000000000,
        updatedAt: 1790000000000,
      ),
    );
  }

  group('SortService & Undo', () {
    test('sort sets user_edited and undo restores exact prior state', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'Kwame Boateng');

      final token = await sortService.sort('t1', DefaultCategoryIds.foodMarket);
      var row = await db.transactionDao.findById('t1');
      expect(row!.categoryId, DefaultCategoryIds.foodMarket);
      expect(row.userEdited, isTrue);

      final result = await sortService.undo(token);
      expect(result, UndoResult.applied);

      row = await db.transactionDao.findById('t1');
      expect(row!.categoryId, DefaultCategoryIds.notSortedYet);
      expect(row.userEdited, isFalse);
      expect(row.editedAt, isNull);
    });

    test('saveRule creates rule, updates unedited matches, skips edited, and undoes as one batch', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'Kwame Boateng');
      await insertTransferOut(id: 't2', counterpartyName: '  kwame   boateng ');
      await insertTransferOut(
        id: 't3',
        counterpartyName: 'Kwame Boateng',
        categoryId: DefaultCategoryIds.entertainment,
        userEdited: true,
      );

      final count = await sortService.countUneditedForCounterparty(
        (await db.transactionDao.findById('t1'))!,
      );
      expect(count, 1);

      final token = await sortService.sort(
        't1',
        DefaultCategoryIds.familyGifts,
        saveRule: true,
      );

      expect((await db.transactionDao.findById('t1'))!.categoryId,
          DefaultCategoryIds.familyGifts);
      expect((await db.transactionDao.findById('t2'))!.categoryId,
          DefaultCategoryIds.familyGifts);
      expect((await db.transactionDao.findById('t3'))!.categoryId,
          DefaultCategoryIds.entertainment);
      expect(await db.categoryDao.listActiveRules(), hasLength(1));

      final undoResult = await sortService.undo(token);
      expect(undoResult, UndoResult.applied);
      expect((await db.transactionDao.findById('t1'))!.categoryId,
          DefaultCategoryIds.notSortedYet);
      expect((await db.transactionDao.findById('t2'))!.categoryId,
          DefaultCategoryIds.notSortedYet);
      expect(await db.categoryDao.listActiveRules(), isEmpty);
    });

    test('stale undo returns UndoResult.stale and changes nothing', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'Ama Mensah');
      await insertTransferOut(id: 't2', counterpartyName: 'Ama Mensah');

      final token = await sortService.sort(
        't1',
        DefaultCategoryIds.foodMarket,
        saveRule: true,
      );

      // Concurrent edit to t2 invalidates the batch token.
      await sortService.recategorise('t2', DefaultCategoryIds.shopping);

      final result = await sortService.undo(token);
      expect(result, UndoResult.stale);
      expect((await db.transactionDao.findById('t1'))!.categoryId,
          DefaultCategoryIds.foodMarket);
      expect((await db.transactionDao.findById('t2'))!.categoryId,
          DefaultCategoryIds.shopping);
      expect(await db.categoryDao.listActiveRules(), hasLength(1));
    });

    test('"Always" sorts past sends by their own reference when it is clear', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'TELECEL PUSH');
      await insertTransferOut(
        id: 't2',
        counterpartyName: 'TELECEL PUSH',
        reference: 'Food',
      );
      await insertTransferOut(id: 't3', counterpartyName: 'TELECEL PUSH');

      final token = await sortService.sort(
        't1',
        DefaultCategoryIds.utilitiesBills,
        saveRule: true,
      );
      Future<String> at(String id) async =>
          (await db.transactionDao.findById(id))!.categoryId;
      expect(await at('t2'), DefaultCategoryIds.foodMarket);
      expect(await at('t3'), DefaultCategoryIds.utilitiesBills);
      expect(token.snapshots, hasLength(3));
      expect(token.movedByReference, 1);

      expect(await sortService.undo(token), UndoResult.applied);
      expect(await at('t2'), DefaultCategoryIds.notSortedYet);
    });

    test('deleting a category takes its rules along, and undo brings both back', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'TELECEL PUSH');
      await sortService.sort(
        't1',
        DefaultCategoryIds.utilitiesBills,
        saveRule: true,
      );
      Future<bool> listed() async => (await db.categoryDao.listActiveCategories())
          .any((c) => c.id == DefaultCategoryIds.utilitiesBills);

      final token = await sortService.deleteCategory(
        DefaultCategoryIds.utilitiesBills,
      );
      expect(await listed(), isFalse);
      expect(await db.categoryDao.listActiveRules(), isEmpty);
      // Past payments stay where they were.
      expect(
        (await db.transactionDao.findById('t1'))!.categoryId,
        DefaultCategoryIds.utilitiesBills,
      );

      expect(await sortService.undo(token), UndoResult.applied);
      expect(await listed(), isTrue);
      expect(await db.categoryDao.listActiveRules(), hasLength(1));
      expect(await sortService.undo(token), UndoResult.stale);
    });

    test('the categories Wally needs cannot be deleted', () async {
      for (final id in DefaultCategoryIds.protected) {
        expect(() => sortService.deleteCategory(id), throwsStateError);
      }
    });

    test('softDelete and dismissUnrecognised both support undo and stale detection', () async {
      await insertTransferOut(id: 't1', counterpartyName: 'Kwame');
      final delToken = await sortService.softDelete('t1');
      expect((await db.transactionDao.findById('t1'))!.deletedAt, isNotNull);

      expect(await sortService.undo(delToken), UndoResult.applied);
      expect((await db.transactionDao.findById('t1'))!.deletedAt, isNull);

      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-1',
          sender: 'MobileMoney',
          body: 'Unknown alert',
          bodyHash: 'abc',
          receivedAt: 1790000000000,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 1,
        ),
      );
      final dismissToken = await sortService.dismissUnrecognised(['raw-1']);
      expect((await db.rawMessageDao.findById('raw-1'))!.parseStatus,
          ParseStatus.dismissed);

      expect(await sortService.undo(dismissToken), UndoResult.applied);
      expect((await db.rawMessageDao.findById('raw-1'))!.parseStatus,
          ParseStatus.unrecognised);
    });

    test('dismisses many messages together, and leaves one read meanwhile', () async {
      Future<ParseStatus> statusOf(String id) async =>
          (await db.rawMessageDao.findById(id))!.parseStatus;
      for (final (id, status) in [
        ('a', ParseStatus.unrecognised),
        ('b', ParseStatus.unrecognised),
        ('read', ParseStatus.parsed),
      ]) {
        await db.rawMessageDao.insertRaw(
          RawMessagesCompanion.insert(
            id: id,
            sender: 'MobileMoney',
            body: 'Unknown alert $id',
            bodyHash: id,
            receivedAt: 1790000000000,
            parseStatus: status,
            parserVersion: 1,
          ),
        );
      }

      final token = await sortService.dismissUnrecognised(['a', 'b', 'read']);
      expect(token.rawIds, ['a', 'b']);
      expect(await statusOf('a'), ParseStatus.dismissed);
      expect(await statusOf('b'), ParseStatus.dismissed);
      expect(await statusOf('read'), ParseStatus.parsed);

      expect(await sortService.undo(token), UndoResult.applied);
      expect(await statusOf('a'), ParseStatus.unrecognised);
      expect(await statusOf('b'), ParseStatus.unrecognised);
      expect(await statusOf('read'), ParseStatus.parsed);
    });
  });

  group('TransactionMutationService', () {
    test('creates quick-log entry, enforces cash pool limit, and updates existing txn', () async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'cash-out-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|cash1',
          type: const Value(TransactionType.cashOut),
          direction: Direction.outflow,
          amountPesewas: 5000,
          occurredAt: 1790000000000,
          categoryId: DefaultCategoryIds.cash,
          source: TxnSource.smsBackfill,
          createdAt: 1790000000000,
          updatedAt: 1790000000000,
        ),
      );

      await expectLater(
        mutationService.createManualOrQuickLog(
          amountPesewas: 6000,
          direction: Direction.outflow,
          categoryId: DefaultCategoryIds.foodMarket,
          occurredAtUtcMs: 1790000001000,
          note: 'waakye',
          drawFromCashPool: true,
          source: TxnSource.quickLog,
        ),
        throwsA(isA<InsufficientCashPoolException>()),
      );

      final createdId = await mutationService.createManualOrQuickLog(
        amountPesewas: 3500,
        direction: Direction.outflow,
        categoryId: DefaultCategoryIds.foodMarket,
        occurredAtUtcMs: 1790000001000,
        note: '35 waakye cash',
        drawFromCashPool: true,
        source: TxnSource.quickLog,
      );

      var created = await db.transactionDao.findById(createdId);
      expect(created!.userEdited, isTrue);
      expect(created.drawFromCashPool, isTrue);
      expect(
        await db.transactionDao.computeLifetimeCashPoolRemaining(),
        1500,
      );

      await mutationService.updateTransaction(
        id: createdId,
        amountPesewas: 4000,
        direction: Direction.outflow,
        categoryId: DefaultCategoryIds.diningOut,
        occurredAtUtcMs: 1790000002000,
        note: 'updated note',
        drawFromCashPool: true,
      );
      created = await db.transactionDao.findById(createdId);
      expect(created!.amountPesewas, 4000);
      expect(created.categoryId, DefaultCategoryIds.diningOut);
      expect(
        await db.transactionDao.computeLifetimeCashPoolRemaining(),
        1000,
      );
    });
  });

  group('suggestedCategoryIds', () {
    Future<List<String>> suggest(String id) async => sortService
        .suggestedCategoryIds((await db.transactionDao.findById(id))!);

    test('never guesses from airtime and bills Wally filed itself', () async {
      for (var i = 0; i < 5; i++) {
        await insertTransferOut(
          id: 'air-$i',
          counterpartyName: 'MTN AIRTIME',
          categoryId: DefaultCategoryIds.airtimeData,
          type: TransactionType.airtimeData,
        );
      }
      await insertTransferOut(id: 'new', counterpartyName: 'ESI OWUSU');

      expect(await suggest('new'), [
        DefaultCategoryIds.foodMarket,
        DefaultCategoryIds.familyGifts,
        DefaultCategoryIds.transportFuel,
      ]);
    });

    test('puts the person first, then the reference, then your habits', () async {
      await insertTransferOut(
        id: 'esi',
        counterpartyName: 'ESI OWUSU',
        categoryId: DefaultCategoryIds.shopping,
        userEdited: true,
      );
      for (var i = 0; i < 2; i++) {
        await insertTransferOut(
          id: 'habit-$i',
          counterpartyName: 'PERSON $i',
          categoryId: DefaultCategoryIds.diningOut,
          userEdited: true,
        );
      }
      await insertTransferOut(
        id: 'new',
        counterpartyName: 'ESI OWUSU',
        reference: 'December rent',
      );

      expect(await suggest('new'), [
        DefaultCategoryIds.shopping,
        DefaultCategoryIds.rentHousing,
        DefaultCategoryIds.diningOut,
      ]);
    });

    test('skips deleted categories and income words', () async {
      await db.categoryDao.softDeleteCategory(
        DefaultCategoryIds.familyGifts,
        1790000000000,
      );
      await insertTransferOut(
        id: 'new',
        counterpartyName: 'ESI OWUSU',
        reference: 'salary',
      );

      expect(await suggest('new'), [
        DefaultCategoryIds.foodMarket,
        DefaultCategoryIds.transportFuel,
      ]);
    });
  });
}
