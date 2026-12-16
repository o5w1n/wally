import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../domain/accra_cycle.dart';
import '../../domain/category_spending.dart';
import '../../domain/ledger_totals.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/cycle_switcher.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';
import 'spending_daily_bars.dart';
import 'spending_donut_chart.dart';
import 'spending_palette.dart';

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
      duration: const Duration(milliseconds: 500),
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
    final topInset = MediaQuery.paddingOf(context).top;
    const headerBrand = WallyBrandPalette.light;
    final cardColor = theme.brightness == Brightness.dark
        ? const Color(0xFF2E2E2E)
        : headerBrand.paper;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: const ValueKey('spending_by_category_screen'),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              key: const ValueKey('spending_header_band'),
              color: headerBrand.deepGreen,
              child: Padding(
                padding: EdgeInsets.fromLTRB(4, topInset + 4, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            Icons.arrow_back,
                            color: headerBrand.paper,
                          ),
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          },
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Spending by category',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: headerBrand.paper,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: WallyCycleSwitcher(
                        label: cycleLabel,
                        subtitle: cycleSubtitle,
                        onDarkBand: true,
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
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 32,
                          child: ColoredBox(color: headerBrand.deepGreen),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                          child: Material(
                            key: const ValueKey('spending_chart_card'),
                            color: cardColor,
                            elevation: theme.brightness == Brightness.light
                                ? 1
                                : 0,
                            shadowColor: Colors.black.withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                              side: BorderSide(color: brand.subtleTrack),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                18,
                                16,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _SummaryHeaderBlock(
                                    categorizedTotalPesewas:
                                        summary.totalCategorizedSpendPesewas,
                                    cycleOutflowPesewas:
                                        cycleTotals.totalOutflow,
                                    budgetPesewas: budgetPesewas,
                                    blurred: blur,
                                    barAnimation: _budgetBarController,
                                  ),
                                  if (rowsAsync.hasError) ...[
                                    const SizedBox(height: 24),
                                    Text(
                                      'Could not load spending for this cycle.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(color: colors.onSurface),
                                    ),
                                  ] else if (summary.items.isEmpty) ...[
                                    const SizedBox(height: 20),
                                    const Center(
                                      child: WallyMascot(
                                        mood: WallyMood.content,
                                        size: 84,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No categorised spending in this cycle yet. '
                                      'Sorted sends and quick-logged spending show up here.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(color: semantic.mutedText),
                                    ),
                                  ] else ...[
                                    const Divider(height: 24),
                                    SpendingDailyBars(
                                      points: dailyPoints,
                                      blurred: blur,
                                      animationCycleKey: _animationCycleKey,
                                    ),
                                    const Divider(height: 24),
                                    SpendingDonutChart(
                                      items: summary.items,
                                      totalPesewas:
                                          summary.totalCategorizedSpendPesewas,
                                      selectedCategoryId: effectiveSelectedId,
                                      blurred: blur,
                                      cardColor: cardColor,
                                      animationCycleKey: _animationCycleKey,
                                      onSliceTap: _handleCategoryTap,
                                      onClearSelection: () {
                                        if (_selectedCategoryId != null) {
                                          setState(
                                            () => _selectedCategoryId = null,
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!rowsAsync.hasError && summary.items.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      for (final (index, item) in summary.items.indexed) ...[
                        if (index > 0 &&
                            item.category.id != effectiveSelectedId &&
                            summary.items[index - 1].category.id !=
                                effectiveSelectedId)
                          const Divider(height: 1, indent: 16, endIndent: 16),
                        _CategoryLegendRow(
                          item: item,
                          index: index,
                          isSelected: item.category.id == effectiveSelectedId,
                          blur: blur,
                          onTap: () => _handleCategoryTap(item),
                        ),
                      ],
                    ],
                  ],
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
    required this.categorizedTotalPesewas,
    required this.cycleOutflowPesewas,
    required this.budgetPesewas,
    required this.blurred,
    required this.barAnimation,
  });

  final int categorizedTotalPesewas;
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
    final isDark = theme.brightness == Brightness.dark;
    final budget = budgetPesewas;

    Widget headlineRow;
    Widget? progressBar;

    if (budget == null) {
      headlineRow = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Categorised spending',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
          const SizedBox(height: 4),
          WallyMoneyText(
            categorizedTotalPesewas,
            blurred: blurred,
            style: theme.textTheme.displaySmall?.copyWith(
              fontSize: 32,
              height: 1.15,
              fontWeight: FontWeight.w700,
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
      final fillColor = isOver
          ? semantic.negative
          : (isDark ? const Color(0xFF149A7E) : brand.deepGreen);

      headlineRow = Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WallyMoneyText(
                categorizedTotalPesewas,
                blurred: blurred,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              Text(
                ' spent',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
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
          padding: const EdgeInsets.only(top: 10),
          child: AnimatedBuilder(
            animation: barAnimation,
            builder: (context, _) {
              final animatedValue =
                  barRatio * Curves.easeOutCubic.transform(barAnimation.value);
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
          const SizedBox(height: 8),
          Text(
            'Cash Withdrawn, Fees and Transfers are not split by '
            'category, so this can be lower than Outflow on Today.',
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
    required this.index,
    required this.isSelected,
    required this.blur,
    required this.onTap,
  });

  final CategorySpendItem item;
  final int index;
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
    final sliceColor = SpendingCategoryPalette.sliceColorFor(
      cat,
      theme.brightness,
      fallbackIndex: index,
    );
    final rowSurface = isSelected
        ? Color.alphaBlend(
            sliceColor.withValues(alpha: isDark ? 0.18 : 0.10),
            theme.scaffoldBackgroundColor,
          )
        : theme.scaffoldBackgroundColor;
    final iconColor = legibleIconColor(
      sliceColor,
      rowSurface,
      theme.brightness,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

    final rawAmountWidget = WallyMoneyText(
      item.amountPesewas,
      blurred: blur,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    );

    final amountWidget = isSelected
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: sliceColor.withValues(alpha: isDark ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: rawAmountWidget,
          )
        : rawAmountWidget;

    final subtitleWidget = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '${item.percent}%',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: isSelected ? colors.onSurface : semantic.mutedText,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          isSelected
              ? ' of categorised spend · Tap again for activity'
              : ' of categorised spend',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
          ),
        ),
      ],
    );

    final semanticsLabel = [
      cat.name,
      blur ? 'amount hidden' : spokenCedis(item.amountPesewas),
      '${item.percent} percent',
      '${item.transactionCount} ${item.transactionCount == 1 ? 'transaction' : 'transactions'}',
    ].join(', ');

    final rowContent = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isSelected ? 12 : 16,
        vertical: 12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isSelected) ...[
            Container(
              key: ValueKey('spending_cat_accent_${cat.slug}'),
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: sliceColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
          ],
          CircleAvatar(
            radius: 20,
            backgroundColor: sliceColor.withValues(alpha: 0.16),
            child: Icon(categoryIconData(cat.icon), color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      amountWidget,
                      const SizedBox(height: 2),
                      subtitleWidget,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            subtitleWidget,
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      amountWidget,
                    ],
                  ),
          ),
        ],
      ),
    );

    final inkRow = InkWell(
      key: ValueKey('spending_cat_${cat.slug}'),
      borderRadius: isSelected ? BorderRadius.circular(16) : null,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: rowContent,
      ),
    );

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
      child: isSelected
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Material(
                color: sliceColor.withValues(alpha: isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: inkRow,
              ),
            )
          : inkRow,
    );
  }
}
