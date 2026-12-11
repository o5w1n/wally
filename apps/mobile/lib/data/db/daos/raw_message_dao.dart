import 'package:drift/drift.dart';

import '../tables.dart';
import '../wally_database.dart';

part 'raw_message_dao.g.dart';

@DriftAccessor(tables: [RawMessages])
class RawMessageDao extends DatabaseAccessor<WallyDatabase>
    with _$RawMessageDaoMixin {
  RawMessageDao(super.db);

  Future<RawMessage?> findBySenderAndHash(String sender, String bodyHash) {
    final normalized = sender.trim().toLowerCase();
    return (select(rawMessages)
          ..where(
            (t) =>
                t.sender.lower().equals(normalized) &
                t.bodyHash.equals(bodyHash),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> insertRaw(RawMessagesCompanion row) {
    return into(rawMessages).insert(row);
  }

  Future<void> updateParseOutcome(
    String id, {
    required ParseStatus status,
    required int parserVersion,
    String? transactionId,
  }) {
    return (update(rawMessages)..where((t) => t.id.equals(id))).write(
      RawMessagesCompanion(
        parseStatus: Value(status),
        parserVersion: Value(parserVersion),
        transactionId: Value(transactionId),
      ),
    );
  }

  Future<void> attachInboxRow(
    String id, {
    required int smsId,
    required int receivedAtUtcMs,
  }) {
    return (update(rawMessages)..where((t) => t.id.equals(id))).write(
      RawMessagesCompanion(
        smsId: Value(smsId),
        receivedAt: Value(receivedAtUtcMs),
      ),
    );
  }

  Future<RawMessage?> findById(String id) {
    return (select(rawMessages)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> updateStatus(String id, ParseStatus status) {
    return (update(rawMessages)..where((t) => t.id.equals(id))).write(
      RawMessagesCompanion(parseStatus: Value(status)),
    );
  }

  Stream<List<RawMessage>> watchByStatus(ParseStatus status) {
    return (select(rawMessages)
          ..where((t) => t.parseStatus.equalsValue(status))
          ..orderBy([(t) => OrderingTerm.desc(t.receivedAt)]))
        .watch();
  }

  Future<List<RawMessage>> listByStatus(ParseStatus status) {
    return (select(rawMessages)
          ..where((t) => t.parseStatus.equalsValue(status))
          ..orderBy([(t) => OrderingTerm.desc(t.receivedAt)]))
        .get();
  }

  Stream<int> watchCountByStatus(ParseStatus status) {
    final countExp = rawMessages.id.count();
    final query = selectOnly(rawMessages)
      ..addColumns([countExp])
      ..where(rawMessages.parseStatus.equalsValue(status));
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }
}
