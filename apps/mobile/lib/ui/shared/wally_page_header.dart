import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The V2 header for a pushed page: back arrow and title on the paper page,
/// no colour band.
class WallyPageHeader extends StatelessWidget {
  const WallyPageHeader({
    super.key,
    this.title = '',
    this.child,
    required this.onBack,
  });

  final String title;

  /// Takes the place of [title].
  final Widget? child;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        4,
        MediaQuery.paddingOf(context).top + 8,
        16,
        8,
      ),
      child: Row(
        // Beside the first line when the child has more than one.
        crossAxisAlignment: child == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: 'Back',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.arrow_back),
            onPressed: onBack,
          ),
          const SizedBox(width: 4),
          Expanded(
            child:
                child ??
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.headlineSmall),
                ),
          ),
        ],
      ),
    );
  }
}

/// Status-bar icons that read on the paper page in either theme.
SystemUiOverlayStyle wallyPageOverlayStyle(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
      .copyWith(statusBarColor: Colors.transparent);
}
