import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/inbox_scanner.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_mobile/ingest/method_channel_sms_bridge.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';

class _FakeSmsBridge implements SmsBridge {
  _FakeSmsBridge({
    this.pages = const [],
    this.totalCount,
    this.throwOnPageNumber,
  });

  final List<List<InboxSmsRecord>> pages;
  final int? totalCount;
  final int? throwOnPageNumber;

  int openCursorCalls = 0;
  int nextPageCalls = 0;
  int closeCursorCalls = 0;
  List<String>? lastSenders;
  int? lastSinceUtcMs;
  final List<int> requestedPageSizes = [];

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
  }) async {
    openCursorCalls += 1;
    lastSenders = List<String>.from(senders);
    lastSinceUtcMs = sinceUtcMs;
    return totalCount ?? pages.fold<int>(0, (sum, p) => sum + p.length);
  }

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async {
    nextPageCalls += 1;
    requestedPageSizes.add(pageSize);
    if (throwOnPageNumber != null && nextPageCalls == throwOnPageNumber) {
      throw StateError('Simulated cursor page failure on page $nextPageCalls');
    }
    final index = nextPageCalls - 1;
    if (index >= pages.length) {
      return const [];
    }
    return pages[index];
  }

  @override
  Future<void> closeInboxCursor() async {
    closeCursorCalls += 1;
  }

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async => const [];

  @override
  Future<void> ackPendingSms() async {}

  @override
  Future<void> scheduleDailyCatchUp() async {}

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

