import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/default_categories.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/category_spending.dart';
import '../../domain/ledger_totals.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/cycle_switcher.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_card.dart';
import '../shared/wally_page_header.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'spending_daily_bars.dart';
import 'spending_donut_chart.dart';

/// Text scale at which multi-column summary and legend rows stack (A11Y-5).
const double _stackedTextScale = 1.5;

/// Read-only per-category spending breakdown for a cycle (spec §8.1 #6, CHR-2).
class SpendingByCategoryScreen extends ConsumerStatefulWidget {
  const SpendingByCategoryScreen({super.key});

  @override
  ConsumerState<SpendingByCategoryScreen> createState() =>
      _SpendingByCategoryScreenState();
}

class _SpendingByCategoryScreenState
    extends ConsumerState<SpendingByCategoryScreen>
    with SingleTickerProviderStateMixin {
  int _cycleOffset = 0;
  String? _selectedCategoryId;
  int _animationCycleKey = 0;
  late final AnimationController _budgetBarController;
  bool _budgetBarStarted = false;

  @override
  void initState() {
    super.initState();
    _budgetBarController = AnimationController(
      vsync: this,
      duration: WallyMotion.count,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _budgetBarController.value = 1.0;
      _budgetBarStarted = true;
    } else if (!_budgetBarStarted) {
      _budgetBarStarted = true;
      _budgetBarController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _budgetBarController.dispose();
    super.dispose();
  }

  void _replayCycleAnimations() {
    _animationCycleKey++;
    if (MediaQuery.disableAnimationsOf(context)) {
      _budgetBarController.value = 1.0;
    } else {
      _budgetBarController.forward(from: 0);
    }
  }

  void _handleCategoryTap(CategorySpendItem item) {
    HapticFeedback.lightImpact();
    if (_selectedCategoryId == item.category.id) {
      context.go(
        '/activity?tab=all&category=${Uri.encodeQueryComponent(item.category.id)}',
      );
      return;
    }
    setState(() => _selectedCategoryId = item.category.id);
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final startDay = plan?.cycleStartDay ?? 1;
    final budgetPesewas = plan?.budgetPesewas;
    final nowUtc = ref.watch(clockProvider)();
    final cycle = AccraCycle.forOffset(nowUtc, startDay, _cycleOffset);
    final cycleLabel = AccraCycle.formatCycleLabel(cycle, startDay);
    final rowsAsync = ref.watch(
      cycleTransactionsByOffsetProvider(_cycleOffset),
    );
    final rows = rowsAsync.asData?.value ?? const [];
    final summary = CategorySpending.computeFromRows(rows);
    final dailyPoints = CategorySpending.computeDailySpend14Days(
      rows,
      cycle: cycle,
      nowUtc: nowUtc,
    );
    final cycleTotals = LedgerTotals.computeFromRows(
      rows,
      cashPoolRemaining: 0,
    );

    final effectiveSelectedId =
        summary.items.any((item) => item.category.id == _selectedCategoryId)
        ? _selectedCategoryId
        : null;

    final txnCount = summary.items.fold<int>(
      0,
      (sum, item) => sum + item.transactionCount,
    );
    final txnWord = txnCount == 1 ? 'transaction' : 'transactions';
    final cycleSubtitle = startDay == 1
        ? '${AccraCycle.formatShortDateRange(cycle)} · $txnCount $txnWord'
        : '$txnCount $txnWord';

    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final scrollHeaderWithContent =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

    final header = WallyPageHeader(
      key: const ValueKey('spending_header_band'),
      title: 'Spending',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      },
    );

    final cyclePill = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: brand.raisedSurface,
        shape: StadiumBorder(side: WallyTheme.cardOutline(context)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: WallyCycleSwitcher(
            label: cycleLabel,
            subtitle: cycleSubtitle,
            prevKey: const ValueKey('spending_prev_cycle'),
            nextKey: const ValueKey('spending_next_cycle'),
            onPrevious: () {
              setState(() {
                _cycleOffset--;
                _selectedCategoryId = null;
                _replayCycleAnimations();
              });
            },
            onNext: _cycleOffset < 0
                ? () {
                    setState(() {
                      _cycleOffset++;
                      _selectedCategoryId = null;
                      _replayCycleAnimations();
                    });
                  }
                : null,
          ),
        ),
      ),
    );

    final hasItems = !rowsAsync.hasError && summary.items.isNotEmpty;

    final bodyChildren = <Widget>[
      if (scrollHeaderWithContent) header,
      cyclePill,
      const SizedBox(height: 12),
      WallyCard(
        key: const ValueKey('spending_summary_card'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _SummaryHeaderBlock(
            cycleOutflowPesewas: cycleTotals.totalOutflow,
            budgetPesewas: budgetPesewas,
            blurred: blur,
            barAnimation: _budgetBarController,
          ),
        ),
      ),
      const SizedBox(height: 12),
      WallyCard(
        key: const ValueKey('spending_chart_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (rowsAsync.hasError)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load spending for this cycle',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              )
            else if (summary.items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(
                  children: [
                    const WallyIfShown(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: WallyMascot(mood: WallyMood.content, size: 84),
                      ),
                    ),
                    Text(
                      'No spending by category in this cycle yet',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: semantic.mutedText,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                child: SpendingDonutChart(
                  items: summary.items,
                  totalPesewas: summary.totalCategorizedSpendPesewas,
                  selectedCategoryId: effectiveSelectedId,
                  blurred: blur,
                  cardColor: brand.raisedSurface,
                  animationCycleKey: _animationCycleKey,
                  onSliceTap: _handleCategoryTap,
                  onClearSelection: () {
                    if (_selectedCategoryId != null) {
                      setState(() => _selectedCategoryId = null);
                    }
                  },
                ),
              ),
              for (final (index, item) in summary.items.indexed) ...[
                if (index > 0) const WallyCardDivider(),
                _CategoryLegendRow(
                  item: item,
                  isSelected: item.category.id == effectiveSelectedId,
                  blur: blur,
                  onTap: () => _handleCategoryTap(item),
                ),
                if (item.category.id == DefaultCategoryIds.notSortedYet)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: WallyTactilePress(
                      child: FilledButton(
                        key: const ValueKey('spending_sort_these'),
                        onPressed: () => context.go('/activity?tab=to_sort'),
                        style: FilledButton.styleFrom(
                          backgroundColor: brand.primaryFill,
                          foregroundColor: brand.onPrimaryFill,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Sort these'),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
      if (hasItems) ...[
        const SizedBox(height: 12),
        WallyCard(
          key: const ValueKey('spending_daily_card'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: SpendingDailyBars(
              points: dailyPoints,
              blurred: blur,
              animationCycleKey: _animationCycleKey,
            ),
          ),
        ),
      ],
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wallyPageOverlayStyle(context),
      child: Scaffold(
        key: const ValueKey('spending_by_category_screen'),
        backgroundColor: brand.page,
        body: scrollHeaderWithContent
            ? SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: bodyChildren,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: bodyChildren,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SummaryHeaderBlock extends StatelessWidget {
  const _SummaryHeaderBlock({
    required this.cycleOutflowPesewas,
    required this.budgetPesewas,
    required this.blurred,
    required this.barAnimation,
  });

  final int cycleOutflowPesewas;
  final int? budgetPesewas;
  final bool blurred;
  final Animation<double> barAnimation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final budget = budgetPesewas;

    Widget headlineRow;
    Widget? progressBar;

    if (budget == null) {
      headlineRow = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Money out',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
          const SizedBox(height: 4),
          WallyMoneyText(
            cycleOutflowPesewas,
            blurred: blurred,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colors.onSurface,
            ),
          ),
        ],
      );
    } else {
      final remaining = budget - cycleOutflowPesewas;
      final isOver = remaining < 0;
      final remainingText = blurred
          ? 'GH₵ ••••'
          : Money.formatGhs(remaining.abs(), trimZeroDecimals: true);
      final budgetText = blurred
          ? 'GH₵ ••••'
          : Money.formatGhs(budget, trimZeroDecimals: true);
      final rightLabel = isOver
          ? 'Over by $remainingText of $budgetText'
          : '$remainingText left of $budgetText';
      final barRatio = budget > 0
          ? (cycleOutflowPesewas / budget).clamp(0.0, 1.0)
          : 0.0;
      final fillColor = isOver ? semantic.negative : brand.primaryFill;

      headlineRow = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              WallyMoneyText(
                cycleOutflowPesewas,
                blurred: blurred,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onSurface,
                ),
              ),
              Text(
                'money out',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
            ],
          ),
          Text(
            rightLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isOver ? semantic.negative : semantic.mutedText,
              fontWeight: isOver ? FontWeight.w600 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );

      progressBar = ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AnimatedBuilder(
            animation: barAnimation,
            builder: (context, _) {
              final animatedValue =
                  barRatio * WallyMotion.easeOut.transform(barAnimation.value);
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 10,
                  child: LinearProgressIndicator(
                    value: animatedValue,
                    backgroundColor: brand.subtleTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(fillColor),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headlineRow,
          ?progressBar,
          const SizedBox(height: 12),
          Text(
            'Counts cash when you withdraw it, plus fees. '
            'The chart shows spending by category',
            key: const ValueKey('spending_exclusions_note'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryLegendRow extends StatelessWidget {
  const _CategoryLegendRow({
    required this.item,
    required this.isSelected,
    required this.blur,
    required this.onTap,
  });

  final CategorySpendItem item;
  final bool isSelected;
  final bool blur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    final isDark = theme.brightness == Brightness.dark;
    final cat = item.category;
    final sliceColor = CategoryColors.resolveSpendingFill(
      cat,
      theme.brightness,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final txnWord = item.transactionCount == 1 ? 'transaction' : 'transactions';
    // The count stays in the TalkBack label; on screen the line is kept
    // short so it never wraps beside the amount.
    final subtitle = isSelected
        ? '${item.percent}% · Tap to open'
        : '${item.percent}%';

    final amount = WallyMoneyText(
      item.amountPesewas,
      blurred: blur,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
    );
    final name = Text(
      cat.name,
      maxLines: stacked ? null : 2,
      overflow: stacked ? null : TextOverflow.ellipsis,
      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
    );
    final meta = Text(
      subtitle,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: isSelected ? colors.onSurface : semantic.mutedText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    final semanticsLabel = [
      cat.name,
      blur ? 'amount hidden' : spokenCedis(item.amountPesewas),
      '${item.percent} percent',
      '${item.transactionCount} $txnWord',
    ].join(', ');

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: semanticsLabel,
      hint: isSelected
          ? 'Tap again to open transactions in Activity'
          : 'Tap to highlight on chart',
      onTap: onTap,
      child: Material(
        color: isSelected
            ? sliceColor.withValues(alpha: isDark ? 0.18 : 0.10)
            : Colors.transparent,
        child: InkWell(
          key: ValueKey('spending_cat_${cat.slug}'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                // The selected row's edge carries the slice colour, so the
                // link to the chart doesn't rest on the tint alone.
                Container(
                  key: isSelected
                      ? ValueKey('spending_cat_accent_${cat.slug}')
                      : null,
                  width: 4,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isSelected ? sliceColor : Colors.transparent,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                CategoryDisc(category: cat, fill: sliceColor),
                const SizedBox(width: 16),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
                    child: stacked
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              name,
                              const SizedBox(height: 2),
                              amount,
                              const SizedBox(height: 2),
                              meta,
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    name,
                                    const SizedBox(height: 2),
                                    meta,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              amount,
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
