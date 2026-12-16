import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/enable_capture_sheet.dart';
import '../theme/wally_theme.dart';
import 'activity_all_tab.dart';
import 'activity_queue_tabs.dart';
import 'activity_widgets.dart';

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
  ActivityDirectionFilter _directionFilter = ActivityDirectionFilter.all;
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
                          onTap: (_) => HapticFeedback.selectionClick(),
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
                  ActivityAllTab(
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
                  ActivityToSortTab(
                    transactionsAsync: transactionsAsync,
                    blur: appState?.balanceBlur ?? false,
                    animateOnFirstLoad: !_toSortAnimatedOnce,
                    onFirstLoadAnimated: () {
                      if (!_toSortAnimatedOnce && mounted) {
                        setState(() => _toSortAnimatedOnce = true);
                      }
                    },
                  ),
                  ActivityUnrecognisedTab(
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tab(
      height: 48,
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : WallyMotion.filterPill,
        curve: WallyMotion.easeOut,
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
