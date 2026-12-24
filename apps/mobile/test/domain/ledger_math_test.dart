import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/core/accra_time.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/accra_cycle.dart';
import 'package:wally_mobile/domain/ledger_totals.dart';
import 'package:wally_mobile/domain/safe_to_spend.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  late WallyDatabase db;

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertTxn({
    required String id,
    required Direction direction,
    required int amountPesewas,
    int feePesewas = 0,
    int taxPesewas = 0,
    required String categoryId,
    required int occurredAtUtcMs,
    bool drawFromCashPool = false,
    int? deletedAt,
  }) async {
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MANUAL',
        dedupKey: 'test|$id',
        direction: direction,
        amountPesewas: amountPesewas,
        feePesewas: Value(feePesewas),
        taxPesewas: Value(taxPesewas),
        occurredAt: occurredAtUtcMs,
        categoryId: categoryId,
        source: TxnSource.manual,
        drawFromCashPool: Value(drawFromCashPool),
        createdAt: occurredAtUtcMs,
        updatedAt: occurredAtUtcMs,
        deletedAt: Value(deletedAt),
      ),
    );
  }

  group('AccraCycle', () {
    test('handles day 1, last day, and year rollover', () {
      final dec1 = AccraCycle.forInstant(DateTime.utc(2026, 12, 1, 9), 1);
      expect(
        dec1.range.startUtcMs,
        DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
      );
      expect(
        dec1.range.endUtcMs,
        DateTime.utc(2027, 1, 1).millisecondsSinceEpoch,
      );
      expect(dec1.daysLeft, 31);

      final dec31 = AccraCycle.forInstant(
        DateTime.utc(2026, 12, 31, 23, 59),
        1,
      );
      expect(dec31.range, dec1.range);
      expect(dec31.daysLeft, 1);

      final dec28 = AccraCycle.forInstant(DateTime.utc(2026, 12, 28), 25);
      expect(
        dec28.range.startUtcMs,
        DateTime.utc(2026, 12, 25).millisecondsSinceEpoch,
      );
      expect(
        dec28.range.endUtcMs,
        DateTime.utc(2027, 1, 25).millisecondsSinceEpoch,
      );
      expect(dec28.daysLeft, 28);
    });

    test(
      'handles cycleStartDay 28 across February in non-leap and leap years',
      () {
        final feb27NonLeap = AccraCycle.forInstant(
          DateTime.utc(2026, 2, 27),
          28,
        );
        expect(
          feb27NonLeap.range.startUtcMs,
          DateTime.utc(2026, 1, 28).millisecondsSinceEpoch,
        );
        expect(
          feb27NonLeap.range.endUtcMs,
          DateTime.utc(2026, 2, 28).millisecondsSinceEpoch,
        );
        expect(feb27NonLeap.daysLeft, 1);

        final feb28NonLeap = AccraCycle.forInstant(
          DateTime.utc(2026, 2, 28),
          28,
        );
        expect(
          feb28NonLeap.range.startUtcMs,
          DateTime.utc(2026, 2, 28).millisecondsSinceEpoch,
        );
        expect(
          feb28NonLeap.range.endUtcMs,
          DateTime.utc(2026, 3, 28).millisecondsSinceEpoch,
        );
        expect(feb28NonLeap.daysLeft, 28);

        final feb29Leap = AccraCycle.forInstant(DateTime.utc(2024, 2, 29), 28);
        expect(
          feb29Leap.range.startUtcMs,
          DateTime.utc(2024, 2, 28).millisecondsSinceEpoch,
        );
        expect(
          feb29Leap.range.endUtcMs,
          DateTime.utc(2024, 3, 28).millisecondsSinceEpoch,
        );
        expect(feb29Leap.daysLeft, 28);
      },
    );
  });

  group('LedgerTotals & Cash Pool', () {
    test('a cash deposit lowers cash on hand and is not money in', () async {
      Future<void> cash(String id, Direction direction, int amount, int day) =>
          insertTxn(
            id: id,
            direction: direction,
            amountPesewas: amount,
            categoryId: DefaultCategoryIds.cash,
            occurredAtUtcMs: DateTime.utc(
              2026,
              12,
              day,
            ).millisecondsSinceEpoch,
          );
      Future<PeriodTotals> december() => LedgerTotals(db).computePeriod(
        AccraCycle.forInstant(DateTime.utc(2026, 12, 15), 1).range,
      );

      // Cash that never came from a withdrawal, so there is nothing to lower.
      await cash('wages', Direction.inflow, 30000, 1);
      expect((await december()).cashPoolRemaining, 0);

      await cash('withdrawal', Direction.outflow, 50000, 2);
      expect((await december()).cashPoolRemaining, 50000);

      await cash('deposit', Direction.inflow, 20000, 3);
      final totals = await december();
      expect(totals.cashPoolRemaining, 30000);
      expect(totals.moneyIn, 0);
      expect(totals.cashWithdrawnPeriod, 50000);
    });

    test('SEQ-4 cross-month cash pool prevents double counting', () async {
      await insertTxn(
        id: 'nov-cashout',
        direction: Direction.outflow,
        amountPesewas: 50000,
        feePesewas: 500,
        categoryId: DefaultCategoryIds.cash,
        occurredAtUtcMs: DateTime.utc(2026, 11, 28, 12).millisecondsSinceEpoch,
      );
      await insertTxn(
        id: 'dec-waakye',
        direction: Direction.outflow,
        amountPesewas: 5000,
        categoryId: DefaultCategoryIds.foodMarket,
        occurredAtUtcMs: DateTime.utc(2026, 12, 2, 10).millisecondsSinceEpoch,
        drawFromCashPool: true,
      );

      final ledger = LedgerTotals(db);
      final novRange = AccraCycle.forInstant(
        DateTime.utc(2026, 11, 28),
        1,
      ).range;
      final decRange = AccraCycle.forInstant(
        DateTime.utc(2026, 12, 2),
        1,
      ).range;

      final novTotals = await ledger.computePeriod(novRange);
      expect(novTotals.cashWithdrawnPeriod, 50000);
      expect(novTotals.fees, 500);
      expect(novTotals.totalOutflow, 50500);
      expect(novTotals.cashPoolRemaining, 45000);

      final decTotals = await ledger.computePeriod(decRange);
      expect(decTotals.categorizedSpend, 5000);
      expect(decTotals.cashDrawdownPeriod, 5000);
      expect(decTotals.totalOutflow, 0);
      expect(decTotals.cashPoolRemaining, 45000);
    });

    test(
      'excludes Transfers amounts from totals while keeping their fees',
      () async {
        await insertTxn(
          id: 'bank-out',
          direction: Direction.outflow,
          amountPesewas: 100000,
          feePesewas: 500,
          taxPesewas: 100,
          categoryId: DefaultCategoryIds.transfers,
          occurredAtUtcMs: DateTime.utc(2026, 12, 5).millisecondsSinceEpoch,
        );
        await insertTxn(
          id: 'bank-in',
          direction: Direction.inflow,
          amountPesewas: 100000,
          categoryId: DefaultCategoryIds.transfers,
          occurredAtUtcMs: DateTime.utc(2026, 12, 6).millisecondsSinceEpoch,
        );
        await insertTxn(
          id: 'salary',
          direction: Direction.inflow,
          amountPesewas: 250000,
          categoryId: DefaultCategoryIds.income,
          occurredAtUtcMs: DateTime.utc(2026, 12, 7).millisecondsSinceEpoch,
        );
        // Soft-deleted row should contribute 0.
        await insertTxn(
          id: 'deleted-spend',
          direction: Direction.outflow,
          amountPesewas: 99999,
          feePesewas: 500,
          categoryId: DefaultCategoryIds.foodMarket,
          occurredAtUtcMs: DateTime.utc(2026, 12, 8).millisecondsSinceEpoch,
          deletedAt: DateTime.utc(2026, 12, 8, 1).millisecondsSinceEpoch,
        );

        final range = AccraCycle.forInstant(DateTime.utc(2026, 12, 7), 1).range;
        final totals = await LedgerTotals(db).computePeriod(range);

        expect(totals.categorizedSpend, 0);
        expect(totals.fees, 600);
        expect(totals.totalOutflow, 600);
        expect(totals.moneyIn, 250000);
        expect(totals.net, 249400);
      },
    );
  });

  group('SafeToSpend', () {
    test('returns summaryOnly when no budget is set, budgeted otherwise', () {
      const totals = PeriodTotals(
        fees: 500,
        cashWithdrawnPeriod: 0,
        categorizedSpend: 10000,
        cashDrawdownPeriod: 0,
        totalOutflow: 10500,
        moneyIn: 50000,
        net: 39500,
        cashPoolRemaining: 0,
      );

      final noBudget = SafeToSpend.compute(
        plan: const BudgetPlanData(
          id: 1,
          cycleStartDay: 1,
          budgetPesewas: null,
        ),
        nowUtc: DateTime.utc(2026, 12, 22),
        totals: totals,
      );
      expect(noBudget.mode, SafeToSpendMode.summaryOnly);
      expect(noBudget.daysLeft, 10);

      final underBudget = SafeToSpend.compute(
        plan: const BudgetPlanData(
          id: 1,
          cycleStartDay: 1,
          budgetPesewas: 30500,
        ),
        nowUtc: DateTime.utc(2026, 12, 22),
        totals: totals,
      );
      expect(underBudget.mode, SafeToSpendMode.budgeted);
      expect(underBudget.remainingPesewas, 20000);
      expect(underBudget.safeTodayPesewas, 2000);
      expect(underBudget.overByPesewas, 0);
      expect(underBudget.isOverBudget, isFalse);

      final overBudget = SafeToSpend.compute(
        plan: const BudgetPlanData(
          id: 1,
          cycleStartDay: 1,
          budgetPesewas: 8000,
        ),
        nowUtc: DateTime.utc(2026, 12, 22),
        totals: totals,
      );
      expect(overBudget.mode, SafeToSpendMode.budgeted);
      expect(overBudget.remainingPesewas, -2500);
      expect(overBudget.safeTodayPesewas, 0);
      expect(overBudget.overByPesewas, 2500);
      expect(overBudget.isOverBudget, isTrue);
    });
  });

  test('AccraTime.formatReadableDateTime formats as 13 Dec 2026 at 01:36', () {
    final ts = DateTime.utc(2026, 12, 13, 1, 36).millisecondsSinceEpoch;
    expect(AccraTime.formatReadableDateTime(ts), '13 Dec 2026 at 01:36');
  });
}
