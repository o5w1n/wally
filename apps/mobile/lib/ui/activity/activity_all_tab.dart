import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../shell/wally_dock.dart';
import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/cycle_switcher.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_card.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'activity_widgets.dart';
import 'transaction_detail_sheet.dart';

/// All transactions tab in Activity: cycle switcher, summary strip, search/filter,
/// and day-grouped transaction list.
class ActivityAllTab extends ConsumerStatefulWidget {
  const ActivityAllTab({
    super.key,
    required this.transactionsAsync,
    required this.cycleRowsAsync,
    required this.cycle,
    required this.cycleOffset,
    required this.categories,
    required this.searchController,
    required this.directionFilter,
    required this.selectedCategoryId,
    required this.blur,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
    required this.onPreviousCycle,
    required this.onNextCycle,
    required this.onSearchChanged,
    required this.onDirectionChanged,
    required this.onCategoryChanged,
  });

  final AsyncValue<List<TransactionWithCategory>> transactionsAsync;
  final AsyncValue<List<TransactionWithCategory>> cycleRowsAsync;
  final AccraCycleRange cycle;
  final int cycleOffset;
  final List<Category> categories;
  final TextEditingController searchController;
  final ActivityDirectionFilter directionFilter;
  final String? selectedCategoryId;
  final bool blur;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;
  final VoidCallback onPreviousCycle;
  final VoidCallback onNextCycle;
  final VoidCallback onSearchChanged;
  final ValueChanged<ActivityDirectionFilter> onDirectionChanged;
  final ValueChanged<String?> onCategoryChanged;

  @override
  ConsumerState<ActivityAllTab> createState() => _ActivityAllTabState();
}

