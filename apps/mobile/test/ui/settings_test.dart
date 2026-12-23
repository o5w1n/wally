import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

class _FakeSmsBridge implements SmsBridge {
  int openInboxCalls = 0;
  bool notificationsAllowed = true;
  int openNotificationSettingsCalls = 0;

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
    openInboxCalls += 1;
    return 0;
  }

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
  Future<bool> checkNotificationPermission() async => notificationsAllowed;

  @override
  Future<bool> requestNotificationPermission() async => notificationsAllowed;

  @override
  Future<bool> openNotificationSettings() async {
    openNotificationSettingsCalls += 1;
    return true;
  }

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

void main() {
  late WallyDatabase db;
  late _FakeSmsBridge bridge;
  final fixedNow = DateTime.utc(2026, 12, 22, 12, 0);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    bridge = _FakeSmsBridge();
  });

  tearDown(() async {
    await db.close();
  });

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
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Settings updates theme, blur, custom categories, privacy page, and re-scan',
    (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings_screen')), findsOneWidget);
      expect(find.text('Budget & cycle'), findsOneWidget);
      expect(find.text('Budget'), findsOneWidget);
      expect(find.text('Capture & display'), findsOneWidget);

      // Theme picker sheet -> persisted to app_state and reflected in subtitle.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_theme_tile')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('settings_theme_tile')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('settings_theme_option_dark')),
      );
      await tester.pumpAndSettle();
      expect((await db.appStateDao.getState()).themeMode, 'dark');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings_theme_tile')),
          matching: find.text('Dark'),
        ),
        findsOneWidget,
      );

      // Categories: create a custom category.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_categories_tile')),
        -200,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_categories_tile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_categories_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('categories_screen')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_quick_log')), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.add),
        ),
        findsNothing,
      );

      final addCategoryButton = find.byKey(
        const ValueKey('add_category_button'),
      );
      await tester.scrollUntilVisible(addCategoryButton, 200);
      await tester.ensureVisible(addCategoryButton);
      await tester.pumpAndSettle();
      expect(find.text('Add category'), findsOneWidget);
      await tester.tap(addCategoryButton);
      await tester.pumpAndSettle();

      // F-6: TalkBack names every icon and colour choice, and the selection.
      final semanticsHandle = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Basket icon'), findsOneWidget);
      expect(find.bySemanticsLabel('Teal colour'), findsOneWidget);
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('category_color_#10B981')),
        ),
        isSemantics(
          label: 'Green colour',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      semanticsHandle.dispose();

      await tester.enterText(
        find.byKey(const ValueKey('category_name_field')),
        'Coffee',
      );
      await tester.pumpAndSettle();
      final saveCatBtn = find.byKey(const ValueKey('category_save_button'));
      await tester.ensureVisible(saveCatBtn);
      await tester.tap(saveCatBtn);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Coffee'), 200);
      expect(find.text('Coffee'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('categories_add_row')),
        200,
      );
      expect(find.text('Add category'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Privacy & security + Data headers + Privacy screen.
      await tester.scrollUntilVisible(find.text('Privacy & security'), 200);
      expect(find.text('Privacy & security'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_privacy_tile')),
        200,
      );
      expect(find.text('Privacy'), findsOneWidget);
      // Bring the row clear of the floating dock before tapping it.
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_privacy_tile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_privacy_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('privacy_screen')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav_quick_log')), findsNothing);
      // Each claim is one line; its detail opens on tap and keeps every fact.
      expect(find.textContaining('no internet permission'), findsNothing);
      await tester.tap(find.text('Sends nothing anywhere'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no internet permission'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Data'), 200);
      expect(find.text('Data'), findsOneWidget);

      // Re-scan inbox triggers full scan & shows outcome SnackBar.
      final callsBefore = bridge.openInboxCalls;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_rescan_tile')),
        -200,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_rescan_tile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_rescan_tile')));
      await tester.pumpAndSettle();
      expect(bridge.openInboxCalls, greaterThan(callsBefore));
      expect(find.textContaining('Up to date:'), findsOneWidget);

      // Budget editor save button uses the bright green in dark mode (set earlier above).
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings_budget_tile')),
        -200,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_budget_tile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_budget_tile')));
      await tester.pumpAndSettle();
      final saveBudgetBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('budget_editor_save_button')),
      );
      expect(
        saveBudgetBtn.style?.backgroundColor?.resolve({}),
        WallyBrandPalette.dark.primaryFill,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Settings shows Notifications off · Turn on when notifications are disabled and opens OS settings',
    (tester) async {
      bridge.notificationsAllowed = false;
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();

      final row = find.byKey(const ValueKey('settings_notifications_tile'));
      await tester.scrollUntilVisible(row, 200);
      expect(row, findsOneWidget);
      expect(find.text('Notifications off · Turn on'), findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(bridge.openNotificationSettingsCalls, 1);
    },
  );

  testWidgets(
    'Settings hides Notifications off row when notifications are allowed',
    (tester) async {
      bridge.notificationsAllowed = true;
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings_notifications_tile')),
        findsNothing,
      );
    },
  );
}
