import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shell/wally_dock.dart';
import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../../domain/wally_guide.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_hint.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'redacted_preview_sheet.dart';
import 'sort_sheet.dart';

/// To Sort queue tab in Activity.
class ActivityToSortTab extends ConsumerStatefulWidget {
  const ActivityToSortTab({
    super.key,
    required this.transactionsAsync,
    required this.blur,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
  });

  final AsyncValue<List<TransactionWithCategory>> transactionsAsync;
  final bool blur;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;

  @override
  ConsumerState<ActivityToSortTab> createState() => _ActivityToSortTabState();
}

class _ActivityToSortTabState extends ConsumerState<ActivityToSortTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: WallyStaggeredEntrance.durationFor(
        WallyStaggeredEntrance.maxStaggeredRows,
      ),
      value: widget.animateOnFirstLoad ? 0 : 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeStartEntrance();
  }

  @override
  void didUpdateWidget(covariant ActivityToSortTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeStartEntrance();
  }

  void _maybeStartEntrance() {
    if (_entranceStarted || !widget.transactionsAsync.hasValue) return;
    _entranceStarted = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!widget.animateOnFirstLoad || reduceMotion) {
      _entranceController.value = 1;
    } else {
      _entranceController.forward(from: 0);
    }
    if (widget.animateOnFirstLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onFirstLoadAnimated();
      });
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nowUtc = ref.watch(clockProvider)();

    if (widget.transactionsAsync.hasError &&
        !widget.transactionsAsync.hasValue) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load your saved transactions. Reopen the app or try again.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      );
    }
    if (!widget.transactionsAsync.hasValue) {
      return const WallyListSkeleton();
    }

    final allRows =
        widget.transactionsAsync.asData?.value ??
        const <TransactionWithCategory>[];
    final toSort = allRows
        .where((item) => item.category.id == DefaultCategoryIds.notSortedYet)
        .toList();

    if (toSort.isEmpty) {
      return ListView(
        padding: WallyDock.scrollPadding(context),
        children: const [
          Padding(
            padding: EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: _ToSortEmptyState(),
          ),
        ],
      );
    }

    return ListView(
      padding: WallyDock.scrollPadding(context),
      children: [
        const SizedBox(height: 4),
        const WallyHint(
          guide: WallyGuide.toSort,
          title: 'What was each one for?',
          body:
              "MoMo doesn't say, so Wally asks. Tap a send and pick a "
              'category. Wally can remember that person next time.',
        ),
        for (var i = 0; i < toSort.length; i++)
          WallyStaggeredEntrance(
            controller: _entranceController,
            index: i,
            child: TransactionRow(
              key: ValueKey('txn_row_${toSort[i].transaction.id}'),
              item: toSort[i],
              blur: widget.blur,
              nowUtc: nowUtc,
              trailingHint: 'Tap to sort',
              showCategory: false,
              onTap: () => showSortSheet(
                context,
                txn: toSort[i].transaction,
                queueLength: toSort.length,
              ),
            ),
          ),
      ],
    );
  }
}

class _ToSortEmptyState extends StatefulWidget {
  const _ToSortEmptyState();

  @override
  State<_ToSortEmptyState> createState() => _ToSortEmptyStateState();
}

class _ToSortEmptyStateState extends State<_ToSortEmptyState> {
  WallyMood _mood = WallyMood.content;
  bool _triggered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_triggered) return;
    _triggered = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _mood = WallyMood.celebrating;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _mood = WallyMood.celebrating);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WallyIfShown(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: WallyMascot(
              key: const ValueKey('to_sort_empty_wally'),
              mood: _mood,
              size: 84,
              semanticLabel: 'Wally celebrates: all sorted',
            ),
          ),
        ),
        Text(
          'Nothing to sort. Wally will ask when a new send arrives',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(color: semantic.mutedText),
        ),
      ],
    );
  }
}

/// Unrecognised SMS review queue tab in Activity.
class ActivityUnrecognisedTab extends ConsumerStatefulWidget {
  const ActivityUnrecognisedTab({
    super.key,
    required this.unrecognised,
    required this.blur,
    required this.isLoading,
    required this.nowUtc,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
  });

  final List<RawMessage> unrecognised;

  /// Messages hold amounts, so hiding amounts hides their text too.
  final bool blur;
  final bool isLoading;
  final DateTime nowUtc;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;

  @override
  ConsumerState<ActivityUnrecognisedTab> createState() =>
      _ActivityUnrecognisedTabState();
}

