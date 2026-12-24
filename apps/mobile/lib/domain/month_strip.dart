import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:wally_parser/wally_parser.dart';

import '../data/db/wally_database.dart';
import 'accra_cycle.dart';
import 'ledger_totals.dart';
import 'safe_to_spend.dart';

/// Every day of one cycle for the month strip, in exact integer pesewas.
///
/// A day's figure is its share of the cycle's money out, so the days add up to
/// the total shown beside the strip.
@immutable
class MonthStripData {
  const MonthStripData({
    required this.startUtcMs,
    required this.outPesewas,
    required this.todayIndex,
    required this.dailyAllowance,
    this.cashDays = const {},
    this.leftOutDays = const {},
  });

  final int startUtcMs;

  /// Money out per day, one entry for each day of the cycle.
  final List<int> outPesewas;

  /// -1 in a past cycle.
  final int todayIndex;

  /// What each day to come has to spend: the Safe-to-Spend figure on Today.
  /// 0 with no budget, nothing left, or in a past cycle.
  final int dailyAllowance;

  /// Days with nothing out whose payments came from cash already withdrawn.
  final Set<int> cashDays;

  /// Other days with nothing out whose payments are kept out of the totals.
  final Set<int> leftOutDays;

  static const int _dayMs = Duration.millisecondsPerDay;

  static MonthStripData compute({
    required List<TransactionWithCategory> rows,
    required AccraCycleRange cycle,
    required DateTime nowUtc,
    SafeToSpendSnapshot? budget,
  }) {
    final start = cycle.range.startUtcMs;
    final dayCount = (cycle.range.endUtcMs - start) ~/ _dayMs;
    final byDay = <int, List<TransactionWithCategory>>{};
    for (final row in rows) {
      final day = (row.transaction.occurredAt - start) ~/ _dayMs;
      (byDay[day] ??= []).add(row);
    }
    final now = nowUtc.millisecondsSinceEpoch;
    final isCurrent = now >= start && now < cycle.range.endUtcMs;
    final cashDays = <int>{};
    final leftOutDays = <int>{};
    for (final MapEntry(key: day, value: dayRows) in byDay.entries) {
      if (moneyOut(dayRows) > 0) continue;
      final paid = dayRows.where(
        (row) => row.transaction.direction == Direction.outflow,
      );
      if (paid.any((row) => row.transaction.drawFromCashPool)) {
        cashDays.add(day);
      } else if (paid.isNotEmpty) {
        leftOutDays.add(day);
      }
    }
    return MonthStripData(
      startUtcMs: start,
      outPesewas: List.unmodifiable([
        for (var i = 0; i < dayCount; i++) moneyOut(byDay[i] ?? const []),
      ]),
      todayIndex: isCurrent ? (now - start) ~/ _dayMs : -1,
      dailyAllowance: isCurrent ? budget?.safeTodayPesewas ?? 0 : 0,
      cashDays: Set.unmodifiable(cashDays),
      leftOutDays: Set.unmodifiable(leftOutDays),
    );
  }

  /// Money out for [rows] by the same rule as the cycle total.
  static int moneyOut(List<TransactionWithCategory> rows) =>
      LedgerTotals.computeFromRows(rows, cashPoolRemaining: 0).totalOutflow;

  int dayStartUtcMs(int index) => startUtcMs + index * _dayMs;

  int indexOf(int utcMs) => (utcMs - startUtcMs) ~/ _dayMs;

  bool isToCome(int index) => todayIndex >= 0 && index > todayIndex;

  /// The last day with something to say: days to come only have a figure when
  /// there's a budget to share over them.
  int get lastPickable => todayIndex >= 0 && dailyAllowance == 0
      ? todayIndex
      : outPesewas.length - 1;

  /// The amount drawn at full height. Below it, bars are in true proportion.
  /// A few big days, like rent, would flatten the rest, so days past four
  /// times the middle spending day are cut at that height instead.
  int get fullHeightPesewas {
    final spent = outPesewas.where((p) => p > 0).toList()..sort();
    if (spent.isEmpty) return dailyAllowance;
    final typical = spent[(spent.length - 1) ~/ 2] * 4;
    return math.max(math.min(spent.last, typical), dailyAllowance);
  }
}
