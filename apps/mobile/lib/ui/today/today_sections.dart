import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../shared/wally_card.dart';
import '../theme/wally_theme.dart';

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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.sms_failed_outlined,
                  size: 20,
                  color: semantic.onWarningContainer,
                ),
                const SizedBox(width: 12),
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

/// Today's one summary card: MoMo balance and cash on hand side by side, the
/// Spending link, and the Unrecognised count as a quiet row when above 0.
///
/// In summary-only mode the hero already shows the balance, so the card
/// carries cash and the links only.
class TodaySummaryCard extends StatelessWidget {
  const TodaySummaryCard({
    super.key,
    required this.summaryOnly,
    required this.latestBalance,
    required this.cashPesewas,
    required this.unrecognisedCount,
    required this.blur,
    required this.nowUtc,
    required this.onTapSpending,
    required this.onTapUnrecognised,
  });

  final bool summaryOnly;
  final Transaction? latestBalance;

  /// Withdrawn cash still on hand; the column shows only when above 0.
  final int cashPesewas;
  final int unrecognisedCount;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTapSpending;
  final VoidCallback onTapUnrecognised;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final balance = summaryOnly ? null : latestBalance?.balanceAfterPesewas;
    final figure = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
    );
    final meta = theme.textTheme.bodyMedium?.copyWith(
      color: semantic.mutedText,
    );

    final balanceBlock = balance == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: WallyMoneyText(balance, blurred: blur, style: figure),
              ),
              const SizedBox(height: 2),
              Text(
                'MoMo · as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)}',
                style: meta,
              ),
            ],
          );
    // Cash is a quiet inline row under the balance, never a second column:
    // two figures side by side wrap mid-amount on a 360 dp phone.
    final cashRow = cashPesewas <= 0
        ? null
        : MergeSemantics(
            child: SizedBox(
              key: const ValueKey('today_cash_pool_row'),
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text('Cash on hand', style: meta),
                  WallyMoneyText(
                    cashPesewas,
                    key: const ValueKey('today_cash_pool_amount'),
                    blurred: blur,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );

    final figures = [?balanceBlock, ?cashRow];
    final Widget? figuresRow = figures.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < figures.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                figures[i],
              ],
            ],
          );

    final spendingLink = Row(
      children: [
        Icon(
          Icons.pie_chart_outline_rounded,
          size: 20,
          color: brand.accent,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Spending',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: brand.primaryFill,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Icon(Icons.chevron_right, size: 20, color: brand.primaryFill),
      ],
    );

    return WallyCard(
      key: const ValueKey('today_summary_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              hint: 'View spending by category',
              button: true,
              child: InkWell(
                key: const ValueKey('today_momo_balance_row'),
                onTap: onTapSpending,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (figuresRow != null) ...[
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: figuresRow,
                        ),
                        const SizedBox(height: 16),
                      ],
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 24),
                        child: spendingLink,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (unrecognisedCount > 0) ...[
            const WallyCardDivider(indent: 16),
            MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  key: const ValueKey('today_unrecognised_badge'),
                  onTap: onTapUnrecognised,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.help_outline,
                            size: 20,
                            color: semantic.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$unrecognisedCount Unrecognised',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: semantic.mutedText,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
