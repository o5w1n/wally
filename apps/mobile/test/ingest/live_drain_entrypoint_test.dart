import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_mobile/ingest/live_drain_entrypoint.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_parser/wally_parser.dart';

class _RecordingSmsBridge implements SmsBridge {
  List<PendingSmsRecord> pending = [];
  int ackCalls = 0;
  final List<
      ({
        String txnId,
        String amountFormatted,
        String? counterpartyName,
        bool hideAmounts,
        List<NotificationCategoryOption> suggestions,
      })> notifications = [];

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
  Future<List<PendingSmsRecord>> stagePendingSms() async =>
      List<PendingSmsRecord>.from(pending);

  @override
  Future<void> ackPendingSms() async {
    ackCalls += 1;
    pending = [];
  }

  @override
  Future<void> scheduleDailyCatchUp() async {}

  @override
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
    bool hideAmounts = false,
    List<NotificationCategoryOption> suggestions = const [],
  }) async {
    notifications.add((
      txnId: txnId,
      amountFormatted: amountFormatted,
      counterpartyName: counterpartyName,
      hideAmounts: hideAmounts,
      suggestions: suggestions,
    ));
  }

  @override
  Future<void> postSortedConfirmationNotification({
    required String categoryName,
    required NotificationUndoSnapshot undoSnapshot,
  }) async {}

  @override
  Future<void> cancelToSortNotification(String txnId) async {}

  @override
  Future<String?> consumeInitialSortTxnId() async => null;

  @override
  Future<PendingNotificationAction?> consumePendingNotificationAction() async =>
      null;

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

class _FailingPipeline extends IngestionPipeline {
  _FailingPipeline({required super.db});

  @override
  Future<IngestOutcome> ingest(IncomingSms sms) async {
    throw StateError('Simulated SQLite error');
  }
}

