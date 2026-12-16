import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../lock/app_lock_gate.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'budget_editor_sheet.dart';
import 'categories_screen.dart';
import 'privacy_screen.dart';
import 'settings_sheets.dart';

/// Settings screen: Budget & cycle, Capture & display, Privacy & security, Data (§8.1 #5).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.showDebugToolsOverride});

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
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final file = await ref
          .read(ledgerExportServiceProvider)
          .writeExportFile(format: format);
      await ref
          .read(smsBridgeProvider)
          .shareFile(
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
    final action = await showDialog<_DeleteDialogAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('delete_all_dialog'),
        title: const Text('Delete all data?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Permanently deletes $count ${count == 1 ? 'transaction' : 'transactions'} '
              'and your categories from this phone. Your SMS messages are not touched.',
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              key: const ValueKey('delete_all_export_backup_button'),
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop(_DeleteDialogAction.exportBackup),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              icon: const Icon(Icons.ios_share_outlined, size: 18),
              label: const Text('Export ledger backup first'),
            ),
          ],
        ),
        actions: [
          FilledButton.tonal(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_DeleteDialogAction.cancel),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('confirm_delete_all_button'),
            onPressed: () =>
                Navigator.of(dialogContext)
                    .pop(_DeleteDialogAction.confirmDelete),
            style: TextButton.styleFrom(
              foregroundColor: semantic.negative,
              minimumSize: const Size(48, 48),
            ),
            child: const Text('Delete all data'),
          ),
        ],
      ),
    );

    if (action == _DeleteDialogAction.exportBackup) {
      if (context.mounted) {
        await showExportLedgerSheet(
          context,
          onExport: (format) => _onExport(context, ref, format),
        );
      }
      return;
    }
    if (action != _DeleteDialogAction.confirmDelete) return;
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

  String _themeLabel(String mode) {
    return switch (mode) {
      'light' => 'Light',
      'dark' => 'Dark',
      _ => 'System',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final budgetPlan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final scanState = ref.watch(scanProgressProvider);
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    const headerBrand = WallyBrandPalette.light;
    final canvas = theme.scaffoldBackgroundColor;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;

    final permissionGranted =
        appState?.smsPermissionState == SmsPermissionState.granted;
    final themeMode = appState?.themeMode ?? 'system';
    final budgetText = budgetPlan?.budgetPesewas != null
        ? '${Money.formatGhs(budgetPlan!.budgetPesewas!)} · Day ${budgetPlan.cycleStartDay}'
        : 'Not set · Cycle starts day ${budgetPlan?.cycleStartDay ?? 1}';

    final headerBand = ColoredBox(
      key: const ValueKey('settings_header_band'),
      color: headerBrand.deepGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 14),
            child: Semantics(
              header: true,
              child: Text(
                'Settings',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: headerBrand.paper,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: canvas,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );

    final listChildren = <Widget>[
      if (largeText) headerBand,
      const _SectionHeader('Budget & cycle'),
      _SettingsNavRow(
        key: const ValueKey('settings_budget_tile'),
        icon: Icons.savings_outlined,
        tint: const Color(0xFF044035),
        title: 'Monthly budget',
        subtitle: budgetText,
        tabularSubtitle: true,
        onTap: () => showBudgetEditorSheet(context),
      ),
      const Divider(height: 1, indent: 72),
      _SettingsNavRow(
        key: const ValueKey('settings_categories_tile'),
        icon: Icons.category_outlined,
        tint: const Color(0xFF3B8296),
        title: 'Categories',
        subtitle: 'Add, rename, or hide categories',
        onTap: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(builder: (_) => const CategoriesScreen()),
        ),
      ),
      const Divider(height: 1),
      const _SectionHeader('Capture & display'),
      ListTile(
        key: const ValueKey('settings_capture_status_tile'),
        minVerticalPadding: 10,
        leading: _TintedRowIcon(
          icon: permissionGranted
              ? Icons.check_circle_outline
              : Icons.warning_amber_rounded,
          tint: permissionGranted ? semantic.positive : semantic.warning,
        ),
        title: Text(
          permissionGranted ? 'MoMo capture is on' : 'MoMo capture is off',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              permissionGranted
                  ? 'Reading MobileMoney messages locally'
                  : 'Turn on SMS access to capture MoMo alerts automatically',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            if (!permissionGranted && largeText) ...[
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: () => _onEnableSmsCapture(
                  context,
                  ref,
                  appState?.smsPermissionState,
                ),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Turn on'),
              ),
            ],
          ],
        ),
        trailing: permissionGranted || largeText
            ? null
            : FilledButton.tonal(
                onPressed: () => _onEnableSmsCapture(
                  context,
                  ref,
                  appState?.smsPermissionState,
                ),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Turn on'),
              ),
      ),
      const Divider(height: 1, indent: 72),
      _SettingsNavRow(
        key: const ValueKey('settings_rescan_tile'),
        icon: Icons.refresh,
        tint: const Color(0xFF2F7D6E),
        title: 'Re-scan inbox',
        subtitle: scanState.isScanning
            ? 'Scanning: ${scanState.done} of ${scanState.total}'
            : 'Re-check your MoMo inbox for missed messages',
        enabled: !scanState.isScanning,
        showChevron: false,
        onTap: () => _onRescanInbox(context, ref),
      ),
      const Divider(height: 1, indent: 72),
      _SettingsNavRow(
        key: const ValueKey('settings_theme_tile'),
        icon: Icons.palette_outlined,
        tint: const Color(0xFF8E6BBF),
        title: 'Theme',
        subtitle: _themeLabel(themeMode),
        onTap: () => showThemePickerSheet(context, ref, themeMode),
      ),
      const Divider(height: 1),
      const _SectionHeader('Privacy & security'),
      SwitchListTile.adaptive(
        key: const ValueKey('settings_app_lock_switch'),
        secondary: const _TintedRowIcon(
          icon: Icons.fingerprint,
          tint: Color(0xFF4C6B8A),
        ),
        title: Text(
          'App lock',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Require fingerprint or screen lock to open',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
          ),
        ),
        value: appState?.appLockEnabled ?? false,
        onChanged: (val) {
          HapticFeedback.selectionClick();
          _onToggleAppLock(context, ref, val);
        },
      ),
      const Divider(height: 1, indent: 72),
      SwitchListTile.adaptive(
        key: const ValueKey('settings_balance_blur_switch'),
        secondary: const _TintedRowIcon(
          icon: Icons.visibility_off_outlined,
          tint: Color(0xFF64748B),
        ),
        title: Text(
          'Blur balances',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Hide GH₵ amounts on Today and Activity',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
          ),
        ),
        value: appState?.balanceBlur ?? false,
        onChanged: (val) {
          HapticFeedback.selectionClick();
          ref.read(databaseProvider).appStateDao.setBalanceBlur(val);
        },
      ),
      const Divider(height: 1, indent: 72),
      _SettingsNavRow(
        key: const ValueKey('settings_privacy_tile'),
        icon: Icons.lock_outline,
        tint: const Color(0xFF044035),
        title: 'How Wally protects your data',
        subtitle: 'What Wally reads and stores on your phone',
        onTap: () => Navigator.of(
          context,
          rootNavigator: true,
        ).push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen())),
      ),
      const Divider(height: 1),
      const _SectionHeader('Data'),
      _SettingsNavRow(
        key: const ValueKey('settings_export_tile'),
        icon: Icons.ios_share_outlined,
        tint: const Color(0xFF3B8296),
        title: 'Export ledger',
        subtitle: 'Share a CSV or JSON backup',
        onTap: () => showExportLedgerSheet(
          context,
          onExport: (format) => _onExport(context, ref, format),
        ),
      ),
      const Divider(height: 1, indent: 72),
      ListTile(
        key: const ValueKey('settings_delete_all_tile'),
        minVerticalPadding: 10,
        leading: _TintedRowIcon(
          icon: Icons.delete_forever_outlined,
          tint: semantic.negative,
        ),
        title: Text(
          'Delete all data',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: semantic.negative,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Erase Wally database on this phone',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
          ),
        ),
        onTap: () => _onDeleteAllData(context, ref),
      ),
      if (_showDebugTools) ...[
        const Divider(height: 1),
        const _SectionHeader('Developer'),
        _SettingsNavRow(
          key: const ValueKey('settings_debug_paste_tile'),
          icon: Icons.bug_report_outlined,
          tint: brand.subtleBorder,
          title: 'Paste SMS (Debug)',
          subtitle: 'Feed a test message directly to the parser',
          onTap: () => context.push('/debug/paste-sms'),
        ),
      ],
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: const ValueKey('settings_screen'),
        body: largeText
            ? ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: listChildren,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headerBand,
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: listChildren,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

