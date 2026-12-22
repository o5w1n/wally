import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// One choice in a [WallySegmentTrack].
class WallySegment<T> {
  const WallySegment({
    required this.value,
    required this.label,
    required this.key,
  });

  final T value;
  final String label;
  final Key key;
}

/// A neutral pill track with one lifted segment. No colour carries the
/// meaning: the selected label does (A11Y-6, CON-4).
class WallySegmentTrack<T> extends StatelessWidget {
  const WallySegmentTrack({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.maxWidth = 280,
  });

  final List<WallySegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Width at normal text sizes; the track goes full width once text grows,
  /// so no label breaks.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.2;
    // Three or more labels can't share one row at large text without
    // breaking mid-word, so they stack instead.
    final stacked = largeText && segments.length > 2;
    final children = [
      for (final segment in segments)
        _Segment(
          key: segment.key,
          label: segment.label,
          selected: segment.value == selected,
          onTap: () {
            if (segment.value == selected) return;
            HapticFeedback.selectionClick();
            onChanged(segment.value);
          },
        ),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: largeText ? double.infinity : maxWidth,
        ),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: brand.ink.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(999),
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                )
              : Row(
                  children: [
                    for (final child in children) Expanded(child: child),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : WallyMotion.quick,
        curve: WallyMotion.easeOut,
        decoration: ShapeDecoration(
          color: segmentPillColor(context).withValues(alpha: selected ? 1 : 0),
          shape: const StadiumBorder(),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? theme.colorScheme.onSurface
                          : semantic.mutedText,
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
