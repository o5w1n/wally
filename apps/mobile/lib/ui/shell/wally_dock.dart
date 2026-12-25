import 'package:material_ui/material_ui.dart';

import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';

/// Floating bottom bar: Today and Activity on the left, Spending and Settings
/// on the right, and the quick-log `+` ([WallyQuickLogButton]) raised in the
/// middle, in a notch cut from the bar's top edge (CON-5).
///
/// Content scrolls under it. Pair it with `Scaffold(extendBody: true)` and pad
/// scroll views with [scrollPadding].
class WallyDock extends StatelessWidget {
  const WallyDock({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.toSortCount,
    required this.onQuickLog,
  });

  /// Index of the selected branch: 0 Today, 1 Activity, 2 Spending, 3 Settings.
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final int toSortCount;

  /// On every tab, so the bar never changes shape between screens.
  final VoidCallback onQuickLog;

  static const double _sideMargin = 8;
  static const double _bottomMargin = 8;
  static const double _barHeight = 64;

  /// How far the + rises above the bar. Part of the dock's own height, so the
  /// top of the + can be tapped and lists clear it.
  static const double _rise = 24;

  /// Narrower than the +, because the labels beside it sit below its widest
  /// part and need the room: "Spending" is whole even on a 320dp phone.
  static const double _middleGap = 34;

  /// Bottom padding for a scroll view inside the shell, so its last row
  /// clears the dock. `extendBody` adds the dock's height to the inset.
  static EdgeInsets scrollPadding(BuildContext context) =>
      EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16);

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: _bottomMargin),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _sideMargin),
        child: SizedBox(
          height: _barHeight + _rise,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BarPainter(
                      rise: _rise,
                      fill: brand.raisedSurface,
                      page: brand.page,
                      edge: brand.ink.withValues(alpha: 0.08),
                      shadow: Colors.black.withValues(
                        alpha: isDark ? 0.40 : 0.10,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                top: _rise,
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          _DockItem(
                            key: const ValueKey('nav_today'),
                            label: 'Today',
                            icon: Icons.home_outlined,
                            selectedIcon: Icons.home,
                            selected: currentIndex == 0,
                            flex: 7,
                            onTap: () => onSelect(0),
                          ),
                          _DockItem(
                            key: const ValueKey('nav_activity'),
                            label: 'Activity',
                            icon: Icons.receipt_long_outlined,
                            selectedIcon: Icons.receipt_long,
                            selected: currentIndex == 1,
                            flex: 8,
                            badgeCount: toSortCount,
                            onTap: () => onSelect(1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: _middleGap),
                    Expanded(
                      child: Row(
                        children: [
                          _DockItem(
                            key: const ValueKey('nav_spending'),
                            label: 'Spending',
                            icon: Icons.donut_large_outlined,
                            selectedIcon: Icons.donut_large,
                            selected: currentIndex == 2,
                            flex: 8,
                            onTap: () => onSelect(2),
                          ),
                          _DockItem(
                            key: const ValueKey('nav_settings'),
                            label: 'Settings',
                            icon: Icons.settings_outlined,
                            selectedIcon: Icons.settings,
                            selected: currentIndex == 3,
                            flex: 7,
                            onTap: () => onSelect(3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              WallyQuickLogButton(onPressed: onQuickLog),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rounded bar, with the notch the `+` sits in.
class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.rise,
    required this.fill,
    required this.page,
    required this.edge,
    required this.shadow,
  });

  final double rise;
  final Color fill;

  /// Fills the notch, or scraps of the list behind would show round the +.
  final Color page;
  final Color edge;
  final Color shadow;

  /// Space between the + and the edge of its notch.
  static const double _notchGap = 5;
  static const double _corner = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTRB(0, rise, size.width, size.height);
    final whole = Path()
      ..addRRect(RRect.fromRectAndRadius(bar, const Radius.circular(_corner)));
    const button = WallyQuickLogButton.size / 2;
    final notched = Path.combine(
      PathOperation.intersect,
      whole,
      const CircularNotchedRectangle().getOuterPath(
        bar,
        Rect.fromCircle(
          center: Offset(size.width / 2, button),
          radius: button + _notchGap,
        ),
      ),
    );
    canvas
      ..drawPath(
        whole.shift(const Offset(0, 6)),
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawPath(whole, Paint()..color = page)
      ..drawPath(notched, Paint()..color = fill)
      ..drawPath(
        notched,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.rise != rise ||
      old.fill != fill ||
      old.page != page ||
      old.edge != edge ||
      old.shadow != shadow;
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
    required this.flex,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  /// The tabs beside the + take more room than the outer ones: it keeps the
  /// badge clear of the +, and "Spending" is the longest label.
  final int flex;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    // Dock text grows as far as the phone is wide enough for, up to 1.3x, so
    // all four labels stay whole and one size; TalkBack reads them in full.
    final textScaler = MediaQuery.textScalerOf(context).clamp(
      maxScaleFactor: (MediaQuery.sizeOf(context).width / 320).clamp(1.0, 1.3),
    );
    final color = selected ? brand.primaryFill : brand.mutedInk;

    Widget glyph = Icon(selected ? selectedIcon : icon, size: 24, color: color);
    if (badgeCount > 0) {
      // CON-4: To sort counts are orange, never error red.
      glyph = Badge(
        backgroundColor: brand.accentFill,
        textColor: brand.onAccentFill,
        label: Text('$badgeCount', textScaler: textScaler),
        child: glyph,
      );
    }

    final semanticsLabel = badgeCount > 0
        ? '$label, $badgeCount to sort'
        : label;

    return Expanded(
      flex: flex,
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticsLabel,
        // The tap action must sit on the node TalkBack reads (A11Y-7).
        onTap: onTap,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: 36,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                glyph,
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textScaler: textScaler,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedContainer(
                  duration: WallyMotion.quick,
                  curve: WallyMotion.easeOut,
                  width: selected ? 20 : 0,
                  height: 3,
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: color,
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

/// The quick-log `+`, in the middle of the dock.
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
            color: brand.accentFill,
            shape: const CircleBorder(),
            elevation: 2,
            shadowColor: Colors.black.withValues(alpha: 0.4),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(Icons.add, size: 28, color: brand.onAccentFill),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