class _ActivityAllTabState extends ConsumerState<ActivityAllTab>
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
  void didUpdateWidget(covariant ActivityAllTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeStartEntrance();
  }

  void _maybeStartEntrance() {
    if (_entranceStarted) return;
    if (!widget.cycleRowsAsync.hasValue) return;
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
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();

    if (widget.cycleRowsAsync.hasError && !widget.cycleRowsAsync.hasValue) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Could not load your saved transactions. Reopen the app or try again.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ],
      );
    }

    final allRows =
        widget.transactionsAsync.asData?.value ??
        const <TransactionWithCategory>[];
    final cycleRows =
        widget.cycleRowsAsync.asData?.value ??
        const <TransactionWithCategory>[];
    final query = widget.searchController.text.trim().toLowerCase();

    final filtered = cycleRows.where((item) {
      final txn = item.transaction;
      if (widget.directionFilter == ActivityDirectionFilter.outflow &&
          txn.direction != Direction.outflow) {
        return false;
      }
      if (widget.directionFilter == ActivityDirectionFilter.inflow &&
          txn.direction != Direction.inflow) {
        return false;
      }
      if (widget.selectedCategoryId != null &&
          txn.categoryId != widget.selectedCategoryId) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystacks = [
          txn.counterpartyName,
          txn.counterpartyId,
          txn.reference,
          txn.note,
          item.category.name,
        ];
        final matched = haystacks.any(
          (h) => h != null && h.toLowerCase().contains(query),
        );
        if (!matched) return false;
      }
      return true;
    }).toList();

    final dayGroups = <String, List<TransactionWithCategory>>{};
    for (final item in filtered) {
      final key = AccraTime.accraDayKey(item.transaction.occurredAt);
      (dayGroups[key] ??= []).add(item);
    }

    final groups = <_ActivityDayGroup>[];
    var txnAnimIndex = 0;
    for (final group in dayGroups.values) {
      var dayNet = 0;
      for (final item in group) {
        final txn = item.transaction;
        if (txn.direction == Direction.inflow) {
          dayNet += txn.amountPesewas;
        } else {
          dayNet -= txn.amountPesewas + txn.feePesewas + txn.taxPesewas;
        }
      }
      groups.add(
        _ActivityDayGroup(
          title: AccraTime.formatDayHeader(
            group.first.transaction.occurredAt,
            nowUtc: nowUtc,
          ),
          netPesewas: dayNet,
          firstAnimIndex: txnAnimIndex,
          items: group,
        ),
      );
      txnAnimIndex += group.length;
    }

    final cycleTotals = LedgerTotals.computeFromRows(
      cycleRows,
      cashPoolRemaining: 0,
    );
    final activeFilterCount =
        (widget.directionFilter != ActivityDirectionFilter.all ? 1 : 0) +
        (widget.selectedCategoryId != null ? 1 : 0);
    final selectedCategory = widget.selectedCategoryId == null
        ? null
        : widget.categories
              .where((c) => c.id == widget.selectedCategoryId)
              .firstOrNull;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= activityStackedFilterScale;

    return ListView(
      padding: WallyDock.scrollPadding(context),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            key: const ValueKey('activity_cycle_card'),
            color: brand.raisedSurface,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: WallyCycleSwitcher(
                label: AccraCycle.formatShortDateRange(widget.cycle),
                subtitle:
                    '${cycleRows.length} ${cycleRows.length == 1 ? 'transaction' : 'transactions'}',
                prevKey: const ValueKey('activity_prev_cycle'),
                nextKey: const ValueKey('activity_next_cycle'),
                onPrevious: widget.onPreviousCycle,
                onNext: widget.cycleOffset < 0 ? widget.onNextCycle : null,
              ),
            ),
          ),
        ),
        if (cycleRows.isNotEmpty) ...[
          const SizedBox(height: 12),
          WallyCard(
            key: const ValueKey('activity_summary_card'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: ActivitySummaryStrip(
                totals: cycleTotals,
                blur: widget.blur,
                stacked: stacked,
              ),
            ),
          ),
        ],
        if (activeFilterCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (widget.directionFilter != ActivityDirectionFilter.all)
                  OutlinedButton.icon(
                    onPressed: () =>
                        widget.onDirectionChanged(ActivityDirectionFilter.all),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: brand.subtleBorder),
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(
                      widget.directionFilter == ActivityDirectionFilter.outflow
                          ? 'Money out'
                          : 'Money in',
                    ),
                  ),
                if (selectedCategory != null)
                  OutlinedButton.icon(
                    onPressed: () => widget.onCategoryChanged(null),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: const StadiumBorder(),
                      side: BorderSide(color: brand.subtleBorder),
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(selectedCategory.name),
                  ),
                TextButton(
                  key: const ValueKey('activity_active_clear_button'),
                  onPressed: () {
                    widget.onDirectionChanged(ActivityDirectionFilter.all);
                    widget.onCategoryChanged(null);
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Clear'),
                ),
              ],
            ),
          ),
        if (!widget.cycleRowsAsync.hasValue)
          const WallyListSkeleton(shrinkWrap: true)
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              children: [
                const WallyIfShown(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: WallyMascot(
                      key: ValueKey('activity_empty_wally'),
                      mood: WallyMood.content,
                      size: 84,
                    ),
                  ),
                ),
                if (cycleRows.isNotEmpty) ...[
                  Text(
                    'No transactions match your filter',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const ValueKey('activity_clear_filters'),
                    onPressed: () {
                      widget.searchController.clear();
                      widget.onDirectionChanged(ActivityDirectionFilter.all);
                      widget.onCategoryChanged(null);
                      widget.onSearchChanged();
                    },
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Clear filters'),
                  ),
                ] else if (allRows.isEmpty) ...[
                  Text(
                    'No transactions yet',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your MoMo sends and cash purchases appear here once logged or scanned.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => showQuickLogSheet(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: brand.primaryFill,
                      foregroundColor: brand.onPrimaryFill,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(180, 48),
                    ),
                    child: const Text('Quick-log spending'),
                  ),
                ] else ...[
                  Text(
                    'No transactions in this cycle',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Switch cycles above or log cash spending.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                ],
              ],
            ),
          )
        else
          for (final group in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: MergeSemantics(
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      Text(
                        group.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (group.netPesewas != 0)
                        WallyMoneyText(
                          group.netPesewas,
                          blurred: widget.blur,
                          showSign: true,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: group.netPesewas > 0
                                ? semantic.positive
                                : semantic.mutedText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            WallyCard(
              child: Column(
                children: [
                  for (var i = 0; i < group.items.length; i++) ...[
                    if (i > 0) const WallyCardDivider(),
                    ActivityStaggeredRowEntrance(
                      controller: _entranceController,
                      index: group.firstAnimIndex + i,
                      child: TransactionRow(
                        key: ValueKey(
                          'txn_row_${group.items[i].transaction.id}',
                        ),
                        item: group.items[i],
                        blur: widget.blur,
                        nowUtc: nowUtc,
                        underDayHeader: true,
                        onTap: () => showTransactionDetailSheet(
                          context,
                          item: group.items[i],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _ActivityDayGroup {
  const _ActivityDayGroup({
    required this.title,
    required this.netPesewas,
    required this.firstAnimIndex,
    required this.items,
  });

  final String title;
  final int netPesewas;
  final int firstAnimIndex;
  final List<TransactionWithCategory> items;
}
