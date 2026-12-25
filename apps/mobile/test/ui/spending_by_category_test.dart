import 'dart:math' as math;
import 'dart:ui' show Paragraph;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/ui/spending/spending_ring.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

/// Notes how wide each label is as it's drawn, leaving out the icons.
class _LabelCanvas implements Canvas {
  final widths = <double>[];

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) {
    if (paragraph.longestLine > 18) widths.add(paragraph.longestLine);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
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
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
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

  Finder k(String key) => find.byKey(ValueKey(key));
  Finder row(String id) => k('spending_row_$id');
  const food = DefaultCategoryIds.foodMarket;

  Future<void> pay(
    String id,
    DateTime at,
    int amount,
    String categoryId, {
    int fee = 0,
    bool fromCash = false,
  }) => db.transactionDao.insertTransaction(
    TransactionsCompanion.insert(
      id: id,
      provider: 'MANUAL',
      dedupKey: 'MANUAL|$id',
      direction: Direction.outflow,
      amountPesewas: amount,
      feePesewas: Value(fee),
      drawFromCashPool: Value(fromCash),
      note: Value(id),
      occurredAt: at.millisecondsSinceEpoch,
      categoryId: categoryId,
      source: TxnSource.manual,
      createdAt: at.millisecondsSinceEpoch,
      updatedAt: at.millisecondsSinceEpoch,
    ),
  );

  Future<void> openSpending(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    await pumpApp(tester, disableAnimations: disableAnimations);
    await tester.tap(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
    expect(k('spending_by_category_screen'), findsOneWidget);
  }

  Future<void> tapRow(WidgetTester tester, String id) async {
    await tester.ensureVisible(row(id));
    await tester.pumpAndSettle();
    await tester.tap(row(id));
    await tester.pumpAndSettle();
  }

  Finder total(String text) => find.descendant(
    of: k('spending_total'),
    matching: find.textContaining(text, findRichText: true),
  );

  testWidgets('one total, with cash and fees among the rows', (tester) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 20000, cycleStartDay: 1);
    await seedSampleCycleSpending();
    await openSpending(tester);

    expect(total('150.00'), findsOneWidget);
    expect(total('75%'), findsOneWidget);
    expect(total('of GH₵200'), findsOneWidget);
    expect(
      find.descendant(
        of: row(DefaultCategoryIds.cash),
        matching: find.text('GH₵50.00'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cash withdrawn'), findsOneWidget);
    expect(k('spending_earlier_cash'), findsNothing);
    // Today's figure is read out before a day is picked.
    expect(
      find.descendant(
        of: k('spending_day_reading'),
        matching: find.text('GH₵75.35'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a row lights its slice, then opens its payments', (
    tester,
  ) async {
    await seedSampleCycleSpending();
    await openSpending(tester);
    await tapRow(tester, food);
    expect(find.text('50% · Tap to open'), findsOneWidget);

    // The middle of the ring clears it.
    await tester.ensureVisible(k('spending_ring'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(k('spending_ring')));
    await tester.pumpAndSettle();
    expect(find.text('50% · Tap to open'), findsNothing);

    // Food is the first slice, on the right of the ring.
    final ring = tester.getRect(k('spending_ring'));
    await tester.tapAt(ring.center + const Offset(97, 0));
    await tester.pumpAndSettle();
    expect(find.text('50% · Tap to open'), findsOneWidget);

    await tapRow(tester, food);
    expect(k('activity_screen'), findsOneWidget);
    expect(k('txn_row_sp-food'), findsOneWidget);
    expect(k('txn_row_sp-health'), findsNothing);
  });

  testWidgets('a category in November opens November, every time', (
    tester,
  ) async {
    await pay('dec', DateTime.utc(2026, 12, 20, 9), 1000, food);
    await pay('nov', DateTime.utc(2026, 11, 20, 9), 2000, food);
    await openSpending(tester);
    for (final (option, shown, hidden) in [
      (1, 'nov', 'dec'),
      (0, 'dec', 'nov'),
    ]) {
      await tester.tap(k('spending_month_button'));
      await tester.pumpAndSettle();
      await tester.tap(k('cycle_option_$option'));
      await tester.pumpAndSettle();
      await tapRow(tester, food);
      await tapRow(tester, food);
      expect(k('txn_row_$shown'), findsOneWidget);
      expect(k('txn_row_$hidden'), findsNothing);
      await tester.tap(k('nav_today'));
      await tester.pumpAndSettle();
      await tester.tap(k('today_momo_balance_row'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a month picked after following a link survives a tab switch', (
    tester,
  ) async {
    await pay('dec', DateTime.utc(2026, 12, 20, 9), 1000, food);
    await pay('nov', DateTime.utc(2026, 11, 20, 9), 2000, food);
    await openSpending(tester);
    await tapRow(tester, food);
    await tapRow(tester, food);
    expect(k('txn_row_dec'), findsOneWidget);
    await tester.tap(k('activity_month_button'));
    await tester.pumpAndSettle();
    await tester.tap(k('cycle_option_1'));
    await tester.pumpAndSettle();
    await tester.tap(k('nav_today'));
    await tester.pumpAndSettle();
    await tester.tap(k('nav_activity'));
    await tester.pumpAndSettle();
    expect(k('txn_row_nov'), findsOneWidget);
    expect(k('txn_row_dec'), findsNothing);
  });

  testWidgets('a link clears a search and filter left on Activity', (
    tester,
  ) async {
    await pay('dec', DateTime.utc(2026, 12, 20, 9), 1000, food);
    await openSpending(tester);
    await tapRow(tester, food);
    await tapRow(tester, food);
    await tester.tap(k('activity_search_button'));
    await tester.pumpAndSettle();
    await tester.enterText(k('activity_search_field'), 'zzz');
    await tester.pumpAndSettle();
    expect(k('txn_row_dec'), findsNothing);
    await tester.tap(k('nav_today'));
    await tester.pumpAndSettle();
    await tester.tap(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
    await tapRow(tester, food);
    await tapRow(tester, food);
    expect(k('txn_row_dec'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("cash from an earlier month comes off, and isn't an empty page", (
    tester,
  ) async {
    await pay(
      'out',
      DateTime.utc(2026, 11, 20),
      50000,
      DefaultCategoryIds.cash,
    );
    await pay('w', DateTime.utc(2026, 12, 2), 5000, food, fromCash: true);
    await openSpending(tester);
    expect(k('spending_empty'), findsNothing);
    expect(total('0.00'), findsOneWidget);
    await tester.ensureVisible(k('spending_earlier_cash'));
    expect(
      find.descendant(
        of: k('spending_earlier_cash'),
        matching: find.text('-GH₵50.00'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('says how much cash was already logged, and what fees cost', (
    tester,
  ) async {
    await pay(
      'out',
      DateTime.utc(2026, 12, 1),
      30000,
      DefaultCategoryIds.cash,
      fee: 300,
    );
    await pay('w', DateTime.utc(2026, 12, 2), 1500, food, fromCash: true);
    await openSpending(tester);
    expect(find.text('94%\nless GH₵15.00 logged'), findsOneWidget);

    // Fees sit on other payments, so there is nothing to open.
    await tapRow(tester, DefaultCategoryIds.fees);
    expect(find.textContaining('Tap to open'), findsNothing);
    await tapRow(tester, DefaultCategoryIds.fees);
    expect(k('spending_by_category_screen'), findsOneWidget);
  });

  testWidgets('its tab keeps the month, and the link from Today starts over', (
    tester,
  ) async {
    await pay('dec', DateTime.utc(2026, 12, 20, 9), 1000, food);
    await pay('nov', DateTime.utc(2026, 11, 20, 9), 2000, food);
    await openSpending(tester);
    await tester.tap(k('spending_month_button'));
    await tester.pumpAndSettle();
    await tester.tap(k('cycle_option_1'));
    await tester.pumpAndSettle();
    expect(total('20.00'), findsOneWidget);

    await tester.tap(k('nav_today'));
    await tester.pumpAndSettle();
    await tester.tap(k('nav_spending'));
    await tester.pumpAndSettle();
    expect(total('20.00'), findsOneWidget);

    await tester.tap(k('nav_today'));
    await tester.pumpAndSettle();
    await tester.tap(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
    expect(total('10.00'), findsOneWidget);
  });

  test(
    'every slice has room for its icon, and the rest share what is left',
    () {
      const least = 0.3;
      double sum(List<double> of) => of.fold(0, (a, b) => a + b);

      expect(ringSweeps([500], least), [closeTo(2 * math.pi, 1e-9)]);
      // Nothing is small: each gets exactly its share.
      expect(ringSweeps([3, 1], least), [
        closeTo(1.5 * math.pi, 1e-9),
        closeTo(0.5 * math.pi, 1e-9),
      ]);

      final mixed = ringSweeps([62000, 41000, 24000, 1500, 900, 1], least);
      expect(sum(mixed), closeTo(2 * math.pi, 1e-9));
      expect(mixed.sublist(3), everyElement(least));
      expect(mixed[0] / mixed[1], closeTo(62 / 41, 1e-9));
      expect(mixed[1] / mixed[2], closeTo(41 / 24, 1e-9));

      // Shrinking the big ones can push a middling one under the least too.
      final chain = ringSweeps([100000, 5100, 1, 1, 1, 1, 1], least);
      expect(sum(chain), closeTo(2 * math.pi, 1e-9));
      expect(chain, everyElement(greaterThanOrEqualTo(least)));
    },
  );

  testWidgets('a row inside Other lights Other', (tester) async {
    final spend = (await db.select(db.categories).get())
        .where((c) => c.kind == CategoryKind.spend)
        .where((c) => c.id != DefaultCategoryIds.notSortedYet)
        .take(9)
        .toList();
    for (final (i, c) in spend.indexed) {
      await pay('p$i', DateTime.utc(2026, 12, 3), 10000 - i * 1000, c.id);
    }
    await openSpending(tester);
    await tapRow(tester, spend.last.id);
    final ring = tester.widget<SpendingRing>(k('spending_ring_chart'));
    expect(ring.slices, hasLength(7));
    expect(ring.slices.last.name, 'Other');
    expect(ring.selectedId, ring.slices.last.id);

    // Only the ring's label says what that slice is, so it keeps its name.
    await tester.tapAt(tester.getCenter(k('spending_ring')));
    await tester.pumpAndSettle();
    final paint = find.descendant(
      of: k('spending_ring'),
      matching: find.byType(CustomPaint),
    );
    final canvas = _LabelCanvas();
    tester
        .widget<CustomPaint>(paint)
        .painter!
        .paint(canvas, tester.getSize(paint));
    expect(canvas.widths, hasLength(greaterThan(4)));
    // 'Other 12%' is far wider than any percentage on its own.
    expect(canvas.widths.first, greaterThan(canvas.widths.last * 1.8));
  });

  testWidgets('over budget says by how much', (tester) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 10000, cycleStartDay: 1);
    await seedSampleCycleSpending();
    await openSpending(tester);
    expect(total('150%'), findsOneWidget);
    expect(total('Over by GH₵50.00'), findsOneWidget);
  });

  testWidgets('hidden amounts stay hidden, and an empty month shows Wally', (
    tester,
  ) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 20000, cycleStartDay: 1);
    await openSpending(tester, disableAnimations: true);
    expect(k('spending_empty'), findsOneWidget);
    expect(find.byType(WallyMascot), findsOneWidget);

    await seedSampleCycleSpending();
    await db.appStateDao.setBalanceBlur(true);
    await tester.pumpAndSettle();
    expect(k('spending_ring'), findsOneWidget);
    expect(find.textContaining(RegExp(r'GH₵\d')), findsNothing);
    await tapRow(tester, food);
    expect(find.textContaining(RegExp(r'GH₵\d')), findsNothing);
  });

  testWidgets('picking a day changes the reading, not the ring', (
    tester,
  ) async {
    await seedSampleCycleSpending();
    await openSpending(tester);
    await tester.tap(k('spending_previous_day'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: k('spending_day_reading'),
        matching: find.text('Yesterday'),
      ),
      findsOneWidget,
    );
    expect(total('150.00'), findsOneWidget);
  });

  for (final (width, scale) in [
    (320.0, 1.0),
    (360.0, 1.0),
    (360.0, 1.15),
    (411.0, 1.15),
    (411.0, 1.3),
    (360.0, 2.0),
  ]) {
    testWidgets('the total is readable at ${width}dp and ${scale}x text', (
      tester,
    ) async {
      await tester.runAsync(loadMontserrat);
      await db.budgetPlanDao.updatePlan(
        budgetPesewas: 100000,
        cycleStartDay: 1,
      );
      await pay('big', DateTime.utc(2026, 12, 3), 1256485, food);
      await openSpending(tester);
      tester.view.physicalSize = Size(width * 3, 2400);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      for (final line in ["You've spent", 'Over by GH₵11,564.85']) {
        final text = find.descendant(
          of: find.text(line),
          matching: find.byType(RichText),
        );
        final paragraph = tester.renderObject<RenderParagraph>(text);
        final shown = tester.getRect(text);
        // Nothing squeezes the words below the size they were set at.
        expect(shown.width, moreOrLessEquals(paragraph.size.width));
        expect(
          paragraph.text.style!.fontSize! * scale,
          greaterThanOrEqualTo(12),
        );
      }
      final inRing = find.descendant(
        of: k('spending_ring'),
        matching: k('spending_total'),
      );
      if (inRing.evaluate().isNotEmpty) {
        final ring = tester.getRect(k('spending_ring'));
        final hole = tester
            .widgetList<SizedBox>(
              find.ancestor(of: inRing, matching: find.byType(SizedBox)),
            )
            .first
            .width!;
        final box = tester.getRect(inRing);
        expect(box.height, lessThanOrEqualTo(hole));
        expect((box.center - ring.center).distance, lessThan(1));
      }
    });
  }
}
