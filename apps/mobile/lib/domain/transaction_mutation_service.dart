import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:wally_parser/wally_parser.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'dedup_key.dart';
import 'sort_service.dart';

/// Thrown when a cash-pool-funded spend exceeds the remaining Cash pool.
class InsufficientCashPoolException implements Exception {
  final int requestedPesewas;
  final int availablePesewas;

  const InsufficientCashPoolException({
    required this.requestedPesewas,
    required this.availablePesewas,
  });

  @override
  String toString() =>
      'Cash drawdown ($requestedPesewas) exceeds remaining pool ($availablePesewas).';
}

/// Thrown when a message left Unrecognised while the user was recording it,
/// so saving would count it twice.
class MessageAlreadyReadException implements Exception {
  const MessageAlreadyReadException();
}

/// Handles creating quick-log / manual transactions and editing existing ones.
class TransactionMutationService {
  final WallyDatabase db;
  final int Function() _nowUtcMs;
  final String Function() _generateId;

  TransactionMutationService(
    this.db, {
    int Function()? nowUtcMs,
    String Function()? generateId,
  })  : _nowUtcMs =
            nowUtcMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch),
        _generateId = generateId ?? (() => const Uuid().v7());

  Future<String> createManualOrQuickLog({
    required int amountPesewas,
    required Direction direction,
    required String categoryId,
    required int occurredAtUtcMs,
    String? note,
    required bool drawFromCashPool,
    required TxnSource source,
  }) async {
    if (amountPesewas <= 0) {
      throw ArgumentError.value(
        amountPesewas,
        'amountPesewas',
        'Amount must be positive.',
      );
    }
    if (source != TxnSource.quickLog && source != TxnSource.manual) {
      throw ArgumentError.value(
        source,
        'source',
        'Manual entries must use quickLog or manual source.',
      );
    }
    if (drawFromCashPool && direction != Direction.outflow) {
      throw ArgumentError('Only outgoing expenses can draw from cash pool.');
    }

    return db.transaction(() async {
      if (drawFromCashPool) {
        final pool =
            await db.transactionDao.computeLifetimeCashPoolRemaining();
        if (amountPesewas > pool) {
          throw InsufficientCashPoolException(
            requestedPesewas: amountPesewas,
            availablePesewas: pool,
          );
        }
      }

      final id = _generateId();
      final now = _nowUtcMs();
      final cleanedNote = note?.trim();

      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: id,
          provider: 'MANUAL',
          dedupKey: 'manual|$id',
          type: const Value(null),
          direction: direction,
          amountPesewas: amountPesewas,
          occurredAt: occurredAtUtcMs,
          categoryId: categoryId,
          note: Value(
            cleanedNote == null || cleanedNote.isEmpty ? null : cleanedNote,
          ),
          source: source,
          drawFromCashPool: Value(drawFromCashPool),
          userEdited: const Value(true),
          editedAt: Value(now),
          createdAt: now,
          updatedAt: now,
        ),
      );

      return id;
    });
  }

  /// Records an unread MoMo message as one ledger entry, using what the user
  /// confirmed. The message is linked to the entry, so no later parser or
  /// inbox scan can count it again.
  Future<RecordMessageUndoToken> recordMessage({
    required String rawId,
    required int amountPesewas,
    required Direction direction,
    required String categoryId,
    required int occurredAtUtcMs,
    String? note,
  }) {
    if (amountPesewas <= 0) {
      throw ArgumentError.value(
        amountPesewas,
        'amountPesewas',
        'Amount must be positive.',
      );
    }

    return db.transaction(() async {
      final raw = await db.rawMessageDao.findById(rawId);
      if (raw == null || raw.parseStatus != ParseStatus.unrecognised) {
        throw const MessageAlreadyReadException();
      }

      final id = _generateId();
      final now = _nowUtcMs();
      final cleanedNote = note?.trim();
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: id,
          provider: 'MTN_MOMO',
          dedupKey: DedupKey.forManual(id),
          direction: direction,
          amountPesewas: amountPesewas,
          occurredAt: occurredAtUtcMs,
          categoryId: categoryId,
          note: Value(
            cleanedNote == null || cleanedNote.isEmpty ? null : cleanedNote,
          ),
          source: TxnSource.manual,
          userEdited: const Value(true),
          editedAt: Value(now),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.rawMessageDao.updateParseOutcome(
        raw.id,
        status: ParseStatus.parsed,
        parserVersion: raw.parserVersion,
        transactionId: id,
      );
      return RecordMessageUndoToken(
        rawId: raw.id,
        txnId: id,
        expectedUpdatedAt: now,
      );
    });
  }

  Future<void> updateTransaction({
    required String id,
    required int amountPesewas,
    required Direction direction,
    required String categoryId,
    required int occurredAtUtcMs,
    String? note,
    required bool drawFromCashPool,
  }) async {
    if (amountPesewas <= 0) {
      throw ArgumentError.value(
        amountPesewas,
        'amountPesewas',
        'Amount must be positive.',
      );
    }
    if (drawFromCashPool && direction != Direction.outflow) {
      throw ArgumentError('Only outgoing expenses can draw from cash pool.');
    }

    await db.transaction(() async {
      final existing = await db.transactionDao.findById(id);
      if (existing == null || existing.deletedAt != null) {
        throw StateError('Transaction $id not found or deleted.');
      }

      if (drawFromCashPool) {
        final basePool =
            await db.transactionDao.computeLifetimeCashPoolRemaining();
        final effectiveAvailable = existing.drawFromCashPool
            ? basePool + existing.amountPesewas
            : basePool;
        if (amountPesewas > effectiveAvailable) {
          throw InsufficientCashPoolException(
            requestedPesewas: amountPesewas,
            availablePesewas: effectiveAvailable,
          );
        }
      }

      final now = _nowUtcMs();
      final cleanedNote = note?.trim();

      await (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          amountPesewas: Value(amountPesewas),
          direction: Value(direction),
          categoryId: Value(categoryId),
          occurredAt: Value(occurredAtUtcMs),
          note: Value(
            cleanedNote == null || cleanedNote.isEmpty ? null : cleanedNote,
          ),
          drawFromCashPool: Value(drawFromCashPool),
          userEdited: const Value(true),
          editedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    });
  }
}
