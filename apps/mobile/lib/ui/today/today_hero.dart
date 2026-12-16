import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/safe_to_spend.dart';
import '../theme/wally_theme.dart';

/// Full-bleed fill of the Today hero, read from the cycle budget.
enum TodayHeroTone { green, butter, blush }

/// Under budget (or no budget) is green, the last quarter of the budget is
/// butter, over budget is blush. Integer maths only: money stays in pesewas.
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

/// Ink for each fill, AA on its background (§1 of the v3 motion spec).
class _ToneInk {
  const _ToneInk({
    required this.fill,
    required this.ink,
    required this.muted,
    required this.alert,
    required this.statusBar,
  });

  final Color fill;
  final Color ink;
  final Color muted;
  final Color alert;
  final SystemUiOverlayStyle statusBar;

  static const _paper = Color(0xFFFFFBF2);
  static const _charcoal = Color(0xFF242424);
  static const _alertRed = Color(0xFF991B1B);

  static _ToneInk of(TodayHeroTone tone) => switch (tone) {
    TodayHeroTone.green => _ToneInk(
      fill: const Color(0xFF044035),
      ink: _paper,
      muted: const Color(0xFFD4E4DF),
      alert: _paper,
      statusBar: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
    TodayHeroTone.butter => _ToneInk(
      fill: const Color(0xFFFFD67C),
      ink: _charcoal,
      muted: const Color(0xFF3F3A2C),
      alert: _alertRed,
      statusBar: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
    TodayHeroTone.blush => _ToneInk(
      fill: const Color(0xFFFFE5E5),
      ink: _charcoal,
      muted: const Color(0xFF4A3838),
      alert: _alertRed,
      statusBar: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
    ),
  };
}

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
  });

  final TodayHeroTone tone;
  final bool blur;
  final VoidCallback onToggleBlur;
  final Widget child;

  ThemeData _themeFor(ThemeData base, _ToneInk ink) {
    final semantic =
        base.extension<WallySemanticColors>() ?? WallySemanticColors.light;
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        onSurface: ink.ink,
        onSurfaceVariant: ink.muted,
        secondaryContainer: const Color(0xFFFFD67C),
        onSecondaryContainer: const Color(0xFF242424),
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
          negative: ink.alert,
          mutedText: ink.muted,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = _ToneInk.of(tone);
    final base = Theme.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ink.statusBar,
      child: Theme(
        data: _themeFor(base, ink),
        child: ColoredBox(
          key: ValueKey('today_hero_${tone.name}'),
          color: ink.fill,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + 8, 12, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Today',
                          style: base.textTheme.headlineSmall?.copyWith(
                            color: ink.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
                const SizedBox(height: 12),
                Padding(padding: const EdgeInsets.only(right: 8), child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
