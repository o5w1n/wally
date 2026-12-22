import 'package:material_ui/material_ui.dart';

import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';

/// Floating bottom dock: Today · Activity · Settings, with the quick-log
/// `+` ([WallyQuickLogButton]) level with it on the right (CON-5).
///
/// An inset rounded pill that content scrolls under. Pair it with
/// `Scaffold(extendBody: true)` and pad scroll views with [scrollPadding].
class WallyDock extends StatelessWidget {
  const WallyDock({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.toSortCount,
    required this.onQuickLog,
  });

  /// Index of the selected branch: 0 Today, 1 Activity, 2 Settings.
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final int toSortCount;

  /// Null hides `+` but keeps its space, so the tabs never shift under a
  /// thumb when moving between screens.
  final VoidCallback? onQuickLog;

  static const double _sideMargin = 16;
  static const double _bottomMargin = 12;
  static const double _quickLogGap = 10;

  /// Bottom padding for a scroll view inside the shell, so its last row
  /// clears the dock. `extendBody` adds the dock's height to the inset.
  static EdgeInsets scrollPadding(BuildContext context) =>
      EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16);

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onQuickLog = this.onQuickLog;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: _bottomMargin),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _sideMargin),
        child: Row(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: brand.raisedSurface,
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: brand.ink.withValues(alpha: 0.08)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.40 : 0.10,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      _DockItem(
                        key: const ValueKey('nav_today'),
                        label: 'Today',
                        icon: Icons.home_outlined,
                        selectedIcon: Icons.home,
                        selected: currentIndex == 0,
                        onTap: () => onSelect(0),
                      ),
                      _DockItem(
                        key: const ValueKey('nav_activity'),
                        label: 'Activity',
                        icon: Icons.receipt_long_outlined,
                        selectedIcon: Icons.receipt_long,
                        selected: currentIndex == 1,
                        badgeCount: toSortCount,
                        onTap: () => onSelect(1),
                      ),
                      _DockItem(
                        key: const ValueKey('nav_settings'),
                        label: 'Settings',
                        icon: Icons.settings_outlined,
                        selectedIcon: Icons.settings,
                        selected: currentIndex == 2,
                        onTap: () => onSelect(2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: _quickLogGap),
            if (onQuickLog != null)
              WallyQuickLogButton(onPressed: onQuickLog)
            else
              const SizedBox(width: WallyQuickLogButton.size),
          ],
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = selected ? brand.primaryFill : brand.mutedInk;

    Widget glyph = Icon(selected ? selectedIcon : icon, size: 24, color: color);
    if (badgeCount > 0) {
      // CON-4: To Sort counts use the amber token, never error red.
      glyph = Badge(
        backgroundColor: semantic.warning,
        textColor: isDark ? brand.charcoal : brand.paper,
        label: Text('$badgeCount'),
        child: glyph,
      );
    }

    final semanticsLabel = badgeCount > 0
        ? '$label, $badgeCount to sort'
        : label;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticsLabel,
        // The tap action must sit on the node TalkBack reads (A11Y-7).
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: AnimatedContainer(
            duration: WallyMotion.filterPill,
            curve: WallyMotion.easeOut,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: selected
                  ? brand.primaryFill.withValues(alpha: 0.12)
                  : Colors.transparent,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                glyph,
                const SizedBox(height: 2),
                // Dock labels stop growing at 1.3x, as tab bars do, so all
                // three stay whole at 200% text; TalkBack reads them in full.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The quick-log `+`, beside the dock.
class WallyQuickLogButton extends StatelessWidget {
  const WallyQuickLogButton({super.key, required this.onPressed});

  static const double size = 56;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return Tooltip(
      message: 'Quick log',
      child: Semantics(
        button: true,
        label: 'Quick log',
        onTap: onPressed,
        excludeSemantics: true,
        child: WallyTactilePress(
          child: Material(
            key: const ValueKey('nav_quick_log'),
            color: brand.primaryFill,
            shape: const CircleBorder(),
            elevation: 6,
            shadowColor: Colors.black.withValues(alpha: 0.5),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(Icons.add, size: 28, color: brand.onPrimaryFill),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
