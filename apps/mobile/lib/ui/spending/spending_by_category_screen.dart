import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/month_strip.dart';
import '../../domain/spending_breakdown.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/cycle_picker.dart';
import '../shared/loading_skeleton.dart';
import '../shared/month_day_picker.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_page_header.dart' show wallyPageOverlayStyle;
import '../shell/wally_dock.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'spending_pace_section.dart';
import 'spending_ring.dart';

/// Text scale at which rows stack and the header scrolls away (A11Y-5).
const double _stackedTextScale = 1.5;

/// Past this text scale, or on a narrower screen, the total no longer fits
/// inside the ring.
const double _centreTextScale = 1.15;
const double _centreScreenWidth = 360;

/// The slice that holds the smallest rows together.
const String _otherId = 'other';
const Color _otherColor = Color(0xFF5D8C84);

String _percentLabel(int percent) => percent == 0 ? '<1%' : '$percent%';
String _spokenPercent(int percent) =>
    percent == 0 ? 'under 1 percent' : '$percent percent';

/// Where one cycle's money went: day by day, then as a ring and a list that
/// add up to the same total (spec §8.1 #6, CHR-2), and for the current cycle
/// how that compares with the usual (§7.6). Read-only.
class SpendingByCategoryScreen extends ConsumerStatefulWidget {
  const SpendingByCategoryScreen({super.key});

  @override
  ConsumerState<SpendingByCategoryScreen> createState() =>
      _SpendingByCategoryScreenState();
}

