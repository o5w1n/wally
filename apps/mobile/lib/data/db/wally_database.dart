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
export 'daos/transaction_dao.dart' show TransactionDao, TransactionWithCategory;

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
  int get schemaVersion => 12;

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
        // Mascot dropped from V1: rebuilds app_state without mascot_enabled,
        // defaulting later columns that did not exist yet.
        await m.alterTable(
          TableMigration(
            appState,
            newColumns: [
              appState.notificationPermissionAsked,
              appState.notificationSortUsed,
              appState.showWally,
              appState.guidesSeen,
              appState.hideTopAmount,
              appState.dailyReminderEnabled,
              appState.dailyReminderMinute,
            ],
          ),
        );
      }
      if (from < 4) {
        await _rewriteDefaultColors(_v4DefaultColorRewrites);
      }
      if (from < 5) {
        await _renameQueueCategoryToV5();
      }
      if (from < 6) {
        await _addMissingAppStateColumns(m, [
          appState.notificationPermissionAsked,
          appState.notificationSortUsed,
        ]);
      }
      if (from < 7) {
        await _addMissingAppStateColumns(m, [appState.showWally]);
      }
      if (from < 8) {
        await _addMissingAppStateColumns(m, [appState.guidesSeen]);
      }
      if (from < 9) {
        await _addMissingAppStateColumns(m, [appState.hideTopAmount]);
        await _splitHideAmountsToV9();
      }
      if (from < 10) {
        await _personQueueIconToV10();
      }
      if (from < 11) {
        await _rewriteDefaultColors(_v11DefaultColorRewrites);
      }
      if (from < 12) {
        await _addMissingAppStateColumns(m, [
          appState.dailyReminderEnabled,
          appState.dailyReminderMinute,
        ]);
      }
    },
  );

  static const List<(String id, String oldHex, String newHex)>
  _v4DefaultColorRewrites = [
    (DefaultCategoryIds.foodMarket, '#10B981', '#044035'),
    (DefaultCategoryIds.transportFuel, '#3B82F6', '#F4B942'),
    (DefaultCategoryIds.utilitiesBills, '#F59E0B', '#3B8296'),
    (DefaultCategoryIds.airtimeData, '#8B5CF6', '#8E6BBF'),
    (DefaultCategoryIds.healthPharmacy, '#EF4444', '#2F7D6E'),
    (DefaultCategoryIds.familyGifts, '#E11D48', '#C9956B'),
  ];

  /// The built-in categories get colours of their own, no longer shared with
  /// the swatches people pick from.
  static const List<(String id, String oldHex, String newHex)>
  _v11DefaultColorRewrites = [
    (DefaultCategoryIds.foodMarket, '#044035', '#006640'),
    (DefaultCategoryIds.transportFuel, '#F4B942', '#AA6F00'),
    (DefaultCategoryIds.utilitiesBills, '#3B8296', '#009BCF'),
    (DefaultCategoryIds.airtimeData, '#8E6BBF', '#703388'),
    (DefaultCategoryIds.rentHousing, '#6366F1', '#7668AA'),
    (DefaultCategoryIds.healthPharmacy, '#2F7D6E', '#009159'),
    (DefaultCategoryIds.diningOut, '#F97316', '#8385FF'),
    (DefaultCategoryIds.shopping, '#EC4899', '#B63985'),
    (DefaultCategoryIds.entertainment, '#14B8A6', '#DD66BC'),
    (DefaultCategoryIds.familyGifts, '#C9956B', '#7E4A00'),
    (DefaultCategoryIds.savingsInvestments, '#059669', '#8C9C00'),
    (DefaultCategoryIds.loanRepayments, '#64748B', '#1053B2'),
    (DefaultCategoryIds.cash, '#0D9488', '#00A098'),
    (DefaultCategoryIds.notSortedYet, '#F59E0B', '#F28C38'),
  ];

  /// Updates default categories still on their old colour, leaving any whose
  /// `color_hex` the user changed untouched.
  Future<void> _rewriteDefaultColors(
    List<(String id, String oldHex, String newHex)> rewrites,
  ) async {
    if (!await _hasTable('categories')) return;

    for (final (id, oldHex, newHex) in rewrites) {
      await customStatement(
        'UPDATE categories SET color_hex = ? '
        'WHERE id = ? AND UPPER(color_hex) = ?',
        [newHex, id, oldHex.toUpperCase()],
      );
    }
  }

  /// Renames the built-in queue category to the term the rest of the app
  /// uses (CON-2). A name the user already changed is left alone.
  Future<void> _renameQueueCategoryToV5() async {
    if (!await _hasTable('categories')) return;
    await customStatement(
      'UPDATE categories SET name = ? WHERE id = ? AND name = ?',
      ['To sort', DefaultCategoryIds.notSortedYet, 'Not Sorted Yet'],
    );
  }

  /// The eye and the Settings switch shared one flag. Whoever had amounts
  /// hidden keeps the top one hidden too.
  Future<void> _splitHideAmountsToV9() async {
    if (!await _hasTable('app_state')) return;
    await customStatement(
      'UPDATE app_state SET hide_top_amount = balance_blur',
    );
  }

  /// To sort holds sends to people, so it shows a person instead of the
  /// question mark (or v9's tag).
  Future<void> _personQueueIconToV10() async {
    if (!await _hasTable('categories')) return;
    await customStatement(
      'UPDATE categories SET icon = ? WHERE id = ? AND icon IN (?, ?)',
      ['person', DefaultCategoryIds.notSortedYet, 'help_outline', 'sell'],
    );
  }

  /// Adds [columns] to `app_state` where absent (older upgrades may already
  /// have rebuilt `app_state` with them via TableMigration).
  Future<void> _addMissingAppStateColumns(
    Migrator m,
    List<GeneratedColumn<Object>> columns,
  ) async {
    if (!await _hasTable('app_state')) return;

    final cols = await customSelect('PRAGMA table_info(app_state)').get();
    final existingNames = cols.map((row) => row.read<String>('name')).toSet();
    for (final column in columns) {
      if (!existingNames.contains(column.name)) {
        await m.addColumn(appState, column);
      }
    }
  }

  Future<bool> _hasTable(String name) async {
    final table = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable<String>(name)],
    ).getSingleOrNull();
    return table != null;
  }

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
          notificationPermissionAsked: Value(false),
          notificationSortUsed: Value(false),
          showWally: Value(true),
          guidesSeen: Value(''),
          hideTopAmount: Value(false),
          dailyReminderEnabled: Value(false),
          dailyReminderMinute: Value(1200),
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
