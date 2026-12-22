import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';

/// One-time onboarding step right after SMS permission is granted, explaining
/// why Wally asks for Android 13+ notification permission (FR-12a, §6.3.1).
class NotificationPromptScreen extends ConsumerStatefulWidget {
  const NotificationPromptScreen({super.key});

  @override
  ConsumerState<NotificationPromptScreen> createState() =>
      _NotificationPromptScreenState();
}

class _NotificationPromptScreenState
    extends ConsumerState<NotificationPromptScreen> {
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _skipIfAlreadyAllowed();
    });
  }

  Future<void> _skipIfAlreadyAllowed() async {
    if (!mounted) return;
    final allowed = await ref
        .read(notificationPermissionProvider.notifier)
        .refresh();
    if (!mounted || !allowed) return;
    await ref
        .read(databaseProvider)
        .appStateDao
        .setNotificationPermissionAsked(true);
    if (!mounted) return;
    context.go('/onboarding/scanning');
  }

  Future<void> _onAllowPressed() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final allowed = await ref
          .read(smsBridgeProvider)
          .requestNotificationPermission();
      if (!mounted) return;
      ref.read(notificationPermissionProvider.notifier).setKnown(allowed);
      await ref
          .read(databaseProvider)
          .appStateDao
          .setNotificationPermissionAsked(true);
      if (!mounted) return;
      context.go('/onboarding/scanning');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _onNotNowPressed() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(databaseProvider)
          .appStateDao
          .setNotificationPermissionAsked(true);
      if (!mounted) return;
      context.go('/onboarding/scanning');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final isDark = theme.brightness == Brightness.dark;
    final iconColor = isDark ? brand.butter : brand.deepGreen;
    final overlayStyle =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        key: const ValueKey('onboarding_notifications_screen'),
        backgroundColor: brand.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _NudgePreview(iconColor: iconColor),
                          const SizedBox(height: 28),
                          Semantics(
                            header: true,
                            child: Text(
                              'Sort a send without opening Wally',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: brand.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Get a nudge when a send needs sorting',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          key: const ValueKey(
                            'onboarding_notifications_allow_button',
                          ),
                          onPressed: _submitting ? null : _onAllowPressed,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: const StadiumBorder(),
                            backgroundColor: brand.primaryFill,
                            foregroundColor: brand.onPrimaryFill,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Turn on notifications'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const ValueKey(
                            'onboarding_notifications_skip_button',
                          ),
                          onPressed: _submitting ? null : _onNotNowPressed,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: brand.ink,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Not now'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pictures the real prompt: its title, the send, and three category buttons.
class _NudgePreview extends StatelessWidget {
  const _NudgePreview({required this.iconColor});

  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    TextStyle style(Color color, {FontWeight weight = FontWeight.w500}) =>
        TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 14,
          fontWeight: weight,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        );

    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: brand.stepBadgeBg,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 20,
                    color: iconColor,
                  ),
                  const SizedBox(width: 8),
                  Text('Wally', style: style(brand.mutedInk)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'What was this for?',
                style: style(brand.ink, weight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '${Money.formatGhs(3500)} to Auntie Esi',
                style: style(brand.ink),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 20,
                runSpacing: 8,
                children: [
                  for (final name in const ['Food', 'Family', 'Transport'])
                    Text(
                      name,
                      style: style(brand.primaryFill, weight: FontWeight.w600),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
