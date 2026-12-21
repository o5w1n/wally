import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'onboarding_illustrations.dart';

/// Full-screen Android 13+ "Allow restricted settings" walkthrough (06).
class RestrictedSettingsScreen extends ConsumerStatefulWidget {
  const RestrictedSettingsScreen({super.key});

  @override
  ConsumerState<RestrictedSettingsScreen> createState() =>
      _RestrictedSettingsScreenState();
}

class _RestrictedSettingsScreenState
    extends ConsumerState<RestrictedSettingsScreen> {
  bool _busy = false;
  String? _statusMessage;

  Future<void> _openAppInfo() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      await ref.read(smsBridgeProvider).openAppSettings();
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Could not open App info. Open your phone Settings to allow restricted settings.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _checkPermissionAgain() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final bridge = ref.read(smsBridgeProvider);
      final appStateDao = ref.read(databaseProvider).appStateDao;
      final granted = await bridge.checkPermission();
      if (!mounted) return;
      if (granted) {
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
        return;
      }

      // Android 13+ "Allow restricted settings" unlocks the OS permission prompt
      // rather than auto-granting READ_SMS, so re-prompt when still false.
      final outcome = await bridge.requestPermission();
      if (!mounted) return;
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
        case PermissionRequestOutcome.denied:
          await appStateDao.setSmsPermissionState(SmsPermissionState.denied);
          if (!mounted) return;
          context.go('/onboarding/disclosure');
        case PermissionRequestOutcome.restricted:
          setState(() {
            _statusMessage = 'SMS permission is still off. Turn on Allow restricted settings in App info first.';
          });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Could not check SMS permission. Try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _useManualEntryInstead() async {
    if (_busy) return;
    setState(() {
      _busy = true;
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
          _busy = false;
        });
      }
    }
  }

  Future<void> _onBackPressed() async {
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    try {
      await ref
          .read(databaseProvider)
          .appStateDao
          .setSmsPermissionState(SmsPermissionState.notAsked);
      if (!mounted) return;
      context.go('/onboarding/disclosure');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    final overlayStyle =
        (theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        key: const ValueKey('onboarding_restricted_screen'),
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
                        onPressed: _busy ? null : _onBackPressed,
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
                            child: RestrictedGearIllustration(size: 76),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Allow restricted settings',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontSize: 28,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: brand.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Android blocks SMS permissions for apps installed outside Google Play until you allow restricted settings once.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 16,
                              height: 1.45,
                              color: brand.mutedInk,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _RestrictedStepRow(
                            number: '1',
                            text: 'Open App info',
                            brand: brand,
                            textTheme: theme.textTheme,
                          ),
                          const SizedBox(height: 14),
                          _RestrictedStepRow(
                            number: '2',
                            text: 'Tap the three-dot menu, then Allow restricted settings',
                            brand: brand,
                            textTheme: theme.textTheme,
                          ),
                          const SizedBox(height: 14),
                          _RestrictedStepRow(
                            number: '3',
                            text: 'Return here and tap Check again',
                            brand: brand,
                            textTheme: theme.textTheme,
                          ),
                          if (_statusMessage != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              _statusMessage!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 14,
                                color: semantic.warning,
                                fontWeight: FontWeight.w600,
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
                          onPressed: _busy ? null : _openAppInfo,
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
                          child: const Text('Open App info'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : _checkPermissionAgain,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: brand.ink,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Check again'),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _useManualEntryInstead,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: brand.mutedInk,
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          child: const Text('Use manual entry instead'),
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

class _RestrictedStepRow extends StatelessWidget {
  const _RestrictedStepRow({
    required this.number,
    required this.text,
    required this.brand,
    required this.textTheme,
  });

  final String number;
  final String text;
  final WallyBrandPalette brand;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: brand.stepBadgeBg,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: brand.ink,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodyLarge?.copyWith(
              fontSize: 16,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: brand.ink,
            ),
          ),
        ),
      ],
    );
  }
}
