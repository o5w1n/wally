import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/cycle_switcher.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'activity_filter_sheet.dart';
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

    final entries = <_ActivityEntry>[];
    var groupIndex = 0;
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
      entries.add(
        _ActivityDayHeader(
          AccraTime.formatDayHeader(
            group.first.transaction.occurredAt,
            nowUtc: nowUtc,
          ),
          dayNet,
          showTopDivider: groupIndex > 0,
        ),
      );
      groupIndex++;
      for (final item in group) {
        entries.add(_ActivityTxnEntry(item, animIndex: txnAnimIndex++));
      }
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

    final searchField = TextField(
      key: const ValueKey('activity_search_field'),
      controller: widget.searchController,
      onChanged: (_) => widget.onSearchChanged(),
      style: theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        hintText: 'Search name, note, or reference',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: query.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () {
                  widget.searchController.clear();
                  widget.onSearchChanged();
                },
                icon: const Icon(Icons.close),
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        isDense: true,
      ),
    );

    final filterButton = activeFilterCount > 0
        ? FilledButton.tonalIcon(
            key: const ValueKey('activity_filter_button'),
            onPressed: () => _openFilterSheet(context),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(
              'Filter · $activeFilterCount',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          )
        : OutlinedButton.icon(
            key: const ValueKey('activity_filter_button'),
            onPressed: () => _openFilterSheet(context),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              side: BorderSide(color: brand.subtleBorder),
            ),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Filter'),
          );

    final cardColor = theme.brightness == Brightness.dark
        ? const Color(0xFF2E2E2E)
        : WallyBrandPalette.light.paper;

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 36,
              child: ColoredBox(color: WallyBrandPalette.light.deepGreen),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Material(
                key: const ValueKey('activity_cycle_card'),
                color: cardColor,
                elevation: theme.brightness == Brightness.light ? 1 : 0,
                shadowColor: Colors.black.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: brand.subtleTrack),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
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
          ],
        ),
        if (cycleRows.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: ActivitySummaryStrip(
              totals: cycleTotals,
              blur: widget.blur,
              stacked: stacked,
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stacked) ...[
                searchField,
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [filterButton]),
              ] else
                Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 8),
                    filterButton,
                  ],
                ),
              if (activeFilterCount > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.directionFilter != ActivityDirectionFilter.all)
                      OutlinedButton.icon(
                        onPressed: () => widget.onDirectionChanged(
                          ActivityDirectionFilter.all,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.close, size: 16),
                        label: Text(
                          widget.directionFilter ==
                                  ActivityDirectionFilter.outflow
                              ? 'Money Out'
                              : 'Money In',
                        ),
                      ),
                    if (selectedCategory != null)
                      OutlinedButton.icon(
                        onPressed: () => widget.onCategoryChanged(null),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: const StadiumBorder(),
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
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        if (!widget.cycleRowsAsync.hasValue)
          const WallyListSkeleton(shrinkWrap: true)
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              children: [
                const WallyMascot(
                  key: ValueKey('activity_empty_wally'),
                  mood: WallyMood.content,
                  size: 84,
                ),
                const SizedBox(height: 12),
                if (cycleRows.isNotEmpty) ...[
                  Text(
                    'No transactions match your filter.',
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
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                    child: const Text(
                      'Quick-log spending',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ] else ...[
                  Text(
                    'No transactions in this cycle',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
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
          for (final entry in entries)
            switch (entry) {
              _ActivityDayHeader(
                :final title,
                :final netPesewas,
                :final showTopDivider,
              ) =>
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showTopDivider)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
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
                                title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (netPesewas != 0)
                                WallyMoneyText(
                                  netPesewas,
                                  blurred: widget.blur,
                                  showSign: true,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: netPesewas > 0
                                        ? semantic.positive
                                        : semantic.mutedText,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              _ActivityTxnEntry(:final item, :final animIndex) =>
                ActivityStaggeredRowEntrance(
                  controller: _entranceController,
                  index: animIndex,
                  child: TransactionRow(
                    key: ValueKey('txn_row_${item.transaction.id}'),
                    showFee: true,
                    item: item,
                    blur: widget.blur,
                    nowUtc: nowUtc,
                    onTap: () =>
                        showTransactionDetailSheet(context, item: item),
                  ),
                ),
            },
      ],
    );
  }

  Future<void> _openFilterSheet(BuildContext context) async {
    final result = await showActivityFilterSheet(
      context,
      categories: widget.categories,
      initialDirection: widget.directionFilter,
      initialCategoryId: widget.selectedCategoryId,
    );
    if (result == null) return;
    widget.onDirectionChanged(result.$1);
    widget.onCategoryChanged(result.$2);
  }
}

sealed class _ActivityEntry {
  const _ActivityEntry();
}

class _ActivityDayHeader extends _ActivityEntry {
  final String title;
  final int netPesewas;
  final bool showTopDivider;
  const _ActivityDayHeader(
    this.title,
    this.netPesewas, {
    required this.showTopDivider,
  });
}

class _ActivityTxnEntry extends _ActivityEntry {
  final TransactionWithCategory item;
  final int animIndex;
  const _ActivityTxnEntry(this.item, {required this.animIndex});
}
