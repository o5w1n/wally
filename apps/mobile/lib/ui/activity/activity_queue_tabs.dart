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
import '../shared/wally_card.dart';
import '../shared/wally_hint.dart';
import '../shared/wally_if_shown.dart';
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
        WallyCard(
          child: Column(
            children: [
              for (var i = 0; i < toSort.length; i++) ...[
                if (i > 0) const WallyCardDivider(),
                ActivityStaggeredRowEntrance(
                  controller: _entranceController,
                  index: i,
                  child: TransactionRow(
                    key: ValueKey('txn_row_${toSort[i].transaction.id}'),
                    item: toSort[i],
                    blur: widget.blur,
                    nowUtc: nowUtc,
                    trailingHint: 'Tap to sort',
                    showCategory: false,
                    onTap: () =>
                        showSortSheet(context, txn: toSort[i].transaction),
                  ),
                ),
              ],
            ],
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
class ActivityUnrecognisedTab extends StatefulWidget {
  const ActivityUnrecognisedTab({
    super.key,
    required this.unrecognised,
    required this.isLoading,
    required this.nowUtc,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
  });

  final List<RawMessage> unrecognised;
  final bool isLoading;
  final DateTime nowUtc;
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

    return ListView(
      padding: WallyDock.scrollPadding(context),
      children: [
        const SizedBox(height: 4),
        WallyHint(
          guide: WallyGuide.unrecognised,
          title: "Wally couldn't read these yet",
          body:
              "They aren't in your totals. Tap one to see it, or to share a "
              'copy with your details hidden.',
          fallback: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              "Wally couldn't read these yet",
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: WallyTheme.semanticOf(context).mutedText),
            ),
          ),
        ),
        WallyCard(
          child: Column(
            children: [
              for (var i = 0; i < widget.unrecognised.length; i++) ...[
                if (i > 0) const WallyCardDivider(),
                _unrecognisedRow(context, i),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _unrecognisedRow(BuildContext context, int itemIndex) {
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
    return ActivityStaggeredRowEntrance(
      controller: _entranceController,
      index: itemIndex,
      child: Semantics(
        button: true,
        label: 'Unrecognised message from ${raw.sender}, $when',
        onTap: () => showRedactedPreviewSheet(context, raw: raw),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('unrecognised_row_${raw.id}'),
          onTap: () => showRedactedPreviewSheet(context, raw: raw),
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
                      color: brand.ink.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.sms_outlined,
                      size: 20,
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Sender IDs are one word ("MobileMoney"); at
                        // large text it shrinks to fit rather than breaking
                        // mid-word.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            raw.sender,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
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
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, color: semantic.mutedText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
