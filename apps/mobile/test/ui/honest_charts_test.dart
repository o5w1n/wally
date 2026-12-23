import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/category_spending.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/transaction_row.dart';
import 'package:wally_mobile/ui/spending/spending_daily_bars.dart';
import 'package:wally_mobile/ui/spending/spending_donut_chart.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  group('daily bars', () {
    double height(int amount, {int max = 10000}) =>
        dailyBarHeight(amountPesewas: amount, maxPesewas: max, chartHeight: 48);

    test('are as tall as the money, with nothing for an empty day', () {
      expect(height(10000), 48);
      expect(height(5000), 24);
      expect(height(0), 0);
      expect(height(0, max: 0), 0);
    });

    test('keep a small day visible', () {
      expect(height(1), greaterThan(0));
      expect(height(1), lessThanOrEqualTo(6));
    });

    testWidgets('an empty day is a dot and a day to come is blank', (
      tester,
    ) async {
      DailySpendPoint day(int n, int amount, {bool today = false}) =>
          DailySpendPoint(
            dayStartUtcMs: DateTime.utc(2026, 12, n).millisecondsSinceEpoch,
            amountPesewas: amount,
            isToday: today,
          );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: SpendingDailyBars(
                points: [
                  day(1, 0),
                  day(2, 5000),
                  day(3, 10000, today: true),
                  day(4, 0),
                  day(5, 0),
                ],
                blurred: false,
                animationCycleKey: 0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final paint = find.descendant(
        of: k('spending_daily_bars'),
        matching: find.byType(CustomPaint),
      );
      expect(paint, paintsExactlyCountTimes(#drawCircle, 1));
      expect(paint, paintsExactlyCountTimes(#drawRRect, 2));
    });
  });

  group('unsorted money on Spending', () {
    late WallyDatabase db;
    final fixedNow = DateTime.utc(2026, 12, 22, 12);

    setUp(() async {
      db = WallyDatabase.inMemory();
      await db.seedDefaults();
      await db.appStateDao.setOnboardingDone(true);
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    });

    tearDown(() => db.close());

    Future<void> addSpend(String id, String categoryId, int amount) {
      final at = fixedNow.millisecondsSinceEpoch;
      return db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: id,
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|$id',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: amount,
          counterpartyName: const Value('YAW BOATENG'),
          occurredAt: at,
          categoryId: categoryId,
          source: TxnSource.smsLive,
          createdAt: at,
          updatedAt: at,
        ),
      );
    }

    Future<void> openSpending(WidgetTester tester) async {
      tester.view.physicalSize = const Size(411, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
      await tester.tap(find.text('Spending').first);
      await tester.pumpAndSettle();
      expect(k('spending_by_category_screen'), findsOneWidget);
    }

    test('comes after every real category, however large', () async {
      await addSpend('a', DefaultCategoryIds.notSortedYet, 9000);
      await addSpend('b', DefaultCategoryIds.foodMarket, 100);
      final rows = await db.transactionDao.listActiveInRange(
        0,
        fixedNow.millisecondsSinceEpoch + 1,
      );
      expect(
        CategorySpending.computeFromRows(rows).items.map((i) => i.category.id),
        [DefaultCategoryIds.foodMarket, DefaultCategoryIds.notSortedYet],
      );
    });

    testWidgets('is grey here, and has a button to sort it', (tester) async {
      await addSpend('a', DefaultCategoryIds.notSortedYet, 9000);
      await addSpend('b', DefaultCategoryIds.foodMarket, 3000);
      await openSpending(tester);

      final grey = CategoryColors.resolveFill('#6B7280', Brightness.light);
      final disc = tester.widget<Container>(
        find
            .descendant(
              of: find.descendant(
                of: k('spending_cat_not_sorted_yet'),
                matching: find.byType(CategoryDisc),
              ),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((disc.decoration! as BoxDecoration).color, grey);
      expect(
        find.descendant(
          of: find.byType(SpendingDonutChart),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..arc(color: CategoryColors.resolveFill('#006640', Brightness.light))
          ..arc(color: grey),
      );

      await tester.tap(k('spending_sort_these'));
      await tester.pumpAndSettle();
      expect(k('txn_row_a'), findsOneWidget);
    });

    testWidgets('offers no button once everything is sorted', (tester) async {
      await addSpend('b', DefaultCategoryIds.foodMarket, 3000);
      await openSpending(tester);
      expect(k('spending_sort_these'), findsNothing);
    });
  });
}
