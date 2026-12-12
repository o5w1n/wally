import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../lock/app_lock_gate.dart';
import '../theme/wally_theme.dart';
import 'budget_editor_sheet.dart';
import 'categories_screen.dart';
import 'privacy_screen.dart';

/// Settings screen: Budget & Cycle, Categories, Appearance, Capture, Privacy (§8.1 #5).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.showDebugToolsOverride,
  });

  final bool? showDebugToolsOverride;

  bool get _showDebugTools => showDebugToolsOverride ?? kDebugMode;

  Future<void> _onEnableSmsCapture(
    BuildContext context,
    WidgetRef ref,
    SmsPermissionState? current,
  ) async {
    final bridge = ref.read(smsBridgeProvider);
    final dao = ref.read(databaseProvider).appStateDao;
    if (current == SmsPermissionState.revoked) {
      await bridge.openAppSettings();
      if (!context.mounted) return;
      if (await bridge.checkPermission()) {
        await dao.setSmsPermissionState(SmsPermissionState.granted);
        if (context.mounted) {
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
      }
      return;
    }
    final outcome = await bridge.requestPermission();
    if (!context.mounted) return;
    switch (outcome) {
      case PermissionRequestOutcome.granted:
        await dao.setSmsPermissionState(SmsPermissionState.granted);
        if (context.mounted) {
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
      case PermissionRequestOutcome.restricted:
        await dao.setSmsPermissionState(SmsPermissionState.restricted);
        await bridge.openAppSettings();
      case PermissionRequestOutcome.denied:
        await dao.setSmsPermissionState(SmsPermissionState.denied);
    }
  }

  Future<void> _onRescanInbox(BuildContext context, WidgetRef ref) async {
    final summary = await ref
        .read(scanProgressProvider.notifier)
        .runCatchUp(forceFullScan: true);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (summary == null) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Turn on SMS capture to scan your MoMo inbox.'),
        ),
      );
      return;
    }
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          'Up to date: ${summary.newTransactions} new transactions',
        ),
      ),
    );
  }

  Future<void> _onToggleAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final dao = ref.read(databaseProvider).appStateDao;
    if (!enable) {
      await dao.setAppLockEnabled(false);
      return;
    }

    final bridge = ref.read(smsBridgeProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final available = await bridge.canAuthenticateBiometric();
    if (!available) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Set up a screen lock or fingerprint in Android Settings first',
          ),
        ),
      );
      return;
    }

    // Backgrounding during the device-credential screen may re-lock the gate;
    // unlocking after success keeps this flow from ending on the lock screen.
    final verified = await bridge.authenticateBiometric(
      reason: 'Confirm your identity to turn on app lock',
    );
    if (!verified) return;
    ref.read(appLockUnlockedProvider.notifier).unlock();
    await dao.setAppLockEnabled(true);
  }

  Future<void> _onExport(
    BuildContext context,
    WidgetRef ref,
    String format,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final file = await ref
          .read(ledgerExportServiceProvider)
          .writeExportFile(format: format);
      await ref.read(smsBridgeProvider).shareFile(
            filePath: file.path,
            mimeType: format == 'csv' ? 'text/csv' : 'application/json',
            subject: 'Wally ledger export (${format.toUpperCase()})',
          );
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Exported ${format.toUpperCase()} ready to share'),
        ),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not export your ledger. Try again.'),
        ),
      );
    }
  }

  Future<void> _onDeleteAllData(BuildContext context, WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final count = await db.transactionDao.watchActiveCount().first;
    if (!context.mounted) return;

    final semantic = WallyTheme.semanticOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('delete_all_dialog'),
        title: const Text('Delete all data?'),
        content: Text(
          'Permanently deletes $count ${count == 1 ? 'transaction' : 'transactions'} '
          'and your categories from this phone. Your SMS messages are not touched.',
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('confirm_delete_all_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: semantic.negative,
              minimumSize: const Size(48, 48),
            ),
            child: const Text('Delete all data'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await db.deleteAllData();
      await ref.read(smsBridgeProvider).clearPendingSmsQueue();
      await ref.read(ledgerExportServiceProvider).clearExports();
      ref.read(quickLogDraftSessionProvider.notifier).clear();
      messenger?.showSnackBar(
        const SnackBar(content: Text('All Wally data deleted')),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not finish deleting your data. Try Delete all data again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final budgetPlan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final scanState = ref.watch(scanProgressProvider);
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    final permissionGranted =
        appState?.smsPermissionState == SmsPermissionState.granted;
    final themeMode = appState?.themeMode ?? 'system';
    final budgetText = budgetPlan?.budgetPesewas != null
        ? '${Money.formatGhs(budgetPlan!.budgetPesewas!)} · Day ${budgetPlan.cycleStartDay}'
        : 'Not set · Cycle starts day ${budgetPlan?.cycleStartDay ?? 1}';

    return Scaffold(
      key: const ValueKey('settings_screen'),
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _SectionHeader('Budget & Ledger'),
          ListTile(
            key: const ValueKey('settings_budget_tile'),
            leading: const Icon(Icons.savings_outlined),
            title: const Text('Budget & Cycle'),
            subtitle: Text(budgetText),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showBudgetEditorSheet(context),
          ),
          ListTile(
            key: const ValueKey('settings_categories_tile'),
            leading: const Icon(Icons.category_outlined),
            title: const Text('Categories'),
            subtitle: const Text('Add, rename, or hide categories'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CategoriesScreen(),
              ),
            ),
          ),
          const Divider(),
          _SectionHeader('Appearance'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Theme',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  key: const ValueKey('settings_theme_selector'),
                  segments: const [
                    ButtonSegment<String>(value: 'system', label: Text('System')),
                    ButtonSegment<String>(value: 'light', label: Text('Light')),
                    ButtonSegment<String>(value: 'dark', label: Text('Dark')),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (selected) {
                    ref
                        .read(databaseProvider)
                        .appStateDao
                        .setThemeMode(selected.first);
                  },
                ),
              ],
            ),
          ),
          SwitchListTile.adaptive(
            key: const ValueKey('settings_balance_blur_switch'),
            secondary: const Icon(Icons.visibility_off_outlined),
            title: const Text('Blur balances'),
            subtitle: const Text('Hide GH₵ amounts on Today and Activity'),
            value: appState?.balanceBlur ?? false,
            onChanged: (val) {
              ref.read(databaseProvider).appStateDao.setBalanceBlur(val);
            },
          ),
          SwitchListTile.adaptive(
            key: const ValueKey('settings_mascot_switch'),
            secondary: const Icon(Icons.pets_outlined),
            title: const Text('Show Wally mascot'),
            subtitle: const Text('Optional character on Today'),
            value: appState?.mascotEnabled ?? true,
            onChanged: (val) {
              ref.read(databaseProvider).appStateDao.setMascotEnabled(val);
            },
          ),
          const Divider(),
          _SectionHeader('SMS Capture'),
          ListTile(
            key: const ValueKey('settings_capture_status_tile'),
            leading: Icon(
              permissionGranted
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_rounded,
              color: permissionGranted ? semantic.positive : semantic.warning,
            ),
            title: Text(
              permissionGranted ? 'MoMo capture is on' : 'MoMo capture is off',
            ),
            subtitle: Text(
              permissionGranted
                  ? 'Reading MobileMoney messages locally'
                  : 'Turn on SMS access to capture MoMo alerts automatically',
            ),
            trailing: permissionGranted
                ? null
                : FilledButton.tonal(
                    onPressed: () => _onEnableSmsCapture(
                      context,
                      ref,
                      appState?.smsPermissionState,
                    ),
                    child: const Text('Turn on'),
                  ),
          ),
          ListTile(
            key: const ValueKey('settings_rescan_tile'),
            leading: const Icon(Icons.refresh),
            title: const Text('Re-scan inbox'),
            subtitle: Text(
              scanState.isScanning
                  ? 'Scanning: ${scanState.done} of ${scanState.total}'
                  : 'Re-check your MoMo inbox for missed messages',
            ),
            enabled: !scanState.isScanning,
            onTap: () => _onRescanInbox(context, ref),
          ),
          const Divider(),
          _SectionHeader('Privacy & Data'),
          SwitchListTile.adaptive(
            key: const ValueKey('settings_app_lock_switch'),
            secondary: const Icon(Icons.fingerprint),
            title: const Text('App lock'),
            subtitle: const Text('Require fingerprint or screen lock to open'),
            value: appState?.appLockEnabled ?? false,
            onChanged: (val) => _onToggleAppLock(context, ref, val),
          ),
          ListTile(
            key: const ValueKey('settings_export_csv_tile'),
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Export ledger (CSV)'),
            subtitle: const Text('Share a spreadsheet backup of your ledger'),
            onTap: () => _onExport(context, ref, 'csv'),
          ),
          ListTile(
            key: const ValueKey('settings_export_json_tile'),
            leading: const Icon(Icons.data_object),
            title: const Text('Export ledger (JSON)'),
            subtitle: const Text('Share full structured ledger backup'),
            onTap: () => _onExport(context, ref, 'json'),
          ),
          ListTile(
            key: const ValueKey('settings_privacy_tile'),
            leading: const Icon(Icons.lock_outline),
            title: const Text('Privacy'),
            subtitle: const Text('What Wally reads and stores on your phone'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyScreen(),
              ),
            ),
          ),
          ListTile(
            key: const ValueKey('settings_delete_all_tile'),
            leading: Icon(Icons.delete_forever_outlined, color: semantic.negative),
            title: Text(
              'Delete all data',
              style: TextStyle(color: semantic.negative),
            ),
            subtitle: const Text('Erase Wally database on this phone'),
            onTap: () => _onDeleteAllData(context, ref),
          ),
          if (_showDebugTools) ...[
            const Divider(),
            _SectionHeader('Developer'),
            ListTile(
              key: const ValueKey('settings_debug_paste_tile'),
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Paste SMS (Debug)'),
              onTap: () => context.push('/debug/paste-sms'),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