class _ActivityUnrecognisedTabState
    extends ConsumerState<ActivityUnrecognisedTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  /// The messages picked to dismiss together. Null when not picking.
  Set<String>? _picked;
  bool _busy = false;

  void _toggle(String id) {
    HapticFeedback.selectionClick();
    final picked = {...?_picked};
    if (!picked.remove(id)) picked.add(id);
    setState(() => _picked = picked);
  }

  Future<void> _dismiss(Set<String> ids) async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.lightImpact();
    final sortService = ref.read(sortServiceProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final token = await sortService.dismissUnrecognised(ids);
      final count = token.rawIds.length;
      if (count > 0) {
        showWallyUndoSnackBarWithMessenger(
          messenger,
          message: count == 1
              ? 'Unrecognised message dismissed'
              : '$count messages dismissed',
          onUndo: () => sortService.undo(token),
        );
      }
      if (mounted) setState(() => _picked = null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: WallyStaggeredEntrance.durationFor(
        WallyStaggeredEntrance.maxStaggeredRows,
      ),
      value: widget.animateOnFirstLoad ? 0 : 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeStartEntrance();
  }

  @override
  void didUpdateWidget(covariant ActivityUnrecognisedTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.unrecognised.isEmpty) _picked = null;
    _maybeStartEntrance();
  }

  void _maybeStartEntrance() {
    if (_entranceStarted || widget.isLoading) return;
    _entranceStarted = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!widget.animateOnFirstLoad || reduceMotion) {
      _entranceController.value = 1;
    } else {
      _entranceController.forward(from: 0);
    }
    if (widget.animateOnFirstLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onFirstLoadAnimated();
      });
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    if (widget.isLoading) {
      return const WallyListSkeleton();
    }
    if (widget.unrecognised.isEmpty) {
      return ListView(
        padding: WallyDock.scrollPadding(context),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              children: [
                const WallyIfShown(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: WallyMascot(
                      key: ValueKey('unrecognised_empty_wally'),
                      mood: WallyMood.content,
                      size: 84,
                    ),
                  ),
                ),
                Text(
                  'No unrecognised MoMo messages',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: semantic.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final ids = {for (final raw in widget.unrecognised) raw.id};
    final picked = _picked?.intersection(ids);
    final picking = picked != null;

    return PopScope(
      canPop: !picking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _picked = null);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (picking || ids.length > 1) _pickBar(ids, picked),
          Expanded(
            child: ListView(
              padding: picking
                  ? const EdgeInsets.only(bottom: 16)
                  : WallyDock.scrollPadding(context),
              children: [
                if (!picking) ...[
                  const SizedBox(height: 4),
                  WallyHint(
                    guide: WallyGuide.unrecognised,
                    title: "Wally couldn't read these yet",
                    body:
                        "They aren't in your totals. Tap one to record it "
                        'yourself, or to share a copy with your details '
                        'hidden.',
                    fallback: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        "Wally couldn't read these yet",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                    ),
                  ),
                ],
                for (var i = 0; i < widget.unrecognised.length; i++)
                  _unrecognisedRow(context, i, picked),
              ],
            ),
          ),
          if (picking) _dismissButton(picked),
        ],
      ),
    );
  }

  /// Select, or Cancel and Select all while picking.
  Widget _pickBar(Set<String> ids, Set<String>? picked) {
    final style = TextButton.styleFrom(
      foregroundColor: WallyTheme.brandOf(context).primaryFill,
      minimumSize: const Size(48, 48),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Wrap(
        alignment: picked == null
            ? WrapAlignment.end
            : WrapAlignment.spaceBetween,
        children: [
          if (picked == null)
            TextButton(
              key: const ValueKey('unrecognised_select'),
              onPressed: () => setState(() => _picked = {}),
              style: style,
              child: const Text('Select'),
            )
          else ...[
            TextButton(
              key: const ValueKey('unrecognised_select_cancel'),
              onPressed: () => setState(() => _picked = null),
              style: style,
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const ValueKey('unrecognised_select_all'),
              onPressed: () => setState(
                () => _picked = picked.length == ids.length ? {} : ids,
              ),
              style: style,
              child: Text(
                picked.length == ids.length ? 'Select none' : 'Select all',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dismissButton(Set<String> picked) {
    final brand = WallyTheme.brandOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: FilledButton(
        key: const ValueKey('unrecognised_dismiss_picked'),
        onPressed: picked.isEmpty || _busy ? null : () => _dismiss(picked),
        style: FilledButton.styleFrom(
          backgroundColor: brand.primaryFill,
          foregroundColor: brand.onPrimaryFill,
          shape: const StadiumBorder(),
          minimumSize: const Size.fromHeight(48),
        ),
        child: Text(picked.isEmpty ? 'Dismiss' : 'Dismiss ${picked.length}'),
      ),
    );
  }

  Widget _unrecognisedRow(
    BuildContext context,
    int itemIndex,
    Set<String>? picked,
  ) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final raw = widget.unrecognised[itemIndex];
    final relative = AccraTime.formatRelativeDateTime(
      raw.receivedAt,
      nowUtc: widget.nowUtc,
    );
    // Standing alone as a row's second line, it starts with a capital.
    final when = '${relative[0].toUpperCase()}${relative.substring(1)}';
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final message = widget.blur
        ? 'Message hidden'
        : raw.body.trim().replaceAll(RegExp(r'\s+'), ' ');
    final picking = picked != null;
    final isPicked = picked?.contains(raw.id) ?? false;
    void onTap() =>
        picking ? _toggle(raw.id) : showRedactedPreviewSheet(context, raw: raw);
    final onLongPress = picking ? null : () => _toggle(raw.id);
    return WallyStaggeredEntrance(
      controller: _entranceController,
      index: itemIndex,
      child: Semantics(
        button: true,
        label: 'Unrecognised message, $when. $message',
        checked: picking ? isPicked : null,
        onTap: onTap,
        onLongPress: onLongPress,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('unrecognised_row_${raw.id}'),
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isPicked
                          ? brand.primaryFill
                          : brand.ink.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                      border: picking && !isPicked
                          ? Border.all(color: brand.subtleBorder, width: 2)
                          : null,
                    ),
                    child: picking && !isPicked
                        ? null
                        : Icon(
                            isPicked ? Icons.check : Icons.sms_outlined,
                            size: 20,
                            color: isPicked
                                ? brand.onPrimaryFill
                                : semantic.mutedText,
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message,
                          maxLines: stacked ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          when,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.mutedText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!picking) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, color: semantic.mutedText),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
