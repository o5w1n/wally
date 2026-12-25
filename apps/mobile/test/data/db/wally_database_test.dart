import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  late WallyDatabase db;

  setUp(() {
    db = WallyDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
  });

  group('WallyDatabase schema & seed', () {
    test('seeds all 17 default categories idempotently, plus budget_plan and app_state', () async {
      final categories = await db.select(db.categories).get();
      expect(categories, hasLength(17));

      final bySlug = {for (final c in categories) c.slug: c};
      expect(
        bySlug.keys,
        containsAll(<String>[
          'food_market',
          'transport_fuel',
          'utilities_bills',
          'airtime_data',
          'rent_housing',
          'health_pharmacy',
          'dining_out',
          'shopping',
          'entertainment',
          'family_gifts',
          'savings_investments',
          'loan_repayments',
          'cash',
          'transfers',
          'fees',
          'income',
          'not_sorted_yet',
        ]),
      );

      final transfers = bySlug['transfers']!;
      expect(transfers.name, 'Transfers');
      expect(transfers.excludeFromTotals, isTrue);
      expect(transfers.kind, CategoryKind.transfer);

      expect(bySlug['not_sorted_yet']!.name, 'To sort');
      expect(bySlug['not_sorted_yet']!.kind, CategoryKind.spend);
      expect(bySlug['cash']!.name, 'Cash');
      expect(bySlug['cash']!.kind, CategoryKind.cash);
      expect(bySlug['fees']!.name, 'Fees');
      expect(bySlug['fees']!.kind, CategoryKind.fee);
      expect(bySlug['income']!.name, 'Income');
      expect(bySlug['income']!.kind, CategoryKind.income);
      expect(bySlug['food_market']!.name, 'Food & Market');
      expect(bySlug['airtime_data']!.name, 'Airtime & Data');
      expect(bySlug['utilities_bills']!.name, 'Utilities & Bills');

      final slugMap = await db.categoryDao.slugToIdMap();
      expect(slugMap, hasLength(17));
      expect(await db.categoryDao.idForSlug('transfers'), transfers.id);
      expect(slugMap['not_sorted_yet'], DefaultCategoryIds.notSortedYet);

      // Re-seeding is idempotent.
      await db.seedDefaults();
      expect(await db.select(db.categories).get(), hasLength(17));

      final budgetRows = await db.select(db.budgetPlan).get();
      expect(budgetRows, hasLength(1));
      expect(budgetRows.single.id, 1);
      expect(budgetRows.single.cycleStartDay, 1);
      expect(budgetRows.single.budgetPesewas, isNull);

      final appState = await db.appStateDao.getState();
      expect(appState.id, 1);
      expect(appState.onboardingDone, isFalse);
      expect(appState.smsPermissionState, SmsPermissionState.notAsked);
      expect(appState.themeMode, 'system');
      expect(appState.balanceBlur, isFalse);
      expect(appState.lastInboxScanAt, isNull);
    });

    test('enforces unique constraints on raw_messages(sender, bodyHash) and transactions(dedupKey)', () async {
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-1',
          sender: 'MobileMoney',
          body: 'Payment made for GHS 10.00',
          bodyHash: 'hash-abc',
          receivedAt: 1700000000000,
          parseStatus: ParseStatus.parsed,
          parserVersion: 1,
        ),
      );

      await expectLater(
        () => db.rawMessageDao.insertRaw(
          RawMessagesCompanion.insert(
            id: 'raw-2',
            sender: 'MobileMoney',
            body: 'Payment made for GHS 10.00',
            bodyHash: 'hash-abc',
            receivedAt: 1700000001000,
            parseStatus: ParseStatus.parsed,
            parserVersion: 1,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|12345',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 1000,
          occurredAt: 1700000000000,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsBackfill,
          createdAt: 1700000000000,
          updatedAt: 1700000000000,
        ),
      );

      await expectLater(
        () => db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            id: 'txn-2',
            provider: 'MTN_MOMO',
            dedupKey: 'MTN_MOMO|12345',
            type: const Value(TransactionType.transferOut),
            direction: Direction.outflow,
            amountPesewas: 1000,
            occurredAt: 1700000000000,
            categoryId: DefaultCategoryIds.notSortedYet,
            source: TxnSource.smsLive,
            createdAt: 1700000001000,
            updatedAt: 1700000001000,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('watchActiveTransactionsNewestFirst orders by occurredAt DESC, createdAt DESC and excludes deleted rows', () async {
      final stream = db.transactionDao.watchActiveTransactionsNewestFirst();
      final emissions = <List<TransactionWithCategory>>[];
      final sub = stream.listen(emissions.add);

      await pumpEventQueue();
      expect(emissions.last, isEmpty);

      // Older occurredAt
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-old',
          provider: 'MTN_MOMO',
          dedupKey: 'k-old',
          direction: Direction.outflow,
          amountPesewas: 500,
          occurredAt: 1000,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );

      // Same occurredAt as txn-new-2, earlier createdAt
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-new-1',
          provider: 'MTN_MOMO',
          dedupKey: 'k-new-1',
          direction: Direction.outflow,
          amountPesewas: 1500,
          occurredAt: 2000,
          categoryId: DefaultCategoryIds.transportFuel,
          source: TxnSource.manual,
          createdAt: 2001,
          updatedAt: 2001,
        ),
      );

      // Same occurredAt as txn-new-1, later createdAt
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-new-2',
          provider: 'MTN_MOMO',
          dedupKey: 'k-new-2',
          direction: Direction.inflow,
          amountPesewas: 2500,
          occurredAt: 2000,
          categoryId: DefaultCategoryIds.income,
          source: TxnSource.smsBackfill,
          createdAt: 2002,
          updatedAt: 2002,
        ),
      );

      // Soft-deleted row should be excluded
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-deleted',
          provider: 'MTN_MOMO',
          dedupKey: 'k-del',
          direction: Direction.outflow,
          amountPesewas: 300,
          occurredAt: 3000,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: 3000,
          updatedAt: 3000,
          deletedAt: const Value(3005),
        ),
      );

      await pumpEventQueue();
      expect(emissions.last.map((e) => e.transaction.id).toList(), <String>[
        'txn-new-2',
        'txn-new-1',
        'txn-old',
      ]);
      expect(emissions.last.first.category.slug, 'income');

      await sub.cancel();
    });

    test(
      'watchCountByStatus and watchCountInNotSortedYet react accurately',
      () async {
        final unrecognisedCounts = <int>[];
        final toSortCounts = <int>[];
        final activeCounts = <int>[];

        final sub1 = db.rawMessageDao
            .watchCountByStatus(ParseStatus.unrecognised)
            .listen(unrecognisedCounts.add);
        final sub2 = db.transactionDao.watchCountInNotSortedYet().listen(
          toSortCounts.add,
        );
        final sub3 = db.transactionDao.watchActiveCount().listen(
          activeCounts.add,
        );

        await pumpEventQueue();
        expect(unrecognisedCounts.last, 0);
        expect(toSortCounts.last, 0);
        expect(activeCounts.last, 0);

        await db.rawMessageDao.insertRaw(
          RawMessagesCompanion.insert(
            id: 'raw-u1',
            sender: 'MobileMoney',
            body: 'Unknown format',
            bodyHash: 'h1',
            receivedAt: 1000,
            parseStatus: ParseStatus.unrecognised,
            parserVersion: 1,
          ),
        );
        await pumpEventQueue();
        expect(unrecognisedCounts.last, 1);

        await db.rawMessageDao.updateParseOutcome(
          'raw-u1',
          status: ParseStatus.dismissed,
          parserVersion: 1,
        );
        await pumpEventQueue();
        expect(unrecognisedCounts.last, 0);

        await db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            id: 'txn-sort-1',
            provider: 'MTN_MOMO',
            dedupKey: 'k-sort-1',
            type: const Value(TransactionType.transferOut),
            direction: Direction.outflow,
            amountPesewas: 4500,
            occurredAt: 1000,
            categoryId: DefaultCategoryIds.notSortedYet,
            source: TxnSource.smsLive,
            createdAt: 1000,
            updatedAt: 1000,
          ),
        );
        await pumpEventQueue();
        expect(toSortCounts.last, 1);
        expect(activeCounts.last, 1);

        await db.transactionDao.updateParsedFields(
          'txn-sort-1',
          const TransactionsCompanion(
            categoryId: Value(DefaultCategoryIds.foodMarket),
          ),
        );
        await pumpEventQueue();
        expect(toSortCounts.last, 0);
        expect(activeCounts.last, 1);

        await sub1.cancel();
        await sub2.cancel();
        await sub3.cancel();
      },
    );

    test('RawMessageDao lookup, TransactionDao userEdited guard, CategoryDao rules, and AppStateDao mutations', () async {
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-a',
          sender: 'MobileMoney',
          body: 'Sample body',
          bodyHash: 'hash-a',
          receivedAt: 1000,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 1,
        ),
      );
      final foundRaw = await db.rawMessageDao.findBySenderAndHash(
        'MobileMoney',
        'hash-a',
      );
      expect(foundRaw?.id, 'raw-a');
      expect(
        (await db.rawMessageDao.listByStatus(ParseStatus.unrecognised))
            .map((r) => r.id),
        <String>['raw-a'],
      );

      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-edited',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|edited-1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 2000,
          occurredAt: 1500,
          categoryId: DefaultCategoryIds.diningOut,
          source: TxnSource.smsBackfill,
          userEdited: const Value(true),
          createdAt: 1500,
          updatedAt: 1500,
        ),
      );

      // updateParsedFields must not overwrite userEdited = true rows.
      await db.transactionDao.updateParsedFields(
        'txn-edited',
        const TransactionsCompanion(
          categoryId: Value(DefaultCategoryIds.notSortedYet),
          amountPesewas: Value(9999),
        ),
      );
      final afterUpdate = await db.transactionDao.findByDedupKey(
        'MTN_MOMO|edited-1',
      );
      expect(afterUpdate?.categoryId, DefaultCategoryIds.diningOut);
      expect(afterUpdate?.amountPesewas, 2000);

      // CategoryDao active rules exclude soft-deleted rows.
      await db
          .into(db.categoryRules)
          .insert(
            CategoryRulesCompanion.insert(
              id: 'rule-active',
              matchField: MatchField.counterpartyName,
              matchValue: 'kwame mensah',
              categoryId: DefaultCategoryIds.familyGifts,
              createdAt: 1000,
            ),
          );
      await db
          .into(db.categoryRules)
          .insert(
            CategoryRulesCompanion.insert(
              id: 'rule-deleted',
              matchField: MatchField.counterpartyId,
              matchValue: '0240000000',
              categoryId: DefaultCategoryIds.transportFuel,
              createdAt: 1001,
              deletedAt: const Value(1002),
            ),
          );
      final activeRules = await db.categoryDao.listActiveRules();
      expect(activeRules.map((r) => r.id), <String>['rule-active']);

      // AppStateDao watchState and mutations.
      final states = <AppStateData>[];
      final stateSub = db.appStateDao.watchState().listen(states.add);
      await pumpEventQueue();
      expect(states.last.smsPermissionState, SmsPermissionState.notAsked);

      await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
      await db.appStateDao.setOnboardingDone(true);
      await db.appStateDao.updateLastInboxScanAt(1700000050000);
      await pumpEventQueue();

      expect(states.last.smsPermissionState, SmsPermissionState.granted);
      expect(states.last.onboardingDone, isTrue);
      expect(states.last.lastInboxScanAt, 1700000050000);

      await stateSub.cancel();
    });

    test('deleteAllData wipes user data and re-seeds defaults, and v1->v2 upgrade adds appLockEnabled', () async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'txn-wipe-1',
          provider: 'MANUAL',
          dedupKey: 'manual|wipe-1',
          direction: Direction.outflow,
          amountPesewas: 2500,
          occurredAt: 1700000000000,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: 1700000000000,
          updatedAt: 1700000000000,
        ),
      );
      await db.budgetPlanDao.updatePlan(
        cycleStartDay: 15,
        budgetPesewas: 50000,
      );
      await db.appStateDao.setOnboardingDone(true);
      await db.appStateDao.setAppLockEnabled(true);

      await db.deleteAllData();

      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await db.select(db.rawMessages).get(), isEmpty);
      expect(await db.select(db.categoryRules).get(), isEmpty);
      expect(await db.select(db.categories).get(), hasLength(17));

      final plan = await db.budgetPlanDao.getPlan();
      expect(plan.cycleStartDay, 1);
      expect(plan.budgetPesewas, isNull);

      final state = await db.appStateDao.getState();
      expect(state.onboardingDone, isFalse);
      expect(state.appLockEnabled, isFalse);
      expect(state.smsPermissionState, SmsPermissionState.notAsked);
    });
  });

  group('WallyDatabase upgrades', () {
    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
    tearDownAll(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
    );

    // app_state as shipped before schema v3; v2 added app_lock_enabled.
    WallyDatabase openAt(int version) {
      return WallyDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE app_state (
                id INTEGER NOT NULL,
                onboarding_done INTEGER NOT NULL DEFAULT 0
                  CHECK (onboarding_done IN (0, 1)),
                sms_permission_state TEXT NOT NULL DEFAULT 'notAsked',
                last_inbox_scan_at INTEGER NULL,
                mascot_enabled INTEGER NOT NULL DEFAULT 1
                  CHECK (mascot_enabled IN (0, 1)),
                theme_mode TEXT NOT NULL DEFAULT 'system',
                balance_blur INTEGER NOT NULL DEFAULT 0
                  CHECK (balance_blur IN (0, 1)),
                PRIMARY KEY (id)
              )
            ''');
            if (version >= 2) {
              raw.execute(
                'ALTER TABLE app_state ADD COLUMN app_lock_enabled INTEGER '
                'NOT NULL DEFAULT 0 CHECK (app_lock_enabled IN (0, 1))',
              );
            }
            raw.execute(
              "INSERT INTO app_state (id, onboarding_done, sms_permission_state, "
              "last_inbox_scan_at, mascot_enabled, theme_mode, balance_blur) "
              "VALUES (1, 1, 'granted', 1700000000000, 0, 'dark', 1)",
            );
            if (version >= 2) {
              raw.execute('UPDATE app_state SET app_lock_enabled = 1');
            }
            raw.userVersion = version;
          },
        ),
      );
    }

    for (final from in [1, 2]) {
      test(
        'v$from -> current drops mascot_enabled and keeps every other app_state value',
        () async {
          final upgraded = openAt(from);
          addTearDown(upgraded.close);

          final state = await upgraded.appStateDao.getState();
          expect(state.onboardingDone, isTrue);
          expect(state.smsPermissionState, SmsPermissionState.granted);
          expect(state.lastInboxScanAt, 1700000000000);
          expect(state.themeMode, 'dark');
          expect(state.balanceBlur, isTrue);
          expect(state.appLockEnabled, from >= 2);
          expect(state.notificationPermissionAsked, isFalse);
          expect(state.notificationSortUsed, isFalse);
          expect(state.showWally, isTrue);

          final columns = await upgraded
              .customSelect('PRAGMA table_info(app_state)')
              .map((row) => row.read<String>('name'))
              .get();
          expect(columns, isNot(contains('mascot_enabled')));
          expect(columns, contains('app_lock_enabled'));
          expect(
            (await upgraded.customSelect('PRAGMA user_version').getSingle())
                .read<int>('user_version'),
            upgraded.schemaVersion,
          );
        },
      );
    }

    WallyDatabase openV4WithQueueNamed(
      String name, {
      String icon = 'help_outline',
      int version = 4,
    }) {
      return WallyDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE categories (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                slug TEXT NOT NULL,
                icon TEXT NOT NULL,
                color_hex TEXT NOT NULL,
                kind TEXT NOT NULL,
                exclude_from_totals INTEGER NOT NULL DEFAULT 0,
                is_default INTEGER NOT NULL DEFAULT 0,
                sort_order INTEGER NOT NULL DEFAULT 0,
                deleted_at INTEGER NULL
              )
            ''');
            raw.execute(
              "INSERT INTO categories (id, name, slug, icon, color_hex, kind, "
              "exclude_from_totals, is_default, sort_order) "
              "VALUES (?, ?, 'not_sorted_yet', ?, '#F59E0B', "
              "'spend', 0, 1, 17)",
              [DefaultCategoryIds.notSortedYet, name, icon],
            );
            raw.userVersion = version;
          },
        ),
      );
    }

    Future<String> queueName(WallyDatabase db) async {
      final cats = await db.categoryDao.watchActiveCategories().first;
      return cats
          .singleWhere((c) => c.id == DefaultCategoryIds.notSortedYet)
          .name;
    }

    test('v4 -> v5 renames the untouched queue category to To sort', () async {
      final upgraded = openV4WithQueueNamed('Not Sorted Yet');
      addTearDown(upgraded.close);

      expect(await queueName(upgraded), 'To sort');
    });

    for (final (version, icon) in [(4, 'help_outline'), (9, 'sell')]) {
      test('v$version -> current gives the queue its person icon', () async {
        final upgraded = openV4WithQueueNamed(
          'Later',
          icon: icon,
          version: version,
        );
        addTearDown(upgraded.close);

        final cats = await upgraded.categoryDao.watchActiveCategories().first;
        expect(
          cats.singleWhere((c) => c.id == DefaultCategoryIds.notSortedYet).icon,
          'person',
        );
      });
    }

    test('v4 -> v5 keeps a queue name the user changed', () async {
      final upgraded = openV4WithQueueNamed('Later');
      addTearDown(upgraded.close);

      expect(await queueName(upgraded), 'Later');
    });

    test('v3 -> v4 updates untouched v3 default category colours and preserves user-picked ones', () async {
      final upgraded = WallyDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE categories (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                slug TEXT NOT NULL,
                icon TEXT NOT NULL,
                color_hex TEXT NOT NULL,
                kind TEXT NOT NULL,
                exclude_from_totals INTEGER NOT NULL DEFAULT 0,
                is_default INTEGER NOT NULL DEFAULT 0,
                sort_order INTEGER NOT NULL DEFAULT 0,
                deleted_at INTEGER NULL
              )
            ''');
            const rows = [
              // User customised Food & Market colour before v4 -> must stay #64748B.
              (
                DefaultCategoryIds.foodMarket,
                'Food & Market',
                'food_market',
                '#64748B',
                1,
              ),
              // Remaining v3 default seeds -> must upgrade to v4 palette.
              (
                DefaultCategoryIds.transportFuel,
                'Transport & Fuel',
                'transport_fuel',
                '#3B82F6',
                2,
              ),
              (
                DefaultCategoryIds.utilitiesBills,
                'Utilities & Bills',
                'utilities_bills',
                '#F59E0B',
                3,
              ),
              (
                DefaultCategoryIds.airtimeData,
                'Airtime & Data',
                'airtime_data',
                '#8B5CF6',
                4,
              ),
              (
                DefaultCategoryIds.healthPharmacy,
                'Health & Pharmacy',
                'health_pharmacy',
                '#EF4444',
                6,
              ),
              (
                DefaultCategoryIds.familyGifts,
                'Family & Gifts',
                'family_gifts',
                '#E11D48',
                10,
              ),
            ];
            for (final (id, name, slug, hex, order) in rows) {
              raw.execute(
                "INSERT INTO categories (id, name, slug, icon, color_hex, kind, "
                "exclude_from_totals, is_default, sort_order) "
                "VALUES (?, ?, ?, 'category', ?, 'spend', 0, 1, ?)",
                [id, name, slug, hex, order],
              );
            }
            raw.userVersion = 3;
          },
        ),
      );
      addTearDown(upgraded.close);

      final cats = await upgraded.categoryDao.watchActiveCategories().first;
      final byId = {for (final c in cats) c.id: c.colorHex};

      expect(byId[DefaultCategoryIds.foodMarket], '#64748B');
      expect(byId[DefaultCategoryIds.transportFuel], '#AA6F00');
      expect(byId[DefaultCategoryIds.utilitiesBills], '#009BCF');
      expect(byId[DefaultCategoryIds.airtimeData], '#703388');
      expect(byId[DefaultCategoryIds.healthPharmacy], '#009159');
      expect(byId[DefaultCategoryIds.familyGifts], '#7E4A00');
      expect(
        (await upgraded.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        upgraded.schemaVersion,
      );
    });

    test('v10 -> current recolours untouched built-ins, never a colour '
        'someone chose', () async {
      const v10Hexes = {
        DefaultCategoryIds.foodMarket: '#044035',
        DefaultCategoryIds.transportFuel: '#F4B942',
        DefaultCategoryIds.utilitiesBills: '#3B8296',
        DefaultCategoryIds.airtimeData: '#8E6BBF',
        DefaultCategoryIds.rentHousing: '#6366F1',
        DefaultCategoryIds.healthPharmacy: '#2F7D6E',
        DefaultCategoryIds.diningOut: '#F97316',
        DefaultCategoryIds.shopping: '#EC4899',
        DefaultCategoryIds.entertainment: '#14B8A6',
        DefaultCategoryIds.familyGifts: '#C9956B',
        DefaultCategoryIds.savingsInvestments: '#059669',
        DefaultCategoryIds.loanRepayments: '#64748B',
        DefaultCategoryIds.cash: '#0D9488',
        DefaultCategoryIds.notSortedYet: '#F59E0B',
      };
      // Cash was repainted Lavender by hand; "mine" is a category of their own
      // on a colour Food & Market used to share.
      final rows = {
        ...v10Hexes,
        DefaultCategoryIds.cash: '#8E6BBF',
        'mine': '#044035',
      };
      final upgraded = WallyDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE categories (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                slug TEXT NOT NULL,
                icon TEXT NOT NULL,
                color_hex TEXT NOT NULL,
                kind TEXT NOT NULL,
                exclude_from_totals INTEGER NOT NULL DEFAULT 0,
                is_default INTEGER NOT NULL DEFAULT 0,
                sort_order INTEGER NOT NULL DEFAULT 0,
                deleted_at INTEGER NULL
              )
            ''');
            for (final MapEntry(key: id, value: hex) in rows.entries) {
              raw.execute(
                'INSERT INTO categories (id, name, slug, icon, color_hex, '
                "kind) VALUES (?, ?, ?, 'category', ?, 'spend')",
                [id, id, id, hex],
              );
            }
            raw.userVersion = 10;
          },
        ),
      );
      addTearDown(upgraded.close);

      final cats = await upgraded.select(upgraded.categories).get();
      final byId = {for (final c in cats) c.id: c.colorHex};
      final seeds = {
        for (final s in defaultCategorySeeds) s.id.value: s.colorHex.value,
      };

      expect(byId['mine'], '#044035');
      expect(byId[DefaultCategoryIds.cash], '#8E6BBF');
      for (final id in v10Hexes.keys) {
        if (id == DefaultCategoryIds.cash) continue;
        expect(byId[id], seeds[id], reason: id);
        expect(byId[id], isNot(v10Hexes[id]), reason: id);
      }
    });

    test('v5 -> current adds notification flags (off) and Wally (shown), and preserves existing app_state', () async {
      final upgraded = WallyDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE app_state (
                id INTEGER NOT NULL,
                onboarding_done INTEGER NOT NULL DEFAULT 0
                  CHECK (onboarding_done IN (0, 1)),
                sms_permission_state TEXT NOT NULL DEFAULT 'notAsked',
                last_inbox_scan_at INTEGER NULL,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                balance_blur INTEGER NOT NULL DEFAULT 0
                  CHECK (balance_blur IN (0, 1)),
                app_lock_enabled INTEGER NOT NULL DEFAULT 0
                  CHECK (app_lock_enabled IN (0, 1)),
                PRIMARY KEY (id)
              )
            ''');
            raw.execute(
              "INSERT INTO app_state (id, onboarding_done, sms_permission_state, "
              "last_inbox_scan_at, theme_mode, balance_blur, app_lock_enabled) "
              "VALUES (1, 1, 'granted', 1700000099000, 'dark', 1, 1)",
            );
            raw.userVersion = 5;
          },
        ),
      );
      addTearDown(upgraded.close);

      final state = await upgraded.appStateDao.getState();
      expect(state.onboardingDone, isTrue);
      expect(state.smsPermissionState, SmsPermissionState.granted);
      expect(state.lastInboxScanAt, 1700000099000);
      expect(state.themeMode, 'dark');
      expect(state.balanceBlur, isTrue);
      expect(state.appLockEnabled, isTrue);
      expect(state.notificationPermissionAsked, isFalse);
      expect(state.notificationSortUsed, isFalse);
      expect(state.showWally, isTrue);
      expect(
        (await upgraded.customSelect('PRAGMA user_version').getSingle())
            .read<int>('user_version'),
        upgraded.schemaVersion,
      );
    });

    for (final from in [6, 7, 11]) {
      test(
        'v$from -> current adds what is missing and keeps app_state',
        () async {
          final upgraded = WallyDatabase(
            NativeDatabase.memory(
              setup: (raw) {
                raw.execute('''
              CREATE TABLE app_state (
                id INTEGER NOT NULL,
                onboarding_done INTEGER NOT NULL DEFAULT 0
                  CHECK (onboarding_done IN (0, 1)),
                sms_permission_state TEXT NOT NULL DEFAULT 'notAsked',
                last_inbox_scan_at INTEGER NULL,
                theme_mode TEXT NOT NULL DEFAULT 'system',
                balance_blur INTEGER NOT NULL DEFAULT 0
                  CHECK (balance_blur IN (0, 1)),
                app_lock_enabled INTEGER NOT NULL DEFAULT 0
                  CHECK (app_lock_enabled IN (0, 1)),
                notification_permission_asked INTEGER NOT NULL DEFAULT 0,
                notification_sort_used INTEGER NOT NULL DEFAULT 0,
                ${from >= 7 ? 'show_wally INTEGER NOT NULL DEFAULT 1,' : ''}
                ${from >= 11 ? "guides_seen TEXT NOT NULL DEFAULT '', hide_top_amount INTEGER NOT NULL DEFAULT 1," : ''}
                PRIMARY KEY (id)
              )
            ''');
                raw.execute(
                  "INSERT INTO app_state (id, onboarding_done, sms_permission_state, "
                  "last_inbox_scan_at, theme_mode, balance_blur, app_lock_enabled) "
                  "VALUES (1, 1, 'granted', 1700000099000, 'dark', 1, 1)",
                );
                raw.execute('UPDATE app_state SET notification_sort_used = 1');
                if (from >= 7) {
                  raw.execute('UPDATE app_state SET show_wally = 0');
                }
                raw.userVersion = from;
              },
            ),
          );
          addTearDown(upgraded.close);

          final state = await upgraded.appStateDao.getState();
          expect(state.onboardingDone, isTrue);
          expect(state.smsPermissionState, SmsPermissionState.granted);
          expect(state.lastInboxScanAt, 1700000099000);
          expect(state.themeMode, 'dark');
          expect(state.balanceBlur, isTrue);
          expect(state.appLockEnabled, isTrue);
          expect(state.notificationPermissionAsked, isFalse);
          expect(state.notificationSortUsed, isTrue);
          expect(state.showWally, from < 7);
          expect(state.dailyReminderEnabled, isFalse);
          expect(state.dailyReminderMinute, 1200);
          expect(state.guidesSeen, isEmpty);
          expect(state.hideTopAmount, isTrue);
          expect(
            (await upgraded.customSelect('PRAGMA user_version').getSingle())
                .read<int>('user_version'),
            upgraded.schemaVersion,
          );
        },
      );
    }
  });
}
