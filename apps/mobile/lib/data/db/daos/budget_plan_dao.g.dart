// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'budget_plan_dao.dart';

// ignore_for_file: type=lint
mixin _$BudgetPlanDaoMixin on DatabaseAccessor<WallyDatabase> {
  $BudgetPlanTable get budgetPlan => attachedDatabase.budgetPlan;
  BudgetPlanDaoManager get managers => BudgetPlanDaoManager(this);
}

class BudgetPlanDaoManager {
  final _$BudgetPlanDaoMixin _db;
  BudgetPlanDaoManager(this._db);
  $$BudgetPlanTableTableManager get budgetPlan =>
      $$BudgetPlanTableTableManager(_db.attachedDatabase, _db.budgetPlan);
}
