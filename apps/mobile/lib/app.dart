import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'core/logger.dart';
import 'data/db/tables.dart';
import 'providers/app_providers.dart';
import 'providers/daily_loop_providers.dart';
import 'router/app_router.dart';
import 'ui/lock/app_lock_gate.dart';
import 'ui/theme/wally_theme.dart';

/// Root Wally application widget.
///
/// Accepts optional [overrides] or [container] for isolated test harnesses while
/// reusing any ancestor [ProviderScope] (such as the one in `main.dart`).
class WallyApp extends StatelessWidget {
  const WallyApp({
    super.key,
    this.overrides = const [],
    this.container,
  });

  final List<Override> overrides;
  final ProviderContainer? container;

  @override
  Widget build(BuildContext context) {
    if (container != null) {
      return UncontrolledProviderScope(
        container: container!,
        child: const _WallyAppShell(),
      );
    }

    if (overrides.isNotEmpty) {
      return ProviderScope(
        overrides: overrides,
        child: const _WallyAppShell(),
      );
    }

    final hasScope =
        context.findAncestorWidgetOfExactType<ProviderScope>() != null ||
            context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
                null;
    if (!hasScope) {
      return const ProviderScope(child: _WallyAppShell());
    }

    return const _WallyAppShell();
  }
}

class _WallyAppShell extends ConsumerStatefulWidget {
  const _WallyAppShell();

  @override
  ConsumerState<_WallyAppShell> createState() => _WallyAppShellState();
}

class _WallyAppShellState extends ConsumerState<_WallyAppShell>
    with WidgetsBindingObserver {
  bool _handlingActive = false;
  StreamSubscription<String?>? _externalDbSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _externalDbSub = ref
        .read(smsBridgeProvider)
        .externalDatabaseChanges
        .listen((_) {
      if (!mounted) return;
      final db = ref.read(databaseProvider);
      db.markTablesUpdated([db.transactions, db.appState, db.rawMessages]);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAppActive();
      _syncDailyReminder();
    });
    // Housekeeping only: a failure here must not get in the way of startup.
    ref
        .read(ledgerExportServiceProvider)
        .clearStaleExports()
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _externalDbSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleAppActive();
      _syncDailyReminder();
    }
  }

  /// Opens a tapped reminder and books the next one again, in case Android
  /// dropped it. A failure here must not get in the way of capture.
  Future<void> _syncDailyReminder() async {
    try {
      final bridge = ref.read(reminderBridgeProvider);
      final target = await bridge.consumeTarget();
      if (!mounted) return;
      if (target != null) {
        ref.read(pendingReminderTargetProvider.notifier).open(target);
      }
      await ref.read(dailyReminderAllowedProvider.notifier).refresh();
      if (!mounted) return;
      final state = await ref.read(databaseProvider).appStateDao.getState();
      if (state.dailyReminderEnabled) {
        await bridge.setDailyReminder(state.dailyReminderMinute);
      }
    } catch (error) {
      WallyLogger.warn('daily_reminder', 'sync failed (${error.runtimeType})');
    }
  }

  Future<void> _handleAppActive() async {
    if (!mounted || _handlingActive) return;
    _handlingActive = true;
    try {
      final db = ref.read(databaseProvider);
      final notificationsAllowed =
          await ref.read(notificationPermissionProvider.notifier).refresh();
      final appState = await db.appStateDao.getState();
      if (!mounted) return;

      if (!appState.onboardingDone) {
        if (appState.smsPermissionState == SmsPermissionState.restricted) {
          final granted = await ref.read(smsBridgeProvider).checkPermission();
          if (mounted && granted) {
            if (notificationsAllowed) {
              await db.appStateDao.setNotificationPermissionAsked(true);
            }
            await db.appStateDao
                .setSmsPermissionState(SmsPermissionState.granted);
          }
        }
        return;
      }

      final pendingTxnId =
          await ref.read(smsBridgeProvider).consumeInitialSortTxnId();
      if (mounted && pendingTxnId != null && pendingTxnId.trim().isNotEmpty) {
        ref
            .read(pendingNotificationSortTxnIdProvider.notifier)
            .setTxnId(pendingTxnId.trim());
      }

      if (appState.smsPermissionState == SmsPermissionState.granted) {
        await ref.read(scanProgressProvider.notifier).runCatchUp();
      } else {
        final pipeline = ref.read(ingestionPipelineProvider);
        await pipeline.reparseUnrecognised();
        await pipeline.refileByReference();
        if (!mounted) return;
        if (appState.smsPermissionState == SmsPermissionState.denied ||
            appState.smsPermissionState == SmsPermissionState.revoked ||
            appState.smsPermissionState == SmsPermissionState.restricted) {
          final granted = await ref.read(smsBridgeProvider).checkPermission();
          if (mounted && granted) {
            await ref.read(scanProgressProvider.notifier).runCatchUp();
          }
        }
      }
    } finally {
      _handlingActive = false;
    }
  }

  ThemeMode _resolveThemeMode(String? raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeModeRaw =
        ref.watch(appStateStreamProvider).asData?.value.themeMode;
    return MaterialApp.router(
      title: 'Wally',
      theme: WallyTheme.light(),
      darkTheme: WallyTheme.dark(),
      themeMode: _resolveThemeMode(themeModeRaw),
      routerConfig: router,
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
