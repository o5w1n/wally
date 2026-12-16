import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/safe_to_spend.dart';
import '../theme/wally_theme.dart';
import 'today_hero.dart';
import 'today_wally.dart';

/// Text scale at which Wally drops below the hero text (MAS-2 / A11Y-5).
const double _stackedTextScale = 1.5;

/// Loading placeholder matching the hero body height.
class TodayHeroPlaceholder extends StatelessWidget {
  const TodayHeroPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 112);
  }
}

/// Safe-to-Spend (or summary-only MoMo balance) hero body inside [TodayHeroFrame].
class TodayHeroCard extends StatelessWidget {
  const TodayHeroCard({
    super.key,
    required this.safeAsync,
    required this.tone,
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
    required this.toSortCount,
    required this.latestOccurredAtMs,
    required this.wallyBody,
    required this.onSetBudget,
    required this.onTapToSort,
  });

  final AsyncValue<SafeToSpendSnapshot> safeAsync;
  final TodayHeroTone tone;
  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;
  final int toSortCount;
  final int? latestOccurredAtMs;
  final Color? wallyBody;
  final VoidCallback onSetBudget;
  final VoidCallback onTapToSort;

  Widget _wally(SafeToSpendSnapshot snapshot) => TodayWally(
    blur: blur,
    isOverBudget: snapshot.isOverBudget,
    overByPesewas: snapshot.overByPesewas,
    toSortCount: toSortCount,
    latestOccurredAtMs: latestOccurredAtMs,
    nowUtc: nowUtc,
    bodyColor: wallyBody,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    const brand = WallyBrandPalette.light;

    final snapshot = safeAsync.asData?.value;
    if (snapshot == null) {
      return const TodayHeroPlaceholder();
    }

    if (snapshot.mode == SafeToSpendMode.summaryOnly) {
      return KeyedSubtree(
        key: const ValueKey('today_summary_hero_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeroWithWally(
              wally: _wally(snapshot),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MoMo balance',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: semantic.mutedText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (latestBalance?.balanceAfterPesewas != null) ...[
                      WallyMoneyText(
                        latestBalance!.balanceAfterPesewas!,
                        blurred: blur,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 38,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                    ] else
                      Text(
                        'No MoMo balance yet',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: semantic.mutedText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              key: const ValueKey('today_set_budget_button'),
              onPressed: onSetBudget,
              style: FilledButton.styleFrom(
                backgroundColor: brand.butter,
                foregroundColor: brand.charcoal,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(
                'Set a monthly budget',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (toSortCount > 0) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _HeroToSortPill(
                  key: const ValueKey('today_to_sort_badge'),
                  count: toSortCount,
                  tone: tone,
                  onTap: onTapToSort,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final isOver = snapshot.isOverBudget;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final dayUnit = snapshot.daysLeft == 1 ? 'day' : 'days';
    final int? pctLeft = isOver
        ? null
        : budgetPercentLeft(
            remainingPesewas: snapshot.remainingPesewas,
            budgetPesewas: snapshot.budgetPesewas!,
          );

    // A11Y-7: TalkBack reads the hero card as one phrase; Wally and the To Sort
    // pill sit outside MergeSemantics so each has its own spoken control label.
    return KeyedSubtree(
      key: const ValueKey('today_safe_to_spend_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeroWithWally(
            wally: _wally(snapshot),
            reserveTop: true,
            child: MergeSemantics(
              child: Padding(
                padding: EdgeInsets.only(
                  right: _HeroWithWally.sideInset(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Safe-to-Spend',
                      semanticsLabel: 'Safe-to-Spend today',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : WallyMotion.heroTick,
                      switchInCurve: WallyMotion.easeOut,
                      switchOutCurve: WallyMotion.easeOut,
                      // Keyed on the amount only: hiding amounts is a privacy action
                      // and must swap instantly, never crossfade the real figure.
                      child: Align(
                        key: ValueKey(snapshot.safeTodayPesewas),
                        alignment: Alignment.centerLeft,
                        child: WallyMoneyText(
                          snapshot.safeTodayPesewas,
                          blurred: blur,
                          trimZeroDecimals: true,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontSize: 40,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isOver) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2, right: 6),
                              child: Icon(
                                Icons.error_outline,
                                size: 18,
                                color: semantic.negative,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              blur
                                  ? 'Over budget · Fees masked'
                                  : 'Over budget by ${Money.formatGhs(snapshot.overByPesewas)} · ${Money.formatGhs(snapshot.totals.fees)} in fees this cycle',
                              semanticsLabel: blur
                                  ? null
                                  : 'Over budget by ${spokenCedis(snapshot.overByPesewas)}, '
                                        '${spokenCedis(snapshot.totals.fees)} in fees this cycle',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.negative,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ] else if (tone == TodayHeroTone.butter)
                      Text(
                        blur
                            ? '/ day · tap eye icon to show'
                            : '/ day · $pctLeft% of budget left · ${snapshot.daysLeft} $dayUnit left',
                        semanticsLabel: blur
                            ? 'per day, tap eye icon to show'
                            : 'per day, $pctLeft percent of budget left, ${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    else
                      Text(
                        blur
                            ? '/ day · tap eye icon to show'
                            : '/ day · ${snapshot.daysLeft} $dayUnit left',
                        semanticsLabel: blur
                            ? 'per day, tap eye icon to show'
                            : 'per day, ${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (toSortCount > 0) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: _HeroToSortPill(
                key: const ValueKey('today_to_sort_badge'),
                count: toSortCount,
                tone: tone,
                onTap: onTapToSort,
              ),
            ),
          ] else if (blur) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Amounts hidden for privacy',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroToSortPill extends StatelessWidget {
  const _HeroToSortPill({
    super.key,
    required this.count,
    required this.tone,
    required this.onTap,
  });

  final int count;
  final TodayHeroTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const brand = WallyBrandPalette.light;
    final pillBg = tone == TodayHeroTone.butter
        ? brand.deepGreen
        : brand.butter;
    final pillFg = tone == TodayHeroTone.butter ? brand.paper : brand.charcoal;

    return Material(
      color: pillBg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '$count to sort',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: pillFg,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, size: 20, color: pillFg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// MAS-2: Wally sits top-right, clear of the hero text, and drops below it
/// once text is scaled up so nothing ever overlaps.
class _HeroWithWally extends StatelessWidget {
  const _HeroWithWally({
    required this.wally,
    required this.child,
    this.reserveTop = false,
  });

  static const double _slot = 84;
  static const double _gap = 8;

  final Widget wally;
  final Widget child;

  /// Keeps only the top rows clear (the footer runs full width underneath).
  final bool reserveTop;

  static bool _isStacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

  /// Right inset the hero's top rows keep so they never run under Wally.
  static double sideInset(BuildContext context) =>
      _isStacked(context) ? 0 : _slot + _gap;

  @override
  Widget build(BuildContext context) {
    if (_isStacked(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child,
          Align(alignment: Alignment.centerRight, child: wally),
        ],
      );
    }
    if (!reserveTop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child),
          const SizedBox(width: _gap),
          wally,
        ],
      );
    }
    return Stack(
      children: [
        child,
        Positioned(top: 0, right: 0, child: wally),
      ],
    );
  }
}
