import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/logger.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../ingest/capture_coordinator.dart';
import '../ingest/inbox_scanner.dart';
import '../ingest/ingestion_pipeline.dart';
import '../ingest/method_channel_sms_bridge.dart';
import '../ingest/reminder_bridge.dart';
import '../ingest/sms_bridge.dart';
import '../domain/daily_reminder.dart';
import '../domain/wally_guide.dart';

/// Immutable progress state for onboarding first-scan and catch-up scans.
@immutable
class ScanProgressState {
  const ScanProgressState({
    this.isScanning = false,
    this.done = 0,
    this.total = 0,
    this.lastSummary,
    this.errorMessage,
  });

  final bool isScanning;
  final int done;
  final int total;
  final ScanSummary? lastSummary;
  final String? errorMessage;

  ScanProgressState copyWith({
    bool? isScanning,
    int? done,
    int? total,
    ScanSummary? lastSummary,
    bool clearLastSummary = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ScanProgressState(
      isScanning: isScanning ?? this.isScanning,
      done: done ?? this.done,
      total: total ?? this.total,
      lastSummary: clearLastSummary ? null : (lastSummary ?? this.lastSummary),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ScanProgressState &&
            other.isScanning == isScanning &&
            other.done == done &&
            other.total == total &&
            other.lastSummary == lastSummary &&
            other.errorMessage == errorMessage;
  }

  @override
  int get hashCode =>
      Object.hash(isScanning, done, total, lastSummary, errorMessage);
}

/// Manages inbox scan progress and coordinates [CaptureCoordinator] runs.
class ScanProgressNotifier extends Notifier<ScanProgressState> {
  Future<ScanSummary?>? _activeRun;
  bool _activeRunIsFull = false;

  @override
  ScanProgressState build() => const ScanProgressState();

  /// Runs the onboarding full inbox scan (SEQ-1).
  Future<ScanSummary?> runFirstScan() {
    return _startRun(
      clearLastSummary: true,
      isFullScan: true,
      nullSummaryErrorMessage: 'SMS permission is off. Allow SMS access to read your MoMo messages, or use manual entry instead.',
      runner: (onProgress) => ref
          .read(captureCoordinatorProvider)
          .runFirstScan(onProgress: onProgress),
    );
  }

  /// Runs an app-open or manual catch-up scan (SEQ-3).
  Future<ScanSummary?> runCatchUp({bool forceFullScan = false}) {
    return _startRun(
      clearLastSummary: false,
      isFullScan: forceFullScan,
      runner: (onProgress) => ref
          .read(captureCoordinatorProvider)
          .runCatchUp(forceFullScan: forceFullScan, onProgress: onProgress),
    );
  }

  Future<ScanSummary?> _startRun({
    required bool clearLastSummary,
    required bool isFullScan,
    String? nullSummaryErrorMessage,
    required Future<ScanSummary?> Function(
      void Function(int done, int total) onProgress,
    )
    runner,
  }) async {
    while (true) {
      final existing = _activeRun;
      if (existing == null) {
        break;
      }
      if (!isFullScan || _activeRunIsFull) {
        return existing;
      }
      try {
        await existing;
      } catch (_) {
        // Proceed with the requested full scan even if the prior run failed.
      }
      if (!ref.mounted) return null;
    }

    state = state.copyWith(
      isScanning: true,
      done: 0,
      total: 0,
      clearLastSummary: clearLastSummary,
      clearErrorMessage: true,
    );

    final future = _executeRun(
      runner,
      nullSummaryErrorMessage: nullSummaryErrorMessage,
    );
    _activeRun = future;
    _activeRunIsFull = isFullScan;
    try {
      return await future;
    } finally {
      if (identical(_activeRun, future)) {
        _activeRun = null;
        _activeRunIsFull = false;
      }
    }
  }

  Future<ScanSummary?> _executeRun(
    Future<ScanSummary?> Function(void Function(int done, int total) onProgress)
    runner, {
    String? nullSummaryErrorMessage,
  }) async {
    try {
      final summary = await runner((done, total) {
        if (!ref.mounted) return;
        state = state.copyWith(isScanning: true, done: done, total: total);
      });
      if (!ref.mounted) return summary;
      if (summary == null && nullSummaryErrorMessage != null) {
        state = state.copyWith(
          isScanning: false,
          clearLastSummary: true,
          errorMessage: nullSummaryErrorMessage,
        );
        return null;
      }
      state = state.copyWith(
        isScanning: false,
        lastSummary: summary,
        clearErrorMessage: true,
      );
      return summary;
    } catch (error) {
      WallyLogger.warn('scan', 'run_failed type=${error.runtimeType}');
      if (!ref.mounted) return null;
      state = state.copyWith(
        isScanning: false,
        errorMessage: 'Could not finish reading your MoMo messages. Try again.',
      );
      return null;
    }
  }
}

/// Persistent SQLite Drift database instance.
final databaseProvider = Provider<WallyDatabase>((ref) {
  final db = WallyDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// Platform SMS bridge (overridable with a fake in tests).
final smsBridgeProvider = Provider<SmsBridge>((ref) {
  return const MethodChannelSmsBridge();
});

/// Android side of the daily reminder (overridable with a fake in tests).
final reminderBridgeProvider = Provider<ReminderBridge>((ref) {
  return const MethodChannelReminderBridge();
});

/// Whether Android would show the daily reminder (`null` before first check).
class DailyReminderAllowedNotifier extends Notifier<bool?> {
  @override
  bool? build() => null;

  Future<void> refresh() async {
    final allowed = await ref.read(reminderBridgeProvider).isAllowed();
    if (ref.mounted) state = allowed;
  }
}

final dailyReminderAllowedProvider =
    NotifierProvider<DailyReminderAllowedNotifier, bool?>(
      DailyReminderAllowedNotifier.new,
    );

/// Where a tapped daily reminder leads, held until the shell opens it.
class PendingReminderTargetNotifier extends Notifier<ReminderTarget?> {
  @override
  ReminderTarget? build() => null;

  void open(ReminderTarget target) => state = target;

  void clear() => state = null;
}

final pendingReminderTargetProvider =
    NotifierProvider<PendingReminderTargetNotifier, ReminderTarget?>(
      PendingReminderTargetNotifier.new,
    );

/// Transactional SMS parser + deduplication pipeline.
final ingestionPipelineProvider = Provider<IngestionPipeline>((ref) {
  return IngestionPipeline(db: ref.watch(databaseProvider));
});

/// Coordinates live pending drain and incremental inbox catch-up.
final captureCoordinatorProvider = Provider<CaptureCoordinator>((ref) {
  final db = ref.watch(databaseProvider);
  return CaptureCoordinator(
    bridge: ref.watch(smsBridgeProvider),
    pipeline: ref.watch(ingestionPipelineProvider),
    appStateDao: db.appStateDao,
  );
});

/// Reactive stream of the single-row `app_state` configuration table.
final appStateStreamProvider = StreamProvider<AppStateData>((ref) {
  return ref.watch(databaseProvider).appStateDao.watchState();
});

/// Whether a guide still needs showing. False until settings have loaded, so
/// a dismissed guide never flashes.
final showGuideProvider = Provider.family<bool, WallyGuide>((ref, guide) {
  final seen = ref.watch(
    appStateStreamProvider.select((s) => s.asData?.value.guidesSeen),
  );
  return seen != null && !parseGuidesSeen(seen).contains(guide);
});

/// Whether Wally appears in the app (MAS-5). Onboarding always shows him.
final showWallyProvider = Provider<bool>(
  (ref) => ref.watch(
    appStateStreamProvider.select((s) => s.asData?.value.showWally ?? true),
  ),
);

/// Reactive stream of active ledger transactions joined with categories.
final transactionsStreamProvider =
    StreamProvider<List<TransactionWithCategory>>((ref) {
      return ref
          .watch(databaseProvider)
          .transactionDao
          .watchActiveTransactionsNewestFirst();
    });

/// Reactive stream of raw SMS messages awaiting review as `unrecognised`.
final unrecognisedCountProvider = StreamProvider<int>((ref) {
  return ref
      .watch(databaseProvider)
      .rawMessageDao
      .watchCountByStatus(ParseStatus.unrecognised);
});

/// Reactive stream of non-deleted transaction count.
final totalActiveTxnCountProvider = StreamProvider<int>((ref) {
  return ref.watch(databaseProvider).transactionDao.watchActiveCount();
});

/// Tracks whether the first-launch animated splash has completed this session.
class OnboardingSplashNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markCompleted() {
    state = true;
  }
}

/// First-launch onboarding splash completion state.
final onboardingSplashCompletedProvider =
    NotifierProvider<OnboardingSplashNotifier, bool>(
      OnboardingSplashNotifier.new,
    );

/// Current OS/channel notification permission status (`null` before first check).
class NotificationPermissionNotifier extends Notifier<bool?> {
  @override
  bool? build() => null;

  Future<bool> refresh() async {
    final allowed =
        await ref.read(smsBridgeProvider).checkNotificationPermission();
    if (ref.mounted) {
      state = allowed;
    }
    return allowed;
  }

  void setKnown(bool allowed) {
    state = allowed;
  }
}

/// Notification permission state checked at startup, resume, and after prompts.
final notificationPermissionProvider =
    NotifierProvider<NotificationPermissionNotifier, bool?>(
      NotificationPermissionNotifier.new,
    );

/// Current scan progress and latest scan summary.
final scanProgressProvider =
    NotifierProvider<ScanProgressNotifier, ScanProgressState>(
      ScanProgressNotifier.new,
    );
