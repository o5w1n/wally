import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/ledger_export_service.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  late WallyDatabase db;
  late LedgerExportService service;
  late Directory tempDir;

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.budgetPlanDao.updatePlan(cycleStartDay: 5, budgetPesewas: 200000);
    tempDir = await Directory.systemTemp.createTemp('wally_export_test_');
    service = LedgerExportService(
      db,
      nowUtc: () => DateTime.utc(2026, 12, 12, 18, 0),
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('buildCsv escapes quotes/commas/newlines, uses exact pesewas, and excludes soft-deleted rows', () async {
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-active',
        provider: 'MANUAL',
        dedupKey: 'manual|t-active',
        direction: Direction.outflow,
        amountPesewas: 3550,
        feePesewas: const Value(50),
        taxPesewas: const Value(0),
        counterpartyName: const Value('Ama, "Shop"'),
        note: const Value('Waakye\nExtra'),
        occurredAt: DateTime.utc(2026, 12, 12, 12, 30).millisecondsSinceEpoch,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.quickLog,
        drawFromCashPool: const Value(true),
        userEdited: const Value(true),
        createdAt: 1797000000000,
        updatedAt: 1797000000000,
      ),
    );
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-deleted',
        provider: 'MANUAL',
        dedupKey: 'manual|t-deleted',
        direction: Direction.outflow,
        amountPesewas: 9999,
        occurredAt: DateTime.utc(2026, 12, 12, 13, 0).millisecondsSinceEpoch,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.manual,
        createdAt: 1797000000000,
        updatedAt: 1797000000000,
        deletedAt: const Value(1797000001000),
      ),
    );

    final csv = await service.buildCsv();
    expect(
      csv,
      contains(
        't-active,2026-12-12 12:30,outflow,manual,GH₵35.50,3550,50,0,,Food & Market,"Ama, ""Shop""",,"Waakye\nExtra",quickLog,true,true',
      ),
    );
    expect(csv, isNot(contains('t-deleted')));

    final csvFile = await service.writeExportFile(
      format: 'csv',
      baseDir: tempDir,
    );
    expect(csvFile.existsSync(), isTrue);
    expect(csvFile.path, endsWith('wally-ledger-2026-12-12.csv'));
    expect(await csvFile.readAsString(), equals(csv));
  });

  test('buildJson produces valid JSON with budget plan, categories, and active transactions', () async {
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-json-1',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|j1',
        type: const Value(TransactionType.transferOut),
        direction: Direction.outflow,
        amountPesewas: 4500,
        occurredAt: DateTime.utc(2026, 12, 11, 9, 0).millisecondsSinceEpoch,
        categoryId: DefaultCategoryIds.notSortedYet,
        source: TxnSource.smsBackfill,
        createdAt: 1797000000000,
        updatedAt: 1797000000000,
      ),
    );

    final jsonFile = await service.writeExportFile(
      format: 'json',
      baseDir: tempDir,
    );
    expect(jsonFile.path, endsWith('wally-ledger-2026-12-12.json'));
    final decoded =
        jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;

    expect(decoded['schema_version'], db.schemaVersion);
    expect(decoded['exported_at_accra'], '2026-12-12 18:00');
    expect(decoded['budget_plan'], {
      'cycle_start_day': 5,
      'budget_pesewas': 200000,
    });
    expect(decoded['categories'] as List, hasLength(17));
    final txns = decoded['transactions'] as List;
    expect(txns, hasLength(1));
    expect((txns.single as Map<String, dynamic>)['amount_pesewas'], 4500);
  });

  test(
    'buildCsv neutralizes spreadsheet formulas in free-text cells only',
    () async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-formula',
          provider: 'MANUAL',
          dedupKey: 'manual|t-formula',
          direction: Direction.outflow,
          amountPesewas: 1000,
          counterpartyName: const Value('=HYPERLINK("http://x","y")'),
          reference: const Value('+233'),
          note: const Value('@lunch'),
          occurredAt: DateTime.utc(2026, 12, 12, 12, 30).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: 1797000000000,
          updatedAt: 1797000000000,
        ),
      );

      final csv = await service.buildCsv();
      final row = csv.split('\n')[1];
      expect(row, contains('"\'=HYPERLINK(""http://x"",""y"")"'));
      expect(row, contains(",'+233,"));
      expect(row, contains(",'@lunch,"));
      expect(row, contains(',1000,'));
    },
  );

  test('clearStaleExports removes only files older than an hour', () async {
    final old = await service.writeExportFile(format: 'csv', baseDir: tempDir);
    final recent = await service.writeExportFile(
      format: 'json',
      baseDir: tempDir,
    );
    final now = DateTime.utc(2026, 12, 12, 18, 0);
    await old.setLastModified(now.subtract(const Duration(minutes: 61)));
    await recent.setLastModified(now.subtract(const Duration(minutes: 59)));

    await service.clearStaleExports(baseDir: tempDir);
    expect(old.existsSync(), isFalse);
    expect(recent.existsSync(), isTrue);

    // Nothing on disk is a no-op.
    await service.clearExports(baseDir: tempDir);
    await service.clearStaleExports(baseDir: tempDir);
  });

  test('clearExports removes every written export file', () async {
    await service.writeExportFile(format: 'csv', baseDir: tempDir);
    await service.writeExportFile(format: 'json', baseDir: tempDir);
    final exportsDir = Directory('${tempDir.path}/exports');
    expect(exportsDir.listSync(), hasLength(2));

    await service.clearExports(baseDir: tempDir);
    expect(exportsDir.existsSync(), isFalse);

    // Clearing again with nothing on disk is a no-op.
    await service.clearExports(baseDir: tempDir);
  });
}
