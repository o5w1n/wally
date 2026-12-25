import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/quick_log/quick_log_parts.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/montserrat.dart';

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

void main() {
  setUpAll(loadMontserrat);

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
    'Quick-log parses "35 waakye cash" with active cash pool, saves expense, and updates cash pool',
    (tester) async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'cash-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|cash1',
          type: const Value(TransactionType.cashOut),
          direction: Direction.outflow,
          amountPesewas: 10000,
          occurredAt: fixedNow.millisecondsSinceEpoch - 10000,
          categoryId: DefaultCategoryIds.cash,
          source: TxnSource.smsBackfill,
          createdAt: fixedNow.millisecondsSinceEpoch - 10000,
          updatedAt: fixedNow.millisecondsSinceEpoch - 10000,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        '35 waakye cash',
      );
      await tester.pumpAndSettle();

      expect(find.text('Save GH₵35.00 expense'), findsOneWidget);
      expect(find.text('Paid from cash'), findsOneWidget);

      final confirmBtn = find.byKey(const ValueKey('quick_log_confirm_button'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      expect(find.text('Saved GH₵35.00 expense'), findsOneWidget);
      expect(await db.transactionDao.computeLifetimeCashPoolRemaining(), 6500);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Low-confidence quick-log preserves note in manual form, enforces input constraints, and keeps session draft',
    (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        'coffee somewhere',
      );
      await tester.pumpAndSettle();

      // Dismiss and re-open: session draft must remain (ERR-5).
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();
      expect(find.text('coffee somewhere'), findsOneWidget);

      // Continue in manual form: typed text kept in Note (ERR-4).
      await tester.tap(find.byKey(const ValueKey('quick_log_mode_toggle')));
      await tester.pumpAndSettle();

      final noteField = tester.widget<TextField>(
        find.byKey(const ValueKey('manual_note_field')),
      );
      expect(noteField.controller?.text, 'coffee somewhere');
      expect(find.text('Enter an amount above GH₵0.00'), findsOneWidget);

      // Invalid amount characters are rejected by formatter (ERR-1).
      await tester.enterText(
        find.byKey(const ValueKey('manual_amount_field')),
        '12.345',
      );
      await tester.pumpAndSettle();
      final amountField = tester.widget<TextField>(
        find.byKey(const ValueKey('manual_amount_field')),
      );
      expect(amountField.controller?.text, '');

      await tester.enterText(
        find.byKey(const ValueKey('manual_amount_field')),
        '18.50',
      );
      await tester.pumpAndSettle();

      final manualSaveBtn = find.byKey(const ValueKey('manual_save_button'));
      await tester.ensureVisible(manualSaveBtn);
      await tester.tap(manualSaveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Saved GH₵18.50 expense'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  for (final (name, size, keyboard, textScale) in [
    ('large phone', const Size(411, 890), 320.0, 1.0),
    ('small phone', const Size(360, 640), 280.0, 1.0),
    ('small phone at 2x text', const Size(360, 640), 280.0, 2.0),
  ]) {
    testWidgets('Save stays above the keyboard in both forms: $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearAllTestValues();
      });
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'cash-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|cash1',
          type: const Value(TransactionType.cashOut),
          direction: Direction.outflow,
          amountPesewas: 10000,
          occurredAt: fixedNow.millisecondsSinceEpoch - 10000,
          categoryId: DefaultCategoryIds.cash,
          source: TxnSource.smsBackfill,
          createdAt: fixedNow.millisecondsSinceEpoch - 10000,
          updatedAt: fixedNow.millisecondsSinceEpoch - 10000,
        ),
      );
      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);

      void expectAboveKeyboard(Finder button) {
        expect(button.hitTestable(), findsOneWidget);
        expect(
          tester.getBottomLeft(button).dy,
          lessThanOrEqualTo(size.height - keyboard),
        );
        expect(tester.takeException(), isNull);
      }

      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        '35 waakye cash',
      );
      await tester.pumpAndSettle();
      expectAboveKeyboard(
        find.byKey(const ValueKey('quick_log_confirm_button')),
      );

      // Over the cash on hand: the reason has to be visible beside Save.
      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        '350 waakye cash',
      );
      await tester.pumpAndSettle();
      expectAboveKeyboard(
        find.byKey(const ValueKey('quick_log_confirm_button')),
      );
      expect(find.byType(QuickLogError).hitTestable(), findsOneWidget);

      final toggle = find.byKey(const ValueKey('quick_log_mode_toggle'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final amount = find.byKey(const ValueKey('manual_amount_field'));
      await tester.enterText(amount, '18.50');
      await tester.pumpAndSettle();
      expectAboveKeyboard(find.byKey(const ValueKey('manual_save_button')));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }

  testWidgets('Quick-log scrolls instead of overflowing in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.enterText(
      find.byKey(const ValueKey('quick_log_text_field')),
      '35 waakye',
    );
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('quick_log_confirm_button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Back from Activity and Settings goes to Today, then leaves', (
    tester,
  ) async {
    final exits = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpApp(tester);

    for (final tab in ['Activity', 'Spending', 'Settings']) {
      await tester.tap(
        find.descendant(of: find.byType(WallyDock), matching: find.text(tab)),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<WallyDock>(find.byType(WallyDock)).currentIndex,
        isNot(0),
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.widget<WallyDock>(find.byType(WallyDock)).currentIndex, 0);
      expect(exits, isEmpty);
    }

    // A sheet over Activity closes first; the tab stays.
    await tester.tap(
      find.descendant(
        of: find.byType(WallyDock),
        matching: find.text('Activity'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.widget<WallyDock>(find.byType(WallyDock)).currentIndex, 1);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(exits, ['SystemNavigator.pop']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Dock holds two tabs either side of a raised + (CON-5)', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byKey(const ValueKey('nav_quick_log_pill')), findsNothing);
    final rects = [
      for (final name in [
        'nav_today',
        'nav_activity',
        'nav_quick_log',
        'nav_spending',
        'nav_settings',
      ])
        tester.getRect(find.byKey(ValueKey(name))),
    ];
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].center.dx, greaterThan(rects[i - 1].center.dx));
    }

    final dock = tester.getRect(find.byType(WallyDock));
    final plusRect = rects[2];
    final settingsRect = rects.last;
    // In the middle and standing above the tabs, but inside the dock's own
    // height, so lists still scroll clear of it.
    expect(plusRect.center.dx, closeTo(dock.center.dx, 0.5));
    expect(plusRect.top, lessThan(settingsRect.top - 16));
    expect(plusRect.top, greaterThanOrEqualTo(dock.top));

    final add = tester.widget<Material>(
      find.byKey(const ValueKey('nav_quick_log')),
    );
    expect(add.color, WallyBrandPalette.light.accentFill);
    final plus = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_quick_log')),
        matching: find.byIcon(Icons.add),
      ),
    );
    expect(plus.color, WallyBrandPalette.light.onAccentFill);

    // The part above the bar opens it too.
    await tester.tapAt(plusRect.topCenter + const Offset(0, 6));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav_settings')));
    await tester.pumpAndSettle();
    // The row keeps its shape: + stays, and the tabs hold still.
    expect(find.byKey(const ValueKey('nav_quick_log')), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey('nav_settings'))),
      settingsRect,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('Dock labels stay whole at ${width.toInt()}dp and 2x text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);

      for (final label in ['Today', 'Activity', 'Spending', 'Settings']) {
        final text = find.descendant(
          of: find.byType(WallyDock),
          matching: find.text(label),
        );
        final paragraph = tester.renderObject<RenderParagraph>(text);
        expect(paragraph.didExceedMaxLines, isFalse);
        // getRect includes the fit-to-width scale; never under 14sp drawn.
        final scale = tester.getRect(text).width / paragraph.size.width;
        expect(
          paragraph.textScaler.scale(14) * scale,
          greaterThanOrEqualTo(14),
          reason: label,
        );
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'Quick-log uses frameless parse strip and category picker without nested Card',
    (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('quick_log_text_field')),
        '35 waakye cash',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('quick_log_parse_strip')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Card),
        ),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('quick_log_category_pill')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('quick_log_pick_category_transport_fuel')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Transport & Fuel'), findsOneWidget);

      final confirmBtn = find.byKey(const ValueKey('quick_log_confirm_button'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      final saved = await db.transactionDao.listActiveInRange(
        0,
        fixedNow.millisecondsSinceEpoch + 100000,
      );
      expect(saved, hasLength(1));
      expect(
        saved.single.transaction.categoryId,
        DefaultCategoryIds.transportFuel,
      );
      expect(saved.single.transaction.amountPesewas, 3500);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Manual entry uses native decimal keyboard, Today date pill, and category strip with All picker',
    (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick_log_mode_toggle')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('manual_date_pill')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('manual_date_pill')),
          matching: find.text('Today'),
        ),
        findsOneWidget,
      );

      final amountField = tester.widget<TextField>(
        find.byKey(const ValueKey('manual_amount_field')),
      );
      expect(
        amountField.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      expect(
        find.byKey(const ValueKey('manual_category_strip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('manual_cat_all_button')),
        findsOneWidget,
      );

      final allCategoriesBtn = find.byKey(
        const ValueKey('manual_cat_all_button'),
      );
      await tester.ensureVisible(allCategoriesBtn);
      await tester.tap(allCategoriesBtn);
      await tester.pumpAndSettle();

      final healthOption = find.byKey(
        const ValueKey('quick_log_pick_category_health_pharmacy'),
      );
      await tester.ensureVisible(healthOption);
      await tester.tap(healthOption);
      await tester.pumpAndSettle();

      expect(find.text('Health & Pharmacy'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('manual_amount_field')),
        '42.00',
      );
      await tester.pumpAndSettle();

      final manualSaveBtn = find.byKey(const ValueKey('manual_save_button'));
      await tester.ensureVisible(manualSaveBtn);
      await tester.tap(manualSaveBtn);
      await tester.pumpAndSettle();

      final saved = await db.transactionDao.listActiveInRange(
        0,
        fixedNow.millisecondsSinceEpoch + 100000,
      );
      expect(saved, hasLength(1));
      expect(
        saved.single.transaction.categoryId,
        DefaultCategoryIds.healthPharmacy,
      );
      expect(saved.single.transaction.amountPesewas, 4200);
      expect(saved.single.transaction.source, TxnSource.manual);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  Future<void> typeQuickLog(WidgetTester tester, String text) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('quick_log_text_field')),
      text,
    );
    await tester.pumpAndSettle();
  }

  Future<List<TransactionWithCategory>> savedRows() => db.transactionDao
      .listActiveInRange(0, fixedNow.millisecondsSinceEpoch + 100000);

  testWidgets('An unknown word keeps the amount and asks for a category', (
    tester,
  ) async {
    await typeQuickLog(tester, '15 zobolo');

    expect(find.byKey(const ValueKey('quick_log_helper')), findsNothing);
    expect(find.text('GH₵15.00'), findsOneWidget);
    expect(find.text('No category yet'), findsOneWidget);
    expect(find.text('Save GH₵15.00 expense'), findsNothing);

    // The button asks first and saves nothing.
    final button = find.byKey(const ValueKey('quick_log_confirm_button'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(await savedRows(), isEmpty);
    await tester.tap(
      find.byKey(const ValueKey('quick_log_pick_category_dining_out')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Save GH₵15.00 expense'), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final saved = (await savedRows()).single;
    expect(saved.transaction.amountPesewas, 1500);
    expect(saved.transaction.note, 'zobolo');
    expect(saved.category.id, DefaultCategoryIds.diningOut);
  });

  testWidgets('Income needs no category question', (tester) async {
    await typeQuickLog(tester, '15 zobolo');
    await tester.tap(find.byKey(const ValueKey('quick_log_direction_inflow')));
    await tester.pumpAndSettle();
    expect(find.text('Save GH₵15.00 income'), findsOneWidget);
  });

  testWidgets('Two amounts ask for one, not for an amount', (tester) async {
    await typeQuickLog(tester, '15 20 waakye');
    expect(
      find.text('Type one amount at a time, or use the full form'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('quick_log_confirm_button')),
      findsNothing,
    );
  });

  testWidgets('A bare amount is not repeated as its own note', (tester) async {
    await typeQuickLog(tester, '15');
    expect(find.byIcon(Icons.notes), findsNothing);
  });

  testWidgets('The chosen category chip shows its tick without the icon', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick_log_mode_toggle')));
    await tester.pumpAndSettle();

    final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
    expect(chips.where((c) => c.selected), hasLength(1));
    for (final chip in chips) {
      expect(chip.avatar == null, chip.selected);
      expect(chip.showCheckmark, isNot(isFalse));
    }
  });
}
