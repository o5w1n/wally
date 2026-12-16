import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/cycle_switcher.dart';
import '../shared/enable_capture_sheet.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'redacted_preview_sheet.dart';
import 'sort_sheet.dart';
import 'transaction_detail_sheet.dart';

enum _DirectionFilter { all, outflow, inflow }

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double _stackedFilterScale = 1.5;

const Duration _rowEntranceDuration = Duration(milliseconds: 220);
const Duration _rowStaggerDelay = Duration(milliseconds: 35);
const int _maxStaggeredRows = 8;

/// Activity ledger screen with All, To Sort, and Unrecognised tabs (VIS-2, FR-09, FR-11).
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({
    super.key,
    this.initialTab = 'all',
    this.initialCategoryId,
  });

  final String initialTab;
  final String? initialCategoryId;

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  _DirectionFilter _directionFilter = _DirectionFilter.all;
  String? _selectedCategoryId;
  int _cycleOffset = 0;

  bool _allAnimatedOnce = false;
  bool _toSortAnimatedOnce = false;
  bool _unrecognisedAnimatedOnce = false;

  int _tabIndexFor(String tab) {
    return switch (tab) {
      'to_sort' => 1,
      'unrecognised' => 2,
      _ => 0,
    };
  }

  bool? _reduceMotion;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A11Y-4: TabController's duration is fixed at creation, so rebuild it
    // when the system reduced-motion setting changes.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion == _reduceMotion) return;
    final previous = _reduceMotion == null ? null : _tabController;
    _reduceMotion = reduceMotion;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: previous?.index ?? _tabIndexFor(widget.initialTab),
      animationDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
    );
    previous?.dispose();
  }

  @override
  void didUpdateWidget(covariant ActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      final target = _tabIndexFor(widget.initialTab);
      if (_tabController.index != target) {
        _tabController.animateTo(target);
      }
    }
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _selectedCategoryId = widget.initialCategoryId;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final scanState = ref.watch(scanProgressProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final cycleRowsAsync = ref.watch(
      cycleTransactionsByOffsetProvider(_cycleOffset),
    );
    final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final unrecognisedAsync = ref.watch(unrecognisedListProvider);
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;
    final unrecognised =
        unrecognisedAsync.asData?.value ?? const <RawMessage>[];
    final unrecognisedCount = unrecognised.length;

    final startDay = plan?.cycleStartDay ?? 1;
    final nowUtc = ref.watch(clockProvider)();
    final cycle = AccraCycle.forOffset(nowUtc, startDay, _cycleOffset);
    final topInset = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    const brandLight = WallyBrandPalette.light;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: const ValueKey('activity_screen'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              key: const ValueKey('activity_header_band'),
              color: brandLight.deepGreen,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Activity',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: brandLight.paper,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _ActivityCapturePill(
                          permissionState: appState?.smsPermissionState,
                          scanState: scanState,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedBuilder(
                      animation: _tabController,
                      builder: (context, _) {
                        final selected = _tabController.index;
                        return TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          dividerColor: Colors.transparent,
                          splashBorderRadius: BorderRadius.circular(999),
                          indicatorSize: TabBarIndicatorSize.tab,
                          labelPadding: const EdgeInsets.only(right: 8),
                          indicatorPadding: EdgeInsets.zero,
                          indicator: BoxDecoration(
                            color: brandLight.butter,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          labelColor: brandLight.charcoal,
                          unselectedLabelColor: brandLight.paper,
                          labelStyle: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          tabs: [
                            _SegmentedPillTab(
                              label: 'All',
                              selected: selected == 0,
                            ),
                            _SegmentedPillTab(
                              label: toSortCount > 0
                                  ? 'To Sort ($toSortCount)'
                                  : 'To Sort',
                              selected: selected == 1,
                            ),
                            _SegmentedPillTab(
                              label: unrecognisedCount > 0
                                  ? 'Unrecognised ($unrecognisedCount)'
                                  : 'Unrecognised',
                              selected: selected == 2,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _AllTransactionsTab(
                    transactionsAsync: transactionsAsync,
                    cycleRowsAsync: cycleRowsAsync,
                    cycle: cycle,
                    cycleOffset: _cycleOffset,
                    categories: categories,
                    searchController: _searchController,
                    directionFilter: _directionFilter,
                    selectedCategoryId: _selectedCategoryId,
                    blur: appState?.balanceBlur ?? false,
                    animateOnFirstLoad: !_allAnimatedOnce,
                    onFirstLoadAnimated: () {
                      if (!_allAnimatedOnce && mounted) {
                        setState(() => _allAnimatedOnce = true);
                      }
                    },
                    onPreviousCycle: () => setState(() => _cycleOffset--),
                    onNextCycle: () => setState(() {
                      if (_cycleOffset < 0) _cycleOffset++;
                    }),
                    onSearchChanged: () => setState(() {}),
                    onDirectionChanged: (f) =>
                        setState(() => _directionFilter = f),
                    onCategoryChanged: (id) =>
                        setState(() => _selectedCategoryId = id),
                  ),
                  _ToSortTab(
                    transactionsAsync: transactionsAsync,
                    blur: appState?.balanceBlur ?? false,
                    animateOnFirstLoad: !_toSortAnimatedOnce,
                    onFirstLoadAnimated: () {
                      if (!_toSortAnimatedOnce && mounted) {
                        setState(() => _toSortAnimatedOnce = true);
                      }
                    },
                  ),
                  _UnrecognisedTab(
                    unrecognised: unrecognised,
                    isLoading: !unrecognisedAsync.hasValue,
                    animateOnFirstLoad: !_unrecognisedAnimatedOnce,
                    onFirstLoadAnimated: () {
                      if (!_unrecognisedAnimatedOnce && mounted) {
                        setState(() => _unrecognisedAnimatedOnce = true);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedPillTab extends StatelessWidget {
  const _SegmentedPillTab({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    const brandLight = WallyBrandPalette.light;
    return Tab(
      height: 48,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected
              ? Colors.transparent
              : brandLight.paper.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(label),
      ),
    );
  }
}

class _ActivityCapturePill extends StatelessWidget {
  const _ActivityCapturePill({
    required this.permissionState,
    required this.scanState,
  });

  final SmsPermissionState? permissionState;
  final ScanProgressState scanState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const brandLight = WallyBrandPalette.light;

    if (scanState.isScanning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: brandLight.paper.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Reading messages: ${scanState.done} of ${scanState.total}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: brandLight.paper,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    if (permissionState != SmsPermissionState.granted) {
      return Material(
        color: brandLight.butter,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () =>
              showEnableCaptureSheet(context, permissionState: permissionState),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Center(
                child: Text(
                  'Capture off: tap to turn on',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: brandLight.charcoal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Text(
      'Up to date',
      style: theme.textTheme.bodyMedium?.copyWith(
        color: brandLight.onGreenMuted,
      ),
    );
  }
}

class _AllTransactionsTab extends ConsumerStatefulWidget {
  const _AllTransactionsTab({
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
  final _DirectionFilter directionFilter;
  final String? selectedCategoryId;
  final bool blur;
  final bool animateOnFirstLoad;
  final VoidCallback onFirstLoadAnimated;
  final VoidCallback onPreviousCycle;
  final VoidCallback onNextCycle;
  final VoidCallback onSearchChanged;
  final ValueChanged<_DirectionFilter> onDirectionChanged;
  final ValueChanged<String?> onCategoryChanged;

  @override
  ConsumerState<_AllTransactionsTab> createState() =>
      _AllTransactionsTabState();
}

class _AllTransactionsTabState extends ConsumerState<_AllTransactionsTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    final totalMs =
        _rowEntranceDuration.inMilliseconds +
        _rowStaggerDelay.inMilliseconds * (_maxStaggeredRows - 1);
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
  void didUpdateWidget(covariant _AllTransactionsTab oldWidget) {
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
      if (widget.directionFilter == _DirectionFilter.outflow &&
          txn.direction != Direction.outflow) {
        return false;
      }
      if (widget.directionFilter == _DirectionFilter.inflow &&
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
        (widget.directionFilter != _DirectionFilter.all ? 1 : 0) +
        (widget.selectedCategoryId != null ? 1 : 0);
    final selectedCategory = widget.selectedCategoryId == null
        ? null
        : widget.categories
              .where((c) => c.id == widget.selectedCategoryId)
              .firstOrNull;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedFilterScale;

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
            child: _ActivitySummaryStrip(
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
                    if (widget.directionFilter != _DirectionFilter.all)
                      OutlinedButton.icon(
                        onPressed: () =>
                            widget.onDirectionChanged(_DirectionFilter.all),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.close, size: 16),
                        label: Text(
                          widget.directionFilter == _DirectionFilter.outflow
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
                        widget.onDirectionChanged(_DirectionFilter.all);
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
                      widget.onDirectionChanged(_DirectionFilter.all);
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
                _StaggeredRowEntrance(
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
    final result = await showModalBottomSheet<(_DirectionFilter, String?)>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
      builder: (_) => _ActivityFilterSheet(
        categories: widget.categories,
        initialDirection: widget.directionFilter,
        initialCategoryId: widget.selectedCategoryId,
      ),
    );
    if (result == null) return;
    widget.onDirectionChanged(result.$1);
    widget.onCategoryChanged(result.$2);
  }
}

class _ActivitySummaryStrip extends StatelessWidget {
  const _ActivitySummaryStrip({
    required this.totals,
    required this.blur,
    required this.stacked,
  });

  final PeriodTotals totals;
  final bool blur;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final outflowValue = totals.totalOutflow > 0 ? -totals.totalOutflow : 0;

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SummaryStackedRow(
            label: 'Money in',
            pesewas: totals.moneyIn,
            showSign: true,
            blur: blur,
            color: semantic.positive,
          ),
          const SizedBox(height: 6),
          _SummaryStackedRow(
            label: 'Outflow',
            pesewas: outflowValue,
            blur: blur,
            color: colors.onSurface,
          ),
          const SizedBox(height: 6),
          _SummaryStackedRow(
            label: 'Fees',
            pesewas: totals.fees,
            blur: blur,
            color: semantic.warning,
            labelColor: semantic.warning,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _SummaryColumn(
            label: 'Money in',
            pesewas: totals.moneyIn,
            showSign: true,
            blur: blur,
            color: semantic.positive,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryColumn(
            label: 'Outflow',
            pesewas: outflowValue,
            blur: blur,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryColumn(
            label: 'Fees',
            pesewas: totals.fees,
            blur: blur,
            color: semantic.warning,
            labelColor: semantic.warning,
          ),
        ),
      ],
    );
  }
}

class _SummaryColumn extends StatelessWidget {
  const _SummaryColumn({
    required this.label,
    required this.pesewas,
    required this.blur,
    required this.color,
    this.showSign = false,
    this.labelColor,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;
  final bool showSign;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: labelColor ?? semantic.mutedText,
            ),
          ),
          const SizedBox(height: 2),
          WallyMoneyText(
            pesewas,
            blurred: blur,
            showSign: showSign,
            trimZeroDecimals: true,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStackedRow extends StatelessWidget {
  const _SummaryStackedRow({
    required this.label,
    required this.pesewas,
    required this.blur,
    required this.color,
    this.showSign = false,
    this.labelColor,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;
  final bool showSign;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return MergeSemantics(
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: labelColor ?? semantic.mutedText,
              ),
            ),
            WallyMoneyText(
              pesewas,
              blurred: blur,
              showSign: showSign,
              trimZeroDecimals: true,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCanvasBridge extends StatelessWidget {
  const _HeaderCanvasBridge();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: WallyBrandPalette.light.deepGreen,
      child: Container(
        height: 16,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}

class _ToSortTab extends ConsumerStatefulWidget {
  const _ToSortTab({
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
  ConsumerState<_ToSortTab> createState() => _ToSortTabState();
}

class _ToSortTabState extends ConsumerState<_ToSortTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    final totalMs =
        _rowEntranceDuration.inMilliseconds +
        _rowStaggerDelay.inMilliseconds * (_maxStaggeredRows - 1);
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
  void didUpdateWidget(covariant _ToSortTab oldWidget) {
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
          const _HeaderCanvasBridge(),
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
      return Column(
        children: const [
          _HeaderCanvasBridge(),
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
          _HeaderCanvasBridge(),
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
        if (index == 0) return const _HeaderCanvasBridge();
        final itemIndex = index - 1;
        final item = toSort[itemIndex];
        return _StaggeredRowEntrance(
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

class _UnrecognisedTab extends StatefulWidget {
  const _UnrecognisedTab({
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
  State<_UnrecognisedTab> createState() => _UnrecognisedTabState();
}

class _UnrecognisedTabState extends State<_UnrecognisedTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    final totalMs =
        _rowEntranceDuration.inMilliseconds +
        _rowStaggerDelay.inMilliseconds * (_maxStaggeredRows - 1);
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
  void didUpdateWidget(covariant _UnrecognisedTab oldWidget) {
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
      return Column(
        children: const [
          _HeaderCanvasBridge(),
          Expanded(child: WallyListSkeleton()),
        ],
      );
    }
    if (widget.unrecognised.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const _HeaderCanvasBridge(),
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
        if (index == 0) return const _HeaderCanvasBridge();
        final itemIndex = index - 1;
        final raw = widget.unrecognised[itemIndex];
        final redacted = AlertRedactor().redact(raw.body);
        return _StaggeredRowEntrance(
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

class _StaggeredRowEntrance extends StatelessWidget {
  const _StaggeredRowEntrance({
    required this.controller,
    required this.index,
    required this.child,
  });

  final AnimationController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (index >= _maxStaggeredRows || controller.value == 1) {
      return child;
    }
    final totalMs = controller.duration?.inMilliseconds ?? 1;
    final start = (_rowStaggerDelay.inMilliseconds * index) / totalMs;
    final end =
        (_rowStaggerDelay.inMilliseconds * index +
            _rowEntranceDuration.inMilliseconds) /
        totalMs;
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(
        start.clamp(0.0, 1.0),
        end.clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, child) {
        final t = anim.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
    );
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

class _ActivityFilterSheet extends StatefulWidget {
  const _ActivityFilterSheet({
    required this.categories,
    required this.initialDirection,
    required this.initialCategoryId,
  });

  final List<Category> categories;
  final _DirectionFilter initialDirection;
  final String? initialCategoryId;

  @override
  State<_ActivityFilterSheet> createState() => _ActivityFilterSheetState();
}

class _ActivityFilterSheetState extends State<_ActivityFilterSheet> {
  late _DirectionFilter _direction;
  String? _categoryId;

  @override
  void initState() {
    super.initState();
    _direction = widget.initialDirection;
    _categoryId = widget.initialCategoryId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _direction = _DirectionFilter.all;
                      _categoryId = null;
                    });
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Reset'),
                ),
                const Spacer(),
                Text(
                  'Filter',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Direction',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey('filter_direction_all'),
                  label: const Text('All'),
                  selected: _direction == _DirectionFilter.all,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.all),
                ),
                ChoiceChip(
                  key: const ValueKey('filter_direction_outflow'),
                  label: const Text('Money Out'),
                  selected: _direction == _DirectionFilter.outflow,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.outflow),
                ),
                ChoiceChip(
                  key: const ValueKey('filter_direction_inflow'),
                  label: const Text('Money In'),
                  selected: _direction == _DirectionFilter.inflow,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.inflow),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Category',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            _FilterCategoryRow(
              key: const ValueKey('filter_category_all'),
              label: 'All categories',
              icon: Icons.apps_outlined,
              iconColor: semantic.mutedText,
              tintColor: brand.subtleTrack.withValues(alpha: 0.45),
              selected: _categoryId == null,
              onTap: () => setState(() => _categoryId = null),
            ),
            for (final cat in widget.categories)
              _FilterCategoryRow(
                key: ValueKey('filter_category_${cat.slug}'),
                label: cat.name,
                icon: categoryIconData(cat.icon),
                iconColor: legibleIconColor(
                  parseHexColor(cat.colorHex),
                  colors.surface,
                  theme.brightness,
                ),
                tintColor: parseHexColor(cat.colorHex).withValues(alpha: 0.14),
                selected: _categoryId == cat.id,
                onTap: () => setState(
                  () => _categoryId = _categoryId == cat.id ? null : cat.id,
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('activity_filter_apply_button'),
              onPressed: () =>
                  Navigator.of(context).pop((_direction, _categoryId)),
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(
                'Apply filters',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterCategoryRow extends StatelessWidget {
  const _FilterCategoryRow({
    super.key,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.tintColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color tintColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: tintColor,
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check, color: theme.colorScheme.primary, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
