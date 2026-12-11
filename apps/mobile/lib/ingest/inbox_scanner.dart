import '../core/logger.dart';
import '../data/db/tables.dart';
import 'ingestion_pipeline.dart';
import 'sms_bridge.dart';

/// Default allowlist of MoMo sender IDs read from the Android SMS inbox.
const List<String> defaultAllowlistedSenders = ['MobileMoney'];

/// Summary counts produced by an inbox scan or catch-up pass.
class ScanSummary {
  final int scanned;
  final int newTransactions;
  final int unrecognised;

  /// Messages whose ingestion threw. They are retried on the next scan.
  final int failed;

  const ScanSummary({
    required this.scanned,
    required this.newTransactions,
    required this.unrecognised,
    this.failed = 0,
  });
}

/// Paged, oldest-first Android SMS inbox scanner (Contract 5.2).
class InboxScanner {
  InboxScanner({
    required this.bridge,
    required this.pipeline,
    this.pageSize = 200,
  }) {
    RangeError.checkValueInInterval(pageSize, 1, 10000, 'pageSize');
  }

  final SmsBridge bridge;
  final IngestionPipeline pipeline;
  final int pageSize;

  /// Scans allowlisted inbox SMS newer than [sinceUtcMs] (or all when `null`),
  /// paging oldest-first and closing the native cursor in `finally`.
  Future<ScanSummary> scan({
    required List<String> senders,
    int? sinceUtcMs,
    void Function(int done, int total)? onProgress,
  }) async {
    final cleanSenders =
        senders.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (cleanSenders.isEmpty) {
      throw ArgumentError.value(
        senders,
        'senders',
        'At least one non-empty sender must be allowlisted.',
      );
    }

    var hasPrimaryError = false;
    try {
      final total = await bridge.openInboxCursor(
        senders: cleanSenders,
        sinceUtcMs: sinceUtcMs,
      );
      if (total == 0) {
        WallyLogger.info(
          'inbox_scanner',
          'scanned=0 new=0 unrecognised=0 total=0',
        );
        return const ScanSummary(
          scanned: 0,
          newTransactions: 0,
          unrecognised: 0,
        );
      }

      var done = 0;
      var scanned = 0;
      var newTransactions = 0;
      var unrecognised = 0;
      var failed = 0;

      while (true) {
        final page = await bridge.nextInboxPage(pageSize: pageSize);
        if (page.isEmpty) {
          break;
        }

        for (final record in page) {
          if (record.body.trim().isNotEmpty) {
            // One bad message must not block every message after it.
            final IngestOutcome outcome;
            try {
              outcome = await pipeline.ingest(
                IncomingSms(
                  sender: record.address.trim(),
                  body: record.body,
                  receivedAtUtcMs: record.dateUtcMs,
                  smsInboxId: record.smsId,
                  source: TxnSource.smsBackfill,
                ),
              );
            } catch (e) {
              failed += 1;
              WallyLogger.warn(
                'inbox_scanner',
                'ingest failed (${e.runtimeType})',
              );
              done += 1;
              continue;
            }
            scanned += 1;
            if (outcome == IngestOutcome.newTransaction) {
              newTransactions += 1;
            } else if (outcome == IngestOutcome.unrecognised) {
              unrecognised += 1;
            }
          }
          done += 1;
        }

        onProgress?.call(done, total);
      }

      WallyLogger.info(
        'inbox_scanner',
        'scanned=$scanned new=$newTransactions unrecognised=$unrecognised '
            'failed=$failed total=$total',
      );
      return ScanSummary(
        scanned: scanned,
        newTransactions: newTransactions,
        unrecognised: unrecognised,
        failed: failed,
      );
    } catch (_) {
      hasPrimaryError = true;
      rethrow;
    } finally {
      try {
        await bridge.closeInboxCursor();
      } catch (_) {
        if (!hasPrimaryError) {
          rethrow;
        }
      }
    }
  }
}