void main() {
  const transferOutSms =
      'Payment made for GHS 45.00 to KWAME BOATENG. '
      'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
      'Reference: Lunch. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

  const transferInSms =
      'Payment received for GHS 100.00 from AMA MENSAH Current Balance: GHS 901.53 . '
      'Available Balance: GHS 901.53. Reference: Gift. '
      'Transaction ID: 87594203330. TRANSACTION FEE: 0.00';

  late WallyDatabase db;
  late _RecordingSmsBridge bridge;

  setUp(() {
    db = WallyDatabase.inMemory();
    bridge = _RecordingSmsBridge();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'runHeadlessLiveDrain posts To Sort notification only for unruled TRANSFER_OUT and acks',
    () async {
      bridge.pending = const [
        PendingSmsRecord(
          address: 'MobileMoney',
          body: transferOutSms,
          receivedAtUtcMs: 1790000001000,
        ),
        PendingSmsRecord(
          address: 'MobileMoney',
          body: transferInSms,
          receivedAtUtcMs: 1790000002000,
        ),
      ];

      final ok = await runHeadlessLiveDrain(
        db: db,
        bridge: bridge,
        pipeline: IngestionPipeline(db: db),
      );

      expect(ok, isTrue);
      expect(bridge.ackCalls, 1);
      expect(bridge.notifications, hasLength(1));
      expect(bridge.notifications.single.amountFormatted, 'GH₵45.00');
      expect(bridge.notifications.single.counterpartyName, 'Kwame Boateng');
      expect(bridge.notifications.single.hideAmounts, isFalse);
      // A first send still gets buttons, from the starter categories.
      expect(bridge.notifications.single.suggestions, hasLength(3));
    },
  );

  test(
    'runHeadlessLiveDrain skips notification when counterparty already has a rule',
    () async {
      await db.into(db.categoryRules).insert(
            CategoryRulesCompanion.insert(
              id: 'rule-1',
              matchField: MatchField.counterpartyName,
              matchValue: 'kwame boateng',
              categoryId: DefaultCategoryIds.foodMarket,
              createdAt: 1790000000000,
            ),
          );
      bridge.pending = const [
        PendingSmsRecord(
          address: 'MobileMoney',
          body: transferOutSms,
          receivedAtUtcMs: 1790000001000,
        ),
      ];

      final ok = await runHeadlessLiveDrain(
        db: db,
        bridge: bridge,
        pipeline: IngestionPipeline(db: db),
      );

      expect(ok, isTrue);
      expect(bridge.ackCalls, 1);
      expect(bridge.notifications, isEmpty);
    },
  );

  test(
    'runHeadlessLiveDrain withholds ackPendingSms when an item throws',
    () async {
      bridge.pending = const [
        PendingSmsRecord(
          address: 'MobileMoney',
          body: transferOutSms,
          receivedAtUtcMs: 1790000001000,
        ),
      ];

      final ok = await runHeadlessLiveDrain(
        db: db,
        bridge: bridge,
        pipeline: _FailingPipeline(db: db),
      );

      expect(ok, isFalse);
      expect(bridge.ackCalls, 0);
      expect(bridge.notifications, isEmpty);
    },
  );

  test('runHeadlessLiveDrain hides notification details while app lock is on',
      () async {
    await db.appStateDao.setAppLockEnabled(true);
    bridge.pending = const [
      PendingSmsRecord(
        address: 'MobileMoney',
        body: transferOutSms,
        receivedAtUtcMs: 1790000001000,
      ),
    ];

    await runHeadlessLiveDrain(
      db: db,
      bridge: bridge,
      pipeline: IngestionPipeline(db: db),
    );

    expect(bridge.notifications.single.hideAmounts, isTrue);
  });

  test(
    'runHeadlessLiveDrain passes hideAmounts and up to 3 deduped suggestions',
    () async {
      await db.appStateDao.setBalanceBlur(true);
      // Seed prior sorted transactions so suggestedCategoryIds returns 3 categories.
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'seed-1',
          provider: 'MTN_MOMO',
          dedupKey: 'manual|seed-1',
          direction: Direction.outflow,
          amountPesewas: 2000,
          counterpartyName: const Value('KWAME BOATENG'),
          occurredAt: 1790000000100,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.smsLive,
          createdAt: 1790000000100,
          updatedAt: 1790000000100,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'seed-2',
          provider: 'MTN_MOMO',
          dedupKey: 'manual|seed-2',
          direction: Direction.outflow,
          amountPesewas: 1500,
          occurredAt: 1790000000200,
          categoryId: DefaultCategoryIds.transportFuel,
          source: TxnSource.smsLive,
          createdAt: 1790000000200,
          updatedAt: 1790000000200,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'seed-3',
          provider: 'MTN_MOMO',
          dedupKey: 'manual|seed-3',
          direction: Direction.outflow,
          amountPesewas: 1000,
          occurredAt: 1790000000300,
          categoryId: DefaultCategoryIds.diningOut,
          source: TxnSource.smsLive,
          createdAt: 1790000000300,
          updatedAt: 1790000000300,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'seed-4',
          provider: 'MTN_MOMO',
          dedupKey: 'manual|seed-4',
          direction: Direction.outflow,
          amountPesewas: 500,
          occurredAt: 1790000000400,
          categoryId: DefaultCategoryIds.shopping,
          source: TxnSource.smsLive,
          createdAt: 1790000000400,
          updatedAt: 1790000000400,
        ),
      );

      bridge.pending = const [
        PendingSmsRecord(
          address: 'MobileMoney',
          body: transferOutSms,
          receivedAtUtcMs: 1790000001000,
        ),
      ];

      final ok = await runHeadlessLiveDrain(
        db: db,
        bridge: bridge,
        pipeline: IngestionPipeline(db: db),
      );

      expect(ok, isTrue);
      expect(bridge.notifications, hasLength(1));
      final posted = bridge.notifications.single;
      expect(posted.hideAmounts, isTrue);
      expect(posted.counterpartyName, 'Kwame Boateng');
      expect(posted.suggestions, hasLength(3));
      expect(posted.suggestions.map((s) => s.id).toSet(), hasLength(3));
      expect(posted.suggestions.first.id, DefaultCategoryIds.foodMarket);
      // Android cuts longer labels short when three share a row.
      expect(posted.suggestions.first.name, 'Food');
    },
  );

  test('alert buttons shorten default names only', () {
    expect(alertButtonLabel('Transport & Fuel'), 'Transport');
    expect(alertButtonLabel('Dining Out'), 'Dining Out');
    // Names the user chose stay as typed.
    expect(alertButtonLabel('Mum & Dad'), 'Mum & Dad');
    // Two buttons never read the same.
    expect(
      alertButtonLabel('Food & Market', otherNames: ['food']),
      'Food & Market',
    );
  });
}
