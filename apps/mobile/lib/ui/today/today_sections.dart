import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/ledger_totals.dart';
import '../theme/wally_theme.dart';

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double _stackedTextScale = 1.5;

/// Compact banner shown on Today when MoMo SMS capture is off or revoked.
class TodayCaptureBanner extends StatelessWidget {
  const TodayCaptureBanner({
    super.key,
    required this.revoked,
    required this.onTap,
  });

  final bool revoked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Material(
      color: semantic.warningContainer,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.sms_failed_outlined,
                  size: 20,
                  color: semantic.onWarningContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    revoked
                        ? 'MoMo capture was turned off · Turn on'
                        : 'MoMo capture is off · Turn on',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: semantic.onWarningContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: semantic.onWarningContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// MoMo balance and Spending-by-category link row below the cycle strip.
class TodayMoMoBalanceRow extends StatelessWidget {
  const TodayMoMoBalanceRow({
    super.key,
    required this.summaryOnly,
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
    required this.onTap,
  });

  final bool summaryOnly;
  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final balance = latestBalance?.balanceAfterPesewas;

    final Widget body;
    if (summaryOnly) {
      body = Text(
        'Spending by category',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      );
    } else {
      final subLine = balance != null
          ? 'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)} · Spending by category'
          : 'No MoMo balance yet · Spending by category';
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'MoMo balance',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (balance != null)
                WallyMoneyText(
                  balance,
                  blurred: blur,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subLine,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ],
      );
    }

    return MergeSemantics(
      child: Semantics(
        hint: 'View spending by category',
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: body),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 22, color: brand.primaryFill),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frameless Money in · Outflow · Fees cycle strip on Today.
class TodayCycleMetricsStrip extends StatelessWidget {
  const TodayCycleMetricsStrip({
    super.key,
    required this.totals,
    required this.blur,
    required this.onTap,
  });

  final PeriodTotals totals;
  final bool blur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final outflowValue = totals.totalOutflow > 0 ? -totals.totalOutflow : 0;

    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StackedMetricRow(
                label: 'Money in',
                pesewas: totals.moneyIn,
                showSign: true,
                blur: blur,
                color: semantic.positive,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Outflow',
                pesewas: outflowValue,
                blur: blur,
                color: colors.onSurface,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Fees',
                pesewas: totals.fees,
                blur: blur,
                color: semantic.warning,
                labelColor: semantic.warning,
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _MetricColumn(
                  label: 'Money in',
                  pesewas: totals.moneyIn,
                  showSign: true,
                  blur: blur,
                  color: semantic.positive,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricColumn(
                  label: 'Outflow',
                  pesewas: outflowValue,
                  blur: blur,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricColumn(
                  label: 'Fees',
                  pesewas: totals.fees,
                  blur: blur,
                  color: semantic.warning,
                  labelColor: semantic.warning,
                ),
              ),
            ],
          );

    return MergeSemantics(
      child: Semantics(
        hint: 'View spending by category',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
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
          const SizedBox(height: 4),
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

class _StackedMetricRow extends StatelessWidget {
  const _StackedMetricRow({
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

/// Action row on Today (e.g. Unrecognised badge) linking to Activity.
class TodayActionRow extends StatelessWidget {
  const TodayActionRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: semantic.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}
