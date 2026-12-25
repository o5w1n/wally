import 'dart:math' as math;

import 'package:flutter/foundation.dart' hide Category;
import 'package:wally_parser/wally_parser.dart';

import '../data/db/default_categories.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'ledger_totals.dart';

enum SpendKind { category, fees, cash }

/// One row of where the money went.
@immutable
class SpendPart {
  const SpendPart({
    required this.kind,
    required this.category,
    required this.amountPesewas,
    required this.transactionCount,
    this.percent = 0,
  });

  final SpendKind kind;

  /// Null for fees and cash when no payment is filed under them.
  final Category? category;
  final int amountPesewas;
  final int transactionCount;

  /// Whole percent of everything in the ring. The parts add up to 100.
  final int percent;

  String get id => switch (kind) {
    SpendKind.category => category!.id,
    SpendKind.fees => DefaultCategoryIds.fees,
    SpendKind.cash => DefaultCategoryIds.cash,
  };

  bool get isUnsorted => id == DefaultCategoryIds.notSortedYet;
}

/// A slice of the ring: one part, or the smallest ones together as Other.
@immutable
class SpendSlice {
  const SpendSlice(this.parts);

  final List<SpendPart> parts;

  bool get isOther => parts.length > 1;
  bool get isUnsorted => !isOther && parts.single.isUnsorted;
  int get amountPesewas =>
      parts.fold<int>(0, (sum, p) => sum + p.amountPesewas);
  int get percent => parts.fold<int>(0, (sum, p) => sum + p.percent);
}

/// Where one cycle's money out went (spec §7.3, §8.1 #6), in exact integer
/// pesewas: the parts, less [earlierCashPesewas], are [totalOutPesewas].
@immutable
class SpendingBreakdown {
  const SpendingBreakdown({
    required this.totalOutPesewas,
    required this.parts,
    required this.loggedCashPesewas,
    required this.earlierCashPesewas,
  });

  /// The same `total_outflow` Today and Activity show.
  final int totalOutPesewas;

  /// Largest first, with unsorted money last.
  final List<SpendPart> parts;

  /// Cash purchases already counted under their own categories, and so taken
  /// off the cash part.
  final int loggedCashPesewas;

  /// Cash spent here beyond what was withdrawn here. An earlier cycle counted
  /// it as money out, so it comes off this one's total.
  final int earlierCashPesewas;

  static const int maxSlices = 7;

  static SpendingBreakdown compute(List<TransactionWithCategory> rows) {
    final totals = LedgerTotals.computeFromRows(rows, cashPoolRemaining: 0);
    final byCategory = <String, SpendPart>{};
    var fees = SpendPart(
      kind: SpendKind.fees,
      category: null,
      amountPesewas: totals.fees,
      transactionCount: 0,
    );
    Category? cash;
    var withdrawals = 0;

    for (final TransactionWithCategory(:transaction, :category) in rows) {
      if (transaction.deletedAt != null ||
          transaction.direction != Direction.outflow) {
        continue;
      }
      if (category.kind == CategoryKind.cash) {
        cash ??= category;
        withdrawals++;
      }
      final counted =
          category.kind != CategoryKind.cash && !category.excludeFromTotals;
      final isFee = counted && category.kind == CategoryKind.fee;
      if (isFee || transaction.feePesewas + transaction.taxPesewas > 0) {
        fees = _add(fees, isFee ? transaction.amountPesewas : 0, category);
      }
      if (counted && !isFee) {
        byCategory[category.id] = _add(
          byCategory[category.id] ??
              SpendPart(
                kind: SpendKind.category,
                category: category,
                amountPesewas: 0,
                transactionCount: 0,
              ),
          transaction.amountPesewas,
          category,
        );
      }
    }

    final cashLeft = totals.cashWithdrawnPeriod - totals.cashDrawdownPeriod;
    final parts =
        [
          ...byCategory.values,
          fees,
          SpendPart(
            kind: SpendKind.cash,
            category: cash,
            amountPesewas: math.max(0, cashLeft),
            transactionCount: withdrawals,
          ),
        ].where((p) => p.amountPesewas > 0).toList()..sort((a, b) {
          // Unsorted money isn't a category yet, so it never leads the list.
          if (a.isUnsorted != b.isUnsorted) return a.isUnsorted ? 1 : -1;
          final byAmount = b.amountPesewas.compareTo(a.amountPesewas);
          if (byAmount != 0) return byAmount;
          return (a.category?.sortOrder ?? 99).compareTo(
            b.category?.sortOrder ?? 99,
          );
        });

    return SpendingBreakdown(
      totalOutPesewas: totals.totalOutflow,
      parts: List.unmodifiable(_withPercents(parts)),
      loggedCashPesewas: totals.cashDrawdownPeriod,
      earlierCashPesewas: math.max(0, -cashLeft),
    );
  }

  /// At most [maxSlices]: the largest parts, the rest as Other, and unsorted
  /// money always on its own at the end.
  List<SpendSlice> get slices {
    final sorted = parts.where((p) => !p.isUnsorted).toList();
    final unsorted = parts.where((p) => p.isUnsorted);
    final room = maxSlices - unsorted.length;
    final own = sorted.length <= room ? sorted.length : room - 1;
    return List.unmodifiable([
      for (final part in sorted.take(own)) SpendSlice([part]),
      if (own < sorted.length) SpendSlice(List.unmodifiable(sorted.skip(own))),
      for (final part in unsorted) SpendSlice([part]),
    ]);
  }

  static SpendPart _add(SpendPart part, int pesewas, Category category) =>
      SpendPart(
        kind: part.kind,
        category: part.kind == SpendKind.fees
            ? part.category ??
                  (category.kind == CategoryKind.fee ? category : null)
            : part.category,
        amountPesewas: part.amountPesewas + pesewas,
        transactionCount: part.transactionCount + 1,
      );

  /// Rounds down, then gives the points left over to the parts that lost the
  /// most, so the ring always reads 100%.
  static List<SpendPart> _withPercents(List<SpendPart> parts) {
    final sum = parts.fold<int>(0, (total, p) => total + p.amountPesewas);
    if (sum == 0) return parts;
    final percents = [for (final p in parts) p.amountPesewas * 100 ~/ sum];
    final byLoss = [for (var i = 0; i < parts.length; i++) i]
      ..sort((a, b) {
        final lost = (parts[b].amountPesewas * 100 % sum).compareTo(
          parts[a].amountPesewas * 100 % sum,
        );
        return lost != 0 ? lost : a.compareTo(b);
      });
    final short = 100 - percents.fold<int>(0, (total, p) => total + p);
    for (final i in byLoss.take(short)) {
      percents[i]++;
    }
    return [
      for (final (i, p) in parts.indexed)
        SpendPart(
          kind: p.kind,
          category: p.category,
          amountPesewas: p.amountPesewas,
          transactionCount: p.transactionCount,
          percent: percents[i],
        ),
    ];
  }
}
