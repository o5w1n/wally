import 'package:material_ui/material_ui.dart';

import '../../domain/ledger_totals.dart';
import '../theme/wally_theme.dart';

/// Out leads; In and Fees share the line under it and move apart, never
/// breaking an amount, when they no longer fit (A11Y-5).
class ActivityMonthTotals extends StatelessWidget {
  const ActivityMonthTotals({
    super.key,
    required this.totals,
    required this.blur,
  });

  final PeriodTotals totals;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabelledAmount(
          label: 'Out',
          pesewas: totals.totalOutflow,
          blur: blur,
          style: theme.textTheme.titleMedium,
        ),
        Wrap(
          spacing: 12,
          children: [
            _LabelledAmount(
              label: 'In',
              pesewas: totals.moneyIn,
              showSign: true,
              blur: blur,
              style: theme.textTheme.titleSmall?.copyWith(
                color: semantic.positive,
              ),
            ),
            if (totals.fees > 0)
              _LabelledAmount(
                label: 'Fees',
                pesewas: totals.fees,
                blur: blur,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: semantic.warning,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LabelledAmount extends StatelessWidget {
  const _LabelledAmount({
    required this.label,
    required this.pesewas,
    required this.blur,
    required this.style,
    this.showSign = false,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final TextStyle? style;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              label,
              semanticsLabel: 'Money ${label.toLowerCase()}'.replaceFirst(
                'Money fees',
                'Fees',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WallyTheme.semanticOf(context).mutedText,
              ),
            ),
            const SizedBox(width: 4),
            WallyMoneyText(
              pesewas,
              blurred: blur,
              showSign: showSign,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}
