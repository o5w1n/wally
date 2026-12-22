import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/sort_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import 'wally_dock.dart';

/// Root shell: the floating dock (Today · Activity · Settings) with `+`
/// beside it, over the three branches.
class WallyShellScaffold extends ConsumerStatefulWidget {
  const WallyShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<WallyShellScaffold> createState() => _WallyShellScaffoldState();
}

class _WallyShellScaffoldState extends ConsumerState<WallyShellScaffold> {
  static const int _todayBranch = 0;
  static const int _settingsBranch = 2;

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
      await showSortSheet(context, txn: txn, openedFromNotification: true);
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

    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;

    final index = widget.navigationShell.currentIndex;
    // Logging from Settings is out of place, so `+` stays off that screen.
    final showQuickLog = index != _settingsBranch;

    return PopScope(
      canPop: index == _todayBranch,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onTapDestination(_todayBranch);
      },
      child: Scaffold(
        extendBody: true,
        body: widget.navigationShell,
        bottomNavigationBar: WallyDock(
          currentIndex: index,
          onSelect: _onTapDestination,
          toSortCount: toSortCount,
          onQuickLog: showQuickLog ? () => showQuickLogSheet(context) : null,
        ),
      ),
    );
  }
}
