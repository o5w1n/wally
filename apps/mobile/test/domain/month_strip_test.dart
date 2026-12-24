import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/month_strip.dart';
import 'package:wally_mobile/domain/safe_to_spend.dart';
import 'package:wally_parser/wally_parser.dart';

Category _category(CategoryKind kind, {bool excluded = false}) => Category(
  id: DefaultCategoryIds.foodMarket,
  name: 'Any',
  slug: 'any',
  icon: 'any',
  colorHex: '#000000',
  kind: kind,
  excludeFromTotals: excluded,
  isDefault: true,
  sortOrder: 0,
);

var _id = 0;

TransactionWithCategory _row(
  DateTime at,
  int amount, {
  Direction direction = Direction.outflow,
  CategoryKind kind = CategoryKind.spend,
  bool excluded = false,
  int fee = 0,
  bool fromCash = false,
}) {
  final ms = at.millisecondsSinceEpoch;
  return TransactionWithCategory(
    transaction: Transaction(
      id: '${_id++}',
      provider: 'MANUAL',
      dedupKey: 'k$_id',
      direction: direction,
      amountPesewas: amount,
      feePesewas: fee,
      taxPesewas: 0,
      occurredAt: ms,
      categoryId: DefaultCategoryIds.foodMarket,
      source: TxnSource.manual,
      drawFromCashPool: fromCash,
      userEdited: false,
      createdAt: ms,
      updatedAt: ms,
    ),
    category: _category(kind, excluded: excluded),
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 23, 9);
  final december = AccraCycle.forInstant(now, 1);

  test('the days add up to the money out beside the strip', () {
    final rows = [
      _row(DateTime.utc(2026, 12, 1), 65500),
      _row(DateTime.utc(2026, 12, 1, 23, 59, 59), 1000, fee: 50),
      _row(DateTime.utc(2026, 12, 7), 30000, kind: CategoryKind.cash, fee: 300),
      // Cash spending was already counted when it was withdrawn.
      _row(DateTime.utc(2026, 12, 8), 5000, fromCash: true),
      _row(DateTime.utc(2026, 12, 9), 9900, excluded: true, fee: 75),
      _row(DateTime.utc(2026, 12, 10), 99900, direction: Direction.inflow),
      _row(DateTime.utc(2026, 12, 23, 8), 6900),
    ];
    final strip = MonthStripData.compute(
      rows: rows,
      cycle: december,
      nowUtc: now,
    );

    expect(strip.outPesewas, hasLength(31));
    expect(strip.outPesewas[0], 66550);
    expect(strip.outPesewas[6], 30300);
    expect(strip.outPesewas[7], 0);
    expect(strip.outPesewas[8], 75);
    expect(strip.outPesewas[9], 0);
    expect(strip.outPesewas[22], 6900);
    expect(strip.todayIndex, 22);
    // The 8th has a payment listed but nothing out, and says why.
    expect(strip.cashDays, {7});
    expect(strip.leftOutDays, isEmpty);
    expect(
      strip.outPesewas.reduce((a, b) => a + b),
      LedgerTotals.computeFromRows(rows, cashPoolRemaining: 0).totalOutflow,
    );
  });

  test('a day of payments kept out of the totals is not an empty day', () {
    final strip = MonthStripData.compute(
      rows: [
        _row(DateTime.utc(2026, 12, 9), 9900, excluded: true),
        _row(DateTime.utc(2026, 12, 10), 5000, direction: Direction.inflow),
      ],
      cycle: december,
      nowUtc: now,
    );
    expect(strip.leftOutDays, {8});
    expect(strip.cashDays, isEmpty);
  });

  test('days to come show the same figure as Safe-to-Spend on Today', () {
    final rows = [_row(DateTime.utc(2026, 12, 5), 235485)];
    MonthStripData compute(int? budget) => MonthStripData.compute(
      rows: rows,
      cycle: december,
      nowUtc: now,
      budget: SafeToSpend.compute(
        plan: BudgetPlanData(id: 1, cycleStartDay: 1, budgetPesewas: budget),
        nowUtc: now,
        totals: LedgerTotals.computeFromRows(rows, cashPoolRemaining: 0),
      ),
    );

    final strip = compute(300000);
    expect(strip.dailyAllowance, 7168);
    expect(strip.isToCome(22), isFalse);
    expect(strip.isToCome(23), isTrue);
    expect(strip.lastPickable, 30);

    // Nothing to share out: over budget, or no budget at all.
    for (final budget in [200000, null]) {
      expect(compute(budget).dailyAllowance, 0);
      expect(compute(budget).lastPickable, 22);
    }
  });

  test('a past cycle has no today and nothing to come', () {
    final strip = MonthStripData.compute(
      rows: [_row(DateTime.utc(2026, 11, 14), 4000)],
      cycle: AccraCycle.forOffset(now, 15, -1),
      nowUtc: now,
    );
    // 15 Oct to 14 Nov is the cycle before last; 15 Nov to 14 Dec is this one.
    expect(strip.outPesewas, hasLength(30));
    expect(strip.todayIndex, -1);
    expect(strip.isToCome(29), isFalse);
    expect(strip.lastPickable, 29);
  });

  test('one huge day is cut short instead of flattening the rest', () {
    MonthStripData strip(List<int> days) => MonthStripData(
      startUtcMs: december.range.startUtcMs,
      outPesewas: days,
      todayIndex: -1,
      dailyAllowance: 0,
    );
    expect(strip([2000, 0, 3000, 2500, 65000]).fullHeightPesewas, 10000);
    // Ordinary months keep true proportion from the tallest day down.
    expect(strip([2000, 0, 3000, 2500, 6500]).fullHeightPesewas, 6500);
    expect(strip([0, 0]).fullHeightPesewas, 0);
  });

  test('cycle titles name the month, the year when needed, or the dates', () {
    String title(int startDay, int offset) => AccraCycle.formatTitle(
      AccraCycle.forOffset(now, startDay, offset),
      startDay,
      nowUtc: now,
    );
    expect(title(1, 0), 'December');
    expect(title(1, -12), 'December 2025');
    expect(title(25, 0), '25 Nov - 24 Dec');
  });
}
