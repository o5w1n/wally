import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/safe_to_spend.dart';
import 'package:wally_mobile/ui/today/today_celebration.dart';
import 'package:wally_mobile/ui/today/today_hero.dart';
import 'package:wally_parser/wally_parser.dart';

const _totals = PeriodTotals(
  fees: 0,
  cashWithdrawnPeriod: 0,
  categorizedSpend: 0,
  cashDrawdownPeriod: 0,
  totalOutflow: 0,
  moneyIn: 0,
  net: 0,
  cashPoolRemaining: 0,
);

SafeToSpendSnapshot _snap({required int? budget, required int remaining}) =>
    SafeToSpendSnapshot(
      mode: budget == null
          ? SafeToSpendMode.summaryOnly
          : SafeToSpendMode.budgeted,
      cycle: AccraCycleRange(range: DateRangeUtc(0, 1), daysLeft: 10),
      totals: _totals,
      budgetPesewas: budget,
      remainingPesewas: remaining,
      daysLeft: 10,
      safeTodayPesewas: remaining < 0 ? 0 : remaining ~/ 10,
      overByPesewas: remaining < 0 ? -remaining : 0,
    );

void main() {
  group('todayHeroTone', () {
    test('green while loading or with no budget', () {
      expect(todayHeroTone(null), TodayHeroTone.green);
      expect(
        todayHeroTone(_snap(budget: null, remaining: 0)),
        TodayHeroTone.green,
      );
    });

    test('green above a quarter of the budget left', () {
      expect(
        todayHeroTone(_snap(budget: 200000, remaining: 50001)),
        TodayHeroTone.green,
      );
    });

    test('butter from exactly a quarter down to zero', () {
      expect(
        todayHeroTone(_snap(budget: 200000, remaining: 50000)),
        TodayHeroTone.butter,
      );
      expect(
        todayHeroTone(_snap(budget: 200000, remaining: 0)),
        TodayHeroTone.butter,
      );
    });

    test('blush once over budget, by even one pesewa', () {
      expect(
        todayHeroTone(_snap(budget: 200000, remaining: -1)),
        TodayHeroTone.blush,
      );
    });
  });

  group('budgetPercentLeft', () {
    test('uses exact integer arithmetic with half-up rounding', () {
      expect(
        budgetPercentLeft(remainingPesewas: 200000, budgetPesewas: 200000),
        100,
      );
      expect(
        budgetPercentLeft(remainingPesewas: 50000, budgetPesewas: 200000),
        25,
      );
      expect(
        budgetPercentLeft(remainingPesewas: 32000, budgetPesewas: 200000),
        16,
      );
      expect(
        budgetPercentLeft(remainingPesewas: 32500, budgetPesewas: 200000),
        16,
      );
      expect(
        budgetPercentLeft(remainingPesewas: 33000, budgetPesewas: 200000),
        17,
      );
      expect(budgetPercentLeft(remainingPesewas: 0, budgetPesewas: 200000), 0);
      expect(
        budgetPercentLeft(remainingPesewas: -500, budgetPesewas: 200000),
        0,
      );
    });
  });

  group('AccraCycle short date formatting', () {
    test('formats calendar and custom payday cycles with short hyphen', () {
      final dec = AccraCycle.forInstant(DateTime.utc(2026, 12, 22), 1);
      expect(AccraCycle.formatShortDateRange(dec), '1 Dec - 31 Dec');

      final payday = AccraCycle.forInstant(DateTime.utc(2026, 12, 22), 15);
      expect(AccraCycle.formatShortDateRange(payday), '15 Dec - 14 Jan');
    });
  });

  group('TodayCelebration.previousCycleUnderBudget', () {
    const foodCat = Category(
      id: DefaultCategoryIds.foodMarket,
      name: 'Food & Market',
      slug: 'food_market',
      icon: 'shopping_basket',
      colorHex: '#044035',
      kind: CategoryKind.spend,
      excludeFromTotals: false,
      isDefault: true,
      sortOrder: 0,
      deletedAt: null,
    );
    final prevRows = [
      TransactionWithCategory(
        transaction: Transaction(
          id: 'prev-1',
          provider: 'MANUAL',
          providerTxnId: null,
          dedupKey: 'test|prev-1',
          type: null,
          direction: Direction.outflow,
          amountPesewas: 221500,
          feePesewas: 0,
          taxPesewas: 0,
          balanceAfterPesewas: null,
          counterpartyName: null,
          counterpartyId: null,
          reference: null,
          occurredAt: DateTime.utc(2026, 11, 20, 12).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.foodMarket,
          note: null,
          source: TxnSource.manual,
          drawFromCashPool: false,
          userEdited: false,
          editedAt: null,
          createdAt: DateTime.utc(2026, 11, 20, 12).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 11, 20, 12).millisecondsSinceEpoch,
          deletedAt: null,
        ),
        category: foodCat,
      ),
    ];

    test('shows on days 1 to 3 of a calendar cycle and hides on day 4', () {
      const plan = BudgetPlanData(
        id: 1,
        cycleStartDay: 1,
        budgetPesewas: 240000,
      );
      expect(
        TodayCelebration.previousCycleUnderBudget(
          plan: plan,
          nowUtc: DateTime.utc(2026, 12, 1, 8),
          prevCycleRows: prevRows,
          blur: false,
        ),
        isNotNull,
      );
      expect(
        TodayCelebration.previousCycleUnderBudget(
          plan: plan,
          nowUtc: DateTime.utc(2026, 12, 3, 23, 59),
          prevCycleRows: prevRows,
          blur: false,
        ),
        isNotNull,
      );
      expect(
        TodayCelebration.previousCycleUnderBudget(
          plan: plan,
          nowUtc: DateTime.utc(2026, 12, 4, 0, 1),
          prevCycleRows: prevRows,
          blur: false,
        ),
        isNull,
      );
    });

    test(
      'respects custom payday cycleStartDay 15 (shows day 17, hides day 18)',
      () {
        const plan = BudgetPlanData(
          id: 1,
          cycleStartDay: 15,
          budgetPesewas: 240000,
        );
        expect(
          TodayCelebration.previousCycleUnderBudget(
            plan: plan,
            nowUtc: DateTime.utc(2026, 12, 17, 12),
            prevCycleRows: prevRows,
            blur: false,
          )?.title,
          'Last cycle finished under budget',
        );
        expect(
          TodayCelebration.previousCycleUnderBudget(
            plan: plan,
            nowUtc: DateTime.utc(2026, 12, 18, 12),
            prevCycleRows: prevRows,
            blur: false,
          ),
          isNull,
        );
      },
    );
  });
}
