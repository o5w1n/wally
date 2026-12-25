import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/daily_reminder.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/sort_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import 'wally_dock.dart';

/// Root shell: the floating dock (Today · Activity · + · Spending · Settings)
/// over the four branches.
class WallyShellScaffold extends ConsumerStatefulWidget {
  const WallyShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<WallyShellScaffold> createState() => _WallyShellScaffoldState();
}

class _WallyShellScaffoldState extends ConsumerState<WallyShellScaffold> {
  static const int _todayBranch = 0;

  bool _openingSortSheet = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeOpenPendingSort(ref.read(pendingNotificationSortTxnIdProvider));
      _openReminderTarget(ref.read(pendingReminderTargetProvider));
    });
  }

  void _openReminderTarget(ReminderTarget? target) {
    if (!mounted || target == null) return;
    ref.read(pendingReminderTargetProvider.notifier).clear();
    // Sheets and pushed screens would otherwise stay on top. A quick-log
    // draft survives this (ERR-5).
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    switch (target) {
      case ReminderTarget.toSort:
        // A new request every time, or a second tap on the same link would
        // leave Activity on whichever tab it was last on.
        context.go('/activity?tab=to_sort', extra: Object());
      case ReminderTarget.quickLog:
        showQuickLogSheet(context);
    }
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
    ref.listen<ReminderTarget?>(
      pendingReminderTargetProvider,
      (_, next) => _openReminderTarget(next),
    );

    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;

    final index = widget.navigationShell.currentIndex;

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
          onQuickLog: () => showQuickLogSheet(context),
        ),
      ),
    );
  }
}