enum _DeleteDialogAction { cancel, exportBackup, confirmDelete }

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        child: Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _TintedRowIcon extends StatelessWidget {
  const _TintedRowIcon({required this.icon, required this.tint});

  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hex =
        '#${(tint.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final resolvedTint = CategoryColors.resolveFill(
      hex,
      theme.brightness,
      fallback: tint,
    );
    final rowSurface = Color.alphaBlend(
      resolvedTint.withValues(alpha: 0.14),
      theme.cardTheme.color ?? theme.scaffoldBackgroundColor,
    );
    final iconColor = theme.brightness == Brightness.dark
        ? CategoryColors.legibleTextColor(
            resolvedTint,
            rowSurface,
            theme.brightness,
          )
        : legibleIconColor(resolvedTint, rowSurface, theme.brightness);
    return CircleAvatar(
      radius: 20,
      backgroundColor: resolvedTint.withValues(alpha: 0.14),
      child: Icon(icon, size: 20, color: iconColor),
    );
  }
}

class _SettingsNavRow extends StatelessWidget {
  const _SettingsNavRow({
    super.key,
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    this.tabularSubtitle = false,
    this.enabled = true,
    this.showChevron = true,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final bool tabularSubtitle;
  final bool enabled;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return ListTile(
      minVerticalPadding: 10,
      enabled: enabled,
      leading: _TintedRowIcon(icon: icon, tint: tint),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: semantic.mutedText,
          fontFeatures: tabularSubtitle
              ? const [FontFeature.tabularFigures()]
              : null,
        ),
      ),
      trailing: showChevron
          ? Icon(Icons.chevron_right, color: semantic.mutedText)
          : null,
      onTap: enabled ? onTap : null,
    );
  }
}
