import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'restricted_settings_card.dart';

/// Full-screen prominent disclosure shown immediately before requesting SMS access (ONB-1, O1, O4).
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
          await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
          if (!mounted) return;
          context.go('/onboarding/scanning');
        case PermissionRequestOutcome.restricted:
          await appStateDao.setSmsPermissionState(
            SmsPermissionState.restricted,
          );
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

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final isRestricted =
        appState?.smsPermissionState == SmsPermissionState.restricted;
    final isDenied = appState?.smsPermissionState == SmsPermissionState.denied;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    if (isRestricted) {
      return Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: const RestrictedSettingsCard(),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: colors.primaryContainer,
                              child: Icon(
                                Icons.sms_outlined,
                                color: colors.onPrimaryContainer,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Wally',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Let Wally read your MTN MoMo messages',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _DisclosurePoint(
                          icon: Icons.check_circle_outline,
                          iconColor: semantic.positive,
                          text: 'Reads only MTN MoMo alerts (MobileMoney)',
                        ),
                        const SizedBox(height: 16),
                        _DisclosurePoint(
                          icon: Icons.visibility_off_outlined,
                          iconColor: semantic.mutedText,
                          text: 'Wally never reads personal messages or OTP codes',
                        ),
                        const SizedBox(height: 16),
                        _DisclosurePoint(
                          icon: Icons.phonelink_lock_outlined,
                          iconColor: colors.primary,
                          text: 'Nothing leaves your phone — 100% offline',
                        ),
                        if (isDenied) ...[
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'SMS permission was not granted. You can allow it now or choose Not now to enter transactions manually.',
                              style: theme.textTheme.bodyMedium,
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
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Allow Wally to read MoMo messages'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _submitting ? null : _onNotNowPressed,
                        style: TextButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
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
    );
  }
}

class _DisclosurePoint extends StatelessWidget {
  const _DisclosurePoint({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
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
        Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
      ],
    );
  }
}
