import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../shell/wally_dock.dart';
import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../../domain/month_strip.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/loading_skeleton.dart';
import '../shared/month_day_picker.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'activity_month_totals.dart';
import 'activity_widgets.dart';
import 'transaction_detail_sheet.dart';

/// All transactions tab in Activity: the month's totals and strip, then its
/// payments by day. The strip stays put while the list scrolls, so dragging
/// along it can move the list underneath.
class ActivityAllTab extends ConsumerStatefulWidget {
  const ActivityAllTab({
    super.key,
    required this.transactionsAsync,
    required this.cycleRowsAsync,
    required this.cycle,
    required this.categories,
    required this.searchController,
    required this.directionFilter,
    required this.selectedCategoryId,
    required this.blur,
    required this.animateOnFirstLoad,
    required this.onFirstLoadAnimated,
    required this.onSearchChanged,
    required this.onDirectionChanged,
    required this.onCategoryChanged,
  });

  final AsyncValue<List<TransactionWithCategory>> transactionsAsync;
  final AsyncValue<List<TransactionWithCategory>> cycleRowsAsync;
  final AccraCycleRange cycle;
  final List<Category> categories;
  final TextEditingController searchController;
  final ActivityDirectionFilter directionFilter;
  final String? selectedCategoryId;
  final bool blur;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;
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

  /// The list grows both ways from this sliver, so putting a day first in it
  /// lands exactly on that day, however many payments come before.
  final _anchorKey = GlobalKey();
  final _scrollController = ScrollController();
  int? _selectedDay;
  int? _anchorDay;

  late Object _showing;

  Object _whatIsShown() => (
    widget.cycle.range.startUtcMs,
    widget.cycle.range.endUtcMs,
    widget.directionFilter,
    widget.selectedCategoryId,
    widget.searchController.text.trim(),
  );

  void _pickDay(int day) => setState(() => _selectedDay = day);

