import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:wally_parser/wally_parser.dart';

import '../data/db/default_categories.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import 'categoriser.dart';

/// Prior row state captured for stale-checked Undo (Contract 5.5, REV-1/REV-2).
class PriorTxnSnapshot {
  final String id;
  final String priorCategoryId;
  final bool priorUserEdited;
  final int? priorEditedAt;
  final int priorUpdatedAt;
  final int expectedUpdatedAt;

  const PriorTxnSnapshot({
    required this.id,
    required this.priorCategoryId,
    required this.priorUserEdited,
    required this.priorEditedAt,
    required this.priorUpdatedAt,
    required this.expectedUpdatedAt,
  });
}

/// Token returned by reversible mutations to restore exact prior state.
sealed class UndoToken {
  const UndoToken();
}

class SortUndoToken extends UndoToken {
  final List<PriorTxnSnapshot> snapshots;
  final String? createdRuleId;
  final List<String> restoredRuleIds;

  /// How many past sends went where their own reference said, not to the
  /// category the rule is for.
  final int movedByReference;

  const SortUndoToken({
    required this.snapshots,
    this.createdRuleId,
    this.restoredRuleIds = const [],
    this.movedByReference = 0,
  });
}

class SoftDeleteUndoToken extends UndoToken {
  final String txnId;
  final int? priorDeletedAt;
  final int priorUpdatedAt;
  final int expectedUpdatedAt;

  const SoftDeleteUndoToken({
    required this.txnId,
    required this.priorDeletedAt,
    required this.priorUpdatedAt,
    required this.expectedUpdatedAt,
  });
}

class DismissRawUndoToken extends UndoToken {
  /// The messages that were dismissed.
  final List<String> rawIds;

  const DismissRawUndoToken(this.rawIds);
}

/// Reverses recording an unread message by hand.
class RecordMessageUndoToken extends UndoToken {
  final String rawId;
  final String txnId;
  final int expectedUpdatedAt;

  const RecordMessageUndoToken({
    required this.rawId,
    required this.txnId,
    required this.expectedUpdatedAt,
  });
}

/// Reverses deleting a category.
class DeleteCategoryUndoToken extends UndoToken {
  final String categoryId;
  final int deletedAt;

  /// The "Always" rules that went with it.
  final List<String> ruleIds;

  const DeleteCategoryUndoToken({
    required this.categoryId,
    required this.deletedAt,
    required this.ruleIds,
  });
}

/// Outcome of executing [SortService.undo].
enum UndoResult {
  applied,
  stale,
}

/// Handles To Sort triage, counterparty rules, soft deletes, unrecognised dismissals,
/// and stale-safe 5-second Undo (Contract 5.5, FR-09, FR-11, FR-16).
class SortService {
  final WallyDatabase db;
  final int Function() _nowUtcMs;
  final String Function() _generateId;

