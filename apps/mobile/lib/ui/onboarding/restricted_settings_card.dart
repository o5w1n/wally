import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';

/// Guides users on sideloaded builds to enable Android's "Allow restricted settings".
class RestrictedSettingsCard extends ConsumerStatefulWidget {
  const RestrictedSettingsCard({super.key});

  @override
  ConsumerState<RestrictedSettingsCard> createState() =>
      _RestrictedSettingsCardState();
}

class _RestrictedSettingsCardState
    extends ConsumerState<RestrictedSettingsCard> {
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
          _statusMessage =
              'Could not open App info. Open your phone Settings to allow restricted settings.';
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
        await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        if (!mounted) return;
        context.go('/onboarding/scanning');
        return;
      }

      // Android 13+ "Allow restricted settings" unlocks the OS permission prompt
      // rather than auto-granting READ_SMS, so re-prompt when still false.
      final outcome = await bridge.requestPermission();
      if (!mounted) return;
      switch (outcome) {
        case PermissionRequestOutcome.granted:
          await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
          if (!mounted) return;
          context.go('/onboarding/scanning');
        case PermissionRequestOutcome.denied:
          await appStateDao.setSmsPermissionState(SmsPermissionState.denied);
        case PermissionRequestOutcome.restricted:
          setState(() {
            _statusMessage =
                'SMS permission is still off. Turn on Allow restricted settings in App info first.';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  color: colors.primary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Allow restricted settings',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Android blocks SMS permissions for apps installed outside Google Play until you allow restricted settings once.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Text(
              '1. Open App info',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '2. Tap the three-dot menu (⋮) -> Allow restricted settings',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '3. Return here and tap Check permission again',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                _statusMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _openAppInfo,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Open App info'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _checkPermissionAgain,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Check permission again'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _useManualEntryInstead,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Use manual entry instead'),
            ),
          ],
        ),
      ),
    );
  }
}
