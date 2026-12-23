import 'package:flutter/foundation.dart' hide Category;
import 'package:wally_parser/wally_parser.dart';

import '../data/db/default_categories.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'accra_cycle.dart';

/// Per-category `categorized_spend` row for Spending by category (spec §8.1 #6).
@immutable
class CategorySpendItem {
  const CategorySpendItem({
    required this.category,
    required this.amountPesewas,
    required this.transactionCount,
    required this.percent,
  });

  final Category category;
  final int amountPesewas;
  final int transactionCount;
  final int percent;
}

/// Read-only categorized spending breakdown for one cycle (spec §7.3, §8.1 #6).
@immutable
class CategorySpendingSummary {
  const CategorySpendingSummary({
    required this.totalCategorizedSpendPesewas,
    required this.items,
  });

  final int totalCategorizedSpendPesewas;
  final List<CategorySpendItem> items;
}

/// Single Accra calendar day categorised spend total (exact int pesewas).
@immutable
class DailySpendPoint {
  const DailySpendPoint({
    required this.dayStartUtcMs,
    required this.amountPesewas,
    required this.isToday,
  });

  final int dayStartUtcMs;
  final int amountPesewas;
  final bool isToday;
}

/// Computes read-only `categorized_spend` breakdown in exact integer pesewas.
abstract final class CategorySpending {
  static const int _daysInBarWindow = 14;

  static bool _isCategorizedSpendRow(TransactionWithCategory row) {
    final txn = row.transaction;
    final cat = row.category;
    if (txn.deletedAt != null) return false;
    if (txn.direction != Direction.outflow) return false;
    if (cat.kind == CategoryKind.cash || cat.excludeFromTotals) return false;
    return true;
  }

  /// Computes categorised daily spend for a 14-day window within [cycle] (Africa/Accra).
  static List<DailySpendPoint> computeDailySpend14Days(
    List<TransactionWithCategory> rows, {
    required AccraCycleRange cycle,
    required DateTime nowUtc,
  }) {
    final cycleStart = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.startUtcMs,
      isUtc: true,
    );
    final cycleLastDay = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.endUtcMs,
      isUtc: true,
    ).subtract(const Duration(days: 1));
    final accraNow = nowUtc.toUtc();
    final today = DateTime.utc(accraNow.year, accraNow.month, accraNow.day);

    final inCycleToday =
        !today.isBefore(cycleStart) && !today.isAfter(cycleLastDay);
    final anchorEnd = inCycleToday ? today : cycleLastDay;
    final daysFromStart = anchorEnd.difference(cycleStart).inDays;
    final windowStart = daysFromStart >= (_daysInBarWindow - 1)
        ? anchorEnd.subtract(const Duration(days: _daysInBarWindow - 1))
        : cycleStart;

    final totalCycleDays = cycleLastDay.difference(windowStart).inDays + 1;
    final dayCount = totalCycleDays < _daysInBarWindow
        ? (totalCycleDays < 1 ? 1 : totalCycleDays)
        : _daysInBarWindow;

    final windowStartMs = windowStart.millisecondsSinceEpoch;
    final todayMs = today.millisecondsSinceEpoch;
    final buckets = List<int>.filled(dayCount, 0);

    for (final row in rows) {
      if (!_isCategorizedSpendRow(row)) continue;
      final occurredAt = row.transaction.occurredAt;
      if (occurredAt < windowStartMs ||
          occurredAt < cycle.range.startUtcMs ||
          occurredAt >= cycle.range.endUtcMs) {
        continue;
      }
      final dayIndex =
          (occurredAt - windowStartMs) ~/ Duration.millisecondsPerDay;
      if (dayIndex >= 0 && dayIndex < buckets.length) {
        buckets[dayIndex] += row.transaction.amountPesewas;
      }
    }

    return List<DailySpendPoint>.unmodifiable([
      for (var i = 0; i < buckets.length; i++)
        () {
          final dayMs = windowStartMs + i * Duration.millisecondsPerDay;
          return DailySpendPoint(
            dayStartUtcMs: dayMs,
            amountPesewas: buckets[i],
            isToday: dayMs == todayMs,
          );
        }(),
    ]);
  }

  static CategorySpendingSummary computeFromRows(
    List<TransactionWithCategory> rows,
  ) {
    final buckets = <String, _CategoryBucket>{};
    var total = 0;

    for (final row in rows) {
      if (!_isCategorizedSpendRow(row)) continue;
      final txn = row.transaction;
      final cat = row.category;

      total += txn.amountPesewas;
      final existing = buckets[cat.id];
      if (existing == null) {
        buckets[cat.id] = _CategoryBucket(
          category: cat,
          amountPesewas: txn.amountPesewas,
          transactionCount: 1,
        );
      } else {
        existing.amountPesewas += txn.amountPesewas;
        existing.transactionCount += 1;
      }
    }

    final sorted = buckets.values.toList()
      ..sort((a, b) {
        // Unsorted money isn't a category yet, so it never leads the list.
        final aUnsorted = a.category.id == DefaultCategoryIds.notSortedYet;
        final bUnsorted = b.category.id == DefaultCategoryIds.notSortedYet;
        if (aUnsorted != bUnsorted) return aUnsorted ? 1 : -1;
        final byAmount = b.amountPesewas.compareTo(a.amountPesewas);
        if (byAmount != 0) return byAmount;
        final byOrder = a.category.sortOrder.compareTo(b.category.sortOrder);
        if (byOrder != 0) return byOrder;
        return a.category.name.compareTo(b.category.name);
      });

    final items = sorted
        .map(
          (b) => CategorySpendItem(
            category: b.category,
            amountPesewas: b.amountPesewas,
            transactionCount: b.transactionCount,
            percent: total > 0
                ? ((b.amountPesewas * 100) + (total ~/ 2)) ~/ total
                : 0,
          ),
        )
        .toList(growable: false);

    return CategorySpendingSummary(
      totalCategorizedSpendPesewas: total,
      items: items,
    );
  }
}

class _CategoryBucket {
  _CategoryBucket({
    required this.category,
    required this.amountPesewas,
    required this.transactionCount,
  });

  final Category category;
  int amountPesewas;
  int transactionCount;
}
