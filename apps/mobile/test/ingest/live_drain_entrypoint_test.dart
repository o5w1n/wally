import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_mobile/ingest/live_drain_entrypoint.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';

class _RecordingSmsBridge implements SmsBridge {
  List<PendingSmsRecord> pending = [];
  int ackCalls = 0;
  final List<({String txnId, String amountFormatted, String? counterpartyName})>
      notifications = [];

  @override
  Future<bool> checkPermission() async => true;

  @override
  Future<PermissionRequestOutcome> requestPermission() async =>
      PermissionRequestOutcome.granted;

  @override
  Future<bool> openAppSettings() async => true;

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
  }) async {
    notifications.add((
      txnId: txnId,
      amountFormatted: amountFormatted,
      counterpartyName: counterpartyName,
    ));
  }

  @override
  Future<String?> consumeInitialSortTxnId() async => null;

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
      expect(bridge.notifications.single.counterpartyName, 'KWAME BOATENG');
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
}
