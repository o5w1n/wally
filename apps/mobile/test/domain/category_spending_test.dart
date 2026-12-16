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
  int occurredAt = 1700000000000,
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
      occurredAt: occurredAt,
      categoryId: category.id,
      note: null,
      source: TxnSource.manual,
      drawFromCashPool: drawFromCashPool,
      userEdited: false,
      editedAt: null,
      createdAt: occurredAt,
      updatedAt: occurredAt,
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

    test('slice amounts sum exactly to totalCategorizedSpendPesewas', () {
      final bills = _cat(
        id: DefaultCategoryIds.utilitiesBills,
        name: 'Utilities & Bills',
        kind: CategoryKind.spend,
        sortOrder: 3,
      );
      final airtime = _cat(
        id: DefaultCategoryIds.airtimeData,
        name: 'Airtime & Data',
        kind: CategoryKind.spend,
        sortOrder: 4,
      );
      final family = _cat(
        id: DefaultCategoryIds.familyGifts,
        name: 'Family & Gifts',
        kind: CategoryKind.spend,
        sortOrder: 10,
      );

      final summary = CategorySpending.computeFromRows([
        _row(
          id: 's1',
          direction: Direction.outflow,
          amountPesewas: 69033,
          category: food,
        ),
        _row(
          id: 's2',
          direction: Direction.outflow,
          amountPesewas: 43517,
          category: transport,
        ),
        _row(
          id: 's3',
          direction: Direction.outflow,
          amountPesewas: 32550,
          category: bills,
        ),
        _row(
          id: 's4',
          direction: Direction.outflow,
          amountPesewas: 21801,
          category: airtime,
        ),
        _row(
          id: 's5',
          direction: Direction.outflow,
          amountPesewas: 14799,
          category: family,
        ),
      ]);

      final sliceSum = summary.items.fold<int>(
        0,
        (sum, item) => sum + item.amountPesewas,
      );
      expect(summary.items.length, 5);
      expect(sliceSum, 181700);
      expect(sliceSum, summary.totalCategorizedSpendPesewas);
    });
  });

  group('CategorySpending.computeDailySpend14Days', () {
    final food = _cat(
      id: DefaultCategoryIds.foodMarket,
      name: 'Food & Market',
      kind: CategoryKind.spend,
      sortOrder: 1,
    );
    final cash = _cat(
      id: DefaultCategoryIds.cash,
      name: 'Cash',
      kind: CategoryKind.cash,
      sortOrder: 13,
    );
    final transfers = _cat(
      id: DefaultCategoryIds.transfers,
      name: 'Transfers',
      kind: CategoryKind.transfer,
      exclude: true,
      sortOrder: 14,
    );
    final income = _cat(
      id: DefaultCategoryIds.income,
      name: 'Income',
      kind: CategoryKind.income,
      sortOrder: 16,
    );

    test(
      'mid-cycle returns 14 Accra days ending on Today and excludes non-spend',
      () {
        final now = DateTime.utc(2026, 12, 20, 18, 30);
        final cycle = AccraCycle.forOffset(now, 1, 0);

        final points = CategorySpending.computeDailySpend14Days(
          [
            // Dec 7 (last day of window start = 20 - 13 = Dec 7)
            _row(
              id: 'd7',
              direction: Direction.outflow,
              amountPesewas: 1200,
              category: food,
              occurredAt: DateTime.utc(
                2026,
                12,
                7,
                23,
                59,
              ).millisecondsSinceEpoch,
            ),
            // Dec 6 (before window start, still in cycle)
            _row(
              id: 'd6',
              direction: Direction.outflow,
              amountPesewas: 5000,
              category: food,
              occurredAt: DateTime.utc(
                2026,
                12,
                6,
                23,
                59,
              ).millisecondsSinceEpoch,
            ),
            // Today Dec 20
            _row(
              id: 'd20-a',
              direction: Direction.outflow,
              amountPesewas: 4000,
              category: food,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                0,
                0,
              ).millisecondsSinceEpoch,
            ),
            _row(
              id: 'd20-b',
              direction: Direction.outflow,
              amountPesewas: 6000,
              category: food,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                12,
                0,
              ).millisecondsSinceEpoch,
            ),
            // Excluded rows on Today
            _row(
              id: 'd20-cash',
              direction: Direction.outflow,
              amountPesewas: 9999,
              category: cash,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                9,
                0,
              ).millisecondsSinceEpoch,
            ),
            _row(
              id: 'd20-transfer',
              direction: Direction.outflow,
              amountPesewas: 9999,
              category: transfers,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                9,
                0,
              ).millisecondsSinceEpoch,
            ),
            _row(
              id: 'd20-in',
              direction: Direction.inflow,
              amountPesewas: 9999,
              category: income,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                9,
                0,
              ).millisecondsSinceEpoch,
            ),
            _row(
              id: 'd20-del',
              direction: Direction.outflow,
              amountPesewas: 9999,
              category: food,
              occurredAt: DateTime.utc(
                2026,
                12,
                20,
                9,
                0,
              ).millisecondsSinceEpoch,
              deletedAt: 1700000000000,
            ),
          ],
          cycle: cycle,
          nowUtc: now,
        );

        expect(points.length, 14);
        expect(
          points.first.dayStartUtcMs,
          DateTime.utc(2026, 12, 7).millisecondsSinceEpoch,
        );
        expect(points.first.amountPesewas, 1200);
        expect(points.first.isToday, isFalse);

        expect(
          points.last.dayStartUtcMs,
          DateTime.utc(2026, 12, 20).millisecondsSinceEpoch,
        );
        expect(points.last.amountPesewas, 10000);
        expect(points.last.isToday, isTrue);
      },
    );

    test(
      'early in cycle anchors window to cycle start and marks Today at day 3',
      () {
        final now = DateTime.utc(2026, 12, 3, 14);
        final cycle = AccraCycle.forOffset(now, 1, 0);

        final points = CategorySpending.computeDailySpend14Days(
          [
            _row(
              id: 'd3',
              direction: Direction.outflow,
              amountPesewas: 3500,
              category: food,
              occurredAt: DateTime.utc(2026, 12, 3, 10).millisecondsSinceEpoch,
            ),
          ],
          cycle: cycle,
          nowUtc: now,
        );

        expect(points.length, 14);
        expect(
          points.first.dayStartUtcMs,
          DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
        );
        expect(points[2].isToday, isTrue);
        expect(points[2].amountPesewas, 3500);
        expect(points.where((p) => p.isToday).length, 1);
      },
    );

    test('past cycle ends on cycle last day with no Today bar', () {
      final now = DateTime.utc(2026, 12, 20, 12);
      final prevCycle = AccraCycle.forOffset(now, 1, -1);

      final points = CategorySpending.computeDailySpend14Days(
        [
          _row(
            id: 'nov30',
            direction: Direction.outflow,
            amountPesewas: 5000,
            category: food,
            occurredAt: DateTime.utc(2026, 11, 30, 18).millisecondsSinceEpoch,
          ),
        ],
        cycle: prevCycle,
        nowUtc: now,
      );

      expect(points.length, 14);
      expect(
        points.first.dayStartUtcMs,
        DateTime.utc(2026, 11, 17).millisecondsSinceEpoch,
      );
      expect(
        points.last.dayStartUtcMs,
        DateTime.utc(2026, 11, 30).millisecondsSinceEpoch,
      );
      expect(points.last.amountPesewas, 5000);
      expect(points.any((p) => p.isToday), isFalse);
    });
  });
}
