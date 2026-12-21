import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/wally_motion_widgets.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

class _FakeSmsBridge implements SmsBridge {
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

double _wcagContrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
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

  List<String?> interceptHaptics() {
    final recorded = <String?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        recorded.add(call.arguments as String?);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return recorded;
  }

  Future<void> seedSampleTransactions() async {
    final ts = DateTime.utc(2026, 12, 22, 9, 0).millisecondsSinceEpoch;
    await db.budgetPlanDao.updatePlan(budgetPesewas: 200000);
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-in',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|in1',
        type: const Value(TransactionType.transferIn),
        direction: Direction.inflow,
        amountPesewas: 150000,
        balanceAfterPesewas: const Value(250000),
        counterpartyName: const Value('AMA MENSAH'),
        occurredAt: ts,
        categoryId: DefaultCategoryIds.income,
        source: TxnSource.smsBackfill,
        createdAt: ts,
        updatedAt: ts,
      ),
    );
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-out',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|out1',
        type: const Value(TransactionType.cashOut),
        direction: Direction.outflow,
        amountPesewas: 50000,
        balanceAfterPesewas: const Value(200000),
        counterpartyName: const Value('MELCOM'),
        occurredAt: ts + 60000,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.smsBackfill,
        createdAt: ts + 60000,
        updatedAt: ts + 60000,
      ),
    );
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    if (disableAnimations) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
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
    'WallyAnimatedMoneyText counts up over 550 ms and snaps at 0 ms under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: WallyAnimatedMoneyText(150000, animateInitial: true),
          ),
        ),
      );
      expect(find.text('GH₵0.00'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('GH₵0.00'), findsNothing);
      expect(find.text('GH₵1,500.00'), findsNothing);

      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('GH₵1,500.00'), findsOneWidget);

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: WallyAnimatedMoneyText(
                245000,
                animateInitial: true,
                key: ValueKey('reduced_money'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('GH₵2,450.00'), findsOneWidget);
    },
  );

  testWidgets(
    'WallyTactilePress dips to ~0.97 on down, recovers via spring, and is inert under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: WallyTactilePress(
                key: const ValueKey('tactile_target'),
                child: FilledButton(
                  onPressed: () {},
                  child: const Text('Save'),
                ),
              ),
            ),
          ),
        ),
      );

      final buttonCenter = tester.getCenter(find.text('Save'));
      final gesture = await tester.startGesture(buttonCenter);
      await tester.pump();
      await tester.pump(WallyMotion.pressDown);

      final dippedTransform = tester.widget<Transform>(
        find.descendant(
          of: find.byKey(const ValueKey('tactile_target')),
          matching: find.byType(Transform),
        ),
      );
      expect(dippedTransform.transform.storage[0], closeTo(0.97, 0.01));

      await gesture.up();
      await tester.pumpAndSettle();

      final restoredTransform = tester.widget<Transform>(
        find.descendant(
          of: find.byKey(const ValueKey('tactile_target')),
          matching: find.byType(Transform),
        ),
      );
      expect(restoredTransform.transform.storage[0], closeTo(1.0, 0.005));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: WallyTactilePress(
                  key: const ValueKey('tactile_reduced'),
                  child: FilledButton(
                    onPressed: () {},
                    child: const Text('Save'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final g2 = await tester.startGesture(tester.getCenter(find.text('Save')));
      await tester.pump();
      await tester.pump(WallyMotion.pressDown);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('tactile_reduced')),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      await g2.up();
    },
  );

  testWidgets(
    'Today hero reveals/masks blur in 0 ms and does not replay count-up on tab revisit',
    (tester) async {
      await seedSampleTransactions();
      await pumpApp(tester);

      final heroTextFinder = find
          .descendant(
            of: find.byKey(const ValueKey('today_safe_to_spend_card')),
            matching: find.byType(WallyMoneyText),
          )
          .first;
      final heroRendered = tester.widget<Text>(
        find.descendant(of: heroTextFinder, matching: find.byType(Text)).first,
      );
      final initialHeroText = heroRendered.data!;
      expect(initialHeroText, startsWith('GH₵'));
      expect(initialHeroText, isNot('GH₵0'));
      expect(initialHeroText, isNot('GH₵0.00'));
      expect(initialHeroText, isNot('GH₵ ••••'));

      // Blur switches in 0 ms without counting through intermediate numbers.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pump();
      await tester.pump();
      expect(find.text('GH₵ ••••'), findsAtLeastNWidgets(1));
      expect(find.text(initialHeroText), findsNothing);

      // Unblur also snaps directly back without counting from 0.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pump();
      await tester.pump();
      expect(find.text(initialHeroText), findsOneWidget);

      // Switching tabs and returning to Today never replays from GH₵0 / GH₵0.00.
      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav_today')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text(initialHeroText), findsOneWidget);
      expect(
        find.descendant(of: heroTextFinder, matching: find.text('GH₵0')),
        findsNothing,
      );
      expect(
        find.descendant(of: heroTextFinder, matching: find.text('GH₵0.00')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Haptic feedback fires selectionClick for toggles/tabs and lightImpact for saves/undo',
    (tester) async {
      final haptics = interceptHaptics();
      await seedSampleTransactions();
      await pumpApp(tester);

      // Today blur toggle -> selectionClick.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.selectionClick'));
      haptics.clear();

      // Nav tab switch -> selectionClick.
      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.selectionClick'));
      haptics.clear();

      // Activity filter tab tap -> selectionClick.
      await tester.tap(find.text('To sort'));
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.selectionClick'));
      haptics.clear();

      // Quick log save -> lightImpact.
      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        '25 waakye',
      );
      await tester.pumpAndSettle();
      final saveBtn = find.byKey(const ValueKey('quick_log_confirm_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.lightImpact'));
      haptics.clear();

      // Settings blur switch -> selectionClick; Budget save -> lightImpact.
      await tester.tap(find.byKey(const ValueKey('nav_settings')));
      await tester.pumpAndSettle();
      haptics.clear();
      final settingsScrollable = find.descendant(
        of: find.byKey(const ValueKey('settings_screen')),
        matching: find.byType(Scrollable),
      );
      final blurSwitch = find.byKey(
        const ValueKey('settings_balance_blur_switch'),
      );
      await tester.scrollUntilVisible(
        blurSwitch,
        200,
        scrollable: settingsScrollable,
      );
      await tester.ensureVisible(blurSwitch);
      await tester.pumpAndSettle();
      await tester.tap(blurSwitch);
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.selectionClick'));
      haptics.clear();

      final budgetTile = find.byKey(const ValueKey('settings_budget_tile'));
      await tester.scrollUntilVisible(
        budgetTile,
        -200,
        scrollable: settingsScrollable,
      );
      await tester.ensureVisible(budgetTile);
      await tester.pumpAndSettle();
      await tester.tap(budgetTile);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('budget_editor_amount_field')),
        '2000.00',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget_editor_save_button')));
      await tester.pumpAndSettle();
      expect(haptics, contains('HapticFeedbackType.lightImpact'));
    },
  );

  testWidgets('Undo snackbar Undo tap emits lightImpact haptic', (
    tester,
  ) async {
    final haptics = interceptHaptics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWallyUndoSnackBar(
                context,
                message: 'Sorted',
                onUndo: () async => UndoResult.applied,
              ),
              child: const Text('Act'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Act'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(haptics, contains('HapticFeedbackType.lightImpact'));
  });

  testWidgets('Dark-mode Settings row icons maintain >= 4.5:1 contrast', (
    tester,
  ) async {
    await db.appStateDao.setThemeMode('dark');
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('nav_settings')));
    await tester.pumpAndSettle();

    // V2 rows use plain 22 dp icons straight on the card surface.
    final seenIcons = <IconData>{};
    for (final offset in [0.0, 260.0]) {
      if (offset > 0) {
        await tester.drag(find.byType(ListView).first, Offset(0, -offset));
        await tester.pumpAndSettle();
      }
      final settingsFinder = find.byKey(const ValueKey('settings_screen'));
      final card = WallyTheme.brandOf(tester.element(settingsFinder))
          .raisedSurface;
      final icons = tester.widgetList<Icon>(
        find.descendant(of: settingsFinder, matching: find.byType(Icon)),
      );
      for (final icon in icons) {
        if (icon.size != 22 || icon.color == null) continue;
        seenIcons.add(icon.icon!);
        expect(
          _wcagContrast(icon.color!, card),
          greaterThanOrEqualTo(4.5),
          reason: 'Icon ${icon.icon} contrast in dark Settings is too low',
        );
      }
    }
    expect(seenIcons.length, greaterThanOrEqualTo(6));
  });
}
