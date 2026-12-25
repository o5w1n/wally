import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/spending_breakdown.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/ui/shared/transaction_row.dart';
import 'package:wally_mobile/ui/spending/spending_ring.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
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
      await tester.tap(k('nav_spending'));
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
      expect(SpendingBreakdown.compute(rows).parts.map((p) => p.id), [
        DefaultCategoryIds.foodMarket,
        DefaultCategoryIds.notSortedYet,
      ]);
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
                of: k('spending_row_${DefaultCategoryIds.notSortedYet}'),
                matching: find.byType(CategoryDisc),
              ),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((disc.decoration! as BoxDecoration).color, grey);
      expect(
        find.descendant(
          of: find.byType(SpendingRing),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..path(color: CategoryColors.resolveFill('#006640', Brightness.light))
          ..path(color: grey),
      );

      // Only once To sort is tapped, and then clear of the dock.
      expect(k('spending_sort_these'), findsNothing);
      final toSort = k('spending_row_${DefaultCategoryIds.notSortedYet}');
      await tester.ensureVisible(toSort);
      await tester.pumpAndSettle();
      await tester.tap(toSort);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(k('spending_sort_these')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(WallyDock)).dy),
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
