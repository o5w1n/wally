import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'activity_widgets.dart';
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
    final totalMs =
        activityRowEntranceDuration.inMilliseconds +
        activityRowStaggerDelay.inMilliseconds * (activityMaxStaggeredRows - 1);
    _entranceController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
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
          const ActivityHeaderCanvasBridge(),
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
      return const Column(
        children: [
          ActivityHeaderCanvasBridge(),
          Expanded(child: WallyListSkeleton()),
        ],
      );
    }

    final allRows =
        widget.transactionsAsync.asData?.value ??
        const <TransactionWithCategory>[];
    final toSort = allRows
        .where((item) => item.category.id == DefaultCategoryIds.notSortedYet)
        .toList();

    if (toSort.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: const [
          ActivityHeaderCanvasBridge(),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: _ToSortEmptyState(),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: toSort.length + 1,
      separatorBuilder: (_, index) => index == 0
          ? const SizedBox.shrink()
          : const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        if (index == 0) return const ActivityHeaderCanvasBridge();
        final itemIndex = index - 1;
        final item = toSort[itemIndex];
        return ActivityStaggeredRowEntrance(
          controller: _entranceController,
          index: itemIndex,
          child: TransactionRow(
            key: ValueKey('txn_row_${item.transaction.id}'),
            showFee: true,
            item: item,
            blur: widget.blur,
            nowUtc: nowUtc,
            trailingHint: 'Tap to sort',
            onTap: () => showSortSheet(context, txn: item.transaction),
          ),
        );
      },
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
        WallyMascot(
          key: const ValueKey('to_sort_empty_wally'),
          mood: _mood,
          size: 84,
          semanticLabel: 'Wally celebrates: all sorted',
        ),
        const SizedBox(height: 12),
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
class ActivityUnrecognisedTab extends StatefulWidget {
  const ActivityUnrecognisedTab({
    super.key,
    required this.unrecognised,
    required this.isLoading,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
  });

  final List<RawMessage> unrecognised;
  final bool isLoading;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;

  @override
  State<ActivityUnrecognisedTab> createState() =>
      _ActivityUnrecognisedTabState();
}

class _ActivityUnrecognisedTabState extends State<ActivityUnrecognisedTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    final totalMs =
        activityRowEntranceDuration.inMilliseconds +
        activityRowStaggerDelay.inMilliseconds * (activityMaxStaggeredRows - 1);
    _entranceController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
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
      return const Column(
        children: [
          ActivityHeaderCanvasBridge(),
          Expanded(child: WallyListSkeleton()),
        ],
      );
    }
    if (widget.unrecognised.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const ActivityHeaderCanvasBridge(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              children: [
                const WallyMascot(
                  key: ValueKey('unrecognised_empty_wally'),
                  mood: WallyMood.content,
                  size: 84,
                ),
                const SizedBox(height: 12),
                Text(
                  'No unrecognised MoMo messages.',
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

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: widget.unrecognised.length + 1,
      separatorBuilder: (_, index) => index == 0
          ? const SizedBox.shrink()
          : const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        if (index == 0) return const ActivityHeaderCanvasBridge();
        final itemIndex = index - 1;
        final raw = widget.unrecognised[itemIndex];
        final redacted = AlertRedactor().redact(raw.body);
        return ActivityStaggeredRowEntrance(
          controller: _entranceController,
          index: itemIndex,
          child: InkWell(
            key: ValueKey('unrecognised_row_${raw.id}'),
            onTap: () => showRedactedPreviewSheet(context, raw: raw),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: semantic.warning.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.help_outline, color: semantic.warning),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${raw.sender} · ${AccraTime.formatDateTime(raw.receivedAt)}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            redacted,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right, color: semantic.mutedText),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