class _SpendingByCategoryScreenState
    extends ConsumerState<SpendingByCategoryScreen> {
  int _cycleOffset = 0;
  int? _selectedDay;

  /// A [SpendPart.id], or [_otherId].
  String? _selectedId;

  final _paceKey = GlobalKey();
  final _sortTheseKey = GlobalKey();

  void _showPace() {
    final section = _paceKey.currentContext;
    if (section == null) return;
    Scrollable.ensureVisible(
      section,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : WallyMotion.standard,
      curve: WallyMotion.easeOut,
    );
  }

  /// To sort is the last row, so its button would open under the dock.
  void _showSortThese() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _sortTheseKey.currentContext?.findRenderObject();
      if (!mounted || button is! RenderBox) return;
      final size = button.size;
      button.showOnScreen(
        rect: Rect.fromLTRB(
          0,
          0,
          size.width,
          size.height + MediaQuery.paddingOf(context).bottom,
        ),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : WallyMotion.standard,
        curve: WallyMotion.easeOut,
      );
    });
  }

  Future<void> _pickCycle() async {
    final offset = await showCyclePickerSheet(
      context,
      ref,
      currentOffset: _cycleOffset,
    );
    if (offset == null || !mounted) return;
    setState(() {
      _cycleOffset = offset;
      _selectedDay = null;
      _selectedId = null;
    });
  }

  /// First tap picks it out on the ring, the second opens its payments.
  void _onTap(String id, {required bool opens}) {
    HapticFeedback.lightImpact();
    if (_selectedId != id) {
      setState(() => _selectedId = id);
    } else if (opens) {
      context.go(
        '/activity?tab=all&category=${Uri.encodeQueryComponent(id)}'
        '&cycle=$_cycleOffset',
        extra: Object(),
      );
    } else {
      setState(() => _selectedId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blur =
        ref.watch(appStateStreamProvider).asData?.value.balanceBlur ?? false;
    final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final startDay = plan?.cycleStartDay ?? 1;
    final nowUtc = ref.watch(clockProvider)();
    final cycle = AccraCycle.forOffset(nowUtc, startDay, _cycleOffset);
    final rowsAsync = ref.watch(
      cycleTransactionsByOffsetProvider(_cycleOffset),
    );
    // Kept so the month list and its first month are ready to open.
    ref.watch(transactionsStreamProvider);
    final categories = {
      for (final c
          in ref.watch(activeCategoriesStreamProvider).asData?.value ??
              const <Category>[])
        c.id: c,
    };
    final rows = rowsAsync.asData?.value ?? const <TransactionWithCategory>[];
    final breakdown = SpendingBreakdown.compute(rows);
    final strip = MonthStripData.compute(
      rows: rows,
      cycle: cycle,
      nowUtc: nowUtc,
      budget: ref.watch(safeToSpendProvider).asData?.value,
    );

    final pace = _cycleOffset == 0 ? ref.watch(spendingPaceProvider) : null;

    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: WallyTheme.semanticOf(context).mutedText,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final largeText = textScale >= _stackedTextScale;
    final totalAbove =
        textScale > _centreTextScale ||
        MediaQuery.sizeOf(context).width < _centreScreenWidth;

    final slices = breakdown.slices;
    final other = slices.where((s) => s.isOther).firstOrNull;
    final known =
        _selectedId == _otherId && other != null ||
        breakdown.parts.any((p) => p.id == _selectedId);
    final selectedId = known ? _selectedId : null;
    final inOther =
        other != null && other.parts.any((part) => part.id == selectedId);

    String nameOf(SpendPart part) => switch (part.kind) {
      SpendKind.category => part.category!.name,
      SpendKind.fees => 'Fees',
      SpendKind.cash => 'Cash withdrawn',
    };
    Color colorOf(SpendPart part) {
      final category = part.category ?? categories[part.id];
      return category == null
          ? _otherColor
          : CategoryColors.resolveSpendingFill(category, theme.brightness);
    }

    IconData iconOf(SpendPart part) =>
        categoryIconData((part.category ?? categories[part.id])?.icon ?? '');

    final title = AccraCycle.formatTitle(cycle, startDay, nowUtc: nowUtc);
    final header = Padding(
      key: const ValueKey('spending_header_band'),
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 8,
        16,
        8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MonthTitle(
            key: const ValueKey('spending_month_button'),
            title: title,
            spokenTitle: 'Spending, $title',
            onTap: _pickCycle,
          ),
          ExcludeSemantics(child: Text('Spending', style: muted)),
        ],
      ),
    );

    final paceSummary = pace == null
        ? null
        : spendingPaceSummary(pace, startUtcMs: strip.startUtcMs, blur: blur);

    final summary = _Summary(
      totalPesewas: breakdown.totalOutPesewas,
      budgetPesewas: plan?.budgetPesewas,
      isPast: _cycleOffset < 0,
      blur: blur,
      percentOnly: false,
      compact: !totalAbove,
    );

    final body = <Widget>[
      if (largeText) header,
      MonthDayPicker(
        keyPrefix: 'spending',
        strip: strip,
        selectedDay: _selectedDay,
        restingDay: strip.todayIndex >= 0 ? strip.todayIndex : null,
        atRest: Text('Tap a day to see its amount', style: muted),
        nowUtc: nowUtc,
        blur: blur,
        onPick: (day) => setState(() => _selectedDay = day),
      ),
      const SizedBox(height: 16),
      if (rowsAsync.hasError)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load spending for this cycle',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        )
      else if (!rowsAsync.hasValue)
        const WallyListSkeleton(shrinkWrap: true)
      else if (breakdown.parts.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const WallyIfShown(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: WallyMascot(mood: WallyMood.content, size: 84),
                ),
              ),
              Text(
                _cycleOffset < 0
                    ? 'Nothing went out this month'
                    : 'Nothing has gone out yet this month',
                key: const ValueKey('spending_empty'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: muted?.color),
              ),
            ],
          ),
        )
      else ...[
        if (totalAbove)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: summary,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SpendingRing(
            key: const ValueKey('spending_ring_chart'),
            slices: [
              for (final slice in slices)
                RingSlice(
                  id: slice.isOther ? _otherId : slice.parts.single.id,
                  name: slice.isOther ? 'Other' : nameOf(slice.parts.single),
                  color: slice.isOther
                      ? _otherColor
                      : colorOf(slice.parts.single),
                  icon: slice.isOther
                      ? Icons.more_horiz
                      : iconOf(slice.parts.single),
                  amountPesewas: slice.amountPesewas,
                  percentLabel: _percentLabel(slice.percent),
                  named: slice.isOther,
                ),
            ],
            selectedId: inOther ? _otherId : selectedId,
            blurred: blur,
            animationKey: _cycleOffset,
            semanticsLabel: 'Spending ring, the list below reads it out',
            centre: totalAbove
                ? _Summary(
                    totalPesewas: breakdown.totalOutPesewas,
                    budgetPesewas: plan?.budgetPesewas,
                    isPast: _cycleOffset < 0,
                    blur: blur,
                    percentOnly: true,
                    compact: false,
                  )
                : summary,
            onSelect: (id) => _onTap(
              id,
              opens: id != _otherId && id != DefaultCategoryIds.fees,
            ),
            onClear: () {
              if (_selectedId != null) setState(() => _selectedId = null);
            },
          ),
        ),
        if (paceSummary != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SpendingPaceLine(
              key: const ValueKey('spending_pace_summary'),
              summary: paceSummary,
              onTap: _showPace,
            ),
          )
        else
          const SizedBox(height: 8),
        for (final part in breakdown.parts) ...[
          _SpendRow(
            part: part,
            name: nameOf(part),
            category: part.category ?? categories[part.id],
            color: colorOf(part),
            loggedCashPesewas: part.kind == SpendKind.cash
                ? breakdown.loggedCashPesewas
                : 0,
            isSelected: part.id == selectedId,
            isHighlighted:
                part.id == selectedId ||
                selectedId == _otherId && other!.parts.contains(part),
            blur: blur,
            onTap: () {
              _onTap(part.id, opens: part.kind != SpendKind.fees);
              if (part.isUnsorted) _showSortThese();
            },
          ),
          if (part.isUnsorted && part.id == selectedId)
            Padding(
              key: _sortTheseKey,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: WallyTactilePress(
                child: FilledButton(
                  key: const ValueKey('spending_sort_these'),
                  onPressed: () =>
                      context.go('/activity?tab=to_sort', extra: Object()),
                  style: FilledButton.styleFrom(
                    backgroundColor: brand.accentFill,
                    foregroundColor: brand.onAccentFill,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Sort these'),
                ),
              ),
            ),
        ],
        if (breakdown.earlierCashPesewas > 0)
          _EarlierCashRow(pesewas: breakdown.earlierCashPesewas, blur: blur),
      ],
      if (pace != null &&
          rowsAsync.hasValue &&
          (pace.hasUsual || breakdown.parts.isNotEmpty))
        KeyedSubtree(
          key: _paceKey,
          child: SpendingPaceSection(
            key: const ValueKey('spending_pace'),
            pace: pace,
            startUtcMs: strip.startUtcMs,
            dayCount: strip.outPesewas.length,
            blur: blur,
          ),
        ),
    ];

    // A group of its own, so buttons half scrolled under the header are known
    // to be at this area's edge.
    final scroll = Semantics(
      container: true,
      child: SingleChildScrollView(
        padding: WallyDock.scrollPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: body,
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wallyPageOverlayStyle(context),
      child: Scaffold(
        key: const ValueKey('spending_by_category_screen'),
        backgroundColor: brand.page,
        body: largeText
            // Scrolls below the status bar, not behind its clock.
            ? SafeArea(bottom: false, child: scroll)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(child: scroll),
                ],
              ),
      ),
    );
  }
}

