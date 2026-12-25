import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../domain/accra_cycle.dart';
import '../domain/ledger_export_service.dart';
import '../domain/ledger_totals.dart';
import '../domain/safe_to_spend.dart';
import '../domain/sort_service.dart';
import '../domain/spending_pace.dart';
import '../domain/transaction_mutation_service.dart';
import 'app_providers.dart';

/// Clock provider returning current UTC time; overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) {
  return () => DateTime.now().toUtc();
});

/// Reactive stream of the single-row `budget_plan` table.
final budgetPlanStreamProvider = StreamProvider<BudgetPlanData>((ref) {
  return ref.watch(databaseProvider).budgetPlanDao.watchPlan();
});

/// Reactive stream of active (non-deleted) categories ordered for display.
final activeCategoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(databaseProvider).categoryDao.watchActiveCategories();
});

/// Reactive stream of active counterparty rules.
final activeRulesStreamProvider = StreamProvider<List<CategoryRule>>((ref) {
  return ref.watch(databaseProvider).categoryDao.watchActiveRules();
});

/// Count of non-deleted transactions currently in the `To sort` category.
final toSortCountProvider = StreamProvider<int>((ref) {
  return ref.watch(databaseProvider).transactionDao.watchCountInNotSortedYet();
});

/// Active raw messages awaiting user review/share/dismissal.
final unrecognisedListProvider = StreamProvider<List<RawMessage>>((ref) {
  return ref
      .watch(databaseProvider)
      .rawMessageDao
      .watchByStatus(ParseStatus.unrecognised);
});

/// Lifetime cash pool remaining (`max(0, withdrawn - drawdown)`).
final cashPoolRemainingProvider = StreamProvider<int>((ref) {
  return ref
      .watch(databaseProvider)
      .transactionDao
      .watchLifetimeCashPoolRemaining();
});

/// Most recent active transaction with a non-null `balance_after_pesewas`.
final latestBalanceProvider = StreamProvider<Transaction?>((ref) {
  return ref
      .watch(databaseProvider)
      .transactionDao
      .watchLatestBalanceSnapshot();
});

/// Current budget cycle bounds in `Africa/Accra`.
final currentCycleRangeProvider = Provider<AccraCycleRange>((ref) {
  final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
  final startDay = plan?.cycleStartDay ?? 1;
  final nowUtc = ref.watch(clockProvider)();
  return AccraCycle.forInstant(nowUtc, startDay);
});

/// Active transactions within the current budget cycle.
final currentCycleTransactionsProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
      final cycle = ref.watch(currentCycleRangeProvider);
      return ref
          .watch(databaseProvider)
          .transactionDao
          .watchActiveInRange(cycle.range.startUtcMs, cycle.range.endUtcMs);
    });

/// Active transactions for a cycle offset (`0` = current, `-1` = previous).
final cycleTransactionsByOffsetProvider =
    StreamProvider.family<List<TransactionWithCategory>, int>((ref, offset) {
      final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
      final startDay = plan?.cycleStartDay ?? 1;
      final nowUtc = ref.watch(clockProvider)();
      final cycle = AccraCycle.forOffset(nowUtc, startDay, offset);
      return ref
          .watch(databaseProvider)
          .transactionDao
          .watchActiveInRange(cycle.range.startUtcMs, cycle.range.endUtcMs);
    });

/// This cycle's spending against the usual. Null until the ledger has loaded.
final spendingPaceProvider = Provider<SpendingPace?>((ref) {
  final rows = ref.watch(transactionsStreamProvider).asData?.value;
  final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
  if (rows == null || plan == null) return null;
  return SpendingPace.compute(
    rows: rows,
    nowUtc: ref.watch(clockProvider)(),
    cycleStartDay: plan.cycleStartDay,
  );
});

/// Exact integer-pesewa totals for the current budget cycle.
final currentCycleTotalsProvider = Provider<PeriodTotals>((ref) {
  final rows =
      ref.watch(currentCycleTransactionsProvider).asData?.value ??
      const <TransactionWithCategory>[];
  final cashPool = ref.watch(cashPoolRemainingProvider).asData?.value ?? 0;
  return LedgerTotals.computeFromRows(rows, cashPoolRemaining: cashPool);
});

/// Safe-to-Spend snapshot combining `budget_plan`, cycle totals, and Accra clock.
final safeToSpendProvider = Provider<AsyncValue<SafeToSpendSnapshot>>((ref) {
  final planAsync = ref.watch(budgetPlanStreamProvider);
  final txnsAsync = ref.watch(currentCycleTransactionsProvider);
  final cashPoolAsync = ref.watch(cashPoolRemainingProvider);

  if (planAsync.hasError) {
    return AsyncValue.error(planAsync.error!, planAsync.stackTrace!);
  }
  if (txnsAsync.hasError) {
    return AsyncValue.error(txnsAsync.error!, txnsAsync.stackTrace!);
  }
  if (cashPoolAsync.hasError) {
    return AsyncValue.error(cashPoolAsync.error!, cashPoolAsync.stackTrace!);
  }

  final plan = planAsync.asData?.value;
  final rows = txnsAsync.asData?.value;
  final cashPool = cashPoolAsync.asData?.value;
  if (plan == null || rows == null || cashPool == null) {
    return const AsyncValue.loading();
  }

  final totals = LedgerTotals.computeFromRows(
    rows,
    cashPoolRemaining: cashPool,
  );
  final nowUtc = ref.watch(clockProvider)();
  return AsyncValue.data(
    SafeToSpend.compute(plan: plan, nowUtc: nowUtc, totals: totals),
  );
});

