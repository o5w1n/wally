import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';

/// Tracks whether the current foreground session has passed biometric/PIN unlock.
class AppLockUnlockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void unlock() => state = true;

  void lock() => state = false;
}

final appLockUnlockedProvider = NotifierProvider<AppLockUnlockedNotifier, bool>(
  AppLockUnlockedNotifier.new,
);

/// Gates the entire UI when `app_state.app_lock_enabled` is `true` (FR-19).
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _authenticating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keeps the ledger out of the recents thumbnail and screenshots while
    // app lock is on.
    ref.listenManual<bool?>(
      appStateStreamProvider.select((s) => s.asData?.value.appLockEnabled),
      (previous, next) {
        if (next == null || next == previous) return;
        ref
            .read(smsBridgeProvider)
            .setScreenSecure(secure: next)
            .catchError((Object _) {});
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lock as the app leaves the screen, not on return, so no frame of the
    // ledger shows on resume.
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused) {
      return;
    }
    if (!ref.read(appLockUnlockedProvider)) return;
    ref.read(appLockUnlockedProvider.notifier).lock();
    if (mounted) {
      setState(() {
        _errorMessage = null;
      });
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    setState(() {
      _authenticating = true;
      _errorMessage = null;
    });
    try {
      final ok = await ref
          .read(smsBridgeProvider)
          .authenticateBiometric(reason: 'Unlock Wally to view your spending');
      if (!mounted) return;
      if (ok) {
        ref.read(appLockUnlockedProvider.notifier).unlock();
      } else {
        setState(() {
          _errorMessage = 'Could not unlock. Try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _authenticating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final unlocked = ref.watch(appLockUnlockedProvider);

    // Until app_state loads we don't know whether lock is on, so show nothing.
    if (appState == null) {
      return const ColoredBox(
        key: ValueKey('app_lock_loading'),
        color: Colors.transparent,
        child: SizedBox.expand(),
      );
    }
    if (!appState.appLockEnabled || unlocked) {
      return widget.child;
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    return Scaffold(
      key: const ValueKey('app_lock_screen'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 32,
                      backgroundColor: colors.primaryContainer,
                      child: Icon(
                        Icons.lock_outline,
                        size: 32,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Wally is locked',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Use your fingerprint or screen lock to view your MoMo ledger.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.negative,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const ValueKey('app_lock_unlock_button'),
                    onPressed: _authenticating ? null : _unlock,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Unlock Wally'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
