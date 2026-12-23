import 'package:material_ui/material_ui.dart';

import '../../domain/ledger_totals.dart';
import '../theme/wally_theme.dart';

enum ActivityDirectionFilter { all, outflow, inflow }

/// Compact Money in · Money out · Fees summary strip for the selected cycle.
///
/// Money in and Money out share a line only while both figures fit whole.
/// Long amounts and larger text move them to a line each (A11Y-5).
class ActivitySummaryStrip extends StatelessWidget {
  const ActivitySummaryStrip({
    super.key,
    required this.totals,
    required this.blur,
  });

  final PeriodTotals totals;
  final bool blur;

  static const double _columnGap = 16;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth - _columnGap) / 2;
        final style = Theme.of(context).textTheme.titleMedium;
        final fits =
            WallyMoneyText.widthOf(
                  context,
                  totals.moneyIn,
                  blurred: blur,
                  showSign: true,
                  style: style,
                ) <=
                columnWidth &&
            WallyMoneyText.widthOf(
                  context,
                  totals.totalOutflow,
                  blurred: blur,
                  style: style,
                ) <=
                columnWidth;
        return _strip(context, stacked: !fits);
      },
    );
  }

  Widget _strip(BuildContext context, {required bool stacked}) {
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
            const SizedBox(width: _columnGap),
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
              const SizedBox(width: _columnGap),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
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
            FittedBox(
              fit: BoxFit.scaleDown,
              child: WallyMoneyText(
                pesewas,
                blurred: blur,
                showSign: showSign,
                style: amountStyle?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
