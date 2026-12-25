import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/ledger_export_service.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/lock/app_lock_gate.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_reminder_bridge.dart';

class _FakeSmsBridge implements SmsBridge {
  bool biometricAvailable = true;
  bool nextBiometricOutcome = true;
  int authenticateCalls = 0;
  void Function()? onAuthenticate;
  int clearQueueCalls = 0;
  final List<bool> screenSecureCalls = [];
  final List<({String filePath, String mimeType, String? subject})>
  sharedFiles = [];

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
  }) async => 0;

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
  }) async {
    sharedFiles.add((filePath: filePath, mimeType: mimeType, subject: subject));
  }

  @override
  Future<void> clearPendingSmsQueue() async {
    clearQueueCalls += 1;
  }

  @override
  Future<bool> canAuthenticateBiometric() async => biometricAvailable;

  @override
  Future<bool> authenticateBiometric({required String reason}) async {
    authenticateCalls += 1;
    onAuthenticate?.call();
    return nextBiometricOutcome;
  }

  @override
  Future<void> setScreenSecure({required bool secure}) async {
    screenSecureCalls.add(secure);
  }

  @override
  Future<void> completeLiveDrain({required bool success}) async {}
}

void main() {
  late WallyDatabase db;
  late _FakeSmsBridge bridge;
  late FakeReminderBridge reminders;
  late Directory tempDir;
  final fixedNow = DateTime.utc(2026, 12, 12, 18, 0);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    bridge = _FakeSmsBridge();
    reminders = FakeReminderBridge();
    tempDir = await Directory.systemTemp.createTemp('wally_m5_ui_test_');
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpUntil(WidgetTester tester, bool Function() predicate) async {
    for (var i = 0; i < 60 && !predicate(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
          reminderBridgeProvider.overrideWithValue(reminders),
          clockProvider.overrideWithValue(() => fixedNow),
          ledgerExportServiceProvider.overrideWithValue(
            LedgerExportService(
              db,
              nowUtc: () => fixedNow,
              defaultExportDir: tempDir,
            ),
          ),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Export CSV and JSON write files and open share sheet, and Delete all data follows REV-3',
    (tester) async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'm5-txn-1',
          provider: 'MANUAL',
          dedupKey: 'manual|m5-1',
          direction: Direction.outflow,
          amountPesewas: 2500,
          occurredAt: fixedNow.millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: fixedNow.millisecondsSinceEpoch,
          updatedAt: fixedNow.millisecondsSinceEpoch,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_export_tile')),
        200,
      );
      // Bring the row clear of the floating dock before tapping it.
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_export_tile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_export_tile')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings_export_warning')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('settings_export_csv_tile')));
      await pumpUntil(tester, () => bridge.sharedFiles.isNotEmpty);
      await tester.pumpAndSettle();

      expect(bridge.sharedFiles, hasLength(1));
      expect(bridge.sharedFiles.single.mimeType, 'text/csv');
      expect(
        File(bridge.sharedFiles.single.filePath).readAsStringSync(),
        contains('GH₵25.00'),
      );

      await tester.tap(find.byKey(const ValueKey('settings_export_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_export_json_tile')));
      await pumpUntil(tester, () => bridge.sharedFiles.length >= 2);
      await tester.pumpAndSettle();
      expect(bridge.sharedFiles, hasLength(2));
      expect(bridge.sharedFiles.last.mimeType, 'application/json');

      ScaffoldMessenger.of(
        tester.element(find.byKey(const ValueKey('settings_screen'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_delete_all_tile')),
        200,
      );
      // The last row first appears under the floating dock; scroll to the end.
      await tester.dragFrom(const Offset(200, 300), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_delete_all_tile')));
      await pumpUntil(
        tester,
        () => find
            .byKey(const ValueKey('delete_all_dialog'))
            .evaluate()
            .isNotEmpty,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('delete_all_dialog')), findsOneWidget);
      expect(
        find.text(
          'Permanently deletes 1 transaction and your categories from this phone. Your SMS messages are not touched.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('confirm_delete_all_button')));
      final exportsDir = Directory('${tempDir.path}/exports');
      await pumpUntil(
        tester,
        () => bridge.clearQueueCalls == 1 && !exportsDir.existsSync(),
      );
      await tester.pumpAndSettle();

      expect(bridge.clearQueueCalls, 1);
      expect(reminders.scheduled, [null]);
      expect(exportsDir.existsSync(), isFalse);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect((await db.appStateDao.getState()).onboardingDone, isFalse);
      final getStarted = find.byKey(const ValueKey('welcome_skip_button'));
      if (getStarted.evaluate().isNotEmpty) {
        await tester.tap(getStarted);
        await tester.pumpAndSettle();
      }
      expect(find.text('Allow Wally to read MoMo messages'), findsOneWidget);
    },
  );

  testWidgets(
    'Biometric app lock gates app on launch and unlocks on authentication',
    (tester) async {
      await db.appStateDao.setAppLockEnabled(true);
      bridge.nextBiometricOutcome = false;

      await pumpApp(tester);

      expect(find.byKey(const ValueKey('app_lock_screen')), findsOneWidget);
      expect(find.byKey(const ValueKey('today_screen')), findsNothing);
      final lockScaffold = tester.widget<Scaffold>(
        find.byKey(const ValueKey('app_lock_screen')),
      );
      expect(lockScaffold.backgroundColor, WallyBrandPalette.light.paper);
      final mascot = tester.widget<WallyMascot>(find.byType(WallyMascot));
      expect(mascot.mood, WallyMood.hiding);

      await tester.tap(find.byKey(const ValueKey('app_lock_unlock_button')));
      await tester.pumpAndSettle();
      expect(bridge.authenticateCalls, 1);
      expect(find.text('Could not unlock. Try again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('app_lock_screen')), findsOneWidget);

      bridge.nextBiometricOutcome = true;
      await tester.tap(find.byKey(const ValueKey('app_lock_unlock_button')));
      await tester.pumpAndSettle();
      expect(bridge.authenticateCalls, 2);
      expect(find.byKey(const ValueKey('app_lock_screen')), findsNothing);
      expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

      // Leaving the app locks before it returns, so no ledger frame shows on resume.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      // No frames render while hidden, so check the state the first resumed
      // frame will be built from.
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('today_screen'))),
      );
      expect(container.read(appLockUnlockedProvider), isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('app_lock_screen')), findsOneWidget);
      expect(bridge.screenSecureCalls, [true]);
    },
  );

  testWidgets('App lock never renders the ledger before app_state has loaded', (
    tester,
  ) async {
    await db.appStateDao.setAppLockEnabled(true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    // First frame: the app_state stream has not emitted yet.
    expect(find.byKey(const ValueKey('today_screen')), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app_lock_screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('today_screen')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Turning on app lock through the device-credential screen does not re-lock',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();

      // The credential screen is a separate activity, so Wally is hidden
      // while the prompt is up.
      bridge.onAuthenticate = () {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      };
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_app_lock_switch')),
        200,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_app_lock_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_app_lock_switch')));
      await pumpUntil(tester, () => bridge.screenSecureCalls.contains(true));
      await tester.pumpAndSettle();

      expect((await db.appStateDao.getState()).appLockEnabled, isTrue);
      expect(find.byKey(const ValueKey('app_lock_screen')), findsNothing);
      expect(find.byKey(const ValueKey('settings_screen')), findsOneWidget);
    },
  );

  testWidgets(
    'Delete all data dialog offers Export ledger backup first without erasing data',
    (tester) async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'm5-backup-1',
          provider: 'MANUAL',
          dedupKey: 'manual|m5-backup-1',
          direction: Direction.outflow,
          amountPesewas: 3500,
          occurredAt: fixedNow.millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: fixedNow.millisecondsSinceEpoch,
          updatedAt: fixedNow.millisecondsSinceEpoch,
        ),
      );

      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_delete_all_tile')),
        200,
      );
      // The last row first appears under the floating dock; scroll to the end.
      await tester.dragFrom(const Offset(200, 300), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_delete_all_tile')));
      await pumpUntil(
        tester,
        () => find
            .byKey(const ValueKey('delete_all_dialog'))
            .evaluate()
            .isNotEmpty,
      );
      await tester.pumpAndSettle();

      final backupBtn = find.byKey(
        const ValueKey('delete_all_export_backup_button'),
      );
      expect(backupBtn, findsOneWidget);
      expect(find.text('Export ledger backup first'), findsOneWidget);

      await tester.tap(backupBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('delete_all_dialog')), findsNothing);
      expect(
        find.byKey(const ValueKey('settings_export_sheet')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('settings_export_csv_tile')));
      await pumpUntil(tester, () => bridge.sharedFiles.isNotEmpty);
      await tester.pumpAndSettle();

      expect(bridge.sharedFiles, hasLength(1));
      expect(await db.select(db.transactions).get(), hasLength(1));
    },
  );
}
