import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';
import '../providers/app_providers.dart';
import '../ui/activity/activity_screen.dart';
import '../ui/debug/paste_sms_screen.dart';
import '../ui/onboarding/disclosure_screen.dart';
import '../ui/onboarding/first_scan_screen.dart';
import '../ui/onboarding/onboarding_budget_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/shell/wally_shell_scaffold.dart';
import '../ui/spending/spending_by_category_screen.dart';
import '../ui/today/today_screen.dart';

/// Builder signature for the `/ledger` destination when overridden in legacy M2 tests.
typedef LedgerRouteBuilder = Widget Function(
  BuildContext context,
  GoRouterState state,
);

/// Builds Wally's [GoRouter] with onboarding guards and the M3 daily-loop shell.
GoRouter createWallyRouter({
  required Ref ref,
  LedgerRouteBuilder? ledgerBuilder,
  List<RouteBase> extraRoutes = const [],
  bool? enableDebugRoutes,
}) {
  final refreshListenable = _AppStateRefreshListenable(ref);
  final debugRoutesEnabled = enableDebugRoutes ?? kDebugMode;
  final postOnboardingHome = ledgerBuilder != null ? '/ledger' : '/today';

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
        if (location == '/' ||
            location.startsWith('/onboarding') ||
            (location == '/ledger' && ledgerBuilder == null)) {
          return postOnboardingHome;
        }
        return null;
      }

      if (appState.smsPermissionState == SmsPermissionState.granted) {
        if (location != '/onboarding/scanning' &&
            location != '/onboarding/budget') {
          return '/onboarding/scanning';
        }
        return null;
      }

      if (location == '/' ||
          location == '/ledger' ||
          location == '/today' ||
          location == '/activity' ||
          location == '/settings' ||
          location == '/onboarding/scanning' ||
          location == '/onboarding/budget') {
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
        path: '/onboarding/budget',
        builder: (context, state) => const OnboardingBudgetScreen(),
      ),
      if (ledgerBuilder != null)
        GoRoute(path: '/ledger', builder: ledgerBuilder)
      else
        GoRoute(path: '/ledger', redirect: (_, _) => '/today'),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return WallyShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/activity',
                builder: (context, state) {
                  final tab = state.uri.queryParameters['tab'] ?? 'all';
                  final categoryId = state.uri.queryParameters['category'];
                  return ActivityScreen(
                    initialTab: tab,
                    initialCategoryId: categoryId,
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) =>
                    SettingsScreen(showDebugToolsOverride: enableDebugRoutes),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/spending',
        builder: (context, state) => const SpendingByCategoryScreen(),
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
