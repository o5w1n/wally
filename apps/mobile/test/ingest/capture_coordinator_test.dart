import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/capture_coordinator.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_parser/wally_parser.dart';

class _FakeSmsBridge implements SmsBridge {
  bool permissionGranted = true;
  List<PendingSmsRecord> pendingQueue = [];
  List<InboxSmsRecord> inboxRecords = [];
  bool throwOnNextPage = false;

  int openCursorCalls = 0;
  int closeCursorCalls = 0;
  int drainPendingCalls = 0;
  int ackPendingCalls = 0;
  int scheduleDailyCatchUpCalls = 0;
  final List<int?> sinceUtcMsHistory = [];

  int _cursorOffset = 0;
  List<InboxSmsRecord> _filtered = const [];

  @override
  Future<bool> checkPermission() async => permissionGranted;

  @override
  Future<PermissionRequestOutcome> requestPermission() async =>
      permissionGranted
          ? PermissionRequestOutcome.granted
          : PermissionRequestOutcome.denied;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async {
    openCursorCalls += 1;
    sinceUtcMsHistory.add(sinceUtcMs);
    final allowed = senders.map((s) => s.trim().toLowerCase()).toSet();
    _filtered = inboxRecords
        .where(
          (r) =>
              allowed.contains(r.address.trim().toLowerCase()) &&
              (sinceUtcMs == null || r.dateUtcMs > sinceUtcMs),
        )
        .toList()
      ..sort((a, b) => a.dateUtcMs.compareTo(b.dateUtcMs));
    _cursorOffset = 0;
    return _filtered.length;
  }

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async {
    if (throwOnNextPage) {
      throw StateError('Simulated scan error');
    }
    if (_cursorOffset >= _filtered.length) {
      return const [];
    }
    final end = (_cursorOffset + pageSize).clamp(0, _filtered.length);
    final page = _filtered.sublist(_cursorOffset, end);
    _cursorOffset = end;
    return page;
  }

  @override
  Future<void> closeInboxCursor() async {
    closeCursorCalls += 1;
  }

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async {
    drainPendingCalls += 1;
    return List<PendingSmsRecord>.from(pendingQueue);
  }

  @override
  Future<void> ackPendingSms() async {
    ackPendingCalls += 1;
    pendingQueue.clear();
  }

  @override
  Future<void> scheduleDailyCatchUp() async {
    scheduleDailyCatchUpCalls += 1;
  }

  @override
  Future<bool> checkNotificationPermission() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> openNotificationSettings() async => true;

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
  }) async {}

  @override
  Future<void> cancelToSortNotification(String txnId) async {}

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

class _SlowFakeSmsBridge extends _FakeSmsBridge {
  final Completer<void> cursorEntered = Completer<void>();
  final Completer<void> cursorGate = Completer<void>();
  int _pageCallCount = 0;

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async {
    _pageCallCount += 1;
    if (_pageCallCount == 1) {
      if (!cursorEntered.isCompleted) {
        cursorEntered.complete();
      }
      await cursorGate.future;
    }
    return super.nextInboxPage(pageSize: pageSize);
  }
}

/// Throws for any SMS whose body contains `BOOM`, simulating a storage failure.
class _FailingPipeline extends IngestionPipeline {
  _FailingPipeline({required super.db, super.nowUtcMs, super.nextId});

  @override
  Future<IngestOutcome> ingest(IncomingSms sms) {
    if (sms.body.contains('BOOM')) {
      throw StateError('Simulated ingest failure');
    }
    return super.ingest(sms);
  }
}

