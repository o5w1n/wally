import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/ingest/notification_sort_entrypoint.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_parser/wally_parser.dart';

class _ActionSmsBridge implements SmsBridge {
  PendingNotificationAction? pendingAction;
  final List<
      ({String categoryName, NotificationUndoSnapshot undoSnapshot})>
      confirmations = [];
  final List<String> cancelled = [];

  @override
  Future<bool> checkPermission() async => true;

  @override
  Future<PermissionRequestOutcome> requestPermission() async =>
      PermissionRequestOutcome.granted;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> checkNotificationPermission() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> openNotificationSettings() async => true;

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async =>
      0;

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async =>
      const [];

  @override
  Future<void> closeInboxCursor() async {}

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async => const [];

  @override
  Future<void> ackPendingSms() async {}

  @override
  Future<void> scheduleDailyCatchUp() async {}

  @override
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
    bool hideAmounts = false,
    List<NotificationCategoryOption> suggestions = const [],
  }) async {}

  @override
  Future<void> postSortedConfirmationNotification({
    required String categoryName,
    required NotificationUndoSnapshot undoSnapshot,
  }) async {
    confirmations.add((categoryName: categoryName, undoSnapshot: undoSnapshot));
  }

  @override
  Future<void> cancelToSortNotification(String txnId) async {
    cancelled.add(txnId);
  }

  @override
  Future<String?> consumeInitialSortTxnId() async => null;

  @override
  Future<PendingNotificationAction?> consumePendingNotificationAction() async {
    final action = pendingAction;
    pendingAction = null;
    return action;
  }

  @override
  Future<void> completeNotificationAction({
    required bool success,
    bool databaseChanged = false,
    String? txnId,
  }) async {}

  @override
  Stream<String?> get externalDatabaseChanges => const Stream.empty();

  @override
  Future<void> shareText({required String text, String? subject}) async {}

  @override
  Future<void> shareFile({
    required String filePath,
    required String mimeType,
    String? subject,
  }) async {}

  @override
  Future<void> clearPendingSmsQueue() async {}

  @override
  Future<bool> canAuthenticateBiometric() async => false;

  @override
  Future<bool> authenticateBiometric({required String reason}) async => false;

  @override
  Future<void> setScreenSecure({required bool secure}) async {}

  @override
  Future<void> completeLiveDrain({required bool success}) async {}
}

