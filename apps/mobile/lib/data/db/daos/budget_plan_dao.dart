import 'package:drift/drift.dart';

import '../tables.dart';
import '../wally_database.dart';

part 'budget_plan_dao.g.dart';

@DriftAccessor(tables: [BudgetPlan])
class BudgetPlanDao extends DatabaseAccessor<WallyDatabase>
    with _$BudgetPlanDaoMixin {
  BudgetPlanDao(super.db);

  Future<BudgetPlanData> getPlan() {
    return (select(budgetPlan)..where((b) => b.id.equals(1))).getSingle();
  }

  Stream<BudgetPlanData> watchPlan() {
    return (select(budgetPlan)..where((b) => b.id.equals(1))).watchSingle();
  }

  Future<void> updatePlan({
    int? cycleStartDay,
    int? budgetPesewas,
    bool clearBudget = false,
  }) async {
    if (cycleStartDay != null && (cycleStartDay < 1 || cycleStartDay > 28)) {
      throw RangeError.range(cycleStartDay, 1, 28, 'cycleStartDay');
    }
    if (!clearBudget && budgetPesewas != null && budgetPesewas <= 0) {
      throw ArgumentError.value(
        budgetPesewas,
        'budgetPesewas',
        'Budget must be greater than zero.',
      );
    }

    await (update(budgetPlan)..where((b) => b.id.equals(1))).write(
      BudgetPlanCompanion(
        cycleStartDay: cycleStartDay != null
            ? Value(cycleStartDay)
            : const Value.absent(),
        budgetPesewas: clearBudget
            ? const Value(null)
            : (budgetPesewas != null
                ? Value(budgetPesewas)
                : const Value.absent()),
      ),
    );
  }
}
