import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:wally_parser/wally_parser.dart';

import '../core/accra_time.dart';
import '../data/db/wally_database.dart';

/// Exports active ledger data to RFC 4180 CSV or structured JSON for user sharing (FR-18, NFR-SC-05).
class LedgerExportService {
  final WallyDatabase db;
  final DateTime Function() _nowUtc;
  final Directory? defaultExportDir;

  LedgerExportService(
    this.db, {
    DateTime Function()? nowUtc,
    this.defaultExportDir,
  }) : _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  Future<List<TransactionWithCategory>> _fetchActiveTransactions() async {
    final query = db.select(db.transactions).join([
      innerJoin(
        db.categories,
        db.categories.id.equalsExp(db.transactions.categoryId),
      ),
    ])
      ..where(db.transactions.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(db.transactions.occurredAt),
        OrderingTerm.desc(db.transactions.createdAt),
      ]);

    final rows = await query.get();
    return rows
        .map(
          (row) => TransactionWithCategory(
            transaction: row.readTable(db.transactions),
            category: row.readTable(db.categories),
          ),
        )
        .toList();
  }

  /// Builds an RFC 4180 CSV string with exact integer pesewas and `Africa/Accra` timestamps.
  Future<String> buildCsv() async {
    final rows = await _fetchActiveTransactions();
    final buffer = StringBuffer();
    buffer.writeln(
      'id,occurred_at_accra,direction,type,amount_ghs,amount_pesewas,'
      'fee_pesewas,tax_pesewas,balance_after_pesewas,category,'
      'counterparty_name,reference,note,source,draw_from_cash_pool,user_edited',
    );

    for (final row in rows) {
      final txn = row.transaction;
      final cat = row.category;
      final fields = <String>[
        txn.id,
        AccraTime.formatDateTime(txn.occurredAt),
        txn.direction.name,
        txn.type?.name ?? 'manual',
        Money.formatGhs(txn.amountPesewas),
        txn.amountPesewas.toString(),
        txn.feePesewas.toString(),
        txn.taxPesewas.toString(),
        txn.balanceAfterPesewas?.toString() ?? '',
        _neutralizeFormula(cat.name),
        _neutralizeFormula(txn.counterpartyName ?? ''),
        _neutralizeFormula(txn.reference ?? ''),
        _neutralizeFormula(txn.note ?? ''),
        txn.source.name,
        txn.drawFromCashPool.toString(),
        txn.userEdited.toString(),
      ];
      buffer.writeln(fields.map(_escapeCsv).join(','));
    }

    return buffer.toString();
  }

  /// Builds a pretty-printed JSON backup of active budget, categories, and transactions.
  Future<String> buildJson() async {
    final rows = await _fetchActiveTransactions();
    final categories = await db.categoryDao.listActiveCategories();
    final plan = await db.budgetPlanDao.getPlan();
    final exportedAt = _nowUtc().millisecondsSinceEpoch;

    final payload = <String, Object?>{
      'schema_version': db.schemaVersion,
      'exported_at_accra': AccraTime.formatDateTime(exportedAt),
      'budget_plan': <String, Object?>{
        'cycle_start_day': plan.cycleStartDay,
        'budget_pesewas': plan.budgetPesewas,
      },
      'categories': [
        for (final cat in categories)
          <String, Object?>{
            'id': cat.id,
            'name': cat.name,
            'slug': cat.slug,
            'kind': cat.kind.name,
            'color_hex': cat.colorHex,
            'exclude_from_totals': cat.excludeFromTotals,
            'is_default': cat.isDefault,
          },
      ],
      'transactions': [
        for (final row in rows)
          <String, Object?>{
            'id': row.transaction.id,
            'occurred_at_accra':
                AccraTime.formatDateTime(row.transaction.occurredAt),
            'occurred_at_utc_ms': row.transaction.occurredAt,
            'direction': row.transaction.direction.name,
            'type': row.transaction.type?.name ?? 'manual',
            'amount_pesewas': row.transaction.amountPesewas,
            'amount_ghs': Money.formatGhs(row.transaction.amountPesewas),
            'fee_pesewas': row.transaction.feePesewas,
            'tax_pesewas': row.transaction.taxPesewas,
            'balance_after_pesewas': row.transaction.balanceAfterPesewas,
            'category_id': row.category.id,
            'category_slug': row.category.slug,
            'category_name': row.category.name,
            'counterparty_name': row.transaction.counterpartyName,
            'counterparty_id': row.transaction.counterpartyId,
            'reference': row.transaction.reference,
            'note': row.transaction.note,
            'source': row.transaction.source.name,
            'draw_from_cash_pool': row.transaction.drawFromCashPool,
            'user_edited': row.transaction.userEdited,
          },
      ],
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Writes a CSV or JSON export file into `<baseDir>/exports/` for sharing.
  Future<File> writeExportFile({
    required String format,
    Directory? baseDir,
  }) async {
    final normalizedFormat = format.trim().toLowerCase();
    if (normalizedFormat != 'csv' && normalizedFormat != 'json') {
      throw ArgumentError.value(format, 'format', 'Must be csv or json.');
    }
    final content =
        normalizedFormat == 'csv' ? await buildCsv() : await buildJson();
    final exportsDir = await _exportsDir(baseDir);
    await exportsDir.create(recursive: true);

    final dayTag = AccraTime.accraDayKey(_nowUtc().millisecondsSinceEpoch);
    final file = File(p.join(exportsDir.path, 'wally-ledger-$dayTag.$normalizedFormat'));
    await file.writeAsString(content, flush: true);
    return file;
  }

  /// Deletes every previously written export file (Delete all data, REV-3).
  Future<void> clearExports({Directory? baseDir}) async {
    final exportsDir = await _exportsDir(baseDir);
    if (await exportsDir.exists()) {
      await exportsDir.delete(recursive: true);
    }
  }

  /// Deletes export files older than an hour. Newer ones stay, because the app
  /// they were shared to may still be reading them.
  Future<void> clearStaleExports({Directory? baseDir}) async {
    final exportsDir = await _exportsDir(baseDir);
    if (!await exportsDir.exists()) return;
    final cutoff = _nowUtc().subtract(const Duration(hours: 1));
    await for (final entry in exportsDir.list()) {
      if (entry is File && (await entry.lastModified()).isBefore(cutoff)) {
        await entry.delete();
      }
    }
  }

  Future<Directory> _exportsDir(Directory? baseDir) async {
    final root = baseDir ?? defaultExportDir ?? await getTemporaryDirectory();
    return Directory(p.join(root.path, 'exports'));
  }

  static const _formulaTriggers = {'=', '+', '-', '@', '\t', '\r'};

  /// Free-text cells come from SMS names and user notes; a leading formula
  /// character would execute when the CSV is opened in a spreadsheet.
  static String _neutralizeFormula(String value) {
    if (value.isEmpty || !_formulaTriggers.contains(value[0])) return value;
    return "'$value";
  }

  static String _escapeCsv(String value) {
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
