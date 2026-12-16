import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Shared cycle switcher used on Activity and Spending by category.
class WallyCycleSwitcher extends StatelessWidget {
  const WallyCycleSwitcher({
    super.key,
    required this.label,
    this.subtitle,
    required this.onPrevious,
    this.onNext,
    this.prevKey,
    this.nextKey,
    this.onDarkBand = false,
  });

  final String label;
  final String? subtitle;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final Key? prevKey;
  final Key? nextKey;
  final bool onDarkBand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    const darkBandBrand = WallyBrandPalette.light;
    final activeChevronColor = onDarkBand
        ? darkBandBrand.paper
        : brand.primaryFill;
    final disabledChevronColor = onDarkBand
        ? darkBandBrand.paper.withValues(alpha: 0.35)
        : semantic.mutedText.withValues(alpha: 0.4);
    final labelColor = onDarkBand ? darkBandBrand.paper : null;
    final subtitleColor = onDarkBand
        ? darkBandBrand.onGreenMuted
        : semantic.mutedText;

    return Row(
      children: [
        IconButton(
          key: prevKey,
          tooltip: 'Previous cycle',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(Icons.chevron_left, color: activeChevronColor),
          onPressed: onPrevious,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: labelColor,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: subtitleColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        IconButton(
          key: nextKey,
          tooltip: 'Next cycle',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(
            Icons.chevron_right,
            color: onNext != null ? activeChevronColor : disabledChevronColor,
          ),
          onPressed: onNext,
        ),
      ],
    );
  }
}
