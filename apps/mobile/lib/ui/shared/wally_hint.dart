import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/wally_guide.dart';
import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'wally_card.dart';
import 'wally_motion_widgets.dart';

/// A one-time explanation, in the page rather than over it, that stays until
/// the user taps "Got it". Shows [fallback] once seen.
class WallyHint extends ConsumerWidget {
  const WallyHint({
    super.key,
    required this.guide,
    required this.title,
    required this.body,
    this.fallback = const SizedBox.shrink(),
    this.gapBelow = 16,
  });

  final WallyGuide guide;
  final String title;
  final String body;
  final Widget fallback;
  final double gapBelow;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      WallySizeChange(child: _content(context, ref));

  Widget _content(BuildContext context, WidgetRef ref) {
    if (!ref.watch(showGuideProvider(guide))) return fallback;
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    return Padding(
      padding: EdgeInsets.only(bottom: gapBelow),
      child: WallyCard(
        key: ValueKey('hint_${guide.name}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.lightbulb_outline,
                  size: 24,
                  color: brand.primaryFill,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                        height: 1.4,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: ValueKey('hint_${guide.name}_dismiss'),
                        onPressed: () => unawaited(
                          ref
                              .read(databaseProvider)
                              .appStateDao
                              .markGuideSeen(guide),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: brand.primaryFill,
                          minimumSize: const Size(48, 48),
                        ),
                        child: const Text('Got it'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
