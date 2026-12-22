import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/category_spending.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

class _NoopSmsBridge implements SmsBridge {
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

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void main() {
  late WallyDatabase db;
  final fixedNow = DateTime.utc(2026, 12, 22, 12, 0);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });

  tearDown(() async {
    await db.close();
  });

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
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(_NoopSmsBridge()),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seedSampleCycleSpending() async {
    final ts1 = DateTime.utc(2026, 12, 22, 9).millisecondsSinceEpoch;
    final ts2 = DateTime.utc(2026, 12, 20, 14).millisecondsSinceEpoch;
    final ts3 = DateTime.utc(2026, 12, 12, 11).millisecondsSinceEpoch;
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 'sp-food',
        provider: 'MANUAL',
        dedupKey: 'MANUAL|sp-food',
        direction: Direction.outflow,
        amountPesewas: 7535,
        note: const Value('Makola market'),
        occurredAt: ts1,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.manual,
        createdAt: ts1,
        updatedAt: ts1,
      ),
    );
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 'sp-health',
        provider: 'MANUAL',
        dedupKey: 'MANUAL|sp-health',
        direction: Direction.outflow,
        amountPesewas: 2465,
        note: const Value('Pharmacy'),
        occurredAt: ts2,
        categoryId: DefaultCategoryIds.healthPharmacy,
        source: TxnSource.manual,
        createdAt: ts2,
        updatedAt: ts2,
      ),
    );
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 'sp-cash',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|sp-cash',
        type: const Value(TransactionType.cashOut),
        direction: Direction.outflow,
        amountPesewas: 5000,
        occurredAt: ts3,
        categoryId: DefaultCategoryIds.cash,
        source: TxnSource.smsLive,
        createdAt: ts3,
        updatedAt: ts3,
      ),
    );
  }

  test('CategoryColors resolves non-coral default tints, honours user-picked colourHex, and passes AA text contrast', () async {
    final cats = await db.categoryDao.watchActiveCategories().first;
    final spendCats = cats.where((c) => c.kind == CategoryKind.spend).toList();

    for (final brightness in [Brightness.light, Brightness.dark]) {
      final cardSurface = brightness == Brightness.dark
          ? WallyBrandPalette.dark.raisedSurface
          : WallyBrandPalette.light.raisedSurface;
      for (final cat in spendCats) {
        final slice = CategoryColors.resolveFill(cat.colorHex, brightness);
        final hsl = HSLColor.fromColor(slice);
        final isCoral =
            hsl.saturation > 0.30 && (hsl.hue < 18 || hsl.hue > 342);
        expect(
          isCoral,
          isFalse,
          reason: '${cat.name} in $brightness must not use coral',
        );

        final textColor = CategoryColors.legibleTextColor(
          slice,
          cardSurface,
          brightness,
        );
        expect(
          _contrast(textColor, cardSurface),
          greaterThanOrEqualTo(4.5),
          reason: '${cat.name} in $brightness must meet 4.5:1 AA contrast',
        );
      }

      // User-picked colour on a default category must override the seed mapping.
      final customHex = '#64748B';
      expect(
        CategoryColors.resolveFill(customHex, brightness),
        const Color(0xFF64748B),
      );
    }
  });

  testWidgets(
    'Spending by category renders donut, 14-day bars, exact slice sum, and 2-tap drill-down',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 20000, cycleStartDay: 1);
      await seedSampleCycleSpending();

      final rows = await db.transactionDao.listActiveInRange(
        DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
        DateTime.utc(2027, 1, 1).millisecondsSinceEpoch,
      );
      final summary = CategorySpending.computeFromRows(rows);
      expect(
        summary.items.fold<int>(0, (s, i) => s + i.amountPesewas),
        summary.totalCategorizedSpendPesewas,
      );
      expect(summary.totalCategorizedSpendPesewas, 10000);

      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('today_momo_balance_row')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('spending_by_category_screen')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('spending_chart_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('spending_daily_bars')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('spending_donut_chart')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('spending_exclusions_note')),
        findsOneWidget,
      );

      // Money out and what is left add up to the GH₵200 budget: 100.00 by
      // category plus 50.00 withdrawn as cash.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('spending_summary_card')),
          matching: find.text('GH₵150.00'),
        ),
        findsOneWidget,
      );
      expect(find.text('money out'), findsOneWidget);
      expect(find.text('GH₵50 left of GH₵200'), findsOneWidget);

      // Donut total + ledger-accurate legend rows.
      expect(find.text('GH₵100'), findsOneWidget);
      expect(find.text('GH₵75.35'), findsOneWidget);
      expect(find.text('GH₵24.65'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('Today · GH₵75.35'), findsOneWidget);

      // 1st tap selects row + highlights left accent bar + updates donut centre.
      final foodRow = find.byKey(const ValueKey('spending_cat_food_market'));
      await tester.ensureVisible(foodRow);
      await tester.pumpAndSettle();
      await tester.tap(foodRow);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('spending_by_category_screen')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('spending_cat_accent_food_market')),
        findsOneWidget,
      );
      expect(find.text('Food & Market'), findsAtLeastNWidgets(2));

      // Tapping donut centre clears selection back to rest state.
      final donutFinder = find.byKey(const ValueKey('spending_donut_chart'));
      await tester.ensureVisible(donutFinder);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(donutFinder));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('spending_cat_accent_food_market')),
        findsNothing,
      );
      expect(find.text('By category'), findsOneWidget);

      // Selecting on 1st tap and drilling down on 2nd tap opens filtered Activity.
      await tester.ensureVisible(foodRow);
      await tester.pumpAndSettle();
      await tester.tap(foodRow);
      await tester.pumpAndSettle();
      await tester.tap(foodRow);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('activity_screen')), findsOneWidget);
      expect(find.text('Filter · 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_sp-food')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_sp-health')), findsNothing);
    },
  );

  testWidgets(
    'Spending by category supports donut slice tap, balance blur, reduced motion, and Wally empty state',
    (tester) async {
      await pumpApp(tester, disableAnimations: true);

      // Empty cycle shows standalone Wally mascot.
      await tester.tap(find.byKey(const ValueKey('today_momo_balance_row')));
      await tester.pumpAndSettle();
      expect(find.byType(WallyMascot), findsOneWidget);

      // Seed spending and turn on balance blur.
      await seedSampleCycleSpending();
      await db.appStateDao.setBalanceBlur(true);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('spending_donut_chart')),
        findsOneWidget,
      );
      expect(find.text('Today · GH₵ ••••'), findsOneWidget);
      expect(find.text('GH₵75.35'), findsNothing);

      // Tap right side of donut ring (1st slice = Food & Market).
      final donut = find.byKey(const ValueKey('spending_donut_chart'));
      await tester.ensureVisible(donut);
      await tester.pumpAndSettle();
      final rect = tester.getRect(donut);
      await tester.tapAt(Offset(rect.right - 33, rect.center.dy));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('spending_cat_accent_food_market')),
        findsOneWidget,
      );
    },
  );
}
