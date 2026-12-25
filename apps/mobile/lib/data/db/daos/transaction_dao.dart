import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../../domain/categoriser.dart';
import '../tables.dart';
import '../wally_database.dart';

part 'transaction_dao.g.dart';

/// Joined ledger transaction row paired with its active [Category].
class TransactionWithCategory {
  final Transaction transaction;
  final Category category;

  const TransactionWithCategory({
    required this.transaction,
    required this.category,
  });
}

@DriftAccessor(tables: [Transactions, Categories])
class TransactionDao extends DatabaseAccessor<WallyDatabase>
    with _$TransactionDaoMixin {
  TransactionDao(super.db);

  Future<Transaction?> findById(String id) {
    return (select(transactions)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// The To sort queue, newest first.
  Future<List<Transaction>> listInCategory(String categoryId) {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull() & t.categoryId.equals(categoryId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Stream<Transaction?> watchById(String id) {
    return (select(transactions)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<Transaction?> findByDedupKey(String dedupKey) {
    return (select(transactions)..where((t) => t.dedupKey.equals(dedupKey)))
        .getSingleOrNull();
  }

  /// Whether the user typed in an entry for the same money close to
  /// [occurredAtUtcMs]. Entries recorded from a MoMo message don't count:
  /// they belong to that message.
  Future<bool> hasHandLoggedMatch({
    required int amountPesewas,
    required Direction direction,
    required int occurredAtUtcMs,
    required Duration within,
  }) async {
    final match =
        await (select(transactions)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    t.provider.equals('MANUAL') &
                    t.amountPesewas.equals(amountPesewas) &
                    t.direction.equalsValue(direction) &
                    t.occurredAt.isBetweenValues(
                      occurredAtUtcMs - within.inMilliseconds,
                      occurredAtUtcMs + within.inMilliseconds,
                    ),
              )
              ..limit(1))
            .getSingleOrNull();
    return match != null;
  }

  Future<void> insertTransaction(TransactionsCompanion row) {
    return into(transactions).insert(row);
  }

  /// Updates parser-derived fields on [id], never overwriting rows where
  /// `user_edited` is already `true`.
  Future<void> updateParsedFields(String id, TransactionsCompanion fields) {
    return (update(transactions)
          ..where((t) => t.id.equals(id) & t.userEdited.equals(false)))
        .write(fields);
  }

  Stream<List<TransactionWithCategory>> watchActiveTransactionsNewestFirst() {
    final query = select(transactions).join([
      innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(transactions.deletedAt.isNull())
      ..orderBy([
        OrderingTerm.desc(transactions.occurredAt),
        OrderingTerm.desc(transactions.createdAt),
      ]);

    return query.watch().map(_mapJoinedRows);
  }

  Stream<List<TransactionWithCategory>> watchActiveInRange(
    int startUtcMs,
    int endUtcMs,
  ) {
    return _activeInRangeQuery(startUtcMs, endUtcMs)
        .watch()
        .map(_mapJoinedRows);
  }

  Future<List<TransactionWithCategory>> listActiveInRange(
    int startUtcMs,
    int endUtcMs,
  ) async {
    final rows = await _activeInRangeQuery(startUtcMs, endUtcMs).get();
    return _mapJoinedRows(rows);
  }

  JoinedSelectStatement<HasResultSet, dynamic> _activeInRangeQuery(
    int startUtcMs,
    int endUtcMs,
  ) {
    return select(transactions).join([
      innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(
        transactions.deletedAt.isNull() &
            transactions.occurredAt.isBiggerOrEqualValue(startUtcMs) &
            transactions.occurredAt.isSmallerThanValue(endUtcMs),
      )
      ..orderBy([
        OrderingTerm.desc(transactions.occurredAt),
        OrderingTerm.desc(transactions.createdAt),
      ]);
  }

  List<TransactionWithCategory> _mapJoinedRows(List<TypedResult> rows) {
    return rows
        .map(
          (row) => TransactionWithCategory(
            transaction: row.readTable(transactions),
            category: row.readTable(categories),
          ),
        )
        .toList();
  }

  Stream<Transaction?> watchLatestBalanceSnapshot() {
    return (select(transactions)
          ..where(
            (t) =>
                t.deletedAt.isNull() & t.balanceAfterPesewas.isNotNull(),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<int> watchLifetimeCashPoolRemaining() {
    final query = select(transactions).join([
      innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(
        transactions.deletedAt.isNull() &
            (categories.kind.equalsValue(CategoryKind.cash) |
                transactions.drawFromCashPool.equals(true)),
      );
    return query.watch().map(_computeCashPoolFromJoined);
  }

  Future<int> computeLifetimeCashPoolRemaining() async {
    final query = select(transactions).join([
      innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(
        transactions.deletedAt.isNull() &
            (categories.kind.equalsValue(CategoryKind.cash) |
                transactions.drawFromCashPool.equals(true)),
      );
    final rows = await query.get();
    return _computeCashPoolFromJoined(rows);
  }

  /// Withdrawals less cash spent and cash deposited back. A deposit only uses
  /// up cash on hand at that moment: depositing cash that never came from a
  /// withdrawal must not cancel a later one.
  int _computeCashPoolFromJoined(List<TypedResult> rows) {
    final entries = [
      for (final row in rows)
        (txn: row.readTable(transactions), cat: row.readTable(categories)),
    ]..sort((a, b) {
        final byTime = a.txn.occurredAt.compareTo(b.txn.occurredAt);
        return byTime != 0
            ? byTime
            : a.txn.createdAt.compareTo(b.txn.createdAt);
      });

    var pool = 0;
    for (final (:txn, :cat) in entries) {
      if (cat.kind == CategoryKind.cash) {
        pool += switch (txn.direction) {
          Direction.outflow => txn.amountPesewas,
          Direction.inflow => -math.min(txn.amountPesewas, math.max(0, pool)),
        };
      }
      if (txn.drawFromCashPool) {
        pool -= txn.amountPesewas;
      }
    }
    return math.max(0, pool);
  }

  /// Money sent that Wally filed by itself and that carries a reference.
  Future<List<Transaction>> listUneditedSendsWithReference() {
    return (select(transactions)..where(
          (t) =>
              t.deletedAt.isNull() &
              t.userEdited.equals(false) &
              t.direction.equalsValue(Direction.outflow) &
              t.reference.isNotNull(),
        ))
        .get();
  }

  Future<List<Transaction>> listUneditedForCounterparty({
    String? counterpartyId,
    String? counterpartyName,
    String? excludeTxnId,
  }) async {
    final normId = Categoriser.normalizeId(counterpartyId);
    final normName = Categoriser.normalizeName(counterpartyName);
    if (normId == null && normName == null) {
      return const [];
    }

    final candidates = await (select(transactions)
          ..where(
            (t) => t.deletedAt.isNull() & t.userEdited.equals(false),
          ))
        .get();

    return candidates.where((txn) {
      if (excludeTxnId != null && txn.id == excludeTxnId) {
        return false;
      }
      if (normId != null) {
        return Categoriser.normalizeId(txn.counterpartyId) == normId;
      }
      return Categoriser.normalizeName(txn.counterpartyName) == normName;
    }).toList();
  }

  Future<String?> lastUsedCategoryForCounterparty({
    String? counterpartyId,
    String? counterpartyName,
    required String excludeCategoryId,
  }) async {
    final normId = Categoriser.normalizeId(counterpartyId);
    final normName = Categoriser.normalizeName(counterpartyName);
    if (normId == null && normName == null) {
      return null;
    }

    final candidates = await (select(transactions)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.categoryId.isNotValue(excludeCategoryId),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.editedAt),
            (t) => OrderingTerm.desc(t.occurredAt),
          ]))
        .get();

    for (final txn in candidates) {
      if (normId != null &&
          Categoriser.normalizeId(txn.counterpartyId) == normId) {
        return txn.categoryId;
      }
      if (normName != null &&
          Categoriser.normalizeName(txn.counterpartyName) == normName) {
        return txn.categoryId;
      }
    }
    return null;
  }

  /// Spend categories the user picks most often for sends. Rows Wally filed
  /// by itself (airtime, bills) say nothing about a person, so they don't count.
  Future<List<String>> topUserSortedCategoryIds({
    required int limit,
    required String excludeCategoryId,
  }) async {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([transactions.categoryId, countExp])
      ..join([
        innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
      ])
      ..where(
        transactions.deletedAt.isNull() &
            categories.deletedAt.isNull() &
            transactions.type.equalsValue(TransactionType.transferOut) &
            transactions.userEdited.equals(true) &
            categories.kind.equalsValue(CategoryKind.spend) &
            transactions.categoryId.isNotValue(excludeCategoryId),
      )
      ..groupBy([transactions.categoryId])
      ..orderBy([OrderingTerm.desc(countExp)])
      ..limit(limit);

    final rows = await query.get();
    return rows
        .map((r) => r.read(transactions.categoryId))
        .whereType<String>()
        .toList();
  }

  Stream<int> watchCountInNotSortedYet() {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..join([
        innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
      ])
      ..where(
        transactions.deletedAt.isNull() &
            categories.deletedAt.isNull() &
            categories.slug.equals('not_sorted_yet'),
      );
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Stream<int> watchActiveCount() {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(transactions.deletedAt.isNull());
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }
}
