import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Half-open UTC epoch-millisecond interval `[startUtcMs, endUtcMs)`.
@immutable
class DateRangeUtc {
  final int startUtcMs;
  final int endUtcMs;

  DateRangeUtc(this.startUtcMs, this.endUtcMs) {
    if (startUtcMs >= endUtcMs) {
      throw ArgumentError(
        'DateRangeUtc requires startUtcMs < endUtcMs ($startUtcMs >= $endUtcMs).',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DateRangeUtc &&
            other.startUtcMs == startUtcMs &&
            other.endUtcMs == endUtcMs;
  }

  @override
  int get hashCode => Object.hash(startUtcMs, endUtcMs);
}

/// Budget cycle bounds in `Africa/Accra` (UTC+0) paired with remaining days.
@immutable
class AccraCycleRange {
  final DateRangeUtc range;
  final int daysLeft;

  const AccraCycleRange({required this.range, required this.daysLeft});

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AccraCycleRange &&
            other.range == range &&
            other.daysLeft == daysLeft;
  }

  @override
  int get hashCode => Object.hash(range, daysLeft);
}

/// Computes `Africa/Accra` (UTC+0, no DST) budget cycle boundaries.
abstract final class AccraCycle {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _fullMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Computes the active cycle containing [nowUtc] for [cycleStartDay] (`1..28`).
  static AccraCycleRange forInstant(DateTime nowUtc, int cycleStartDay) {
    return forOffset(nowUtc, cycleStartDay, 0);
  }

  /// Computes the cycle at [cycleOffset] relative to the active cycle (`0` = current, `-1` = previous).
  static AccraCycleRange forOffset(
    DateTime nowUtc,
    int cycleStartDay,
    int cycleOffset,
  ) {
    if (cycleStartDay < 1 || cycleStartDay > 28) {
      throw RangeError.range(cycleStartDay, 1, 28, 'cycleStartDay');
    }

    final accraNow = nowUtc.toUtc();
    final todayMidnight = DateTime.utc(
      accraNow.year,
      accraNow.month,
      accraNow.day,
    );

    final baseMonth = accraNow.day >= cycleStartDay
        ? accraNow.month
        : accraNow.month - 1;
    final start = DateTime.utc(
      accraNow.year,
      baseMonth + cycleOffset,
      cycleStartDay,
    );
    final end = DateTime.utc(
      accraNow.year,
      baseMonth + cycleOffset + 1,
      cycleStartDay,
    );

    final rawDaysLeft = end.difference(todayMidnight).inDays;
    final daysLeft = cycleOffset == 0
        ? math.max(1, rawDaysLeft)
        : math.max(0, rawDaysLeft);
    return AccraCycleRange(
      range: DateRangeUtc(
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ),
      daysLeft: daysLeft,
    );
  }

  /// Formats [cycle] as `Dec 2026` (calendar month) or `15 Nov – 14 Dec 2026`.
  static String formatCycleLabel(AccraCycleRange cycle, int cycleStartDay) {
    final start = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.startUtcMs,
      isUtc: true,
    );
    if (cycleStartDay == 1) {
      return '${_months[start.month - 1]} ${start.year}';
    }
    final endInclusive = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.endUtcMs,
      isUtc: true,
    ).subtract(const Duration(days: 1));
    return '${start.day} ${_months[start.month - 1]} – '
        '${endInclusive.day} ${_months[endInclusive.month - 1]} '
        '${endInclusive.year}';
  }

  /// Names [cycle] as a screen title: `December`, `December 2025` in another
  /// year, or `15 Nov - 14 Dec` for a payday cycle.
  static String formatTitle(
    AccraCycleRange cycle,
    int cycleStartDay, {
    required DateTime nowUtc,
  }) {
    final start = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.startUtcMs,
      isUtc: true,
    );
    final name = cycleStartDay == 1
        ? _fullMonths[start.month - 1]
        : formatShortDateRange(cycle);
    return start.year == nowUtc.toUtc().year ? name : '$name ${start.year}';
  }

  /// Formats [cycle] as a compact date range (`1 Dec - 31 Dec`), short hyphen only.
  static String formatShortDateRange(AccraCycleRange cycle) {
    final start = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.startUtcMs,
      isUtc: true,
    );
    final endInclusive = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.endUtcMs,
      isUtc: true,
    ).subtract(const Duration(days: 1));
    return '${start.day} ${_months[start.month - 1]} - '
        '${endInclusive.day} ${_months[endInclusive.month - 1]}';
  }

  /// The next day the budget resets after [nowUtc], as `25 Dec`.
  static String formatNextReset(DateTime nowUtc, int cycleStartDay) {
    final next = DateTime.fromMillisecondsSinceEpoch(
      forInstant(nowUtc, cycleStartDay).range.endUtcMs,
      isUtc: true,
    );
    return '${next.day} ${_months[next.month - 1]}';
  }

  /// Title prefix for a completed cycle celebration (e.g. `November` or `Last cycle`).
  static String formatPreviousCycleTitle(
    AccraCycleRange cycle,
    int cycleStartDay,
  ) {
    if (cycleStartDay != 1) return 'Last cycle';
    final start = DateTime.fromMillisecondsSinceEpoch(
      cycle.range.startUtcMs,
      isUtc: true,
    );
    return _fullMonths[start.month - 1];
  }
}