void main() {
  late WallyDatabase db;
  late _ActionSmsBridge bridge;
  var nowMs = 1790000010000;

  setUp(() async {
    nowMs = 1790000010000;
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    bridge = _ActionSmsBridge();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertUnsortedTxn({
    String id = 'txn-1',
    String categoryId = DefaultCategoryIds.notSortedYet,
    bool userEdited = false,
    int? deletedAt,
    int updatedAt = 1790000001000,
  }) {
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: const Value(TransactionType.transferOut),
        direction: Direction.outflow,
        amountPesewas: 4500,
        counterpartyName: const Value('KWAME BOATENG'),
        occurredAt: 1790000001000,
        categoryId: categoryId,
        source: TxnSource.smsLive,
        userEdited: Value(userEdited),
        createdAt: 1790000001000,
        updatedAt: updatedAt,
        deletedAt: Value(deletedAt),
      ),
    );
  }

  test('sort action sorts once without rule, sets notificationSortUsed, and posts Undo confirmation', () async {
    await insertUnsortedTxn();
    bridge.pendingAction = const NotificationSortAction(
      txnId: 'txn-1',
      categoryId: DefaultCategoryIds.foodMarket,
    );

    final result = await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
      sortService: SortService(db, nowUtcMs: () => nowMs),
    );

    expect(result.success, isTrue);
    expect(result.databaseChanged, isTrue);
    expect(result.txnId, 'txn-1');

    final updated = await db.transactionDao.findById('txn-1');
    expect(updated?.categoryId, DefaultCategoryIds.foodMarket);
    expect(updated?.userEdited, isTrue);
    expect(updated?.updatedAt, nowMs);

    expect(await db.categoryDao.listActiveRules(), isEmpty);
    final appState = await db.appStateDao.getState();
    expect(appState.notificationSortUsed, isTrue);

    expect(bridge.confirmations, hasLength(1));
    final conf = bridge.confirmations.single;
    expect(conf.categoryName, 'Food & Market');
    expect(conf.undoSnapshot.txnId, 'txn-1');
    expect(conf.undoSnapshot.priorCategoryId, DefaultCategoryIds.notSortedYet);
    expect(conf.undoSnapshot.priorUserEdited, isFalse);
    expect(conf.undoSnapshot.priorEditedAt, isNull);
    expect(conf.undoSnapshot.priorUpdatedAt, 1790000001000);
    expect(conf.undoSnapshot.expectedUpdatedAt, nowMs);
  });

  test('sort action is idempotent when txn is already sorted, userEdited, deleted, or missing', () async {
    await insertUnsortedTxn(
      id: 'already-sorted',
      categoryId: DefaultCategoryIds.transportFuel,
    );
    await insertUnsortedTxn(id: 'already-edited', userEdited: true);
    await insertUnsortedTxn(id: 'deleted', deletedAt: 1790000002000);

    for (final id in ['already-sorted', 'already-edited', 'deleted', 'missing']) {
      bridge.pendingAction = NotificationSortAction(
        txnId: id,
        categoryId: DefaultCategoryIds.foodMarket,
      );
      final result = await runHeadlessNotificationAction(
        db: db,
        bridge: bridge,
        sortService: SortService(db, nowUtcMs: () => nowMs),
      );
      expect(result.success, isTrue);
      expect(result.databaseChanged, isFalse);
      expect(bridge.cancelled, contains(id));
    }

    expect(bridge.confirmations, isEmpty);
    expect((await db.appStateDao.getState()).notificationSortUsed, isFalse);
    expect(
      (await db.transactionDao.findById('already-sorted'))?.categoryId,
      DefaultCategoryIds.transportFuel,
    );
    expect(
      (await db.transactionDao.findById('already-edited'))?.categoryId,
      DefaultCategoryIds.notSortedYet,
    );
  });

  test('undo action restores prior state when updatedAt matches and cancels notification', () async {
    await insertUnsortedTxn();
    bridge.pendingAction = const NotificationSortAction(
      txnId: 'txn-1',
      categoryId: DefaultCategoryIds.foodMarket,
    );
    await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
      sortService: SortService(db, nowUtcMs: () => nowMs),
    );
    final snapshot = bridge.confirmations.single.undoSnapshot;

    bridge.pendingAction = NotificationUndoAction(snapshot: snapshot);
    final undoResult = await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
      sortService: SortService(db, nowUtcMs: () => nowMs + 5000),
    );

    expect(undoResult.success, isTrue);
    expect(undoResult.databaseChanged, isTrue);
    expect(bridge.cancelled, contains('txn-1'));

    final restored = await db.transactionDao.findById('txn-1');
    expect(restored?.categoryId, DefaultCategoryIds.notSortedYet);
    expect(restored?.userEdited, isFalse);
    expect(restored?.editedAt, isNull);
    expect(restored?.updatedAt, 1790000001000);
  });

  test('undo action does not overwrite a stale transaction whose updatedAt changed', () async {
    await insertUnsortedTxn();
    bridge.pendingAction = const NotificationSortAction(
      txnId: 'txn-1',
      categoryId: DefaultCategoryIds.foodMarket,
    );
    await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
      sortService: SortService(db, nowUtcMs: () => nowMs),
    );
    final snapshot = bridge.confirmations.single.undoSnapshot;

    // Simulate user changing category in the app before tapping Undo in notification.
    await SortService(db, nowUtcMs: () => nowMs + 2000).sort(
      'txn-1',
      DefaultCategoryIds.diningOut,
    );

    bridge.pendingAction = NotificationUndoAction(snapshot: snapshot);
    final undoResult = await runHeadlessNotificationAction(
      db: db,
      bridge: bridge,
      sortService: SortService(db, nowUtcMs: () => nowMs + 4000),
    );

    expect(undoResult.success, isTrue);
    expect(undoResult.databaseChanged, isFalse);
    expect(bridge.cancelled, contains('txn-1'));

    final current = await db.transactionDao.findById('txn-1');
    expect(current?.categoryId, DefaultCategoryIds.diningOut);
    expect(current?.updatedAt, nowMs + 2000);
  });
}
