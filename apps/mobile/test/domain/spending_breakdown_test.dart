import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/month_strip.dart';
import 'package:wally_mobile/domain/spending_breakdown.dart';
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
  int fee = 0,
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
      feePesewas: fee,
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
  group('AccraCycle.forOffset & formatTitle', () {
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
        expect(AccraCycle.formatTitle(current, 1, nowUtc: now), 'January');

        final prev = AccraCycle.forOffset(now, 1, -1);
        expect(
          prev.range.startUtcMs,
          DateTime.utc(2025, 12, 1).millisecondsSinceEpoch,
        );
        expect(
          prev.range.endUtcMs,
          DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
        );
        expect(AccraCycle.formatTitle(prev, 1, nowUtc: now), 'December 2025');

        final payday = AccraCycle.forOffset(now, 15, 0);
        expect(
          payday.range.startUtcMs,
          DateTime.utc(2025, 12, 15).millisecondsSinceEpoch,
        );
        expect(
          payday.range.endUtcMs,
          DateTime.utc(2026, 1, 15).millisecondsSinceEpoch,
        );
        expect(
          AccraCycle.formatTitle(payday, 15, nowUtc: now),
          '15 Dec - 14 Jan',
        );
      },
    );
  });

  test('a payday cycle over New Year is named by when you look at it', () {
    final january = DateTime.utc(2026, 1, 5);
    final december = DateTime.utc(2026, 12, 24);
    String title(DateTime now, int offset) => AccraCycle.formatTitle(
      AccraCycle.forOffset(now, 15, offset),
      15,
      nowUtc: now,
    );
    expect(title(january, 0), '15 Dec - 14 Jan');
    expect(title(december, 0), '15 Dec - 14 Jan');
    expect(title(december, -12), '15 Dec - 14 Jan 2026');
    expect(title(january, -1), '15 Nov - 14 Dec 2025');
  });

  group('SpendingBreakdown', () {
    Category spend(String id, int order) =>
        _cat(id: id, name: id, kind: CategoryKind.spend, sortOrder: order);
    final food = spend(DefaultCategoryIds.foodMarket, 1);
    final transport = spend(DefaultCategoryIds.transportFuel, 2);
    final unsorted = spend(DefaultCategoryIds.notSortedYet, 17);
    final cash = _cat(
      id: DefaultCategoryIds.cash,
      name: 'Cash',
      kind: CategoryKind.cash,
      sortOrder: 13,
    );
    final feeCategory = _cat(
      id: DefaultCategoryIds.fees,
      name: 'Fees',
      kind: CategoryKind.fee,
      sortOrder: 15,
    );
    final transfers = _cat(
      id: DefaultCategoryIds.transfers,
      name: 'Transfers',
      kind: CategoryKind.transfer,
      exclude: true,
      sortOrder: 14,
    );

    var next = 0;
    TransactionWithCategory out(
      Category category,
      int amount, {
      int fee = 0,
      bool fromCash = false,
      int? deletedAt,
      Direction direction = Direction.outflow,
    }) => _row(
      id: 'r${next++}',
      direction: direction,
      amountPesewas: amount,
      category: category,
      fee: fee,
      drawFromCashPool: fromCash,
      deletedAt: deletedAt,
    );

    /// The promise of the page: everything adds up to one number.
    SpendingBreakdown reconciled(List<TransactionWithCategory> rows) {
      final b = SpendingBreakdown.compute(rows);
      final parts = b.parts.fold(0, (sum, p) => sum + p.amountPesewas);
      expect(parts - b.earlierCashPesewas, b.totalOutPesewas);
      expect(
        b.totalOutPesewas,
        LedgerTotals.computeFromRows(rows, cashPoolRemaining: 0).totalOutflow,
      );
      expect(b.slices.fold(0, (sum, s) => sum + s.amountPesewas), parts);
      if (b.parts.isNotEmpty) {
        expect(b.parts.fold(0, (sum, p) => sum + p.percent), 100);
      }
      expect(b.slices.length, lessThanOrEqualTo(7));
      return b;
    }

    test('counts fees and unlogged cash, and nothing twice', () {
      final b = reconciled([
        out(food, 6000, fee: 100),
        out(food, 1500, fromCash: true),
        out(transport, 2500),
        out(cash, 5000, fee: 50),
        out(transfers, 30000, fee: 200),
        out(food, 9999, deletedAt: 1),
        out(food, 9999, direction: Direction.inflow),
      ]);
      expect(b.totalOutPesewas, 13850);
      expect(b.parts.map((p) => (p.id, p.amountPesewas, p.transactionCount)), [
        (DefaultCategoryIds.foodMarket, 7500, 2),
        (DefaultCategoryIds.cash, 3500, 1),
        (DefaultCategoryIds.transportFuel, 2500, 1),
        (DefaultCategoryIds.fees, 350, 3),
      ]);
      expect(b.loggedCashPesewas, 1500);
      expect(b.earlierCashPesewas, 0);
    });

    test('logging a cash purchase moves money, and the total holds', () {
      final before = reconciled([out(cash, 30000), out(food, 1000)]);
      final after = reconciled([
        out(cash, 30000),
        out(food, 1000),
        out(food, 5000, fromCash: true),
      ]);
      expect(after.totalOutPesewas, before.totalOutPesewas);
      expect(after.parts.first.amountPesewas, 25000);
      expect(after.parts.last.amountPesewas, 6000);
    });

    test('cash withdrawn in an earlier cycle comes off this one', () {
      // Spec 7.3's own example: GH₵50 of waakye from November's cash.
      final b = reconciled([out(food, 5000, fromCash: true)]);
      expect(b.totalOutPesewas, 0);
      expect(b.parts.single.amountPesewas, 5000);
      expect(b.earlierCashPesewas, 5000);

      final mixed = reconciled([
        out(cash, 2000),
        out(food, 5000, fromCash: true),
      ]);
      expect(mixed.parts.map((p) => p.id), [DefaultCategoryIds.foodMarket]);
      expect(mixed.earlierCashPesewas, 3000);
    });

    test('a month of only fees, or only a withdrawal, is not empty', () {
      expect(
        reconciled([out(transfers, 9000, fee: 75)]).parts.single.id,
        DefaultCategoryIds.fees,
      );
      expect(
        reconciled([out(cash, 9000)]).parts.single.id,
        DefaultCategoryIds.cash,
      );
      expect(reconciled([]).parts, isEmpty);
    });

    test('cash moved to an account of your own is not spent', () {
      final b = reconciled([
        out(cash, 30000),
        out(transfers, 5000, fromCash: true),
      ]);
      expect(b.totalOutPesewas, 25000);
      expect(b.parts.single.amountPesewas, 25000);
    });

    test('payments filed under Fees share the row with fees charged', () {
      final b = reconciled([out(feeCategory, 1000), out(food, 5000, fee: 50)]);
      expect(b.parts.map((p) => (p.id, p.amountPesewas)), [
        (DefaultCategoryIds.foodMarket, 5000),
        (DefaultCategoryIds.fees, 1050),
      ]);
      expect(b.parts.last.category, feeCategory);
    });

    group('ring', () {
      List<TransactionWithCategory> spends(int count) => [
        for (var i = 0; i < count; i++)
          out(spend('cat$i', i), 10000 - i * 1000),
      ];

      test('shows seven as they are, and folds the smallest from eight', () {
        expect(
          reconciled(spends(7)).slices.map((s) => s.isOther),
          everyElement(isFalse),
        );
        final slices = reconciled(spends(8)).slices;
        expect(slices, hasLength(7));
        expect(slices.last.isOther, isTrue);
        expect(slices.last.parts.map((p) => p.id), ['cat6', 'cat7']);
      });

      test('unsorted money is last, on its own, however large', () {
        final rows = [...spends(6), out(unsorted, 90000)];
        final whole = reconciled(rows);
        expect(whole.parts.last.isUnsorted, isTrue);
        expect(whole.slices.map((s) => s.isOther), everyElement(isFalse));

        final slices = reconciled([...spends(7), out(unsorted, 1)]).slices;
        expect(slices, hasLength(7));
        expect(slices[5].isOther, isTrue);
        expect(slices[5].parts, hasLength(2));
        expect(slices.last.isUnsorted, isTrue);
      });
    });

    test('percentages add up to 100, largest loss first', () {
      final b = reconciled([
        out(spend('a', 1), 1000),
        out(spend('b', 2), 1000),
        out(spend('c', 3), 1000),
      ]);
      expect(b.parts.map((p) => p.percent), [34, 33, 33]);
    });

    test('agrees with the days of the month strip', () {
      final now = DateTime.utc(2026, 12, 22, 12);
      final cycle = AccraCycle.forOffset(now, 1, 0);
      final rows = [
        for (final (i, category) in [food, transport, cash, transfers].indexed)
          _row(
            id: 'm$i',
            direction: Direction.outflow,
            amountPesewas: 12345 + i,
            fee: 7 * i,
            category: category,
            occurredAt: DateTime.utc(2026, 12, 3 + i, 9).millisecondsSinceEpoch,
          ),
      ];
      expect(
        MonthStripData.compute(
          rows: rows,
          cycle: cycle,
          nowUtc: now,
        ).outPesewas.reduce((a, b) => a + b),
        reconciled(rows).totalOutPesewas,
      );
    });
  });
}
