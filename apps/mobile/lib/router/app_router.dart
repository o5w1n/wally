import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../providers/app_providers.dart';
import '../ui/debug/paste_sms_screen.dart';
import '../ui/ledger/m2_ledger_screen.dart';
import '../ui/onboarding/disclosure_screen.dart';
import '../ui/onboarding/first_scan_screen.dart';

/// Builder signature for the `/ledger` destination so M3+ can swap in the full home screen.
typedef LedgerRouteBuilder = Widget Function(
  BuildContext context,
  GoRouterState state,
);

/// Builds Wally's [GoRouter] with onboarding guards and optional extra routes.
GoRouter createWallyRouter({
  required Ref ref,
  LedgerRouteBuilder? ledgerBuilder,
  List<RouteBase> extraRoutes = const [],
  bool? enableDebugRoutes,
}) {
  final refreshListenable = _AppStateRefreshListenable(ref);
  final debugRoutesEnabled = enableDebugRoutes ?? kDebugMode;

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final appState = ref.read(appStateStreamProvider).asData?.value;
      final location = state.matchedLocation;

      if (appState == null) {
        return location == '/' ? null : '/';
      }

      if (appState.onboardingDone) {
        if (location == '/' || location.startsWith('/onboarding')) {
          return '/ledger';
        }
        return null;
      }

      if (appState.smsPermissionState == SmsPermissionState.granted) {
        if (location != '/onboarding/scanning') {
          return '/onboarding/scanning';
        }
        return null;
      }

      if (location == '/' ||
          location == '/ledger' ||
          location == '/onboarding/scanning') {
        return '/onboarding/disclosure';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: SizedBox.shrink()),
      ),
      GoRoute(
        path: '/onboarding/disclosure',
        builder: (context, state) => const DisclosureScreen(),
      ),
      GoRoute(
        path: '/onboarding/scanning',
        builder: (context, state) => const FirstScanScreen(),
      ),
      GoRoute(
        path: '/ledger',
        builder: ledgerBuilder ??
            (context, state) => M2LedgerScreen(
                  showDebugToolsOverride: enableDebugRoutes,
                ),
      ),
      if (debugRoutesEnabled)
        GoRoute(
          path: '/debug/paste-sms',
          builder: (context, state) => const PasteSmsScreen(),
        ),
      ...extraRoutes,
    ],
  );

  ref.onDispose(() {
    refreshListenable.dispose();
    router.dispose();
  });

  return router;
}

/// Application router wired to `app_state` onboarding & permission redirects.
final appRouterProvider = Provider<GoRouter>((ref) {
  return createWallyRouter(ref: ref);
});

class _AppStateRefreshListenable extends ChangeNotifier {
  _AppStateRefreshListenable(Ref ref) {
    ref.listen<AsyncValue<AppStateData>>(
      appStateStreamProvider,
      (_, _) => notifyListeners(),
    );
  }
}
