import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/accra_cycle.dart';
import '../../domain/category_spending.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../theme/wally_theme.dart';

/// Text scale at which category amount and percent stack below the title (A11Y-5).
const double _stackedTextScale = 1.5;

/// Read-only per-category spending breakdown for a cycle (spec §8.1 #6, CHR-2).
class SpendingByCategoryScreen extends ConsumerStatefulWidget {
  const SpendingByCategoryScreen({super.key});

  @override
  ConsumerState<SpendingByCategoryScreen> createState() =>
      _SpendingByCategoryScreenState();
}

class _SpendingByCategoryScreenState
    extends ConsumerState<SpendingByCategoryScreen> {
  int _cycleOffset = 0;

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final startDay = plan?.cycleStartDay ?? 1;
    final nowUtc = ref.watch(clockProvider)();
    final cycle = AccraCycle.forOffset(nowUtc, startDay, _cycleOffset);
    final cycleLabel = AccraCycle.formatCycleLabel(cycle, startDay);
    final rowsAsync = ref.watch(
      cycleTransactionsByOffsetProvider(_cycleOffset),
    );
    final rows = rowsAsync.asData?.value ?? const [];
    final summary = CategorySpending.computeFromRows(rows);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    return Scaffold(
      key: const ValueKey('spending_by_category_screen'),
      appBar: AppBar(title: const Text('Spending by category')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('spending_prev_cycle'),
                  tooltip: 'Previous cycle',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _cycleOffset--),
                ),
                Expanded(
                  child: Text(
                    cycleLabel,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('spending_next_cycle'),
                  tooltip: 'Next cycle',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _cycleOffset < 0
                      ? () => setState(() => _cycleOffset++)
                      : null,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: MergeSemantics(
                    child: Column(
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
                          summary.totalCategorizedSpendPesewas,
                          blurred: blur,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontSize: 34,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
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
                  ),
                ),
                const Divider(height: 1),
                if (rowsAsync.hasError)
                  _SpendingMessage(
                    'Could not load spending for this cycle.',
                    color: colors.onSurface,
                  )
                else if (summary.items.isEmpty)
                  _SpendingMessage(
                    'No categorised spending in this cycle yet. '
                    'Sorted sends and quick-logged spending show up here.',
                    color: semantic.mutedText,
                  )
                else
                  for (final (index, item) in summary.items.indexed) ...[
                    if (index > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    _CategorySpendRow(
                      item: item,
                      totalPesewas: summary.totalCategorizedSpendPesewas,
                      blur: blur,
                      onTap: () => context.go(
                        '/activity?tab=all&category=${Uri.encodeQueryComponent(item.category.id)}',
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpendingMessage extends StatelessWidget {
  const _SpendingMessage(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: color),
      ),
    );
  }
}

class _CategorySpendRow extends StatelessWidget {
  const _CategorySpendRow({
    required this.item,
    required this.totalPesewas,
    required this.blur,
    required this.onTap,
  });

  final CategorySpendItem item;
  final int totalPesewas;
  final bool blur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    final cat = item.category;
    final rawColor = parseHexColor(cat.colorHex);
    final iconColor = legibleIconColor(
      rawColor,
      theme.scaffoldBackgroundColor,
      theme.brightness,
    );
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final ratio = totalPesewas > 0 ? item.amountPesewas / totalPesewas : 0.0;

    final amountWidget = WallyMoneyText(
      item.amountPesewas,
      blurred: blur,
      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    final percentWidget = Text(
      '${item.percent}%',
      style: theme.textTheme.bodyMedium?.copyWith(
        color: semantic.mutedText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    final semanticsLabel = [
      cat.name,
      blur ? 'amount hidden' : spokenCedis(item.amountPesewas),
      '${item.percent} percent',
      '${item.transactionCount} ${item.transactionCount == 1 ? 'transaction' : 'transactions'}',
    ].join(', ');

    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: semanticsLabel,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('spending_cat_${cat.slug}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: rawColor.withValues(alpha: 0.14),
                  child: Icon(categoryIconData(cat.icon), color: iconColor),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (stacked) ...[
                        Text(
                          cat.name,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [amountWidget, percentWidget],
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            amountWidget,
                            const SizedBox(width: 8),
                            percentWidget,
                          ],
                        ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: ratio.clamp(0.0, 1.0),
                          minHeight: 4,
                          color: iconColor,
                          backgroundColor: colors.surfaceContainerHighest,
                        ),
                      ),
                    ],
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
