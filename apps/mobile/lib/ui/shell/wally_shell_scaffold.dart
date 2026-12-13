import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/sort_sheet.dart';
import '../quick_log/quick_log_sheet.dart';

/// Root bottom-navigation shell in CON-5 order: Today · Activity · `+` · Settings.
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

  int _selectedBarIndex(int branchIndex) {
    return switch (branchIndex) {
      0 => 0,
      1 => 1,
      2 => 3,
      _ => 0,
    };
  }

  void _onTapDestination(int index) {
    if (index == 2) {
      showQuickLogSheet(context);
      return;
    }
    final targetBranch = switch (index) {
      0 => 0,
      1 => 1,
      3 => 2,
      _ => 0,
    };
    widget.navigationShell.goBranch(
      targetBranch,
      initialLocation: targetBranch == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      pendingNotificationSortTxnIdProvider,
      (_, next) => _maybeOpenPendingSort(next),
    );

    final colors = Theme.of(context).colorScheme;
    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;
    final logPill = Container(
      key: const ValueKey('nav_quick_log_pill'),
      width: 48,
      height: 32,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.add, size: 20, color: colors.onPrimaryContainer),
    );

    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedBarIndex(widget.navigationShell.currentIndex),
        onDestinationSelected: _onTapDestination,
        destinations: [
          const NavigationDestination(
            key: ValueKey('nav_today'),
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Today',
          ),
          NavigationDestination(
            key: const ValueKey('nav_activity'),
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
          NavigationDestination(
            key: const ValueKey('nav_quick_log'),
            icon: logPill,
            selectedIcon: logPill,
            label: 'Log',
          ),
          const NavigationDestination(
            key: ValueKey('nav_settings'),
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
