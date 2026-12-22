import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/safe_to_spend.dart';
import '../theme/wally_theme.dart';

/// Full-bleed fill of the Today hero, read from the cycle budget.
enum TodayHeroTone { green, butter, blush }

/// Under budget (or no budget) is green, the last quarter of the budget is
/// amber (butter), over budget is crimson (blush). Integer maths only: money stays in pesewas.
TodayHeroTone todayHeroTone(SafeToSpendSnapshot? snapshot) {
  final budget = snapshot?.budgetPesewas;
  if (snapshot == null ||
      snapshot.mode != SafeToSpendMode.budgeted ||
      budget == null) {
    return TodayHeroTone.green;
  }
  if (snapshot.remainingPesewas < 0) return TodayHeroTone.blush;
  if (snapshot.remainingPesewas * 4 <= budget) return TodayHeroTone.butter;
  return TodayHeroTone.green;
}

/// Whole percentage of [budgetPesewas] left (0..100), integer arithmetic only.
int budgetPercentLeft({
  required int remainingPesewas,
  required int budgetPesewas,
}) {
  if (budgetPesewas <= 0 || remainingPesewas <= 0) return 0;
  if (remainingPesewas >= budgetPesewas) return 100;
  return ((remainingPesewas * 100) + (budgetPesewas ~/ 2)) ~/ budgetPesewas;
}

/// Fill and ink for each tone, AA on each other: deep fills with pale ink in
/// light mode, bright fills with deep ink in dark mode.
class _ToneInk {
  const _ToneInk({required this.fill, required this.ink, required this.muted});

  final Color fill;
  final Color ink;
  final Color muted;

  static _ToneInk of(TodayHeroTone tone, Brightness brightness) =>
      switch ((tone, brightness)) {
        (TodayHeroTone.green, Brightness.light) => const _ToneInk(
          fill: Color(0xFF0A5749),
          ink: Color(0xFFF2FFFD),
          muted: Color(0xFFC5E3DE),
        ),
        (TodayHeroTone.green, Brightness.dark) => const _ToneInk(
          fill: Color(0xFF66E3CC),
          ink: Color(0xFF04211C),
          muted: Color(0xFF06362D),
        ),
        (TodayHeroTone.butter, Brightness.light) => const _ToneInk(
          fill: Color(0xFF8C560F),
          ink: Color(0xFFFFF9F2),
          muted: Color(0xFFFFF1DE),
        ),
        (TodayHeroTone.butter, Brightness.dark) => const _ToneInk(
          fill: Color(0xFFE3AD66),
          ink: Color(0xFF211404),
          muted: Color(0xFF362106),
        ),
        (TodayHeroTone.blush, Brightness.light) => const _ToneInk(
          fill: Color(0xFF8C0F24),
          ink: Color(0xFFFFF2F4),
          muted: Color(0xFFFFDEE3),
        ),
        (TodayHeroTone.blush, Brightness.dark) => const _ToneInk(
          fill: Color(0xFFE3667B),
          ink: Color(0xFF210409),
          muted: Color(0xFF36060E),
        ),
      };
}

/// Fill colour behind the Today hero for [tone].
Color todayHeroFillColor(TodayHeroTone tone, Brightness brightness) =>
    _ToneInk.of(tone, brightness).fill;

/// Status-bar icons over the hero: light on the deep light-mode fills, dark on
/// the bright dark-mode ones.
SystemUiOverlayStyle todayHeroStatusBarStyle(Brightness brightness) =>
    (brightness == Brightness.dark
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light)
        .copyWith(statusBarColor: Colors.transparent);

/// Edge-to-edge colour field under the status bar holding the screen title,
/// the hide-amounts toggle and the hero content.
///
/// Re-themes its subtree so the hero's existing text, dividers and buttons
/// pick up the tone's ink without each widget knowing about the fill.
class TodayHeroFrame extends StatelessWidget {
  const TodayHeroFrame({
    super.key,
    required this.tone,
    required this.blur,
    required this.onToggleBlur,
    required this.child,
    this.cycleDates,
    this.annotateStatusBar = true,
  });

  final TodayHeroTone tone;
  final bool blur;
  final VoidCallback onToggleBlur;
  final Widget child;
  final String? cycleDates;
  final bool annotateStatusBar;

  ThemeData _themeFor(ThemeData base, _ToneInk ink) {
    final semantic =
        base.extension<WallySemanticColors>() ?? WallySemanticColors.light;
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        onSurface: ink.ink,
        onSurfaceVariant: ink.muted,
        secondaryContainer: ink.ink,
        onSecondaryContainer: ink.fill,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: ink.ink,
        displayColor: ink.ink,
      ),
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

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final ink = _ToneInk.of(tone, base.brightness);
    final topInset = MediaQuery.paddingOf(context).top;
    final themed = Theme(
      data: _themeFor(base, ink),
      child: ColoredBox(
        key: ValueKey('today_hero_${tone.name}'),
        color: ink.fill,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, topInset + 10, 12, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        Semantics(
                          container: true,
                          header: true,
                          child: Text(
                            'Today',
                            style: base.textTheme.headlineSmall?.copyWith(
                              color: ink.ink,
                              fontWeight: FontWeight.w700,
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
                    tooltip: blur ? 'Show amounts' : 'Hide amounts',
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
              const SizedBox(height: 14),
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