  SortService(
    this.db, {
    int Function()? nowUtcMs,
    String Function()? generateId,
  })  : _nowUtcMs =
            nowUtcMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch),
        _generateId = generateId ?? (() => const Uuid().v7());

  /// Returns how many other active, unedited transactions share [txn]'s counterparty.
  Future<int> countUneditedForCounterparty(Transaction txn) async {
    final normId = Categoriser.normalizeId(txn.counterpartyId);
    final normName = Categoriser.normalizeName(txn.counterpartyName);
    if (normId == null && normName == null) return 0;

    final matches = await db.transactionDao.listUneditedForCounterparty(
      counterpartyId: normId,
      counterpartyName: normId == null ? normName : null,
      excludeTxnId: txn.id,
    );
    return matches.length;
  }

  /// Good first guesses for a send when nothing better is known.
  static const List<String> _starterCategoryIds = [
    DefaultCategoryIds.foodMarket,
    DefaultCategoryIds.familyGifts,
    DefaultCategoryIds.transportFuel,
  ];

  /// Returns up to 3 suggested category IDs (spec §7.5), strongest evidence
  /// first: this counterparty's last category, a word in the MoMo reference,
  /// the categories the user sorts sends into, then common ones.
  Future<List<String>> suggestedCategoryIds(Transaction txn) async {
    final active = {
      for (final c in await db.categoryDao.listActiveCategories()) c.id: c,
    };
    final lastUsed = await db.transactionDao.lastUsedCategoryForCounterparty(
      counterpartyId: txn.counterpartyId,
      counterpartyName: txn.counterpartyName,
      excludeCategoryId: DefaultCategoryIds.notSortedYet,
    );
    // The guesses below are all about spending.
    final isOutflow = txn.direction == Direction.outflow;
    final referenceSlug = QuickLogParser.parse(
      txn.reference ?? '',
    ).categorySlug;

    final guesses = <String?>[
      lastUsed,
      if (isOutflow) ...[
        active.values
            .where(
              (c) => c.slug == referenceSlug && c.kind == CategoryKind.spend,
            )
            .firstOrNull
            ?.id,
        ...await db.transactionDao.topUserSortedCategoryIds(
          limit: 3,
          excludeCategoryId: DefaultCategoryIds.notSortedYet,
        ),
        ..._starterCategoryIds,
      ],
    ];
    return guesses
        .whereType<String>()
        .where(active.containsKey)
        .toSet()
        .take(3)
        .toList();
  }

  /// Sorts or recategorises [txnId] into [categoryId], optionally saving a counterparty rule
  /// and recategorising all matching unedited past transactions as one undoable batch.
  Future<SortUndoToken> sort(
    String txnId,
    String categoryId, {
    bool saveRule = false,
  }) {
    return db.transaction(() async {
      final txn = await db.transactionDao.findById(txnId);
      if (txn == null || txn.deletedAt != null) {
        throw StateError('Transaction $txnId not found or deleted.');
      }

      final now = _nowUtcMs();
      final snapshots = <PriorTxnSnapshot>[
        PriorTxnSnapshot(
          id: txn.id,
          priorCategoryId: txn.categoryId,
          priorUserEdited: txn.userEdited,
          priorEditedAt: txn.editedAt,
          priorUpdatedAt: txn.updatedAt,
          expectedUpdatedAt: now,
        ),
      ];

      await (db.update(db.transactions)..where((t) => t.id.equals(txn.id)))
          .write(
        TransactionsCompanion(
          categoryId: Value(categoryId),
          userEdited: const Value(true),
          editedAt: Value(now),
          updatedAt: Value(now),
        ),
      );

      if (!saveRule) {
        return SortUndoToken(snapshots: snapshots);
      }

      final ruleSpec = _ruleSpecFor(txn);
      if (ruleSpec == null) {
        return SortUndoToken(snapshots: snapshots);
      }

      final ruleBatch = await _createRuleAndRecategoriseBatch(
        txn: txn,
        categoryId: categoryId,
        ruleSpec: ruleSpec,
        now: now,
      );

      return SortUndoToken(
        snapshots: [...snapshots, ...ruleBatch.snapshots],
        createdRuleId: ruleBatch.createdRuleId,
        restoredRuleIds: ruleBatch.restoredRuleIds,
        movedByReference: ruleBatch.movedByReference,
      );
    });
  }

  /// Saves a counterparty rule and recategorises past unedited sends after [txnId]
  /// was just sorted by [baseToken], merging both into one combined [SortUndoToken].
  Future<SortUndoToken> saveRuleAfterSort({
    required SortUndoToken baseToken,
    required String txnId,
    required String categoryId,
  }) {
    return db.transaction(() async {
      final txn = await db.transactionDao.findById(txnId);
      if (txn == null || txn.deletedAt != null) {
        throw StateError('Transaction $txnId not found or deleted.');
      }
      final ruleSpec = _ruleSpecFor(txn);
      if (ruleSpec == null) {
        return baseToken;
      }

      final now = _nowUtcMs();
      final ruleBatch = await _createRuleAndRecategoriseBatch(
        txn: txn,
        categoryId: categoryId,
        ruleSpec: ruleSpec,
        now: now,
      );

      return SortUndoToken(
        snapshots: [...baseToken.snapshots, ...ruleBatch.snapshots],
        createdRuleId: ruleBatch.createdRuleId,
        restoredRuleIds: [
          ...baseToken.restoredRuleIds,
          ...ruleBatch.restoredRuleIds,
        ],
        movedByReference: ruleBatch.movedByReference,
      );
    });
  }

  Future<SortUndoToken> recategorise(String txnId, String categoryId) {
    return sort(txnId, categoryId, saveRule: false);
  }

  Future<SoftDeleteUndoToken> softDelete(String txnId) {
    return db.transaction(() async {
      final txn = await db.transactionDao.findById(txnId);
      if (txn == null || txn.deletedAt != null) {
        throw StateError('Transaction $txnId not found or already deleted.');
      }

      final now = _nowUtcMs();
      await (db.update(db.transactions)..where((t) => t.id.equals(txn.id)))
          .write(
        TransactionsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );

      return SoftDeleteUndoToken(
        txnId: txn.id,
        priorDeletedAt: txn.deletedAt,
        priorUpdatedAt: txn.updatedAt,
        expectedUpdatedAt: now,
      );
    });
  }

  /// Takes [rawIds] off the Unrecognised list. One that was recorded or read
  /// in the meantime is left alone.
  Future<DismissRawUndoToken> dismissUnrecognised(Iterable<String> rawIds) {
    return db.transaction(() async {
      final dismissed = <String>[];
      for (final id in rawIds) {
        final raw = await db.rawMessageDao.findById(id);
        if (raw?.parseStatus != ParseStatus.unrecognised) continue;
        await db.rawMessageDao.updateStatus(id, ParseStatus.dismissed);
        dismissed.add(id);
      }
      return DismissRawUndoToken(dismissed);
    });
  }

  /// Takes a category off every list, with the "Always" rules that file into
  /// it, or new payments would keep landing somewhere the user can't pick.
  /// Payments already in it stay there.
  Future<DeleteCategoryUndoToken> deleteCategory(String categoryId) {
    if (DefaultCategoryIds.protected.contains(categoryId)) {
      throw StateError('Category $categoryId cannot be deleted.');
    }
    return db.transaction(() async {
      final now = _nowUtcMs();
      final ruleIds = [
        for (final rule in await db.categoryDao.listActiveRules())
          if (rule.categoryId == categoryId) rule.id,
      ];
      for (final id in ruleIds) {
        await db.categoryDao.softDeleteRule(id, now);
      }
      await db.categoryDao.softDeleteCategory(categoryId, now);
      return DeleteCategoryUndoToken(
        categoryId: categoryId,
        deletedAt: now,
        ruleIds: ruleIds,
      );
    });
  }

  /// Reverts [token] atomically if every touched row still matches its expected state.
  /// Returns [UndoResult.stale] with zero writes if any row changed since [token] was issued.
  Future<UndoResult> undo(UndoToken token) {
    return db.transaction(() async {
      switch (token) {
        case SortUndoToken():
          return _undoSort(token);
        case SoftDeleteUndoToken():
          return _undoSoftDelete(token);
        case DismissRawUndoToken():
          return _undoDismissRaw(token);
        case RecordMessageUndoToken():
          return _undoRecordMessage(token);
        case DeleteCategoryUndoToken():
          return _undoDeleteCategory(token);
      }
    });
  }

  Future<UndoResult> _undoSort(SortUndoToken token) async {
    for (final snap in token.snapshots) {
      final current = await db.transactionDao.findById(snap.id);
      if (current == null || current.updatedAt != snap.expectedUpdatedAt) {
        return UndoResult.stale;
      }
    }

    final createdRuleId = token.createdRuleId;
    if (createdRuleId != null) {
      final rule = await (db.select(db.categoryRules)
            ..where((r) => r.id.equals(createdRuleId)))
          .getSingleOrNull();
      if (rule == null || rule.deletedAt != null) {
        return UndoResult.stale;
      }
    }

    for (final snap in token.snapshots) {
      await (db.update(db.transactions)..where((t) => t.id.equals(snap.id)))
          .write(
        TransactionsCompanion(
          categoryId: Value(snap.priorCategoryId),
          userEdited: Value(snap.priorUserEdited),
          editedAt: Value(snap.priorEditedAt),
          updatedAt: Value(snap.priorUpdatedAt),
        ),
      );
    }

    if (createdRuleId != null) {
      await db.categoryDao.softDeleteRule(createdRuleId, _nowUtcMs());
    }
    for (final oldRuleId in token.restoredRuleIds) {
      await db.categoryDao.restoreRule(oldRuleId);
    }

    return UndoResult.applied;
  }

  Future<UndoResult> _undoSoftDelete(SoftDeleteUndoToken token) async {
    final current = await db.transactionDao.findById(token.txnId);
    if (current == null ||
        current.deletedAt == null ||
        current.updatedAt != token.expectedUpdatedAt) {
      return UndoResult.stale;
    }

    await (db.update(db.transactions)..where((t) => t.id.equals(token.txnId)))
        .write(
      TransactionsCompanion(
        deletedAt: Value(token.priorDeletedAt),
        updatedAt: Value(token.priorUpdatedAt),
      ),
    );
    return UndoResult.applied;
  }

  Future<UndoResult> _undoDismissRaw(DismissRawUndoToken token) async {
    for (final id in token.rawIds) {
      final current = await db.rawMessageDao.findById(id);
      if (current?.parseStatus != ParseStatus.dismissed) {
        return UndoResult.stale;
      }
    }

    for (final id in token.rawIds) {
      await db.rawMessageDao.updateStatus(id, ParseStatus.unrecognised);
    }
    return UndoResult.applied;
  }

  Future<UndoResult> _undoDeleteCategory(DeleteCategoryUndoToken token) async {
    final category = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(token.categoryId))).getSingleOrNull();
    if (category?.deletedAt != token.deletedAt) return UndoResult.stale;

    await db.categoryDao.updateCategory(
      token.categoryId,
      const CategoriesCompanion(deletedAt: Value(null)),
    );
    for (final id in token.ruleIds) {
      await db.categoryDao.restoreRule(id);
    }
    return UndoResult.applied;
  }

  Future<UndoResult> _undoRecordMessage(RecordMessageUndoToken token) async {
    final txn = await db.transactionDao.findById(token.txnId);
    final raw = await db.rawMessageDao.findById(token.rawId);
    if (txn == null ||
        raw == null ||
        txn.deletedAt != null ||
        txn.updatedAt != token.expectedUpdatedAt ||
        raw.transactionId != txn.id) {
      return UndoResult.stale;
    }

    final now = _nowUtcMs();
    await (db.update(db.transactions)..where((t) => t.id.equals(txn.id)))
        .write(
      TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    await db.rawMessageDao.updateParseOutcome(
      raw.id,
      status: ParseStatus.unrecognised,
      parserVersion: raw.parserVersion,
    );
    return UndoResult.applied;
  }

  ({MatchField field, String value})? _ruleSpecFor(Transaction txn) {
    final normId = Categoriser.normalizeId(txn.counterpartyId);
    if (normId != null) {
      return (field: MatchField.counterpartyId, value: normId);
    }
    final normName = Categoriser.normalizeName(txn.counterpartyName);
    if (normName != null) {
      return (field: MatchField.counterpartyName, value: normName);
    }
    return null;
  }

  Future<
      ({
        List<PriorTxnSnapshot> snapshots,
        String createdRuleId,
        List<String> restoredRuleIds,
        int movedByReference,
      })> _createRuleAndRecategoriseBatch({
    required Transaction txn,
    required String categoryId,
    required ({MatchField field, String value}) ruleSpec,
    required int now,
  }) async {
    final existingRules = await db.categoryDao.listActiveRules();
    final supersededIds = <String>[];
    for (final rule in existingRules) {
      if (rule.matchField != ruleSpec.field) continue;
      final existingVal = ruleSpec.field == MatchField.counterpartyId
          ? Categoriser.normalizeId(rule.matchValue)
          : Categoriser.normalizeName(rule.matchValue);
      if (existingVal == ruleSpec.value) {
        supersededIds.add(rule.id);
        await db.categoryDao.softDeleteRule(rule.id, now);
      }
    }

    final ruleId = _generateId();
    await db.categoryDao.insertRule(
      CategoryRulesCompanion.insert(
        id: ruleId,
        matchField: ruleSpec.field,
        matchValue: ruleSpec.value,
        categoryId: categoryId,
        createdAt: now,
      ),
    );

    final batchTargets = await db.transactionDao.listUneditedForCounterparty(
      counterpartyId:
          ruleSpec.field == MatchField.counterpartyId ? ruleSpec.value : null,
      counterpartyName:
          ruleSpec.field == MatchField.counterpartyName ? ruleSpec.value : null,
      excludeTxnId: txn.id,
    );

    final slugToCategoryId = await db.categoryDao.slugToIdMap();
    final batchSnapshots = <PriorTxnSnapshot>[];
    var movedByReference = 0;
    for (final target in batchTargets) {
      final newCategoryId = target.direction == Direction.outflow
          ? Categoriser.ruleOrReference(
              ruleCategoryId: categoryId,
              reference: target.reference,
              slugToCategoryId: slugToCategoryId,
            )
          : categoryId;
      if (target.categoryId == newCategoryId) continue;
      if (newCategoryId != categoryId) movedByReference++;
      batchSnapshots.add(
        PriorTxnSnapshot(
          id: target.id,
          priorCategoryId: target.categoryId,
          priorUserEdited: target.userEdited,
          priorEditedAt: target.editedAt,
          priorUpdatedAt: target.updatedAt,
          expectedUpdatedAt: now,
        ),
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(target.id)))
          .write(
        TransactionsCompanion(
          categoryId: Value(newCategoryId),
          updatedAt: Value(now),
        ),
      );
    }

    return (
      snapshots: batchSnapshots,
      createdRuleId: ruleId,
      restoredRuleIds: supersededIds,
      movedByReference: movedByReference,
    );
  }
}
