import 'package:flutter/widgets.dart';
import 'package:wally_parser/wally_parser.dart';

import '../core/logger.dart';
import '../data/db/default_categories.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../domain/body_hash.dart';
import 'ingestion_pipeline.dart';
import 'method_channel_sms_bridge.dart';
import 'sms_bridge.dart';

/// Headless background entrypoint invoked by Android `LiveDrainWorker` (SEQ-2, FR-12).
///
/// Drains staged live SMS through [IngestionPipeline], posts a To Sort notification for
/// any newly created unruled `TRANSFER_OUT`, and acknowledges the queue only when zero
/// items failed to ingest.
@pragma('vm:entry-point')
Future<void> liveSmsDrainEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bridge = const MethodChannelSmsBridge();
  final db = WallyDatabase.open();
  var success = false;
  try {
    success = await runHeadlessLiveDrain(
      db: db,
      bridge: bridge,
      pipeline: IngestionPipeline(db: db),
    );
  } catch (error) {
    WallyLogger.warn('live_drain', 'fatal type=${error.runtimeType}');
    success = false;
  } finally {
    await db.close();
    try {
      await bridge.completeLiveDrain(success: success);
    } catch (_) {
      // Host engine may already be tearing down after timeout.
    }
  }
}

/// Testable core of [liveSmsDrainEntrypoint]. Returns `true` when all staged items
/// either ingested or were non-fatal outcomes (zero failed items).
Future<bool> runHeadlessLiveDrain({
  required WallyDatabase db,
  required SmsBridge bridge,
  required IngestionPipeline pipeline,
}) async {
  final pending = await bridge.stagePendingSms();
  if (pending.isEmpty) {
    return true;
  }

  var failed = 0;
  for (final item in pending) {
    if (item.body.trim().isEmpty) continue;
    try {
      final outcome = await pipeline.ingest(
        IncomingSms(
          sender: item.address,
          body: item.body,
          receivedAtUtcMs: item.receivedAtUtcMs,
          source: TxnSource.smsLive,
        ),
      );
      if (outcome == IngestOutcome.newTransaction) {
        final raw = await db.rawMessageDao.findBySenderAndHash(
          item.address,
          BodyHash.of(item.body),
        );
        final txnId = raw?.transactionId;
        if (txnId != null) {
          final txn = await (db.select(db.transactions)
                ..where((t) => t.id.equals(txnId)))
              .getSingleOrNull();
          if (txn != null &&
              txn.deletedAt == null &&
              txn.type == TransactionType.transferOut &&
              txn.categoryId == DefaultCategoryIds.notSortedYet) {
            await bridge.postToSortNotification(
              txnId: txn.id,
              amountFormatted: Money.formatGhs(txn.amountPesewas),
              counterpartyName: txn.counterpartyName,
            );
          }
        }
      }
    } catch (error) {
      failed += 1;
      WallyLogger.warn('live_drain', 'ingest failed (${error.runtimeType})');
    }
  }

  if (failed == 0) {
    await bridge.ackPendingSms();
  }
  return failed == 0;
}
