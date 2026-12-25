import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/core/accra_time.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/ingestion_pipeline.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/router/app_router.dart';
import 'package:wally_mobile/ui/debug/paste_sms_screen.dart';
import 'package:wally_mobile/ui/ledger/m2_ledger_screen.dart';

class _FakeSmsBridge implements SmsBridge {
  bool permissionGranted = true;
  PermissionRequestOutcome nextRequestOutcome =
      PermissionRequestOutcome.granted;
  List<InboxSmsRecord> inboxRecords = [];
  List<PendingSmsRecord> pendingQueue = [];

  int checkPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int openAppSettingsCalls = 0;
  int openInboxCursorCalls = 0;
  int? lastSinceUtcMs;

  int _cursorOffset = 0;
  List<InboxSmsRecord> _filtered = const [];
  Completer<void>? firstCursorEnteredGate;
  Completer<void>? firstCursorNextPageGate;
  int _nextPageCallCount = 0;

  @override
  Future<bool> checkPermission() async {
    checkPermissionCalls += 1;
    return permissionGranted;
  }

  @override
  Future<PermissionRequestOutcome> requestPermission() async {
    requestPermissionCalls += 1;
    if (nextRequestOutcome == PermissionRequestOutcome.granted) {
      permissionGranted = true;
    }
    return nextRequestOutcome;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls += 1;
    return true;
  }

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async {
    openInboxCursorCalls += 1;
    lastSinceUtcMs = sinceUtcMs;
    final allowed = senders.map((s) => s.trim().toLowerCase()).toSet();
    _filtered =
        inboxRecords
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
    _nextPageCallCount += 1;
    if (_nextPageCallCount == 1 && firstCursorNextPageGate != null) {
      if (firstCursorEnteredGate != null &&
          !firstCursorEnteredGate!.isCompleted) {
        firstCursorEnteredGate!.complete();
      }
      await firstCursorNextPageGate!.future;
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
  Future<void> closeInboxCursor() async {}

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async =>
      List<PendingSmsRecord>.from(pendingQueue);

  @override
  Future<void> ackPendingSms() async => pendingQueue.clear();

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

class _FailingIngestionPipeline extends IngestionPipeline {
  _FailingIngestionPipeline({required super.db});

  @override
  Future<IngestOutcome> ingest(IncomingSms sms) async {
    throw StateError('Simulated SQLite failure');
  }
}

void main() {
  const sampleInflowSms =
      'Payment received for GHS 100.00 from AMA MENSAH Current Balance: GHS 350.00 . '
      'Available Balance: GHS 350.00. Reference: Allowance. '
      'Transaction ID: 87594203999. TRANSACTION FEE: 0.00';

  const sampleOutflowSms =
      'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 309.25. Available Balance: GHS 309.25. '
      'Reference: Food. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.75 TAX charged: GHS 0.00.';

  const samplePastedSms =
      'Payment made for GHS 25.50 to YAW BOATENG. '
      'Current Balance: GHS 283.75. Available Balance: GHS 283.75. '
      'Reference: Transport. Transaction ID: 90007949901. '
      'Fee charged: GHS 0.25 TAX charged: GHS 0.00.';

  group('AccraTime', () {
    test(
      'formats UTC epoch milliseconds in Africa/Accra UTC+0 yyyy-MM-dd HH:mm',
      () {
        final afternoonUtc = DateTime.utc(
          2026,
          12,
          10,
          14,
          5,
        ).millisecondsSinceEpoch;
        final midnightUtc = DateTime.utc(
          2026,
          1,
          1,
          0,
          0,
        ).millisecondsSinceEpoch;
        final yearEndUtc = DateTime.utc(
          2026,
          12,
          31,
          23,
          59,
        ).millisecondsSinceEpoch;

        expect(AccraTime.formatDateTime(afternoonUtc), '2026-12-10 14:05');
        expect(AccraTime.formatDateTime(midnightUtc), '2026-01-01 00:00');
        expect(AccraTime.formatDateTime(yearEndUtc), '2026-12-31 23:59');
      },
    );
  });

  group('M2LedgerScreen & Debug PasteSmsScreen', () {
    late WallyDatabase db;
    late _FakeSmsBridge bridge;

    setUp(() async {
      db = WallyDatabase.inMemory();
      bridge = _FakeSmsBridge();
      await db.appStateDao.setOnboardingDone(true);
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> pumpWallyApp(
      WidgetTester tester, {
      bool? enableDebugRoutes,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            smsBridgeProvider.overrideWithValue(bridge),
            appRouterProvider.overrideWith(
              (ref) => createWallyRouter(
                ref: ref,
                ledgerBuilder: (_, _) =>
                    M2LedgerScreen(showDebugToolsOverride: enableDebugRoutes),
                enableDebugRoutes: enableDebugRoutes,
              ),
            ),
          ],
          child: const WallyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'renders reconciliation counts, tabular GH₵ amounts with fee caption, Accra timestamps, and supports re-scan',
      (tester) async {
        final inflowAt = DateTime.utc(
          2026,
          12,
          10,
          14,
          5,
        ).millisecondsSinceEpoch;
        final outflowAt = DateTime.utc(
          2026,
          12,
          10,
          16,
          30,
        ).millisecondsSinceEpoch;
        final unrecognisedAt = DateTime.utc(
          2026,
          12,
          10,
          17,
          0,
        ).millisecondsSinceEpoch;

        final pipeline = IngestionPipeline(db: db);
        await pipeline.ingest(
          IncomingSms(
            sender: 'MobileMoney',
            body: sampleInflowSms,
            receivedAtUtcMs: inflowAt,
            smsInboxId: 1,
            source: TxnSource.smsBackfill,
          ),
        );
        await pipeline.ingest(
          IncomingSms(
            sender: 'MobileMoney',
            body: sampleOutflowSms,
            receivedAtUtcMs: outflowAt,
            smsInboxId: 2,
            source: TxnSource.smsLive,
          ),
        );
        await pipeline.ingest(
          IncomingSms(
            sender: 'MobileMoney',
            body: 'MTN MoMo: unexpected system notice xyz 123',
            receivedAtUtcMs: unrecognisedAt,
            smsInboxId: 3,
            source: TxnSource.smsBackfill,
          ),
        );
        await db.appStateDao.updateLastInboxScanAt(unrecognisedAt);

        await pumpWallyApp(tester);

        expect(find.byKey(const ValueKey('m2_ledger_screen')), findsOneWidget);
        expect(find.text('Up to date'), findsOneWidget);
        expect(find.text('Transactions: 2'), findsOneWidget);
        expect(find.text('Unrecognised: 1'), findsOneWidget);
        expect(find.text('Total captured: 3'), findsOneWidget);

        expect(find.text('AMA MENSAH'), findsOneWidget);
        expect(find.text('KOFI ADJEI MENSAH'), findsOneWidget);
        expect(find.text('+GH₵100.00'), findsOneWidget);
        expect(find.text('-GH₵40.00'), findsOneWidget);
        expect(find.text('Fee GH₵0.75'), findsOneWidget);

        expect(find.text(AccraTime.formatDateTime(inflowAt)), findsOneWidget);
        expect(find.text(AccraTime.formatDateTime(outflowAt)), findsOneWidget);
        expect(find.text('smsBackfill'), findsOneWidget);
        expect(find.text('smsLive'), findsOneWidget);

        final inflowAmountWidget = tester.widget<Text>(find.text('+GH₵100.00'));
        expect(
          inflowAmountWidget.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );

        final rescanButton = find.widgetWithText(
          OutlinedButton,
          'Re-scan inbox',
        );
        expect(rescanButton, findsOneWidget);
        expect(tester.getSize(rescanButton).height, greaterThanOrEqualTo(48));

        bridge.openInboxCursorCalls = 0;
        await tester.tap(rescanButton);
        await tester.pumpAndSettle();

        // Force full scan passes sinceUtcMs == null even when lastInboxScanAt was set.
        expect(bridge.openInboxCursorCalls, 1);
        expect(bridge.lastSinceUtcMs, isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'displays Capture off banner with action button when smsPermissionState is revoked',
      (tester) async {
        bridge.permissionGranted = false;
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.revoked);

        await pumpWallyApp(tester);

        expect(find.textContaining('Capture off'), findsOneWidget);
        final actionButton = find.widgetWithText(TextButton, 'Enable');
        expect(actionButton, findsOneWidget);
        expect(tester.getSize(actionButton).height, greaterThanOrEqualTo(48));

        await tester.tap(actionButton);
        await tester.pumpAndSettle();
        expect(bridge.openAppSettingsCalls, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'debug PasteSmsScreen ingests pasted MoMo SMS once, shows feedback, and blocks duplicates',
      (tester) async {
        await pumpWallyApp(tester);

        final debugButton = find.byKey(
          const ValueKey('debug_paste_sms_button'),
        );
        expect(debugButton, findsOneWidget);
        expect(tester.getSize(debugButton).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(debugButton).height, greaterThanOrEqualTo(48));

        await tester.tap(debugButton);
        await tester.pumpAndSettle();

        expect(find.text('Paste SMS (Debug)'), findsOneWidget);

        // Blank body triggers plain UI error without crashing.
        await tester.tap(find.widgetWithText(FilledButton, 'Ingest SMS'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('SMS body must not be blank'),
          findsOneWidget,
        );

        // Paste valid MTN MoMo fixture and ingest.
        await tester.enterText(
          find.byKey(const ValueKey('paste_sms_body_field')),
          samplePastedSms,
        );

        // Non-allowlisted sender triggers plain UI error without crashing.
        await tester.enterText(
          find.byKey(const ValueKey('paste_sms_sender_field')),
          'UnknownSender',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Ingest SMS'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No parser registered for sender'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('paste_sms_sender_field')),
          'MobileMoney',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Ingest SMS'));
        await tester.pumpAndSettle();

        expect(find.textContaining('newTransaction'), findsOneWidget);

        // Re-pasting same body returns duplicateRaw without duplicating row.
        await tester.tap(find.widgetWithText(FilledButton, 'Ingest SMS'));
        await tester.pumpAndSettle();

        expect(find.textContaining('duplicateRaw'), findsOneWidget);

        // Navigate back to ledger and confirm row appears exactly once.
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.text('Transactions: 1'), findsOneWidget);
        expect(find.text('YAW BOATENG'), findsOneWidget);
        expect(find.text('-GH₵25.50'), findsOneWidget);
        expect(find.text('Fee GH₵0.25'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'excludes debug Paste-SMS button and /debug/paste-sms route when debug tools are disabled',
      (tester) async {
        late GoRouter capturedRouter;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
              appRouterProvider.overrideWith((ref) {
                capturedRouter = createWallyRouter(
                  ref: ref,
                  ledgerBuilder: (_, _) =>
                      const M2LedgerScreen(showDebugToolsOverride: false),
                  enableDebugRoutes: false,
                );
                return capturedRouter;
              }),
            ],
            child: const WallyApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('debug_paste_sms_button')),
          findsNothing,
        );

        // Navigating to /debug/paste-sms does not resolve to PasteSmsScreen.
        capturedRouter.go('/debug/paste-sms');
        await tester.pumpAndSettle();
        expect(find.text('Paste SMS (Debug)'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        // Also verify standalone M2LedgerScreen respects showDebugToolsOverride: false.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
            ],
            child: const MaterialApp(
              home: M2LedgerScreen(showDebugToolsOverride: false),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('debug_paste_sms_button')),
          findsNothing,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'renders cleanly at 2.0x text scale on 360x640 without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 640 * 2);
        tester.view.devicePixelRatio = 2.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final pipeline = IngestionPipeline(db: db);
        await pipeline.ingest(
          IncomingSms(
            sender: 'MobileMoney',
            body: sampleOutflowSms,
            receivedAtUtcMs: DateTime.utc(
              2026,
              12,
              10,
              16,
              30,
            ).millisecondsSinceEpoch,
            smsInboxId: 1,
            source: TxnSource.smsLive,
          ),
        );

        await pumpWallyApp(tester);

        expect(find.byKey(const ValueKey('m2_ledger_screen')), findsOneWidget);
        expect(find.text('KOFI ADJEI MENSAH'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'displays Capture off banner for restricted state and re-enables via requestPermission() or resume',
      (tester) async {
        bridge.permissionGranted = false;
        bridge.nextRequestOutcome = PermissionRequestOutcome.restricted;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleInflowSms,
            dateUtcMs: 1790000000000,
          ),
        ];
        await db.appStateDao.setSmsPermissionState(
          SmsPermissionState.restricted,
        );

        await pumpWallyApp(tester);

        expect(find.textContaining('Capture off'), findsOneWidget);
        expect(find.text('Up to date'), findsNothing);
        final enableButton = find.widgetWithText(TextButton, 'Enable');
        expect(enableButton, findsOneWidget);

        // Still restricted -> requestPermission() returns restricted, opens App settings.
        await tester.tap(enableButton);
        await tester.pumpAndSettle();
        expect(bridge.requestPermissionCalls, 1);
        expect(bridge.openAppSettingsCalls, 1);

        // User unlocks restricted settings -> tapping Enable prompts and grants without re-opening App settings.
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
        await tester.tap(enableButton);
        await tester.pumpAndSettle();

        expect(bridge.requestPermissionCalls, 2);
        expect(bridge.openAppSettingsCalls, 1);
        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.granted);
        expect(find.text('Up to date'), findsOneWidget);
        expect(find.text('AMA MENSAH'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'WallyApp resume catches up when post-onboarding restricted permission is granted in App info',
      (tester) async {
        bridge.permissionGranted = false;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleInflowSms,
            dateUtcMs: 1790000000000,
          ),
        ];
        await db.appStateDao.setSmsPermissionState(
          SmsPermissionState.restricted,
        );

        await pumpWallyApp(tester);
        expect(find.textContaining('Capture off'), findsOneWidget);

        bridge.permissionGranted = true;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.granted);
        expect(find.text('Up to date'), findsOneWidget);
        expect(find.text('AMA MENSAH'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'shows neutral Checking capture status banner while appState is loading and Capture off for notAsked',
      (tester) async {
        final loadingController = StreamController<AppStateData>();
        addTearDown(loadingController.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
              appStateStreamProvider.overrideWith(
                (ref) => loadingController.stream,
              ),
            ],
            child: const MaterialApp(
              home: M2LedgerScreen(showDebugToolsOverride: false),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Checking capture status...'), findsOneWidget);
        expect(find.text('Up to date'), findsNothing);

        loadingController.add(
          const AppStateData(
            id: 1,
            onboardingDone: true,
            smsPermissionState: SmsPermissionState.notAsked,
            themeMode: 'system',
            balanceBlur: false,
            hideTopAmount: false,
            appLockEnabled: false,
            notificationPermissionAsked: false,
            notificationSortUsed: false,
            showWally: true,
            guidesSeen: '',
            dailyReminderEnabled: false,
            dailyReminderMinute: 1200,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Capture off'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'renders plain error card on transactionsStreamProvider error',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
              transactionsStreamProvider.overrideWith(
                (ref) => Stream<List<TransactionWithCategory>>.error(
                  StateError('sqlite_corrupt'),
                ),
              ),
            ],
            child: const MaterialApp(
              home: M2LedgerScreen(showDebugToolsOverride: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Could not load your saved transactions'),
          findsOneWidget,
        );
        expect(find.text('No transactions captured yet.'), findsNothing);
        expect(find.textContaining('sqlite_corrupt'), findsNothing);
        expect(find.textContaining('StateError'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'shows plain fallback error on unexpected PasteSmsScreen ingestion failure',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
              ingestionPipelineProvider.overrideWithValue(
                _FailingIngestionPipeline(db: db),
              ),
            ],
            child: const MaterialApp(home: PasteSmsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('paste_sms_body_field')),
          samplePastedSms,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Ingest SMS'));
        await tester.pumpAndSettle();

        expect(
          find.text('Could not save that message locally. Try again.'),
          findsOneWidget,
        );
        expect(find.textContaining('Simulated SQLite failure'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    test('ScanProgressNotifier queues forceFullScan: true behind an active incremental runCatchUp', () async {
      const lastScanAt = 1790050000000;
      await db.appStateDao.updateLastInboxScanAt(lastScanAt);

      final entered = Completer<void>();
      final gate = Completer<void>();
      bridge.firstCursorEnteredGate = entered;
      bridge.firstCursorNextPageGate = gate;
      bridge.inboxRecords = const [
        InboxSmsRecord(
          smsId: 1,
          address: 'MobileMoney',
          body: sampleInflowSms,
          dateUtcMs: lastScanAt - 500000000, // older than -24h window
        ),
        InboxSmsRecord(
          smsId: 2,
          address: 'MobileMoney',
          body: sampleOutflowSms,
          dateUtcMs: lastScanAt - 1000, // inside -24h window
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(scanProgressProvider.notifier);
      final incrementalFuture = notifier.runCatchUp(forceFullScan: false);
      await entered.future;
      final fullFuture = notifier.runCatchUp(forceFullScan: true);

      expect(container.read(scanProgressProvider).isScanning, isTrue);
      gate.complete();

      final results = await Future.wait([incrementalFuture, fullFuture]);
      expect(results[0]?.newTransactions, 1);
      expect(results[1]?.newTransactions, 1);
      expect(bridge.openInboxCursorCalls, 2);
      expect(container.read(scanProgressProvider).isScanning, isFalse);

      final txns = await db.select(db.transactions).get();
      expect(txns, hasLength(2));
    });
  });
}
