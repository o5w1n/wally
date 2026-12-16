import 'package:material_ui/material_ui.dart';

import '../../domain/ledger_totals.dart';
import '../theme/wally_theme.dart';

enum ActivityDirectionFilter { all, outflow, inflow }

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double activityStackedFilterScale = 1.5;

const Duration activityRowEntranceDuration = Duration(milliseconds: 220);
const Duration activityRowStaggerDelay = Duration(milliseconds: 35);
const int activityMaxStaggeredRows = 8;

/// Rounded bridge connecting the Deep Green header band to the lower canvas.
class ActivityHeaderCanvasBridge extends StatelessWidget {
  const ActivityHeaderCanvasBridge({super.key});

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

/// First-load staggered vertical rise + fade for up to [activityMaxStaggeredRows].
class ActivityStaggeredRowEntrance extends StatelessWidget {
  const ActivityStaggeredRowEntrance({
    super.key,
    required this.controller,
    required this.index,
    required this.child,
  });

  final AnimationController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (index >= activityMaxStaggeredRows || controller.value == 1) {
      return child;
    }
    final totalMs = controller.duration?.inMilliseconds ?? 1;
    final start = (activityRowStaggerDelay.inMilliseconds * index) / totalMs;
    final end =
        (activityRowStaggerDelay.inMilliseconds * index +
            activityRowEntranceDuration.inMilliseconds) /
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

/// Compact Money in · Outflow · Fees summary strip for the selected cycle.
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
