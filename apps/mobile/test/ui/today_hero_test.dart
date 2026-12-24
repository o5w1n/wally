import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/safe_to_spend.dart';
import 'package:wally_mobile/ui/today/today_celebration.dart';
import 'package:wally_mobile/ui/today/today_hero.dart';
import 'package:wally_parser/wally_parser.dart';

/// A snapshot on [day], with [spent] of [budget] gone.
SafeToSpendSnapshot _snap({
  required int? budget,
  required int spent,
  required DateTime day,
  int cycleStartDay = 1,
}) => SafeToSpend.compute(
  plan: BudgetPlanData(
    id: 1,
    budgetPesewas: budget,
    cycleStartDay: cycleStartDay,
  ),
  nowUtc: day,
  totals: PeriodTotals(
    fees: 0,
    cashWithdrawnPeriod: 0,
    categorizedSpend: spent,
    cashDrawdownPeriod: 0,
    totalOutflow: spent,
    moneyIn: 0,
    net: -spent,
    cashPoolRemaining: 0,
  ),
);

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void main() {
  group('budget pace', () {
    final day23 = DateTime.utc(2026, 12, 23, 13);

    test('compares money spent with the days used, today included', () {
      // An even GH₵3,000 over 31 days is GH₵2,225.80 by the 23rd.
      final snap = _snap(budget: 300000, spent: 235485, day: day23);
      expect(snap.pace, BudgetPace.overPace);
      expect(snap.overPacePesewas, 12905);
    });

    test('spending evenly is on track every day of the month', () {
      for (var d = 1; d <= 31; d++) {
        final snap = _snap(
          budget: 310000,
          spent: 10000 * d,
          day: DateTime.utc(2026, 12, d, 20),
        );
        expect(snap.pace, BudgetPace.onTrack, reason: 'day $d');
        expect(snap.overPacePesewas, 0, reason: 'day $d');
      }
    });

    test('ignores less than a cedi over', () {
      BudgetPace at(int spent) =>
          _snap(budget: 310000, spent: spent, day: day23).pace;
      expect(at(230099), BudgetPace.onTrack);
      expect(at(230100), BudgetPace.overPace);
    });

    test('uses the payday cycle, not the calendar month', () {
      // 15 Nov to 14 Dec is 30 days; 1 Dec is day 17.
      SafeToSpendSnapshot at(int spent) => _snap(
        budget: 300000,
        spent: spent,
        day: DateTime.utc(2026, 12, 1, 9),
        cycleStartDay: 15,
      );
      expect(at(170000).pace, BudgetPace.onTrack);
      expect(at(180000).overPacePesewas, 10000);
    });

    test('over budget by even one pesewa beats pace', () {
      expect(
        _snap(budget: 200000, spent: 200000, day: day23).pace,
        BudgetPace.overPace,
      );
      expect(
        _snap(budget: 200000, spent: 200001, day: day23).pace,
        BudgetPace.overBudget,
      );
    });

    test('spending the last pesewa on the last day is on track', () {
      expect(
        _snap(
          budget: 200000,
          spent: 200000,
          day: DateTime.utc(2026, 12, 31, 22),
        ).pace,
        BudgetPace.onTrack,
      );
    });

    test('no budget has no pace to be over', () {
      expect(
        _snap(budget: null, spent: 5000, day: day23).pace,
        BudgetPace.onTrack,
      );
    });

    test('chip text meets 4.5:1 in both themes', () {
      for (final pace in BudgetPace.values) {
        for (final brightness in Brightness.values) {
          final colors = heroPaceColors(pace, brightness);
          expect(
            _contrast(colors.ink, colors.fill),
            greaterThanOrEqualTo(4.5),
            reason: '$pace $brightness',
          );
        }
      }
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
