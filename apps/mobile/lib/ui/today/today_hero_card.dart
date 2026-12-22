import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../../domain/safe_to_spend.dart';
import '../shared/wally_motion_widgets.dart';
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
    this.showWally = true,
    this.animateInitialAmount = false,
    this.onInitialAmountAnimated,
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
  final bool showWally;
  final bool animateInitialAmount;
  final VoidCallback? onInitialAmountAnimated;
  final VoidCallback onSetBudget;
  final VoidCallback onTapToSort;

  Widget? _wally(SafeToSpendSnapshot snapshot) => !showWally
      ? null
      : TodayWally(
          blur: blur,
          isOverBudget: snapshot.isOverBudget,
          overByPesewas: snapshot.overByPesewas,
          toSortCount: toSortCount,
          latestOccurredAtMs: latestOccurredAtMs,
          nowUtc: nowUtc,
        );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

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
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: WallyAnimatedMoneyText(
                          latestBalance!.balanceAfterPesewas!,
                          smallPesewas: true,
                          blurred: blur,
                          animateInitial: animateInitialAmount,
                          onInitialAnimated: onInitialAmountAnimated,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontSize: 40,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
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
            WallyTactilePress(
              child: FilledButton.tonal(
                key: const ValueKey('today_set_budget_button'),
                onPressed: onSetBudget,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.onSurface,
                  foregroundColor: todayHeroFillColor(tone, theme.brightness),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(
                  'Set a monthly budget',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (toSortCount > 0) ...[
              const SizedBox(height: 12),
              _HeroToSortButton(
                key: const ValueKey('today_to_sort_badge'),
                count: toSortCount,
                tone: tone,
                outlined: true,
                onTap: onTapToSort,
              ),
            ],
          ],
        ),
      );
    }

    final isOver = snapshot.isOverBudget;
    final dayUnit = snapshot.daysLeft == 1 ? 'day' : 'days';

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
                  right: showWally ? _HeroWithWally.sideInset(context) : 0,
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
                    const SizedBox(height: 8),
                    // A long amount shrinks to fit rather than breaking
                    // mid-number beside Wally.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: WallyAnimatedMoneyText(
                        snapshot.safeTodayPesewas,
                        smallPesewas: true,
                        blurred: blur,
                        trimZeroDecimals: true,
                        animateInitial: animateInitialAmount,
                        onInitialAnimated: onInitialAmountAnimated,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 42,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isOver)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2, right: 8),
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
                                  ? 'Over budget'
                                  : 'Over by ${Money.formatGhs(snapshot.overByPesewas)} · ${snapshot.daysLeft}d left',
                              semanticsLabel: blur
                                  ? 'Over budget'
                                  : 'Over budget by ${spokenCedis(snapshot.overByPesewas)}, '
                                        '${snapshot.daysLeft} $dayUnit left',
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
                      )
                    else
                      Text(
                        blur ? '/ day' : '/ day · ${snapshot.daysLeft}d left',
                        semanticsLabel: blur
                            ? 'per day'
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
            _HeroToSortButton(
              key: const ValueKey('today_to_sort_badge'),
              count: toSortCount,
              tone: tone,
              onTap: onTapToSort,
            ),
          ],
        ],
      ),
    );
  }
}

/// Full width, like the budget button it sits under; [outlined] when that
/// button is showing, so only one of the two is filled.
class _HeroToSortButton extends StatelessWidget {
  const _HeroToSortButton({
    super.key,
    required this.count,
    required this.tone,
    this.outlined = false,
    required this.onTap,
  });

  final int count;
  final TodayHeroTone tone;
  final bool outlined;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final label = outlined ? ink : todayHeroFillColor(tone, theme.brightness);

    // A bare InkWell makes no semantics boundary, so without this container
    // its tap would absorb the title and Wally's mood into one node.
    return Semantics(
      container: true,
      button: true,
      child: WallyTactilePress(
        child: Material(
          color: outlined ? Colors.transparent : ink,
          shape: StadiumBorder(
            side: outlined
                ? BorderSide(color: ink, width: 1.5)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Center(
                  heightFactor: 1,
                  child: Text(
                    '$count to sort',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: label,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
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

  /// Null when the user has hidden Wally; [child] then takes the full width.
  final Widget? wally;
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
    final wally = this.wally;
    if (wally == null) return child;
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
    // Full width, or the stack shrinks to the amount and Wally drifts inward.
    return SizedBox(
      width: double.infinity,
      child: Stack(
        children: [
          child,
          Positioned(top: 0, right: 0, child: wally),
        ],
      ),
    );
  }
}