String _momoTransferSms(int index) {
  final txnId = 90007940000 + index;
  return 'Payment made for GHS 12.50 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 500.00. Available Balance: GHS 500.00. '
      'Reference: Snack $index. Transaction ID: $txnId. '
      'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InboxScanner', () {
    late WallyDatabase db;
    late IngestionPipeline pipeline;
    late int idCounter;

    setUp(() {
      db = WallyDatabase.inMemory();
      idCounter = 0;
      pipeline = IngestionPipeline(
        db: db,
        nowUtcMs: () => 1790083065000,
        nextId: () {
          idCounter += 1;
          return 'id-$idCounter';
        },
      );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'pages through 450 messages (200 + 200 + 50), fires progress every 10 messages, closes cursor once, and summarises outcomes',
      () async {
        const baseTs = 1790000000000;
        final allRecords = List<InboxSmsRecord>.generate(450, (i) {
          final String body;
          if (i == 10 || i == 250) {
            body = 'Unrecognised alert format #$i without transaction id';
          } else if (i == 449) {
            body = 'Your MTN MoMo OTP is 482910. Do not share with anyone.';
          } else {
            body = _momoTransferSms(i);
          }
          return InboxSmsRecord(
            smsId: i + 1,
            address: 'MobileMoney',
            body: body,
            dateUtcMs: baseTs + (i * 1000),
          );
        });

        final bridge = _FakeSmsBridge(
          totalCount: 450,
          pages: [
            allRecords.sublist(0, 200),
            allRecords.sublist(200, 400),
            allRecords.sublist(400, 450),
          ],
        );
        final scanner = InboxScanner(bridge: bridge, pipeline: pipeline);
        final progressEvents = <(int, int)>[];

        final summary = await scanner.scan(
          senders: defaultAllowlistedSenders,
          sinceUtcMs: 1789999000000,
          onProgress: (done, total) => progressEvents.add((done, total)),
        );

        expect(bridge.openCursorCalls, 1);
        expect(bridge.lastSenders, ['MobileMoney']);
        expect(bridge.lastSinceUtcMs, 1789999000000);
        expect(bridge.closeCursorCalls, 1);
        expect(bridge.requestedPageSizes, everyElement(200));

        expect(progressEvents, [
          for (var done = 0; done <= 450; done += 10) (done, 450),
        ]);
        expect(summary.scanned, 450);
        expect(summary.newTransactions, 447);
        expect(summary.unrecognised, 2);

        final storedTxns = await db.select(db.transactions).get();
        expect(storedTxns, hasLength(447));
        expect(
          storedTxns.every((t) => t.source == TxnSource.smsBackfill),
          isTrue,
        );
      },
    );

    test('a message that fails to ingest is counted and the scan continues',
        () async {
      final failing = _FailingPipeline(
        db: db,
        nowUtcMs: () => 1790083065000,
        nextId: () {
          idCounter += 1;
          return 'id-$idCounter';
        },
      );
      final bridge = _FakeSmsBridge(
        pages: [
          [
            InboxSmsRecord(
              smsId: 1,
              address: 'MobileMoney',
              body: _momoTransferSms(1),
              dateUtcMs: 1790000001000,
            ),
            const InboxSmsRecord(
              smsId: 2,
              address: 'MobileMoney',
              body: 'BOOM',
              dateUtcMs: 1790000002000,
            ),
            InboxSmsRecord(
              smsId: 3,
              address: 'MobileMoney',
              body: _momoTransferSms(3),
              dateUtcMs: 1790000003000,
            ),
          ],
        ],
      );
      final scanner = InboxScanner(bridge: bridge, pipeline: failing);

      final summary = await scanner.scan(senders: defaultAllowlistedSenders);

      expect(summary.scanned, 2);
      expect(summary.newTransactions, 2);
      expect(summary.failed, 1);
      expect(bridge.closeCursorCalls, 1);
      expect(await db.select(db.transactions).get(), hasLength(2));
    });

    test('empty inbox (total = 0) still calls closeInboxCursor() in finally',
        () async {
      final bridge = _FakeSmsBridge(totalCount: 0, pages: const []);
      final scanner = InboxScanner(bridge: bridge, pipeline: pipeline);
      final progressEvents = <(int, int)>[];

      final summary = await scanner.scan(
        senders: defaultAllowlistedSenders,
        onProgress: (done, total) => progressEvents.add((done, total)),
      );

      expect(bridge.openCursorCalls, 1);
      expect(bridge.closeCursorCalls, 1);
      expect(summary.scanned, 0);
      expect(summary.newTransactions, 0);
      expect(summary.unrecognised, 0);
      expect(progressEvents, isEmpty);
    });

    test(
      'exception thrown on page 2 calls closeInboxCursor() in finally before rethrowing',
      () async {
        final page1 = List<InboxSmsRecord>.generate(
          200,
          (i) => InboxSmsRecord(
            smsId: i + 1,
            address: 'MobileMoney',
            body: _momoTransferSms(i),
            dateUtcMs: 1790000000000 + i * 1000,
          ),
        );
        final bridge = _FakeSmsBridge(
          totalCount: 300,
          pages: [page1],
          throwOnPageNumber: 2,
        );
        final scanner = InboxScanner(bridge: bridge, pipeline: pipeline);

        await expectLater(
          () => scanner.scan(senders: defaultAllowlistedSenders),
          throwsStateError,
        );

        expect(bridge.openCursorCalls, 1);
        expect(bridge.closeCursorCalls, 1);
      },
    );
  });

  group('MethodChannelSmsBridge', () {
    const channel = MethodChannel(smsBridgeChannelName);
    late MethodChannelSmsBridge bridge;
    late List<MethodCall> calls;

    setUp(() {
      calls = [];
      bridge = const MethodChannelSmsBridge();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('maps permission, cursor, pending queue, and schedule calls',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'checkPermission' => 'granted',
          'requestPermission' => 'restricted',
          'openAppSettings' => true,
          'openInboxCursor' => 2,
          'nextInboxPage' => [
              {
                'smsId': 11,
                'address': 'MobileMoney',
                'body':
                    'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. Current Balance: GHS 801.53. Available Balance: GHS 801.53. Reference: Food. Transaction ID: 90007948831. Fee charged: GHS 0.00 TAX charged: GHS 0.00.',
                'date': 1790000001000,
              },
            ],
          'closeInboxCursor' => null,
          'stagePendingSms' => [
              {
                'address': 'MobileMoney',
                'body':
                    'Payment received for GHS 3.00 from JOHN DOE Current Balance: GHS 4.00 . Available Balance: GHS 4.00. Reference: Data from VODAFONE. Transaction ID: 87594203330. TRANSACTION FEE: 0.00',
                'receivedAt': 1790000002000,
              },
            ],
          'ackPendingSms' => null,
          'scheduleDailyCatchUp' => null,
          _ => null,
        };
      });

      expect(await bridge.checkPermission(), isTrue);
      expect(
        await bridge.requestPermission(),
        PermissionRequestOutcome.restricted,
      );
      expect(await bridge.openAppSettings(), isTrue);
      expect(
        await bridge.openInboxCursor(
          senders: const ['MobileMoney'],
          sinceUtcMs: 12345,
        ),
        2,
      );

      final page = await bridge.nextInboxPage(pageSize: 150);
      expect(page, hasLength(1));
      expect(page.first.smsId, 11);
      expect(page.first.address, 'MobileMoney');
      expect(page.first.dateUtcMs, 1790000001000);

      await bridge.closeInboxCursor();

      final pending = await bridge.stagePendingSms();
      expect(pending, hasLength(1));
      expect(pending.first.address, 'MobileMoney');
      expect(pending.first.receivedAtUtcMs, 1790000002000);
      await bridge.ackPendingSms();

      await bridge.scheduleDailyCatchUp();

      expect(calls.map((c) => c.method).toList(), [
        'checkPermission',
        'requestPermission',
        'openAppSettings',
        'openInboxCursor',
        'nextInboxPage',
        'closeInboxCursor',
        'stagePendingSms',
        'ackPendingSms',
        'scheduleDailyCatchUp',
      ]);
      expect(calls[3].arguments, {
        'senders': ['MobileMoney'],
        'sinceUtcMs': 12345,
      });
      expect(calls[4].arguments, {'pageSize': 150});
    });

    test('maps denied permission outcomes safely', () async {
      var mode = 'denied';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        return switch (call.method) {
          'checkPermission' => 'denied',
          'requestPermission' => mode,
          _ => null,
        };
      });

      expect(await bridge.checkPermission(), isFalse);
      expect(
        await bridge.requestPermission(),
        PermissionRequestOutcome.denied,
      );
      mode = 'granted';
      expect(
        await bridge.requestPermission(),
        PermissionRequestOutcome.granted,
      );
    });
  });
}
