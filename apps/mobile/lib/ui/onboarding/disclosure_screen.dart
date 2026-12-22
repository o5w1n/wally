import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'onboarding_illustrations.dart';

/// Full-screen prominent disclosure shown immediately before requesting SMS access (ONB-1, 05).
class DisclosureScreen extends ConsumerStatefulWidget {
  const DisclosureScreen({super.key});

  @override
  ConsumerState<DisclosureScreen> createState() => _DisclosureScreenState();
}

class _DisclosureScreenState extends ConsumerState<DisclosureScreen> {
  bool _submitting = false;

  Future<void> _onAllowPressed() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
    });
    try {
      final outcome = await ref.read(smsBridgeProvider).requestPermission();
      if (!mounted) return;
      final appStateDao = ref.read(databaseProvider).appStateDao;
      switch (outcome) {
        case PermissionRequestOutcome.granted:
          final notifAllowed = await ref
              .read(notificationPermissionProvider.notifier)
              .refresh();
          if (!mounted) return;
          if (notifAllowed) {
            await appStateDao.setNotificationPermissionAsked(true);
          }
          await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
          if (!mounted) return;
          context.go(
            notifAllowed ? '/onboarding/scanning' : '/onboarding/notifications',
          );
        case PermissionRequestOutcome.restricted:
          await appStateDao.setSmsPermissionState(
            SmsPermissionState.restricted,
          );
          if (!mounted) return;
          context.go('/onboarding/restricted');
        case PermissionRequestOutcome.denied:
          await appStateDao.setSmsPermissionState(SmsPermissionState.denied);
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  Future<void> _onNotNowPressed() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
    });
    try {
      final appStateDao = ref.read(databaseProvider).appStateDao;
      await appStateDao.setSmsPermissionState(SmsPermissionState.denied);
      await appStateDao.setOnboardingDone(true);
      if (!mounted) return;
      context.go('/ledger');
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  Future<void> _onBackPressed() async {
    if (_submitting) return;
    final appState = ref.read(appStateStreamProvider).asData?.value;
    if (appState?.smsPermissionState == SmsPermissionState.denied) {
      await ref
          .read(databaseProvider)
          .appStateDao
          .setSmsPermissionState(SmsPermissionState.notAsked);
    }
    if (!mounted) return;
    context.go('/onboarding/welcome');
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final isDenied = appState?.smsPermissionState == SmsPermissionState.denied;
    final brand = WallyTheme.brandOf(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final pointIconColor = isDark ? brand.butter : brand.deepGreen;
    final overlayStyle =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        key: const ValueKey('onboarding_disclosure_screen'),
        backgroundColor: brand.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: _submitting ? null : _onBackPressed,
                        tooltip: 'Back',
                        icon: Icon(Icons.arrow_back, color: brand.ink),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: DisclosurePadlockIllustration(size: 112),
                          ),
                          const SizedBox(height: 28),
                          // Onboarding centres its short headlines under
                          // the illustration; the list below stays
                          // start-aligned so each line is easy to scan.
                          Text(
                            'Let Wally read your MoMo messages',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: 28,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: brand.ink,
                            ),
                          ),
                          const SizedBox(height: 24),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: brand.stepBadgeBg,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  _DisclosurePoint(
                                    icon: Icons.check_circle_outline,
                                    iconColor: pointIconColor,
                                    textColor: brand.ink,
                                    text: 'Reads only MTN MoMo alerts from MobileMoney',
                                  ),
                                  const SizedBox(height: 16),
                                  _DisclosurePoint(
                                    icon: Icons.visibility_off_outlined,
                                    iconColor: pointIconColor,
                                    textColor: brand.ink,
                                    text: 'Never reads personal messages or OTP codes',
                                  ),
                                  const SizedBox(height: 16),
                                  _DisclosurePoint(
                                    icon: Icons.phonelink_lock_outlined,
                                    iconColor: pointIconColor,
                                    textColor: brand.ink,
                                    text: 'Nothing leaves your phone',
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Android words the SMS permission group as "send
                          // and view"; the manifest has no SEND_SMS.
                          Text(
                            'Android will ask to "send and view SMS". Wally can\'t send any.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 14,
                              height: 1.4,
                              color: brand.mutedInk,
                            ),
                          ),
                          if (isDenied) ...[
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: brand.stepBadgeBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                'SMS permission was not granted. You can allow it now or choose Not now to enter transactions manually.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: brand.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: _submitting ? null : _onAllowPressed,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: const StadiumBorder(),
                            backgroundColor: brand.primaryFill,
                            foregroundColor: brand.onPrimaryFill,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          // ONB-1: the label names the outcome (Play
                          // prominent disclosure), so it is never shortened.
                          child: const Text(
                            'Allow Wally to read MoMo messages',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _submitting ? null : _onNotNowPressed,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: brand.ink,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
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

class _DisclosurePoint extends StatelessWidget {
  const _DisclosurePoint({
    required this.icon,
    required this.iconColor,
    required this.textColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final Color textColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: 16,
              height: 1.4,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }
}