/// What Safe-to-Spend would read today with a budget of [budgetPesewas], for
/// the live preview while the user types one.
final safeToSpendPreviewProvider = Provider.autoDispose
    .family<SafeToSpendSnapshot?, int>((ref, budgetPesewas) {
      final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
      if (plan == null) return null;
      return SafeToSpend.compute(
        plan: BudgetPlanData(
          id: plan.id,
          cycleStartDay: plan.cycleStartDay,
          budgetPesewas: budgetPesewas,
        ),
        nowUtc: ref.watch(clockProvider)(),
        totals: ref.watch(currentCycleTotalsProvider),
      );
    });

final sortServiceProvider = Provider<SortService>((ref) {
  return SortService(
    ref.watch(databaseProvider),
    nowUtcMs: () => ref.read(clockProvider)().millisecondsSinceEpoch,
  );
});

final transactionMutationServiceProvider = Provider<TransactionMutationService>(
  (ref) {
    return TransactionMutationService(
      ref.watch(databaseProvider),
      nowUtcMs: () => ref.read(clockProvider)().millisecondsSinceEpoch,
    );
  },
);

final ledgerExportServiceProvider = Provider<LedgerExportService>((ref) {
  return LedgerExportService(
    ref.watch(databaseProvider),
    nowUtc: ref.read(clockProvider),
  );
});

/// Preserves quick-log typed text across sheet dismissals for the session (ERR-5).
class QuickLogDraftSessionNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setDraft(String text) {
    state = text;
  }

  void clear() {
    state = '';
  }
}

final quickLogDraftSessionProvider =
    NotifierProvider<QuickLogDraftSessionNotifier, String>(
      QuickLogDraftSessionNotifier.new,
    );

/// Holds a transaction ID received from tapping a To Sort notification until handled.
class PendingNotificationSortNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setTxnId(String? txnId) {
    state = txnId;
  }

  void clear() {
    state = null;
  }
}

final pendingNotificationSortTxnIdProvider =
    NotifierProvider<PendingNotificationSortNotifier, String?>(
      PendingNotificationSortNotifier.new,
    );

/// Computed MoMo outflow reference used for First Scan payoff and Budget anchor (O2, O3).
@immutable
class OnboardingOutflowSnapshot {
  const OnboardingOutflowSnapshot({
    required this.outflowPesewas,
    required this.periodLabel,
    this.isFullMonth = false,
  });

  final int outflowPesewas;
  final String periodLabel;

  /// Only a whole month is a fair budget suggestion: part of one would set a
  /// budget that is already spent.
  final bool isFullMonth;
}

/// Computes a real MoMo outflow payoff from scanned transactions (exact int pesewas).
final onboardingReferenceOutflowProvider = Provider<OnboardingOutflowSnapshot?>(
  (ref) {
    final rows = ref.watch(transactionsStreamProvider).asData?.value;
    if (rows == null || rows.isEmpty) return null;

    final nowUtc = ref.watch(clockProvider)();
    final prevCycle = AccraCycle.forOffset(nowUtc, 1, -1).range;
    final prevRows = rows
        .where(
          (r) =>
              r.transaction.occurredAt >= prevCycle.startUtcMs &&
              r.transaction.occurredAt < prevCycle.endUtcMs,
        )
        .toList();
    final prevOutflow = LedgerTotals.computeFromRows(
      prevRows,
      cashPoolRemaining: 0,
    ).totalOutflow;
    if (prevOutflow > 0) {
      return OnboardingOutflowSnapshot(
        outflowPesewas: prevOutflow,
        periodLabel: 'Money out last month',
        isFullMonth: true,
      );
    }

    final curCycle = AccraCycle.forOffset(nowUtc, 1, 0).range;
    final curRows = rows
        .where(
          (r) =>
              r.transaction.occurredAt >= curCycle.startUtcMs &&
              r.transaction.occurredAt < curCycle.endUtcMs,
        )
        .toList();
    final curOutflow = LedgerTotals.computeFromRows(
      curRows,
      cashPoolRemaining: 0,
    ).totalOutflow;
    if (curOutflow > 0) {
      return OnboardingOutflowSnapshot(
        outflowPesewas: curOutflow,
        periodLabel: 'Money out this month',
      );
    }

    final totalOutflow = LedgerTotals.computeFromRows(
      rows,
      cashPoolRemaining: 0,
    ).totalOutflow;
    if (totalOutflow > 0) {
      return OnboardingOutflowSnapshot(
        outflowPesewas: totalOutflow,
        periodLabel: 'Money out so far',
      );
    }

    return null;
  },
);
