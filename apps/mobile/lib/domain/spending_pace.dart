import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'accra_cycle.dart';
import 'month_strip.dart';

enum PaceVerdict { more, less, usual }

/// This cycle's running money out up to yesterday, against the average of up to
/// three past cycles by the same day (spec §7.6), in exact integer pesewas.
/// Today is left out: part of a day isn't a fair match for whole ones.
@immutable
class SpendingPace {
  const SpendingPace({
    required this.soFar,
    required this.usual,
    required this.pastCycles,
  });

  static const int maxPastCycles = 3;

  /// Running money out for each day up to yesterday, yesterday last. Empty on
  /// the first day of a cycle.
  final List<int> soFar;

  /// Average running money out for every day of this cycle. Empty until the
  /// ledger covers one whole past cycle.
  final List<int> usual;

  /// How many past cycles [usual] averages.
  final int pastCycles;

  bool get hasUsual => pastCycles > 0;

  /// Whether this cycle has a whole day to compare yet.
  bool get hasStarted => soFar.isNotEmpty;

  int get soFarPesewas => hasStarted ? soFar.last : 0;
  int get usualPesewas => hasUsual && hasStarted ? usual[soFar.length - 1] : 0;
  int get differencePesewas => soFarPesewas - usualPesewas;

  /// Within a twentieth of the usual, or less than a cedi, is no difference
  /// worth naming.
  PaceVerdict get verdict {
    final gap = differencePesewas.abs();
    if (gap < 100 || gap * 20 <= usualPesewas) return PaceVerdict.usual;
    return differencePesewas > 0 ? PaceVerdict.more : PaceVerdict.less;
  }

  /// [rows] is the whole active ledger.
  static SpendingPace compute({
    required List<TransactionWithCategory> rows,
    required DateTime nowUtc,
    required int cycleStartDay,
  }) {
    List<int> running(int offset) {
      final cycle = AccraCycle.forOffset(nowUtc, cycleStartDay, offset);
      final strip = MonthStripData.compute(
        rows: [
          for (final row in rows)
            if (row.transaction.occurredAt >= cycle.range.startUtcMs &&
                row.transaction.occurredAt < cycle.range.endUtcMs)
              row,
        ],
        cycle: cycle,
        nowUtc: nowUtc,
      );
      var total = 0;
      return [for (final out in strip.outPesewas) total += out];
    }

    final current = running(0);
    final today =
        (nowUtc.millisecondsSinceEpoch -
            AccraCycle.forOffset(nowUtc, cycleStartDay, 0).range.startUtcMs) ~/
        Duration.millisecondsPerDay;

    final coveredFrom = _coveredFromUtcMs(rows);
    final past = <List<int>>[];
    for (var offset = -1; offset >= -maxPastCycles; offset--) {
      final start = AccraCycle.forOffset(
        nowUtc,
        cycleStartDay,
        offset,
      ).range.startUtcMs;
      if (coveredFrom == null ||
          coveredFrom >= start + Duration.millisecondsPerDay) {
        break;
      }
      past.add(running(offset));
    }

    return SpendingPace(
      soFar: List.unmodifiable(current.take(today)),
      usual: List.unmodifiable([
        if (past.isNotEmpty)
          for (var day = 0; day < current.length; day++)
            past.fold<int>(
                  0,
                  (sum, cycle) => sum + cycle[math.min(day, cycle.length - 1)],
                ) ~/
                past.length,
      ]),
      pastCycles: past.length,
    );
  }

  /// When the ledger starts. MoMo messages decide it where there are any: one
  /// old payment typed in by hand doesn't mean the months after it are whole.
  static int? _coveredFromUtcMs(List<TransactionWithCategory> rows) {
    int? fromMessages;
    int? fromAnything;
    for (final TransactionWithCategory(:transaction) in rows) {
      final at = transaction.occurredAt;
      fromAnything = math.min(fromAnything ?? at, at);
      if (transaction.source == TxnSource.smsLive ||
          transaction.source == TxnSource.smsBackfill) {
        fromMessages = math.min(fromMessages ?? at, at);
      }
    }
    return fromMessages ?? fromAnything;
  }
}