void main() {
  const sampleSms =
      'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
      'Reference: Food. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

  const olderSms =
      'Payment received for GHS 3.00 from JOHN DOE Current Balance: GHS 4.00 . '
      'Available Balance: GHS 4.00. Reference: Data from VODAFONE. '
      'Transaction ID: 87594203330. TRANSACTION FEE: 0.00';

  late WallyDatabase db;
  late IngestionPipeline pipeline;
  late int idCounter;
  late int clockMs;

  setUp(() {
    db = WallyDatabase.inMemory();
    idCounter = 0;
    clockMs = 1790100000000;
    pipeline = IngestionPipeline(
      db: db,
      nowUtcMs: () => clockMs,
      nextId: () {
        idCounter += 1;
        return 'id-$idCounter';
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('CaptureCoordinator', () {
    test(
      'drains PendingSmsQueue as smsLive AND catches same SMS in -24h inbox window with 15s delta -> 1 transaction',
      () async {
        const lastScanAt = 1790050000000;
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        await db.appStateDao.updateLastInboxScanAt(lastScanAt);

        const liveReceivedAt = lastScanAt - 3600000; // within -24h window
        const inboxDateAt = liveReceivedAt + 15000; // 15-second delta

        final bridge = _FakeSmsBridge()
          ..pendingQueue = [
            const PendingSmsRecord(
              address: 'MobileMoney',
              body: sampleSms,
              receivedAtUtcMs: liveReceivedAt,
            ),
          ]
          ..inboxRecords = [
            const InboxSmsRecord(
              smsId: 77,
              address: 'MobileMoney',
              body: sampleSms,
              dateUtcMs: inboxDateAt,
            ),
          ];

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final summary = await coordinator.runCatchUp();

        expect(summary, isNotNull);
        expect(summary!.newTransactions, 1);
        expect(summary.unrecognised, 0);
        expect(summary.scanned, 2);

        expect(bridge.drainPendingCalls, 1);
        expect(bridge.openCursorCalls, 1);
        expect(bridge.closeCursorCalls, 1);
        expect(bridge.scheduleDailyCatchUpCalls, 1);
        expect(bridge.sinceUtcMsHistory.single, lastScanAt - 86400000);

        final txns = await db.select(db.transactions).get();
        expect(txns, hasLength(1));
        expect(txns.single.source, TxnSource.smsLive);
        expect(txns.single.amountPesewas, 4000);

        final state = await db.appStateDao.getState();
        expect(state.lastInboxScanAt, clockMs);
      },
    );

    test('updates lastInboxScanAt only on successful scan', () async {
      const initialScanAt = 1790050000000;
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
      await db.appStateDao.updateLastInboxScanAt(initialScanAt);

      final bridge = _FakeSmsBridge()
        ..throwOnNextPage = true
        ..inboxRecords = [
          const InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms,
            dateUtcMs: initialScanAt + 1000,
          ),
        ];

      final coordinator = CaptureCoordinator(
        bridge: bridge,
        pipeline: pipeline,
        appStateDao: db.appStateDao,
        nowUtcMs: () => clockMs,
      );

      await expectLater(() => coordinator.runCatchUp(), throwsStateError);

      final state = await db.appStateDao.getState();
      expect(state.lastInboxScanAt, initialScanAt);
      expect(bridge.closeCursorCalls, 1);
      expect(bridge.scheduleDailyCatchUpCalls, 0);
    });

    test(
      'SM-3: when permission was granted and checkPermission() is false, marks revoked and skips inbox scan',
      () async {
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        final bridge = _FakeSmsBridge()
          ..permissionGranted = false
          ..pendingQueue = [
            const PendingSmsRecord(
              address: 'MobileMoney',
              body: sampleSms,
              receivedAtUtcMs: 1790050000000,
            ),
          ];

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final summary = await coordinator.runCatchUp();

        expect(summary, isNull);
        expect(bridge.openCursorCalls, 0);
        expect(bridge.drainPendingCalls, 0);
        expect(bridge.scheduleDailyCatchUpCalls, 0);

        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.revoked);
      },
    );

    test(
      'returns null without setting revoked when permission was denied (not granted)',
      () async {
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.denied);
        final bridge = _FakeSmsBridge()..permissionGranted = false;

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final summary = await coordinator.runCatchUp();

        expect(summary, isNull);
        expect(bridge.openCursorCalls, 0);
        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.denied);
      },
    );

    test(
      'forceFullScan: true passes sinceUtcMs = null and re-scans safely with zero duplicates',
      () async {
        const lastScanAt = 1790050000000;
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        await db.appStateDao.updateLastInboxScanAt(lastScanAt);

        final bridge = _FakeSmsBridge()
          ..inboxRecords = [
            const InboxSmsRecord(
              smsId: 10,
              address: 'MobileMoney',
              body: olderSms,
              dateUtcMs: lastScanAt - 500000000, // well before -24h
            ),
            const InboxSmsRecord(
              smsId: 11,
              address: 'MobileMoney',
              body: sampleSms,
              dateUtcMs: lastScanAt - 1000,
            ),
          ];

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final first = await coordinator.runCatchUp(forceFullScan: true);
        expect(first, isNotNull);
        expect(first!.newTransactions, 2);
        expect(bridge.sinceUtcMsHistory.single, isNull);

        clockMs += 60000;
        final second = await coordinator.runCatchUp(forceFullScan: true);
        expect(second, isNotNull);
        expect(second!.scanned, 2);
        expect(second.newTransactions, 0);
        expect(bridge.sinceUtcMsHistory, [null, null]);

        final txns = await db.select(db.transactions).get();
        expect(txns, hasLength(2));
      },
    );

    test('runFirstScan performs full scan with progress and updates state',
        () async {
      final bridge = _FakeSmsBridge()
        ..inboxRecords = [
          const InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms,
            dateUtcMs: 1790000000000,
          ),
        ];

      final coordinator = CaptureCoordinator(
        bridge: bridge,
        pipeline: pipeline,
        appStateDao: db.appStateDao,
        nowUtcMs: () => clockMs,
      );

      final progress = <(int, int)>[];
      final summary = await coordinator.runFirstScan(
        onProgress: (done, total) => progress.add((done, total)),
      );

      expect(summary, isNotNull);
      expect(summary!.newTransactions, 1);
      expect(bridge.sinceUtcMsHistory.single, isNull);
      expect(progress, [(0, 1), (1, 1)]);

      final state = await db.appStateDao.getState();
      expect(state.smsPermissionState, SmsPermissionState.granted);
      expect(state.lastInboxScanAt, clockMs);
    });

    test('ingest failures do not stop capture, and keep lastInboxScanAt so they are retried', () async {
      const initialScanAt = 1790050000000;
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
      await db.appStateDao.updateLastInboxScanAt(initialScanAt);

      final bridge = _FakeSmsBridge()
        ..pendingQueue = [
          const PendingSmsRecord(
            address: 'MobileMoney',
            body: 'BOOM live',
            receivedAtUtcMs: initialScanAt + 500,
          ),
          const PendingSmsRecord(
            address: 'MobileMoney',
            body: sampleSms,
            receivedAtUtcMs: initialScanAt + 600,
          ),
        ]
        ..inboxRecords = [
          const InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: 'BOOM inbox',
            dateUtcMs: initialScanAt + 1000,
          ),
          const InboxSmsRecord(
            smsId: 2,
            address: 'MobileMoney',
            body: olderSms,
            dateUtcMs: initialScanAt + 2000,
          ),
        ];

      final coordinator = CaptureCoordinator(
        bridge: bridge,
        pipeline: _FailingPipeline(
          db: db,
          nowUtcMs: () => clockMs,
          nextId: () {
            idCounter += 1;
            return 'id-$idCounter';
          },
        ),
        appStateDao: db.appStateDao,
        nowUtcMs: () => clockMs,
      );

      final summary = await coordinator.runCatchUp();

      expect(summary, isNotNull);
      expect(summary!.newTransactions, 2);
      expect(summary.failed, 2);
      expect(bridge.ackPendingCalls, 0);
      expect(bridge.pendingQueue, hasLength(2));
      expect(bridge.scheduleDailyCatchUpCalls, 1);
      expect(await db.select(db.transactions).get(), hasLength(2));

      final state = await db.appStateDao.getState();
      expect(state.lastInboxScanAt, initialScanAt);
    });

    test(
      'acks pending SMS once stored, even if the inbox scan then throws',
      () async {
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        final bridge = _FakeSmsBridge()
          ..throwOnNextPage = true
          ..pendingQueue = [
            const PendingSmsRecord(
              address: 'MobileMoney',
              body: sampleSms,
              receivedAtUtcMs: 1790050000000,
            ),
          ]
          ..inboxRecords = [
            const InboxSmsRecord(
              smsId: 1,
              address: 'MobileMoney',
              body: olderSms,
              dateUtcMs: 1790050001000,
            ),
          ];

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        await expectLater(() => coordinator.runCatchUp(), throwsStateError);
        expect(bridge.ackPendingCalls, 1);
        expect(bridge.pendingQueue, isEmpty);
      },
    );

    test('skips non-allowlisted or blank pending SMS entries safely', () async {
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
      final bridge = _FakeSmsBridge()
        ..pendingQueue = [
          const PendingSmsRecord(
            address: 'SpamBank',
            body: sampleSms,
            receivedAtUtcMs: 1790050000000,
          ),
          const PendingSmsRecord(
            address: 'MobileMoney',
            body: '   ',
            receivedAtUtcMs: 1790050001000,
          ),
          const PendingSmsRecord(
            address: 'MobileMoney',
            body: sampleSms,
            receivedAtUtcMs: 1790050002000,
          ),
        ];

      final coordinator = CaptureCoordinator(
        bridge: bridge,
        pipeline: pipeline,
        appStateDao: db.appStateDao,
        nowUtcMs: () => clockMs,
      );

      final summary = await coordinator.runCatchUp();
      expect(summary, isNotNull);
      expect(summary!.scanned, 1);
      expect(summary.newTransactions, 1);
    });

    test('coalesces concurrent runCatchUp calls without overlapping cursors',
        () async {
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
      final bridge = _SlowFakeSmsBridge()
        ..inboxRecords = [
          const InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms,
            dateUtcMs: 1790050000000,
          ),
        ];

      final coordinator = CaptureCoordinator(
        bridge: bridge,
        pipeline: pipeline,
        appStateDao: db.appStateDao,
        nowUtcMs: () => clockMs,
      );

      final futureA = coordinator.runCatchUp();
      final futureB = coordinator.runCatchUp();
      bridge.cursorGate.complete();

      final results = await Future.wait([futureA, futureB]);
      expect(results[0]?.newTransactions, 1);
      expect(results[1]?.newTransactions, 1);
      expect(bridge.openCursorCalls, 1);
      expect(bridge.closeCursorCalls, 1);
    });

    test(
      'runs queued forceFullScan: true after active incremental runCatchUp completes',
      () async {
        const lastScanAt = 1790050000000;
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        await db.appStateDao.updateLastInboxScanAt(lastScanAt);

        final bridge = _SlowFakeSmsBridge()
          ..inboxRecords = [
            const InboxSmsRecord(
              smsId: 10,
              address: 'MobileMoney',
              body: olderSms,
              dateUtcMs: lastScanAt - 500000000, // older than -24h window
            ),
            const InboxSmsRecord(
              smsId: 11,
              address: 'MobileMoney',
              body: sampleSms,
              dateUtcMs: lastScanAt - 1000, // inside -24h window
            ),
          ];

        final coordinator = CaptureCoordinator(
          bridge: bridge,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final incrementalFuture = coordinator.runCatchUp(forceFullScan: false);
        await bridge.cursorEntered.future;
        final fullFuture = coordinator.runCatchUp(forceFullScan: true);

        bridge.cursorGate.complete();

        final results = await Future.wait([incrementalFuture, fullFuture]);
        expect(results[0]?.newTransactions, 1);
        expect(results[1]?.newTransactions, 1);
        expect(bridge.openCursorCalls, 2);
        expect(bridge.closeCursorCalls, 2);
        expect(bridge.sinceUtcMsHistory, [lastScanAt - 86400000, null]);

        final txns = await db.select(db.transactions).get();
        expect(txns, hasLength(2));
      },
    );

    test(
      'runCatchUp automatically upgrades v1 unrecognised rows to parsed when a newer parser matches',
      () async {
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        const v2Sms =
            'Your payment of GHS 7.00 to MTN AIRTIME has been completed at '
            '2026-12-11 07:54:43. Your new balance: GHS 0.44. '
            'Fee was GHS 0.00 Tax was GHS -. Reference: -. '
            'Financial Transaction Id: 90000000002. '
            'External Transaction Id: 90000000002.'
            'Download the MoMo App for a Faster & Easier Experience. '
            'Click here: https://mtnmymomo.onelink.me/XJOt/MoMo';

        await db.rawMessageDao.insertRaw(
          RawMessagesCompanion.insert(
            id: 'raw-v1-unrec',
            sender: 'MobileMoney',
            body: v2Sms,
            bodyHash: 'v2-hash-1',
            receivedAt: 1796975760000,
            parseStatus: ParseStatus.unrecognised,
            parserVersion: 1,
          ),
        );

        final coordinator = CaptureCoordinator(
          bridge: _FakeSmsBridge()..permissionGranted = true,
          pipeline: pipeline,
          appStateDao: db.appStateDao,
          nowUtcMs: () => clockMs,
        );

        final summary = await coordinator.runCatchUp();
        expect(summary?.newTransactions, 1);

        final upgradedRaw = await db.rawMessageDao.findById('raw-v1-unrec');
        expect(upgradedRaw!.parseStatus, ParseStatus.parsed);
        expect(upgradedRaw.parserVersion, MtnMomoParser().version);
        expect(upgradedRaw.transactionId, isNotNull);

        final txns = await db.select(db.transactions).get();
        expect(txns, hasLength(1));
        expect(txns.single.amountPesewas, 700);
      },
    );
  });
}
