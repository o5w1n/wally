import 'package:flutter/foundation.dart' hide Category;
import 'package:wally_parser/wally_parser.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';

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

/// Computes read-only `categorized_spend` breakdown in exact integer pesewas.
abstract final class CategorySpending {
  static CategorySpendingSummary computeFromRows(
    List<TransactionWithCategory> rows,
  ) {
    final buckets = <String, _CategoryBucket>{};
    var total = 0;

    for (final row in rows) {
      final txn = row.transaction;
      final cat = row.category;
      if (txn.deletedAt != null) continue;
      if (txn.direction != Direction.outflow) continue;
      if (cat.kind == CategoryKind.cash || cat.excludeFromTotals) continue;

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