/// The one total, and how it sits against the budget. In the middle of the
/// ring, or above it with only the percentage inside once text is large.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.totalPesewas,
    required this.budgetPesewas,
    required this.isPast,
    required this.blur,
    required this.percentOnly,
    required this.compact,
  });

  final int totalPesewas;
  final int? budgetPesewas;
  final bool isPast;
  final bool blur;
  final bool percentOnly;

  /// Sized for the middle of the ring.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final budget = budgetPesewas ?? 0;
    final over = budget > 0 && totalPesewas > budget;
    final small = compact
        ? theme.textTheme.bodySmall
        : theme.textTheme.bodyMedium;
    final muted = small?.copyWith(
      color: semantic.mutedText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final chip = budget <= 0 || blur
        ? null
        : DecoratedBox(
            decoration: ShapeDecoration(
              color: over ? semantic.negativeContainer : brand.inset,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                // Rounded down, so it never says 100% with money left.
                '${(totalPesewas < 0 ? 0 : totalPesewas) * 100 ~/ budget}%',
                semanticsLabel:
                    '${(totalPesewas < 0 ? 0 : totalPesewas) * 100 ~/ budget} '
                    'percent of your budget',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: over
                      ? semantic.onNegativeContainer
                      : theme.colorScheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          );
    if (percentOnly) return chip ?? const SizedBox.shrink();

    return MergeSemantics(
      child: Column(
        key: const ValueKey('spending_total'),
        mainAxisSize: MainAxisSize.min,
        children: [
          // Above the ring, the percentage is in its middle instead.
          if (chip != null && compact) ...[chip, const SizedBox(height: 4)],
          Text(isPast ? 'You spent' : "You've spent", style: muted),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: WallyMoneyText(
              totalPesewas,
              blurred: blur,
              smallPesewas: true,
              style:
                  (compact
                          ? theme.textTheme.headlineSmall
                          : theme.textTheme.headlineMedium)
                      ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (budget > 0 && !blur)
            Padding(
              // The ring closes in at this height.
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                over
                    ? 'Over by ${Money.formatGhs(totalPesewas - budget)}'
                    : 'of ${Money.formatGhs(budget, trimZeroDecimals: true)}',
                semanticsLabel: over
                    ? 'Over budget by ${spokenCedis(totalPesewas - budget)}'
                    : 'of ${spokenCedis(budget)}',
                textAlign: TextAlign.center,
                style: over
                    ? muted?.copyWith(
                        color: semantic.negative,
                        fontWeight: FontWeight.w600,
                      )
                    : muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _SpendRow extends StatelessWidget {
  const _SpendRow({
    required this.part,
    required this.name,
    required this.category,
    required this.color,
    required this.loggedCashPesewas,
    required this.isSelected,
    required this.isHighlighted,
    required this.blur,
    required this.onTap,
  });

  final SpendPart part;
  final String name;
  final Category? category;
  final Color color;

  /// Taken off the cash withdrawn because it's counted where it was spent.
  final int loggedCashPesewas;
  final bool isSelected;
  final bool isHighlighted;
  final bool blur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final opens = part.kind != SpendKind.fees;
    final count = part.transactionCount;
    final logged = loggedCashPesewas > 0;
    final note = [
      '${_percentLabel(part.percent)}'
          '${isSelected && opens ? ' · Tap to open' : ''}',
      if (logged)
        blur
            ? 'less what you logged'
            : 'less ${Money.formatGhs(loggedCashPesewas)} logged',
    ].join('\n');

    return Semantics(
      container: true,
      button: true,
      selected: isHighlighted,
      excludeSemantics: true,
      label: [
        name,
        blur ? 'amount hidden' : spokenCedis(part.amountPesewas),
        _spokenPercent(part.percent),
        if (logged)
          blur
              ? 'less what you logged'
              : 'less ${spokenCedis(loggedCashPesewas)} you logged',
        '$count ${count == 1 ? 'transaction' : 'transactions'}',
      ].join(', '),
      hint: !isSelected
          ? 'Shows it on the ring'
          : opens
          ? 'Tap again to open transactions in Activity'
          : 'Tap again to clear',
      onTap: onTap,
      child: Material(
        color: isHighlighted
            ? color.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark
                    ? 0.18
                    : 0.10,
              )
            : Colors.transparent,
        child: InkWell(
          key: ValueKey('spending_row_${part.id}'),
          onTap: onTap,
          child: _RowLayout(
            // The edge carries the slice's colour, so the link to the ring
            // doesn't rest on the tint alone.
            edge: isHighlighted ? color : Colors.transparent,
            disc: category == null
                ? const SizedBox.square(dimension: 40)
                : CategoryDisc(category: category!, fill: color),
            name: name,
            note: note,
            pesewas: part.amountPesewas,
            blur: blur,
          ),
        ),
      ),
    );
  }
}

/// Cash spent this cycle but withdrawn, and counted, in an earlier one. It
/// comes off so the rows still add up to the total.
class _EarlierCashRow extends StatelessWidget {
  const _EarlierCashRow({required this.pesewas, required this.blur});

  final int pesewas;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return MergeSemantics(
      key: const ValueKey('spending_earlier_cash'),
      child: _RowLayout(
        edge: Colors.transparent,
        disc: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: brand.inset, shape: BoxShape.circle),
          child: Icon(Icons.history, size: 20, color: brand.ink),
        ),
        name: 'Paid with earlier cash',
        note: 'Counted when you withdrew it',
        pesewas: -pesewas,
        blur: blur,
      ),
    );
  }
}

class _RowLayout extends StatelessWidget {
  const _RowLayout({
    required this.edge,
    required this.disc,
    required this.name,
    required this.note,
    required this.pesewas,
    required this.blur,
  });

  final Color edge;
  final Widget disc;
  final String name;
  final String note;
  final int pesewas;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final amount = WallyMoneyText(
      pesewas,
      blurred: blur,
      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
    );
    final words = [
      Text(
        name,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      if (stacked) amount,
      Text(
        note,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: WallyTheme.semanticOf(context).mutedText,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: edge,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: 12),
          disc,
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: words,
              ),
            ),
          ),
          if (!stacked) ...[const SizedBox(width: 12), amount],
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}
