import 'package:drift/drift.dart';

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

  Future<Transaction?> findByDedupKey(String dedupKey) {
    return (select(transactions)..where((t) => t.dedupKey.equals(dedupKey)))
        .getSingleOrNull();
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

    return query.watch().map(
          (rows) => rows
              .map(
                (row) => TransactionWithCategory(
                  transaction: row.readTable(transactions),
                  category: row.readTable(categories),
                ),
              )
              .toList(),
        );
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
