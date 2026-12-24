import 'package:flutter/foundation.dart';

import '../data/db/wally_database.dart';
import 'accra_cycle.dart';
import 'ledger_totals.dart';

enum SafeToSpendMode {
  summaryOnly,
  budgeted,
}

/// How the budget is going, judged against the days left.
enum BudgetPace { onTrack, overPace, overBudget }

/// Safe-to-Spend state for Today screen (Contract 5.4, spec §7.4).
@immutable
class SafeToSpendSnapshot {
  final SafeToSpendMode mode;
  final AccraCycleRange cycle;
  final PeriodTotals totals;
  final int? budgetPesewas;
  final int remainingPesewas;
  final int daysLeft;
  final int safeTodayPesewas;
  final int overByPesewas;

  const SafeToSpendSnapshot({
    required this.mode,
    required this.cycle,
    required this.totals,
    required this.budgetPesewas,
    required this.remainingPesewas,
    required this.daysLeft,
    required this.safeTodayPesewas,
    required this.overByPesewas,
  });

  bool get isOverBudget =>
      mode == SafeToSpendMode.budgeted && overByPesewas > 0;

  /// How far spending is past an even share of the budget for the days used so
  /// far, today included. 0 when level, under, or over by less than a cedi.
  int get overPacePesewas {
    final budget = budgetPesewas;
    if (budget == null) return 0;
    final totalDays =
        (cycle.range.endUtcMs - cycle.range.startUtcMs) ~/
        Duration.millisecondsPerDay;
    final daysUsed = totalDays - daysLeft + 1;
    final over = budget - remainingPesewas - budget * daysUsed ~/ totalDays;
    return over < 100 ? 0 : over;
  }

  BudgetPace get pace {
    if (isOverBudget) return BudgetPace.overBudget;
    return overPacePesewas > 0 ? BudgetPace.overPace : BudgetPace.onTrack;
  }
}

/// Pure Safe-to-Spend calculator implementing Contract 5.4.
abstract final class SafeToSpend {
  static SafeToSpendSnapshot compute({
    required BudgetPlanData plan,
    required DateTime nowUtc,
    required PeriodTotals totals,
  }) {
    final cycle = AccraCycle.forInstant(nowUtc, plan.cycleStartDay);
    final budget = plan.budgetPesewas;
    if (budget == null) {
      return SafeToSpendSnapshot(
        mode: SafeToSpendMode.summaryOnly,
        cycle: cycle,
        totals: totals,
        budgetPesewas: null,
        remainingPesewas: 0,
        daysLeft: cycle.daysLeft,
        safeTodayPesewas: 0,
        overByPesewas: 0,
      );
    }

    final remaining = budget - totals.totalOutflow;
    final safeToday = remaining >= 0 ? (remaining ~/ cycle.daysLeft) : 0;
    final overBy = remaining < 0 ? -remaining : 0;

    return SafeToSpendSnapshot(
      mode: SafeToSpendMode.budgeted,
      cycle: cycle,
      totals: totals,
      budgetPesewas: budget,
      remainingPesewas: remaining,
      daysLeft: cycle.daysLeft,
      safeTodayPesewas: safeToday,
      overByPesewas: overBy,
    );
  }
}
