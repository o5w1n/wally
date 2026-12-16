import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/sort_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';

/// Root bottom-navigation shell: Today · Activity · Settings, plus floating `+` FAB.
class WallyShellScaffold extends ConsumerStatefulWidget {
  const WallyShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<WallyShellScaffold> createState() => _WallyShellScaffoldState();
}

class _WallyShellScaffoldState extends ConsumerState<WallyShellScaffold> {
  bool _openingSortSheet = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeOpenPendingSort(ref.read(pendingNotificationSortTxnIdProvider));
    });
  }

  Future<void> _maybeOpenPendingSort(String? txnId) async {
    if (!mounted || txnId == null || _openingSortSheet) return;
    _openingSortSheet = true;
    ref.read(pendingNotificationSortTxnIdProvider.notifier).clear();
    try {
      final txn = await ref
          .read(databaseProvider)
          .transactionDao
          .findById(txnId);
      if (!mounted || txn == null || txn.deletedAt != null) return;
      await showSortSheet(context, txn: txn);
    } finally {
      _openingSortSheet = false;
    }
  }

  void _onTapDestination(int index) {
    if (index != widget.navigationShell.currentIndex) {
      HapticFeedback.selectionClick();
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      pendingNotificationSortTxnIdProvider,
      (_, next) => _maybeOpenPendingSort(next),
    );

    final brand = WallyTheme.brandOf(context);
    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;

    return Scaffold(
      body: widget.navigationShell,
      floatingActionButton: WallyTactilePress(
        child: FloatingActionButton(
          key: const ValueKey('nav_quick_log'),
          tooltip: 'Quick log',
          shape: const CircleBorder(),
          backgroundColor: brand.primaryFill,
          foregroundColor: brand.onPrimaryFill,
          elevation: 3,
          onPressed: () => showQuickLogSheet(context),
          child: const Icon(Icons.add, size: 28),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          NavigationBar(
            selectedIndex: widget.navigationShell.currentIndex,
            onDestinationSelected: _onTapDestination,
            destinations: [
              const NavigationDestination(
                key: ValueKey('nav_today'),
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Today',
              ),
              NavigationDestination(
                key: ValueKey('nav_activity'),
                icon: toSortCount > 0
                    ? Badge(
                        label: Text('$toSortCount'),
                        child: const Icon(Icons.receipt_long_outlined),
                      )
                    : const Icon(Icons.receipt_long_outlined),
                selectedIcon: toSortCount > 0
                    ? Badge(
                        label: Text('$toSortCount'),
                        child: const Icon(Icons.receipt_long),
                      )
                    : const Icon(Icons.receipt_long),
                label: 'Activity',
              ),
              const NavigationDestination(
                key: ValueKey('nav_settings'),
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
