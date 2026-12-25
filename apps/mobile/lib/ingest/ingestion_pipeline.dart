import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';
import 'package:wally_parser/wally_parser.dart';

import '../core/logger.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../domain/body_hash.dart';
import '../domain/categoriser.dart';
import '../domain/dedup_key.dart';

/// Input payload representing a captured SMS message awaiting ingestion.
class IncomingSms {
  final String sender;
  final String body;
  final int receivedAtUtcMs;
  final int? smsInboxId;
  final TxnSource source;

  const IncomingSms({
    required this.sender,
    required this.body,
    required this.receivedAtUtcMs,
    this.smsInboxId,
    required this.source,
  });
}

/// Terminal outcome of ingesting an [IncomingSms].
enum IngestOutcome {
  ignoredNonTransaction,
  duplicateRaw,
  newTransaction,
  mergedExisting,
  unrecognised,
  notATransaction,
}

/// Transactional, idempotent SMS ingestion pipeline (Contract 5.1).
class IngestionPipeline {
  final WallyDatabase db;
  final ParserRegistry _registry;
  final int Function() _nowUtcMs;
  final String Function() _nextId;

  IngestionPipeline({
    required this.db,
    ParserRegistry? registry,
    int Function()? nowUtcMs,
    String Function()? nextId,
  })  : _registry = registry ?? ParserRegistry.mtnMomo(),
        _nowUtcMs =
            nowUtcMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch),
        _nextId = nextId ?? (() => const Uuid().v7());

  /// Ingests [sms] atomically inside a single database transaction.
  Future<IngestOutcome> ingest(IncomingSms sms) {
    return db.transaction(() async {
      if (sms.body.trim().isEmpty) {
        throw ArgumentError.value('', 'sms.body', 'SMS body must not be blank.');
      }

      final trimmedSender = sms.sender.trim();
      final parser = _registry.parserFor(trimmedSender);
      if (parser == null) {
        throw ArgumentError.value(
          '<redacted>',
          'sms.sender',
          'No parser registered for sender.',
        );
      }

      if (OtpPromoGuard.check(sms.body) != null) {
        WallyLogger.info('ingest', 'outcome=ignoredNonTransaction');
        return IngestOutcome.ignoredNonTransaction;
      }

      final canonicalSender = _canonicalSender(trimmedSender, parser);
      final bodyHash = BodyHash.of(sms.body);
      final existingRaw =
          await db.rawMessageDao.findBySenderAndHash(canonicalSender, bodyHash);
      if (existingRaw != null) {
        // A live-captured SMS has no inbox id until the inbox scan sees it.
        final inboxId = sms.smsInboxId;
        if (existingRaw.smsId == null && inboxId != null) {
          await db.rawMessageDao.attachInboxRow(
            existingRaw.id,
            smsId: inboxId,
            receivedAtUtcMs: sms.receivedAtUtcMs,
          );
        }
        WallyLogger.info('ingest', 'outcome=duplicateRaw');
        return IngestOutcome.duplicateRaw;
      }

      final rawId = _nextId();
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: rawId,
          smsId: Value(sms.smsInboxId),
          sender: canonicalSender,
          body: sms.body,
          bodyHash: bodyHash,
          receivedAt: sms.receivedAtUtcMs,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: parser.version,
        ),
      );

      final result =
          parser.parse(canonicalSender, sms.body, sms.receivedAtUtcMs);
      switch (result) {
        case Unrecognised():
          WallyLogger.info(
            'ingest',
            'outcome=unrecognised parserVersion=${parser.version}',
          );
          return IngestOutcome.unrecognised;

        case NotATransaction():
          await db.rawMessageDao.updateParseOutcome(
            rawId,
            status: ParseStatus.notTransaction,
            parserVersion: parser.version,
          );
          WallyLogger.info(
            'ingest',
            'outcome=notATransaction parserVersion=${parser.version}',
          );
          return IngestOutcome.notATransaction;

        case Reversal():
          final applied = await _applyReversal(result, parser);
          await db.rawMessageDao.updateParseOutcome(
            rawId,
            status: applied
                ? ParseStatus.notTransaction
                : ParseStatus.unrecognised,
            parserVersion: parser.version,
          );
          WallyLogger.info(
            'ingest',
            'outcome=reversal applied=$applied parserVersion=${parser.version}',
          );
          return applied
              ? IngestOutcome.notATransaction
              : IngestOutcome.unrecognised;

        case Parsed(:final txn):
          final outcome = await _upsertParsedTransaction(
            rawId: rawId,
            bodyHash: bodyHash,
            parser: parser,
            txn: txn,
            source: sms.source,
          );
          WallyLogger.info(
            'ingest',
            'outcome=${outcome.name} parserVersion=${parser.version}',
          );
          return outcome;
      }
    });
  }

  /// Re-parses stored `unrecognised` and `dismissed` raw messages whenever a
  /// registered parser has a newer `version` than the row's `parserVersion`.
  ///
  /// A dismissed row stays dismissed unless it can now be read, and unless the
  /// user already logged that payment by hand.
  ///
  /// Returns the count of raw messages upgraded to `parsed`.
  Future<int> reparseUnrecognised() {
    return db.transaction(() async {
      final rows = [
        ...await db.rawMessageDao.listByStatus(ParseStatus.unrecognised),
        ...await db.rawMessageDao.listByStatus(ParseStatus.dismissed),
        // Oldest first, so a payment is stored before its reversal is read.
      ]..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
      var upgraded = 0;

      for (final raw in rows) {
        final parser = _registry.parserFor(raw.sender.trim());
        if (parser == null || parser.version <= raw.parserVersion) {
          continue;
        }

        final result = parser.parse(raw.sender, raw.body, raw.receivedAt);
        switch (result) {
          case Parsed(:final txn)
              when raw.parseStatus == ParseStatus.dismissed &&
                  await _isLoggedByHand(txn, raw, parser):
            await db.rawMessageDao.updateParseOutcome(
              raw.id,
              status: ParseStatus.dismissed,
              parserVersion: parser.version,
            );

          case Parsed(:final txn):
            await _upsertParsedTransaction(
              rawId: raw.id,
              bodyHash: raw.bodyHash,
              parser: parser,
              txn: txn,
              source: TxnSource.smsBackfill,
            );
            upgraded += 1;

          case Reversal():
            final applied = await _applyReversal(result, parser);
            await db.rawMessageDao.updateParseOutcome(
              raw.id,
              status: applied ? ParseStatus.notTransaction : raw.parseStatus,
              parserVersion: parser.version,
            );

          case NotATransaction():
            await db.rawMessageDao.updateParseOutcome(
              raw.id,
              status: ParseStatus.notTransaction,
              parserVersion: parser.version,
            );

          case Unrecognised():
            await db.rawMessageDao.updateParseOutcome(
              raw.id,
              status: raw.parseStatus,
              parserVersion: parser.version,
            );
        }
      }

      WallyLogger.info('ingest', 'reparse upgraded=$upgraded');
      return upgraded;
    });
  }

  /// Removes the payment [reversal] undid, if Wally has it. With no such
  /// payment there is nothing to undo, because it was never counted.
  ///
  /// Returns `false` when the payment can't be removed safely: the user edited
  /// it, or it isn't a payment of that amount. The message then stays where
  /// the user can see it.
  Future<bool> _applyReversal(Reversal reversal, MessageParser parser) async {
    final original = await db.transactionDao.findByDedupKey(
      DedupKey.forProviderTxnId(
        provider: _providerCode(parser.provider),
        providerTxnId: reversal.providerTxnId,
      ),
    );
    if (original == null || original.deletedAt != null) return true;
    if (original.userEdited ||
        original.direction != Direction.outflow ||
        original.amountPesewas != reversal.amountPesewas) {
      return false;
    }
    final now = _nowUtcMs();
    await db.transactionDao.updateParsedFields(
      original.id,
      TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
    return true;
  }

  /// Before a message could be recorded from Unrecognised, dismissing it and
  /// logging the payment by hand was the only way to count it.
  Future<bool> _isLoggedByHand(
    ParsedTransaction txn,
    RawMessage raw,
    MessageParser parser,
  ) async {
    final known = await db.transactionDao.findByDedupKey(
      DedupKey.forParsed(
        provider: _providerCode(parser.provider),
        txn: txn,
        bodyHash: raw.bodyHash,
      ),
    );
    if (known != null) return false;
    return db.transactionDao.hasHandLoggedMatch(
      amountPesewas: txn.amountPesewas,
      direction: txn.direction,
      occurredAtUtcMs: txn.occurredAt,
      within: const Duration(days: 1),
    );
  }

  Future<IngestOutcome> _upsertParsedTransaction({
    required String rawId,
    required String bodyHash,
    required MessageParser parser,
    required ParsedTransaction txn,
    required TxnSource source,
  }) async {
    final providerCode = _providerCode(parser.provider);
    final dedupKey = DedupKey.forParsed(
      provider: providerCode,
      txn: txn,
      bodyHash: bodyHash,
    );

    final existing = await db.transactionDao.findByDedupKey(dedupKey);
    final now = _nowUtcMs();

    if (existing == null) {
      final categoryId = await _resolveCategoryId(txn);
      final txnId = _nextId();
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: txnId,
          provider: providerCode,
          providerTxnId: Value(txn.providerTxnId),
          dedupKey: dedupKey,
          type: Value(txn.type),
          direction: txn.direction,
          amountPesewas: txn.amountPesewas,
          feePesewas: Value(txn.feePesewas ?? 0),
          taxPesewas: Value(txn.taxPesewas ?? 0),
          balanceAfterPesewas: Value(txn.balanceAfterPesewas),
          counterpartyName: Value(txn.counterpartyName),
          counterpartyId: Value(txn.counterpartyId),
          reference: Value(txn.reference),
          occurredAt: txn.occurredAt,
          categoryId: categoryId,
          source: source,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await db.rawMessageDao.updateParseOutcome(
        rawId,
        status: ParseStatus.parsed,
        parserVersion: parser.version,
        transactionId: txnId,
      );
      return IngestOutcome.newTransaction;
    }

    if (!existing.userEdited) {
      final categoryId = await _resolveCategoryId(txn);
      await db.transactionDao.updateParsedFields(
        existing.id,
        TransactionsCompanion(
          provider: Value(providerCode),
          providerTxnId: Value(txn.providerTxnId),
          type: Value(txn.type),
          direction: Value(txn.direction),
          amountPesewas: Value(txn.amountPesewas),
          feePesewas: Value(txn.feePesewas ?? 0),
          taxPesewas: Value(txn.taxPesewas ?? 0),
          balanceAfterPesewas: Value(txn.balanceAfterPesewas),
          counterpartyName: Value(txn.counterpartyName),
          counterpartyId: Value(txn.counterpartyId),
          reference: Value(txn.reference),
          occurredAt: Value(txn.occurredAt),
          categoryId: Value(categoryId),
          updatedAt: Value(now),
        ),
      );
    }

    await db.rawMessageDao.updateParseOutcome(
      rawId,
      status: ParseStatus.parsed,
      parserVersion: parser.version,
      transactionId: existing.id,
    );
    return IngestOutcome.mergedExisting;
  }

  /// Moves payments an "Always" rule filed before references counted. Only ones
  /// still in the rule's category move, and never one the user sorted.
  ///
  /// Returns how many moved. Running it again changes nothing.
  Future<int> refileByReference() {
    return db.transaction(() async {
      final rules = await db.categoryDao.listActiveRules();
      if (rules.isEmpty) return 0;
      final slugToCategoryId = await db.categoryDao.slugToIdMap();
      var moved = 0;
      for (final txn
          in await db.transactionDao.listUneditedSendsWithReference()) {
        final ruleCategoryId = Categoriser.ruleCategoryFor(
          counterpartyId: txn.counterpartyId,
          counterpartyName: txn.counterpartyName,
          rules: rules,
        );
        if (ruleCategoryId == null || ruleCategoryId != txn.categoryId) {
          continue;
        }
        final categoryId = Categoriser.ruleOrReference(
          ruleCategoryId: ruleCategoryId,
          reference: txn.reference,
          slugToCategoryId: slugToCategoryId,
        );
        if (categoryId == ruleCategoryId) continue;
        await db.transactionDao.updateParsedFields(
          txn.id,
          TransactionsCompanion(
            categoryId: Value(categoryId),
            updatedAt: Value(_nowUtcMs()),
          ),
        );
        moved += 1;
      }
      WallyLogger.info('ingest', 'refiled=$moved');
      return moved;
    });
  }

  Future<String> _resolveCategoryId(ParsedTransaction txn) async {
    final rules = await db.categoryDao.listActiveRules();
    final slugToCategoryId = await db.categoryDao.slugToIdMap();
    return Categoriser.categorise(
      type: txn.type,
      counterpartyId: txn.counterpartyId,
      counterpartyName: txn.counterpartyName,
      reference: txn.reference,
      rules: rules,
      slugToCategoryId: slugToCategoryId,
    );
  }

  static String _canonicalSender(String trimmedSender, MessageParser parser) {
    if (parser.provider == Provider.mtnMomo &&
        trimmedSender.toLowerCase() == 'mobilemoney') {
      return 'MobileMoney';
    }
    return trimmedSender;
  }

  static String _providerCode(Provider provider) {
    return switch (provider) {
      Provider.mtnMomo => 'MTN_MOMO',
    };
  }
}
