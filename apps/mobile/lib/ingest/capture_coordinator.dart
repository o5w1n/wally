import 'dart:math' show max;

import '../core/logger.dart';
import '../data/db/daos/app_state_dao.dart';
import '../data/db/tables.dart';
import 'inbox_scanner.dart';
import 'ingestion_pipeline.dart';
import 'sms_bridge.dart';

/// Coordinates onboarding first-scan (SEQ-1) and app-open catch-up (SEQ-3).
class CaptureCoordinator {
  static const int _catchUpOverlapMs = Duration.millisecondsPerDay; // 24 hours

  CaptureCoordinator({
    required SmsBridge bridge,
    required IngestionPipeline pipeline,
    required this.appStateDao,
    InboxScanner? scanner,
    List<String> senders = defaultAllowlistedSenders,
    int Function()? nowUtcMs,
  })  : _bridge = bridge,
        _pipeline = pipeline,
        _scanner = scanner ?? InboxScanner(bridge: bridge, pipeline: pipeline),
        _senders = senders
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(growable: false),
        _nowUtcMs =
            nowUtcMs ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch) {
    if (_senders.isEmpty) {
      throw ArgumentError.value(
        senders,
        'senders',
        'At least one non-empty allowlisted sender is required.',
      );
    }
    _allowlistLower = _senders.map((s) => s.toLowerCase()).toSet();
  }

  final SmsBridge _bridge;
  final IngestionPipeline _pipeline;
  final AppStateDao appStateDao;
  final InboxScanner _scanner;
  final List<String> _senders;
  late final Set<String> _allowlistLower;
  final int Function() _nowUtcMs;

  Future<ScanSummary?>? _inFlight;
  bool _inFlightIsFull = false;

  /// Executes the initial full inbox scan after onboarding permission grant.
  Future<ScanSummary?> runFirstScan({
    void Function(int done, int total)? onProgress,
  }) {
    return runCatchUp(forceFullScan: true, onProgress: onProgress);
  }

  /// Executes SEQ-3: checks permission (marking `revoked` on SM-3 loss),
  /// ingests the native pending SMS queue as `smsLive` (acking it only if every
  /// item was stored), scans the inbox (`-24h` overlap window unless
  /// [forceFullScan] or never scanned), updates `lastInboxScanAt` only if
  /// nothing failed, and schedules the daily WorkManager catch-up.
  Future<ScanSummary?> runCatchUp({
    bool forceFullScan = false,
    void Function(int done, int total)? onProgress,
  }) async {
    while (true) {
      final existing = _inFlight;
      if (existing == null) {
        break;
      }
      if (!forceFullScan || _inFlightIsFull) {
        return existing;
      }
      try {
        await existing;
      } catch (_) {
        // Proceed with the requested full scan even if the prior run failed.
      }
    }

    final future = _executeCatchUp(
      forceFullScan: forceFullScan,
      onProgress: onProgress,
    );
    _inFlight = future;
    _inFlightIsFull = forceFullScan;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
        _inFlightIsFull = false;
      }
    }
  }

  Future<ScanSummary?> _executeCatchUp({
    required bool forceFullScan,
    void Function(int done, int total)? onProgress,
  }) async {
    final hasPermission = await _bridge.checkPermission();
    final state = await appStateDao.getState();

    if (!hasPermission) {
      if (state.smsPermissionState == SmsPermissionState.granted) {
        await appStateDao.setSmsPermissionState(SmsPermissionState.revoked);
        WallyLogger.info('capture', 'permission=revoked');
      } else {
        WallyLogger.info(
          'capture',
          'permission=${state.smsPermissionState.name} skipped=true',
        );
      }
      return null;
    }

    if (state.smsPermissionState != SmsPermissionState.granted) {
      await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    }

    final pending = await _bridge.stagePendingSms();
    var liveScanned = 0;
    var liveNew = 0;
    var liveUnrecognised = 0;
    var liveFailed = 0;

    for (final item in pending) {
      final sender = item.address.trim();
      if (!_allowlistLower.contains(sender.toLowerCase()) ||
          item.body.trim().isEmpty) {
        continue;
      }
      final IngestOutcome outcome;
      try {
        outcome = await _pipeline.ingest(
          IncomingSms(
            sender: sender,
            body: item.body,
            receivedAtUtcMs: item.receivedAtUtcMs,
            source: TxnSource.smsLive,
          ),
        );
      } catch (e) {
        // Left staged (no ack below), so the next catch-up retries it.
        liveFailed += 1;
        WallyLogger.warn('capture', 'live ingest failed (${e.runtimeType})');
        continue;
      }
      liveScanned += 1;
      if (outcome == IngestOutcome.newTransaction) {
        liveNew += 1;
      } else if (outcome == IngestOutcome.unrecognised) {
        liveUnrecognised += 1;
      }
    }
    if (liveFailed == 0) {
      await _bridge.ackPendingSms();
    }

    final int? sinceUtcMs = (forceFullScan || state.lastInboxScanAt == null)
        ? null
        : max(0, state.lastInboxScanAt! - _catchUpOverlapMs);

    final inboxSummary = await _scanner.scan(
      senders: _senders,
      sinceUtcMs: sinceUtcMs,
      onProgress: onProgress,
    );

    final upgraded = await _pipeline.reparseUnrecognised();
    await _pipeline.refileByReference();
    final failed = liveFailed + inboxSummary.failed;
    // Holding the checkpoint back makes the next catch-up retry failed messages.
    if (failed == 0) {
      await appStateDao.updateLastInboxScanAt(_nowUtcMs());
    }
    await _bridge.scheduleDailyCatchUp();

    final summary = ScanSummary(
      scanned: liveScanned + inboxSummary.scanned,
      newTransactions: liveNew + inboxSummary.newTransactions + upgraded,
      unrecognised: liveUnrecognised + inboxSummary.unrecognised,
      failed: failed,
    );
    WallyLogger.info(
      'capture',
      'scanned=${summary.scanned} new=${summary.newTransactions} '
          'upgraded=$upgraded unrecognised=${summary.unrecognised} failed=${summary.failed}',
    );
    return summary;
  }
}
