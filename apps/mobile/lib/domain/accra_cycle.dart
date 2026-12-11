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

  const AccraCycleRange({
    required this.range,
    required this.daysLeft,
  });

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
  /// Computes the active cycle containing [nowUtc] for [cycleStartDay] (`1..28`).
  static AccraCycleRange forInstant(DateTime nowUtc, int cycleStartDay) {
    if (cycleStartDay < 1 || cycleStartDay > 28) {
      throw RangeError.range(cycleStartDay, 1, 28, 'cycleStartDay');
    }

    final accraNow = nowUtc.toUtc();
    final todayMidnight = DateTime.utc(
      accraNow.year,
      accraNow.month,
      accraNow.day,
    );

    late final DateTime start;
    late final DateTime end;
    if (accraNow.day >= cycleStartDay) {
      start = DateTime.utc(accraNow.year, accraNow.month, cycleStartDay);
      end = DateTime.utc(accraNow.year, accraNow.month + 1, cycleStartDay);
    } else {
      start = DateTime.utc(accraNow.year, accraNow.month - 1, cycleStartDay);
      end = DateTime.utc(accraNow.year, accraNow.month, cycleStartDay);
    }

    final daysLeft = math.max(1, end.difference(todayMidnight).inDays);
    return AccraCycleRange(
      range: DateRangeUtc(
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ),
      daysLeft: daysLeft,
    );
  }
}
