import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/category_spending.dart';
import 'package:wally_parser/wally_parser.dart';

Category _cat({
  required String id,
  required String name,
  required CategoryKind kind,
  bool exclude = false,
  int sortOrder = 0,
}) {
  return Category(
    id: id,
    name: name,
    slug: id,
    icon: 'category',
    colorHex: '#047857',
    kind: kind,
    excludeFromTotals: exclude,
    isDefault: true,
    sortOrder: sortOrder,
    deletedAt: null,
  );
}

TransactionWithCategory _row({
  required String id,
  required Direction direction,
  required int amountPesewas,
  required Category category,
  bool drawFromCashPool = false,
  int? deletedAt,
}) {
  return TransactionWithCategory(
    transaction: Transaction(
      id: id,
      provider: 'MANUAL',
      providerTxnId: null,
      dedupKey: 'test|$id',
      type: null,
      direction: direction,
      amountPesewas: amountPesewas,
      feePesewas: 0,
      taxPesewas: 0,
      balanceAfterPesewas: null,
      counterpartyName: null,
      counterpartyId: null,
      reference: null,
      occurredAt: 1700000000000,
      categoryId: category.id,
      note: null,
      source: TxnSource.manual,
      drawFromCashPool: drawFromCashPool,
      userEdited: false,
      editedAt: null,
      createdAt: 1700000000000,
      updatedAt: 1700000000000,
      deletedAt: deletedAt,
    ),
    category: category,
  );
}

void main() {
  group('AccraCycle.forOffset & formatCycleLabel', () {
    test(
      'steps backwards cleanly across year boundaries and formats labels',
      () {
        final now = DateTime.utc(2026, 1, 10, 12);

        final current = AccraCycle.forOffset(now, 1, 0);
        expect(
          current.range.startUtcMs,
          DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
        );
        expect(
          current.range.endUtcMs,
          DateTime.utc(2026, 2, 1).millisecondsSinceEpoch,
        );
        expect(AccraCycle.formatCycleLabel(current, 1), 'Jan 2026');

        final prev = AccraCycle.forOffset(now, 1, -1);
        expect(
          prev.range.startUtcMs,
          DateTime.utc(2025, 12, 1).millisecondsSinceEpoch,
        );
        expect(
          prev.range.endUtcMs,
          DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
        );
        expect(AccraCycle.formatCycleLabel(prev, 1), 'Dec 2025');

        final payday = AccraCycle.forOffset(now, 15, 0);
        expect(
          payday.range.startUtcMs,
          DateTime.utc(2025, 12, 15).millisecondsSinceEpoch,
        );
        expect(
          payday.range.endUtcMs,
          DateTime.utc(2026, 1, 15).millisecondsSinceEpoch,
        );
        expect(AccraCycle.formatCycleLabel(payday, 15), '15 Dec – 14 Jan 2026');
      },
    );
  });

  group('CategorySpending.computeFromRows', () {
    final food = _cat(
      id: DefaultCategoryIds.foodMarket,
      name: 'Food & Market',
      kind: CategoryKind.spend,
      sortOrder: 1,
    );
    final transport = _cat(
      id: DefaultCategoryIds.transportFuel,
      name: 'Transport & Fuel',
      kind: CategoryKind.spend,
      sortOrder: 2,
    );
    final cash = _cat(
      id: DefaultCategoryIds.cash,
      name: 'Cash',
      kind: CategoryKind.cash,
      sortOrder: 12,
    );
    final transfers = _cat(
      id: DefaultCategoryIds.transfers,
      name: 'Transfers',
      kind: CategoryKind.transfer,
      exclude: true,
      sortOrder: 13,
    );
    final income = _cat(
      id: DefaultCategoryIds.income,
      name: 'Income',
      kind: CategoryKind.income,
      sortOrder: 15,
    );

    test('includes cash-funded spend, excludes Cash, Transfers, inflows, and deleted', () {
      final summary = CategorySpending.computeFromRows([
        _row(
          id: 'f1',
          direction: Direction.outflow,
          amountPesewas: 6000,
          category: food,
        ),
        _row(
          id: 'f2',
          direction: Direction.outflow,
          amountPesewas: 1500,
          category: food,
          drawFromCashPool: true,
        ),
        _row(
          id: 't1',
          direction: Direction.outflow,
          amountPesewas: 2500,
          category: transport,
        ),
        _row(
          id: 'c1',
          direction: Direction.outflow,
          amountPesewas: 50000,
          category: cash,
        ),
        _row(
          id: 'x1',
          direction: Direction.outflow,
          amountPesewas: 30000,
          category: transfers,
        ),
        _row(
          id: 'i1',
          direction: Direction.inflow,
          amountPesewas: 100000,
          category: income,
        ),
        _row(
          id: 'd1',
          direction: Direction.outflow,
          amountPesewas: 9999,
          category: transport,
          deletedAt: 1700000000100,
        ),
      ]);

      expect(summary.totalCategorizedSpendPesewas, 10000);
      expect(summary.items.length, 2);
      expect(summary.items[0].category.id, DefaultCategoryIds.foodMarket);
      expect(summary.items[0].amountPesewas, 7500);
      expect(summary.items[0].transactionCount, 2);
      expect(summary.items[0].percent, 75);

      expect(summary.items[1].category.id, DefaultCategoryIds.transportFuel);
      expect(summary.items[1].amountPesewas, 2500);
      expect(summary.items[1].transactionCount, 1);
      expect(summary.items[1].percent, 25);
    });
  });
}
