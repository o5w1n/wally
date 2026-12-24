import 'package:flutter/foundation.dart';
import 'package:wally_parser/wally_parser.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'accra_cycle.dart';

/// Exact integer-pesewa period summary per spec §7.3 and Contract 5.3.
@immutable
class PeriodTotals {
  final int fees;
  final int cashWithdrawnPeriod;
  final int categorizedSpend;
  final int cashDrawdownPeriod;
  final int totalOutflow;
  final int moneyIn;
  final int net;
  final int cashPoolRemaining;

  const PeriodTotals({
    required this.fees,
    required this.cashWithdrawnPeriod,
    required this.categorizedSpend,
    required this.cashDrawdownPeriod,
    required this.totalOutflow,
    required this.moneyIn,
    required this.net,
    required this.cashPoolRemaining,
  });

  static const PeriodTotals zero = PeriodTotals(
    fees: 0,
    cashWithdrawnPeriod: 0,
    categorizedSpend: 0,
    cashDrawdownPeriod: 0,
    totalOutflow: 0,
    moneyIn: 0,
    net: 0,
    cashPoolRemaining: 0,
  );

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PeriodTotals &&
            other.fees == fees &&
            other.cashWithdrawnPeriod == cashWithdrawnPeriod &&
            other.categorizedSpend == categorizedSpend &&
            other.cashDrawdownPeriod == cashDrawdownPeriod &&
            other.totalOutflow == totalOutflow &&
            other.moneyIn == moneyIn &&
            other.net == net &&
            other.cashPoolRemaining == cashPoolRemaining;
  }

  @override
  int get hashCode => Object.hash(
        fees,
        cashWithdrawnPeriod,
        categorizedSpend,
        cashDrawdownPeriod,
        totalOutflow,
        moneyIn,
        net,
        cashPoolRemaining,
      );
}

/// Computes [PeriodTotals] from local Drift transactions (Contract 5.3).
class LedgerTotals {
  final WallyDatabase db;

  const LedgerTotals(this.db);

  /// Queries active transactions in [range] plus the lifetime cash pool.
  Future<PeriodTotals> computePeriod(DateRangeUtc range) async {
    final rows = await db.transactionDao.listActiveInRange(
      range.startUtcMs,
      range.endUtcMs,
    );
    final cashPool = await db.transactionDao.computeLifetimeCashPoolRemaining();
    return computeFromRows(rows, cashPoolRemaining: cashPool);
  }

  /// Pure computation over pre-fetched non-deleted [rows] and [cashPoolRemaining].
  static PeriodTotals computeFromRows(
    List<TransactionWithCategory> rows, {
    required int cashPoolRemaining,
  }) {
    var fees = 0;
    var cashWithdrawnPeriod = 0;
    var categorizedSpend = 0;
    var cashDrawdownPeriod = 0;
    var moneyIn = 0;

    for (final row in rows) {
      final txn = row.transaction;
      final cat = row.category;
      if (txn.deletedAt != null) continue;

      if (txn.direction == Direction.outflow) {
        // Fees are always real money spent, even on excluded Transfers.
        fees += txn.feePesewas + txn.taxPesewas;

        if (cat.kind == CategoryKind.cash) {
          cashWithdrawnPeriod += txn.amountPesewas;
        } else if (!cat.excludeFromTotals) {
          categorizedSpend += txn.amountPesewas;
        }
      } else if (txn.direction == Direction.inflow) {
        // Depositing cash moves money the user already had.
        if (cat.kind != CategoryKind.cash && !cat.excludeFromTotals) {
          moneyIn += txn.amountPesewas;
        }
      }

      if (txn.drawFromCashPool) {
        cashDrawdownPeriod += txn.amountPesewas;
      }
    }

    final totalOutflow =
        (categorizedSpend - cashDrawdownPeriod) + fees + cashWithdrawnPeriod;
    final net = moneyIn - totalOutflow;

    return PeriodTotals(
      fees: fees,
      cashWithdrawnPeriod: cashWithdrawnPeriod,
      categorizedSpend: categorizedSpend,
      cashDrawdownPeriod: cashDrawdownPeriod,
      totalOutflow: totalOutflow,
      moneyIn: moneyIn,
      net: net,
      cashPoolRemaining: cashPoolRemaining < 0 ? 0 : cashPoolRemaining,
    );
  }
}
