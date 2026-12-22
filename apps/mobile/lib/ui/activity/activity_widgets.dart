import 'package:material_ui/material_ui.dart';

import '../../domain/ledger_totals.dart';
import '../theme/wally_theme.dart';

enum ActivityDirectionFilter { all, outflow, inflow }

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double activityStackedFilterScale = 1.5;

/// Compact Money in · Money out · Fees summary strip for the selected cycle.
class ActivitySummaryStrip extends StatelessWidget {
  const ActivitySummaryStrip({
    super.key,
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
          const SizedBox(height: 8),
          _SummaryStackedRow(
            label: 'Money out',
            pesewas: totals.totalOutflow,
            blur: blur,
            color: colors.onSurface,
          ),
          const SizedBox(height: 8),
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

    // Two figures fit side by side on a 360 dp phone; a third wraps
    // mid-amount, so Fees sits on its own line, its amount under Money out.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(width: 16),
            Expanded(
              child: _SummaryColumn(
                label: 'Money out',
                pesewas: totals.totalOutflow,
                blur: blur,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MergeSemantics(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Fees',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.warning,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: WallyMoneyText(
                  totals.fees,
                  key: const ValueKey('activity_fees_amount'),
                  blurred: blur,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: semantic.warning,
                  ),
                ),
              ),
            ],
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
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;
  final bool showSign;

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
              color: semantic.mutedText,
            ),
          ),
          const SizedBox(height: 2),
          WallyMoneyText(
            pesewas,
            blurred: blur,
            showSign: showSign,
            style: theme.textTheme.titleMedium?.copyWith(color: color),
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
    final amountStyle = theme.textTheme.titleMedium;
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
              style: amountStyle?.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
