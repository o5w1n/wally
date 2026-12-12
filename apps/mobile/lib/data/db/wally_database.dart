import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:wally_parser/wally_parser.dart';

import 'daos/app_state_dao.dart';
import 'daos/budget_plan_dao.dart';
import 'daos/category_dao.dart';
import 'daos/raw_message_dao.dart';
import 'daos/transaction_dao.dart';
import 'default_categories.dart';
import 'tables.dart';

export 'daos/app_state_dao.dart' show AppStateDao;
export 'daos/budget_plan_dao.dart' show BudgetPlanDao;
export 'daos/category_dao.dart' show CategoryDao;
export 'daos/raw_message_dao.dart' show RawMessageDao;
export 'daos/transaction_dao.dart'
    show TransactionDao, TransactionWithCategory;

part 'wally_database.g.dart';

@DriftDatabase(
  tables: [
    RawMessages,
    Transactions,
    Categories,
    CategoryRules,
    BudgetPlan,
    AppState,
  ],
  daos: [
    RawMessageDao,
    TransactionDao,
    CategoryDao,
    AppStateDao,
    BudgetPlanDao,
  ],
)
class WallyDatabase extends _$WallyDatabase {
  WallyDatabase(super.e);

  /// Creates an isolated in-memory database for tests.
  factory WallyDatabase.inMemory() => WallyDatabase(NativeDatabase.memory());

  /// Opens the persistent on-device SQLite database.
  factory WallyDatabase.open() => WallyDatabase(_openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await seedDefaults();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(appState, appState.appLockEnabled);
          }
          if (from < 3) {
            // Mascot dropped from V1: rebuilds app_state without mascot_enabled.
            await m.alterTable(TableMigration(appState));
          }
        },
      );

  /// Idempotently seeds the 17 default categories and single-row
  /// `budget_plan` / `app_state` records.
  Future<void> seedDefaults() async {
    await batch((Batch b) {
      b.insertAll(
        categories,
        defaultCategorySeeds,
        mode: InsertMode.insertOrIgnore,
      );
      b.insert(
        budgetPlan,
        const BudgetPlanCompanion(
          id: Value(1),
          cycleStartDay: Value(1),
          budgetPesewas: Value(null),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      b.insert(
        appState,
        const AppStateCompanion(
          id: Value(1),
          onboardingDone: Value(false),
          smsPermissionState: Value(SmsPermissionState.notAsked),
          lastInboxScanAt: Value(null),
          themeMode: Value('system'),
          balanceBlur: Value(false),
          appLockEnabled: Value(false),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Wipes all user data from local SQLite and re-seeds clean defaults (FR-18, REV-3).
  Future<void> deleteAllData() {
    return transaction(() async {
      await delete(rawMessages).go();
      await delete(transactions).go();
      await delete(categoryRules).go();
      await delete(categories).go();
      await delete(budgetPlan).go();
      await delete(appState).go();
      await seedDefaults();
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'wally.sqlite'));
    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        rawDb.execute('PRAGMA journal_mode = WAL;');
        rawDb.execute('PRAGMA busy_timeout = 5000;');
      },
    );
  });
}
