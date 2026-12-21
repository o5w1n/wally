import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// A V2 content card: a raised paper surface on the deeper page, radius 24,
/// no border. Rows inside are separated with [WallyCardDivider].
class WallyCard extends StatelessWidget {
  const WallyCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  final Widget child;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: WallyTheme.brandOf(context).raisedSurface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// A hairline between rows of a [WallyCard], inset to start under the text.
class WallyCardDivider extends StatelessWidget {
  const WallyCardDivider({super.key, this.indent = 72});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      endIndent: 16,
      color: WallyTheme.brandOf(context).ink.withValues(alpha: 0.08),
    );
  }
}
