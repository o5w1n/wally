import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../domain/safe_to_spend.dart';
import '../theme/wally_theme.dart';

/// Fill and ink of the Today hero, AA on each other: a deep fill with pale ink
/// in light mode, a bright fill with deep ink in dark mode. It stays green
/// however the budget is going; [HeroPaceChip] says that in words.
class _HeroInk {
  const _HeroInk({required this.fill, required this.ink, required this.muted});

  final Color fill;
  final Color ink;
  final Color muted;

  static _HeroInk of(Brightness brightness) => switch (brightness) {
    Brightness.light => const _HeroInk(
      fill: Color(0xFF0A5749),
      ink: Color(0xFFF2FFFD),
      muted: Color(0xFFC5E3DE),
    ),
    Brightness.dark => const _HeroInk(
      fill: Color(0xFF66E3CC),
      ink: Color(0xFF04211C),
      muted: Color(0xFF06362D),
    ),
  };
}

/// Fill colour behind the Today hero.
Color todayHeroFillColor(Brightness brightness) => _HeroInk.of(brightness).fill;

/// [base] with its text in the hero's ink, for anything on that fill.
ThemeData todayHeroTheme(ThemeData base) {
  final ink = _HeroInk.of(base.brightness);
  final semantic =
      base.extension<WallySemanticColors>() ?? WallySemanticColors.light;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      onSurface: ink.ink,
      onSurfaceVariant: ink.muted,
      secondaryContainer: ink.ink,
      onSecondaryContainer: ink.fill,
    ),
    textTheme: base.textTheme.apply(bodyColor: ink.ink, displayColor: ink.ink),
    iconTheme: base.iconTheme.copyWith(color: ink.ink),
    dividerTheme: base.dividerTheme.copyWith(
      color: ink.ink.withValues(alpha: 0.22),
    ),
    extensions: [
      ...base.extensions.values.where((e) => e is! WallySemanticColors),
      semantic.copyWith(
        positive: ink.ink,
        negative: ink.ink,
        mutedText: ink.muted,
      ),
    ],
  );
}

/// Fill and ink of [HeroPaceChip]. Fixed colours: inside the hero the theme's
/// own status tokens are replaced by the hero's ink.
({Color fill, Color ink}) heroPaceColors(
  BudgetPace pace,
  Brightness brightness,
) {
  final hero = _HeroInk.of(brightness);
  final isDark = brightness == Brightness.dark;
  const brand = WallyBrandPalette.light;
  return switch (pace) {
    BudgetPace.onTrack => (
      fill: Color.alphaBlend(hero.ink.withValues(alpha: 0.12), hero.fill),
      ink: hero.ink,
    ),
    BudgetPace.overPace =>
      isDark
          ? (fill: brand.charcoal, ink: brand.butter)
          : (fill: brand.butter, ink: brand.ink),
    BudgetPace.overBudget =>
      isDark
          ? (fill: brand.charcoal, ink: brand.blush)
          : (fill: brand.blush, ink: WallySemanticColors.light.negative),
  };
}

/// How the budget is going, in words: "On track", "GH₵129 over an even pace"
/// or "Over by GH₵54.85".
class HeroPaceChip extends StatelessWidget {
  const HeroPaceChip({super.key, required this.snapshot, required this.blur});

  final SafeToSpendSnapshot snapshot;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pace = snapshot.pace;
    final colors = heroPaceColors(pace, theme.brightness);
    // Whole cedis: this one is a sense of pace, not a figure to reconcile.
    final overPace = snapshot.overPacePesewas ~/ 100 * 100;
    final (icon, text, spoken) = switch (pace) {
      BudgetPace.onTrack => (Icons.check, 'On track', 'On track'),
      BudgetPace.overPace when blur => (
        Icons.trending_up,
        'Over an even pace',
        'Over an even pace',
      ),
      BudgetPace.overPace => (
        Icons.trending_up,
        '${Money.formatGhs(overPace, trimZeroDecimals: true)} over an even pace',
        '${spokenCedis(overPace)} over an even pace',
      ),
      BudgetPace.overBudget when blur => (
        Icons.error_outline,
        'Over budget',
        'Over budget',
      ),
      BudgetPace.overBudget => (
        Icons.error_outline,
        'Over by ${Money.formatGhs(snapshot.overByPesewas)}',
        'Over budget by ${spokenCedis(snapshot.overByPesewas)}',
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: colors.ink),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                semanticsLabel: spoken,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Status-bar icons over the hero: light on the deep light-mode fills, dark on
/// the bright dark-mode ones.
SystemUiOverlayStyle todayHeroStatusBarStyle(Brightness brightness) =>
    (brightness == Brightness.dark
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light)
        .copyWith(statusBarColor: Colors.transparent);

/// Edge-to-edge colour field under the status bar holding the screen title,
/// the eye for its own amount and the hero content.
///
/// Re-themes its subtree so the hero's existing text, dividers and buttons
/// pick up its ink without each widget knowing about the fill.
class TodayHeroFrame extends StatelessWidget {
  const TodayHeroFrame({
    super.key,
    required this.blur,
    required this.onToggleBlur,
    required this.child,
    this.cycleDates,
    this.annotateStatusBar = true,
  });

  final bool blur;
  final VoidCallback onToggleBlur;
  final Widget child;
  final String? cycleDates;
  final bool annotateStatusBar;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final ink = _HeroInk.of(base.brightness);
    final topInset = MediaQuery.paddingOf(context).top;
    final themed = Theme(
      data: todayHeroTheme(base),
      child: ColoredBox(
        color: ink.fill,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, topInset + 12, 8, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Semantics(
                          container: true,
                          header: true,
                          child: Text(
                            'Today',
                            style: base.textTheme.headlineSmall?.copyWith(
                              color: ink.ink,
                            ),
                          ),
                        ),
                        if (cycleDates != null)
                          Text(
                            cycleDates!,
                            style: base.textTheme.bodyMedium?.copyWith(
                              color: ink.muted,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('today_balance_blur_button'),
                    tooltip: blur ? 'Show this amount' : 'Hide this amount',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: ink.ink.withValues(alpha: 0.12),
                      foregroundColor: ink.ink,
                    ),
                    icon: Icon(
                      blur
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: onToggleBlur,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(padding: const EdgeInsets.only(right: 8), child: child),
            ],
          ),
        ),
      ),
    );
    if (!annotateStatusBar) return themed;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: todayHeroStatusBarStyle(base.brightness),
      child: themed,
    );
  }
}