  void _showSelectedDay() {
    setState(() => _anchorDay = _selectedDay);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    _showing = _whatIsShown();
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
  void didUpdateWidget(covariant ActivityAllTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final showing = _whatIsShown();
    if (showing != _showing) {
      // A different list starts from its newest day.
      _showing = showing;
      _selectedDay = null;
      _anchorDay = null;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    }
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
    _scrollController.dispose();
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
    final strip = MonthStripData.compute(
      rows: cycleRows,
      cycle: widget.cycle,
      nowUtc: nowUtc,
      budget: ref.watch(safeToSpendProvider).asData?.value,
    );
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
      final outPesewas = MonthStripData.moneyOut(group);
      final paidOut = group.where(
        (item) => MonthStripData.moneyOut([item]) > 0,
      );
      // One payment is already its own total, unless a fee came on top.
      final rowSaysIt =
          paidOut.length == 1 &&
          paidOut.single.transaction.amountPesewas >= outPesewas;
      groups.add(
        _ActivityDayGroup(
          dayIndex: strip.indexOf(group.first.transaction.occurredAt),
          title: AccraTime.formatDayHeader(
            group.first.transaction.occurredAt,
            nowUtc: nowUtc,
          ),
          outPesewas: rowSaysIt ? 0 : outPesewas,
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

    // The newest day comes first, so the day to land on is the picked one or,
    // if it has nothing to show, the last one before it.
    final anchorDay = _anchorDay;
    final anchorGroup = anchorDay == null
        ? -1
        : groups.indexWhere((group) => group.dayIndex <= anchorDay);

    // Pinned, the list follows every pick. Otherwise it waits for a finger to
    // lift off the strip, because moving it takes the strip and buttons along.
    MonthDayPicker? headerWhen({required bool pinned}) => cycleRows.isEmpty
        ? null
        : MonthDayPicker(
            keyPrefix: 'activity',
            atRest: ActivityMonthTotals(
              key: const ValueKey('activity_month_totals'),
              totals: cycleTotals,
              blur: widget.blur,
            ),
            strip: strip,
            selectedDay: _selectedDay,
            nowUtc: nowUtc,
            blur: widget.blur,
            onPick: (day) {
              // Out of the way of the list, if a search left it open.
              SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
              _pickDay(day);
              if (pinned) _showSelectedDay();
            },
            onPickEnd: _showSelectedDay,
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        // On a short screen or at very large text, a header that stayed put
        // would leave no room for the list, so it scrolls with it.
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final pinned = constraints.maxHeight >= 240 + 80 * textScale;
        final header = headerWhen(pinned: pinned);
        final sections = <Widget>[
          if (!pinned) ?header,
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
                      onPressed: () => widget.onDirectionChanged(
                        ActivityDirectionFilter.all,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: const StadiumBorder(),
                        side: BorderSide(color: brand.subtleBorder),
                      ),
                      icon: const Icon(Icons.close, size: 16),
                      label: Text(
                        widget.directionFilter ==
                                ActivityDirectionFilter.outflow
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
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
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
                      style: theme.textTheme.titleMedium,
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
                    WallyTactilePress(
                      child: FilledButton(
                        onPressed: () => showQuickLogSheet(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: brand.primaryFill,
                          foregroundColor: brand.onPrimaryFill,
                          shape: const StadiumBorder(),
                          minimumSize: const Size(180, 48),
                        ),
                        child: const Text('Quick-log spending'),
                      ),
                    ),
                  ] else ...[
                    Text(
                      'No transactions in this cycle',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pick another month above, or log cash spending.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ];
        final anchor = anchorGroup < 0 ? 0 : sections.length + anchorGroup;
        final count = sections.length + groups.length;
        Widget section(int index) => index < sections.length
            ? sections[index]
            : _day(groups[index - sections.length], nowUtc);

        final list = CustomScrollView(
          key: const ValueKey('activity_all_list'),
          controller: _scrollController,
          center: _anchorKey,
          slivers: [
            SliverList.builder(
              itemCount: anchor,
              itemBuilder: (context, i) => section(anchor - 1 - i),
            ),
            SliverPadding(
              key: _anchorKey,
              padding: WallyDock.scrollPadding(context),
              sliver: SliverList.builder(
                itemCount: count - anchor,
                itemBuilder: (context, i) => section(anchor + i),
              ),
            ),
          ],
        );
        // Scrolling on by hand is done with the picked day, so the month's
        // totals come back.
        final followed = NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction != ScrollDirection.idle &&
                _selectedDay != null) {
              setState(() => _selectedDay = null);
            }
            return false;
          },
          child: list,
        );
        if (!pinned || header == null) return followed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(child: followed),
          ],
        );
      },
    );
  }

  Widget _day(_ActivityDayGroup group, DateTime nowUtc) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Column(
      key: ValueKey('activity_day_${group.dayIndex}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(group.title, style: theme.textTheme.titleSmall),
                if (group.outPesewas > 0)
                  WallyMoneyText(
                    group.outPesewas,
                    blurred: widget.blur,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ),
        for (var i = 0; i < group.items.length; i++)
          WallyStaggeredEntrance(
            controller: _entranceController,
            index: group.firstAnimIndex + i,
            child: TransactionRow(
              key: ValueKey('txn_row_${group.items[i].transaction.id}'),
              item: group.items[i],
              blur: widget.blur,
              nowUtc: nowUtc,
              underDayHeader: true,
              onTap: () =>
                  showTransactionDetailSheet(context, item: group.items[i]),
            ),
          ),
      ],
    );
  }
}

class _ActivityDayGroup {
  const _ActivityDayGroup({
    required this.dayIndex,
    required this.title,
    required this.outPesewas,
    required this.firstAnimIndex,
    required this.items,
  });

  /// The day's place in the cycle, 0 for its first.
  final int dayIndex;
  final String title;

  /// Money out by the strip's rule, or 0 when there is no total to add.
  final int outPesewas;
  final int firstAnimIndex;
  final List<TransactionWithCategory> items;
}
