import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/safe_to_spend.dart';
import 'package:wally_mobile/ui/today/today_hero.dart';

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
}
