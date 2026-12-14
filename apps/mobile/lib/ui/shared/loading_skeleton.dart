import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Static placeholder rows shown while a list's first data load is pending.
///
/// Loading must never render as empty: "No transactions yet" on a cold start
/// reads as lost data. The skeleton holds the final row geometry so the real
/// list replaces it without a layout jump, and it never animates (A11Y-4).
class WallyListSkeleton extends StatelessWidget {
  const WallyListSkeleton({super.key, this.rows = 6, this.shrinkWrap = false});

  final int rows;

  /// True when embedded in an outer scroll view (Today's ListView).
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).colorScheme.surfaceContainerHighest;
    final children = [
      for (var i = 0; i < rows; i++) _SkeletonRow(fill: fill, wide: i.isEven),
    ];
    return Semantics(
      key: const ValueKey('wally_list_skeleton'),
      label: 'Loading',
      liveRegion: true,
      child: ExcludeSemantics(
        child: shrinkWrap
            ? Column(children: children)
            : ListView(
                physics: const NeverScrollableScrollPhysics(),
                children: children,
              ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow({required this.fill, required this.wide});

  final Color fill;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(wide ? 160 : 120, 14),
                const SizedBox(height: 8),
                bar(80, 12),
              ],
            ),
          ),
          bar(64, 14),
        ],
      ),
    );
  }
}

/// Crossfades from a loading skeleton to loaded content exactly once.
class WallyLoadGate extends StatelessWidget {
  const WallyLoadGate({
    super.key,
    required this.isLoading,
    required this.skeleton,
    required this.child,
  });

  final bool isLoading;
  final Widget skeleton;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : WallyMotion.contentReveal,
      switchInCurve: WallyMotion.easeOut,
      switchOutCurve: WallyMotion.easeOut,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: KeyedSubtree(
        key: ValueKey(isLoading),
        child: isLoading ? skeleton : child,
      ),
    );
  }
}
