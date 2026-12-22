import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';

/// Drops [child] when the user has hidden Wally in Settings (MAS-5).
/// Wrap the mascot together with its own spacing so no gap is left behind.
class WallyIfShown extends ConsumerWidget {
  const WallyIfShown({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(showWallyProvider) ? child : const SizedBox.shrink();
}
