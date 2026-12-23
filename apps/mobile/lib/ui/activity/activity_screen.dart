import 'dart:math' as math;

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
import 'activity_filter_sheet.dart';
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
  bool _searchOpen = false;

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
      animationDuration: reduceMotion ? Duration.zero : WallyMotion.quick,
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

  void _closeSearch() {
    _searchController.clear();
    setState(() => _searchOpen = false);
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    List<Category> categories,
  ) async {
    final result = await showActivityFilterSheet(
      context,
      categories: categories,
      initialDirection: _directionFilter,
      initialCategoryId: _selectedCategoryId,
    );
    if (result == null || !mounted) return;
    setState(() {
      _directionFilter = result.$1;
      _selectedCategoryId = result.$2;
    });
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
    final brand = WallyTheme.brandOf(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeFilterCount =
        (_directionFilter != ActivityDirectionFilter.all ? 1 : 0) +
        (_selectedCategoryId != null ? 1 : 0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: const ValueKey('activity_screen'),
        backgroundColor: brand.page,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              key: const ValueKey('activity_header_band'),
              padding: EdgeInsets.fromLTRB(16, topInset + 12, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) {
                      final onAll = _tabController.index == 0;
                      if (onAll && _searchOpen) {
                        return _ActivitySearchRow(
                          controller: _searchController,
                          onChanged: () => setState(() {}),
                          onClose: _closeSearch,
                        );
                      }
                      return Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Activity',
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                _ActivityCaptureStatus(
                                  permissionState: appState?.smsPermissionState,
                                  scanState: scanState,
                                ),
                              ],
                            ),
                          ),
                          if (onAll) ...[
                            IconButton(
                              key: const ValueKey('activity_search_button'),
                              tooltip: 'Search',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () =>
                                  setState(() => _searchOpen = true),
                              icon: const Icon(Icons.search),
                            ),
                            _ActivityFilterControl(
                              activeCount: activeFilterCount,
                              onPressed: () =>
                                  _openFilterSheet(context, categories),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ActivitySegments(
                      controller: _tabController,
                      toSortCount: toSortCount,
                      unrecognisedCount: unrecognisedCount,
                    ),
                  ),
                ],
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
                    blur: appState?.balanceBlur ?? false,
                    isLoading: !unrecognisedAsync.hasValue,
                    nowUtc: nowUtc,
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

/// All · To sort · Unrecognised as one segmented control. Counts show only
/// above 0 (VIS-3), in orange (CON-4). Each segment is as wide as its label,
/// with the spare width shared out, and the control scrolls instead of
/// clipping once the labels no longer fit.
class _ActivitySegments extends StatelessWidget {
  const _ActivitySegments({
    required this.controller,
    required this.toSortCount,
    required this.unrecognisedCount,
  });

  final TabController controller;
  final int toSortCount;
  final int unrecognisedCount;

  static const double _minLabelPadding = 12;
  static const double _countGap = 8;
  static const List<String> _labels = ['All', 'To sort', 'Unrecognised'];
  static const TextStyle _labelStyle = TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final counts = [0, toSortCount, unrecognisedCount];

    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: _labelStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    Widget segment(String label, int count) {
      // 46 + the TabBar's 2 dp indicator weight = a 48 dp target (A11Y-2).
      return Tab(
        height: 46,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1),
            if (count > 0) ...[
              const SizedBox(width: _countGap),
              Text(
                '$count',
                style: TextStyle(
                  color: semantic.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        var contentWidth = 0.0;
        for (var i = 0; i < _labels.length; i++) {
          contentWidth += measure(_labels[i]);
          if (counts[i] > 0) {
            contentWidth += _countGap + measure('${counts[i]}');
          }
        }
        final spare =
            (constraints.maxWidth - contentWidth) / (2 * _labels.length);
        final labelPadding = math.max(_minLabelPadding, spare).floorToDouble();

        // Clipped so tabs scrolling at large text tuck under the pill's
        // rounded ends instead of a hard edge.
        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DecoratedBox(
            decoration: BoxDecoration(color: brand.ink.withValues(alpha: 0.06)),
            child: TabBar(
              controller: controller,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              splashBorderRadius: BorderRadius.circular(999),
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(4),
              labelPadding: EdgeInsets.symmetric(horizontal: labelPadding),
              onTap: (_) => HapticFeedback.selectionClick(),
              indicator: BoxDecoration(
                color: segmentPillColor(context),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              labelColor: theme.colorScheme.onSurface,
              unselectedLabelColor: semantic.mutedText,
              labelStyle: _labelStyle,
              unselectedLabelStyle: _labelStyle.copyWith(
                fontWeight: FontWeight.w500,
              ),
              tabs: [
                for (var i = 0; i < _labels.length; i++)
                  segment(_labels[i], counts[i]),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Filter as a plain icon; while filters are on it becomes a tonal pill that
/// names how many, so the active state is never hidden.
class _ActivityFilterControl extends StatelessWidget {
  const _ActivityFilterControl({
    required this.activeCount,
    required this.onPressed,
  });

  final int activeCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const key = ValueKey('activity_filter_button');
    if (activeCount == 0) {
      return IconButton(
        key: key,
        tooltip: 'Filter',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onPressed,
        icon: const Icon(Icons.tune),
      );
    }
    return FilledButton.tonalIcon(
      key: key,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const StadiumBorder(),
      ),
      icon: const Icon(Icons.tune, size: 18),
      label: Text(
        'Filter · $activeCount',
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      ),
    );
  }
}

class _ActivitySearchRow extends StatelessWidget {
  const _ActivitySearchRow({
    required this.controller,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('activity_search_field'),
            controller: controller,
            autofocus: true,
            onChanged: (_) => onChanged(),
            textInputAction: TextInputAction.search,
            style: theme.textTheme.bodyLarge,
            decoration: InputDecoration(
              hintText: 'Search',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: brand.raisedSurface,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: WallyTheme.cardOutline(context),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        TextButton(
          key: const ValueKey('activity_search_close'),
          onPressed: onClose,
          style: TextButton.styleFrom(
            foregroundColor: brand.primaryFill,
            minimumSize: const Size(48, 48),
          ),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Capture status under the title (VIS-2).
class _ActivityCaptureStatus extends StatelessWidget {
  const _ActivityCaptureStatus({
    required this.permissionState,
    required this.scanState,
  });

  final SmsPermissionState? permissionState;
  final ScanProgressState scanState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: semantic.mutedText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (scanState.isScanning) {
      return Text(
        scanState.total > 0
            ? 'Reading messages: ${scanState.done} of ${scanState.total}'
            : 'Reading messages',
        style: muted,
      );
    }

    if (permissionState != SmsPermissionState.granted) {
      return InkWell(
        onTap: () =>
            showEnableCaptureSheet(context, permissionState: permissionState),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 18, color: semantic.warning),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Capture off: tap to turn on',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Text('Up to date', style: muted);
  }
}
