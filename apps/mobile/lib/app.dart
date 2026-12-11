import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'data/db/tables.dart';
import 'providers/app_providers.dart';
import 'router/app_router.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAppActive();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleAppActive();
    }
  }

  Future<void> _handleAppActive() async {
    if (!mounted || _handlingActive) return;
    _handlingActive = true;
    try {
      final db = ref.read(databaseProvider);
      final appState = await db.appStateDao.getState();
      if (!mounted) return;

      if (!appState.onboardingDone) {
        if (appState.smsPermissionState == SmsPermissionState.restricted) {
          final granted = await ref.read(smsBridgeProvider).checkPermission();
          if (mounted && granted) {
            await db.appStateDao
                .setSmsPermissionState(SmsPermissionState.granted);
          }
        }
        return;
      }

      if (appState.smsPermissionState == SmsPermissionState.granted) {
        await ref.read(scanProgressProvider.notifier).runCatchUp();
      } else if (appState.smsPermissionState == SmsPermissionState.denied ||
          appState.smsPermissionState == SmsPermissionState.revoked ||
          appState.smsPermissionState == SmsPermissionState.restricted) {
        final granted = await ref.read(smsBridgeProvider).checkPermission();
        if (mounted && granted) {
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
      }
    } finally {
      _handlingActive = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Wally',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0E6F5C)),
      ),
      routerConfig: router,
    );
  }
}
