import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../shell/wally_dock.dart';
import '../../data/db/tables.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../lock/app_lock_gate.dart';
import '../shared/wally_card.dart';
import '../theme/wally_theme.dart';
import 'budget_editor_sheet.dart';
import 'categories_screen.dart';
import 'how_wally_works_screen.dart';
import 'privacy_screen.dart';
import 'settings_sheets.dart';

/// Settings screen: Budget & cycle, Capture & display, Privacy & security,
/// Data (§8.1 #5), as inset groups of one-line rows.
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

  Future<void> _onSetDailyReminder(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
    required int minuteOfDay,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref
          .read(reminderBridgeProvider)
          .setDailyReminder(enabled ? minuteOfDay : null);
      await ref
          .read(databaseProvider)
          .appStateDao
          .setDailyReminder(enabled: enabled, minuteOfDay: minuteOfDay);
      await ref.read(dailyReminderAllowedProvider.notifier).refresh();
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not change the daily reminder. Try again.'),
        ),
      );
    }
  }

  Future<void> _onPickReminderTime(
    BuildContext context,
    WidgetRef ref,
    int minuteOfDay,
  ) async {
    final picked = await showTimePicker(
      context: context,
      helpText: 'Reminder time',
      confirmText: 'Set time',
      initialTime: TimeOfDay(
        hour: minuteOfDay ~/ 60,
        minute: minuteOfDay % 60,
      ),
      // Every other time in Wally is 24-hour.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !context.mounted) return;
    await _onSetDailyReminder(
      context,
      ref,
      enabled: true,
      minuteOfDay: picked.hour * 60 + picked.minute,
    );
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
      await ref.read(reminderBridgeProvider).setDailyReminder(null);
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
    final isDark = theme.brightness == Brightness.dark;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;

    final permissionGranted =
        appState?.smsPermissionState == SmsPermissionState.granted;
    final notificationsAllowed = ref.watch(notificationPermissionProvider);
    final reminderOn = appState?.dailyReminderEnabled ?? false;
    final reminderMinute = appState?.dailyReminderMinute ?? 1200;
    final reminderBlocked =
        reminderOn && ref.watch(dailyReminderAllowedProvider) == false;
    final themeMode = appState?.themeMode ?? 'system';
    final budgetPesewas = budgetPlan?.budgetPesewas;
    final startDay = budgetPlan?.cycleStartDay ?? 1;

    final header = Padding(
      key: const ValueKey('settings_header_band'),
      padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 8),
      child: Semantics(
        header: true,
        child: Text('Settings', style: theme.textTheme.headlineSmall),
      ),
    );

    Widget value(String text, {Color? color}) => Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: color ?? semantic.mutedText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    final listChildren = <Widget>[
      if (largeText) header,
      const _SectionHeader('Budget & cycle'),
      _SettingsGroup(
        children: [
          _SettingsRow(
            key: const ValueKey('settings_budget_tile'),
            icon: Icons.savings_outlined,
            title: 'Budget',
            // A payday cycle is state worth naming; the default isn't.
            subtitle: startDay == 1 ? null : 'Cycle starts on day $startDay',
            trailing: value(
              budgetPesewas == null
                  ? 'Not set'
                  : Money.formatGhs(budgetPesewas),
            ),
            onTap: () => showBudgetEditorSheet(context),
          ),
          _SettingsRow(
            key: const ValueKey('settings_categories_tile'),
            icon: Icons.category_outlined,
            title: 'Categories',
            onTap: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(builder: (_) => const CategoriesScreen()),
            ),
          ),
        ],
      ),
      const _SectionHeader('Capture & display'),
      _SettingsGroup(
        children: [
          _SettingsRow(
            key: const ValueKey('settings_capture_status_tile'),
            icon: Icons.sms_outlined,
            title: 'MoMo capture',
            subtitle: permissionGranted
                ? null
                : 'Turn on to log MoMo alerts by themselves',
            showChevron: false,
            trailing: permissionGranted
                ? value('On', color: semantic.positive)
                : FilledButton.tonal(
                    onPressed: () => _onEnableSmsCapture(
                      context,
                      ref,
                      appState?.smsPermissionState,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Turn on'),
                  ),
          ),
          _SettingsSwitchRow(
            key: const ValueKey('settings_daily_reminder_switch'),
            icon: Icons.notifications_outlined,
            title: 'Daily reminder',
            value: reminderOn,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              _onSetDailyReminder(
                context,
                ref,
                enabled: val,
                minuteOfDay: reminderMinute,
              );
            },
          ),
          if (reminderOn)
            _SettingsRow(
              key: const ValueKey('settings_reminder_time_tile'),
              icon: Icons.schedule,
              title: 'Reminder time',
              trailing: value(
                AccraTime.formatTime(
                  reminderMinute * Duration.millisecondsPerMinute,
                ),
              ),
              onTap: () => _onPickReminderTime(context, ref, reminderMinute),
            ),
          if (notificationsAllowed == false || reminderBlocked)
            _SettingsRow(
              key: const ValueKey('settings_notifications_tile'),
              icon: Icons.notifications_off_outlined,
              title: 'Notifications off · Turn on',
              showChevron: true,
              onTap: () async {
                await ref.read(smsBridgeProvider).openNotificationSettings();
                if (!context.mounted) return;
                await ref
                    .read(notificationPermissionProvider.notifier)
                    .refresh();
              },
            ),
          _SettingsRow(
            key: const ValueKey('settings_rescan_tile'),
            icon: Icons.refresh,
            title: 'Re-scan inbox',
            enabled: !scanState.isScanning,
            showChevron: false,
            trailing: scanState.isScanning
                ? value(
                    scanState.total > 0
                        ? '${scanState.done} of ${scanState.total}'
                        : 'Starting',
                  )
                : null,
            onTap: () => _onRescanInbox(context, ref),
          ),
          _SettingsRow(
            key: const ValueKey('settings_theme_tile'),
            icon: Icons.palette_outlined,
            title: 'Theme',
            trailing: value(_themeLabel(themeMode)),
            onTap: () => showThemePickerSheet(context, ref, themeMode),
          ),
          _SettingsSwitchRow(
            key: const ValueKey('settings_show_wally_switch'),
            icon: Icons.sentiment_satisfied_outlined,
            title: 'Show Wally',
            value: appState?.showWally ?? true,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              ref.read(databaseProvider).appStateDao.setShowWally(val);
            },
          ),
        ],
      ),
      const _SectionHeader('Privacy & security'),
      _SettingsGroup(
        children: [
          _SettingsSwitchRow(
            key: const ValueKey('settings_app_lock_switch'),
            icon: Icons.fingerprint,
            title: 'App lock',
            value: appState?.appLockEnabled ?? false,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              _onToggleAppLock(context, ref, val);
            },
          ),
          _SettingsSwitchRow(
            key: const ValueKey('settings_balance_blur_switch'),
            icon: Icons.visibility_off_outlined,
            title: 'Hide all amounts',
            value: appState?.balanceBlur ?? false,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              ref.read(databaseProvider).appStateDao.setBalanceBlur(val);
            },
          ),
          _SettingsRow(
            key: const ValueKey('settings_privacy_tile'),
            icon: Icons.lock_outline,
            title: 'Privacy',
            onTap: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
            ),
          ),
        ],
      ),
      const _SectionHeader('Help'),
      _SettingsGroup(
        children: [
          _SettingsRow(
            key: const ValueKey('settings_how_wally_works_tile'),
            icon: Icons.help_outline,
            title: 'How Wally works',
            onTap: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                builder: (_) => const HowWallyWorksScreen(),
              ),
            ),
          ),
        ],
      ),
      const _SectionHeader('Data'),
      _SettingsGroup(
        children: [
          _SettingsRow(
            key: const ValueKey('settings_export_tile'),
            icon: Icons.ios_share_outlined,
            title: 'Export ledger',
            onTap: () => showExportLedgerSheet(
              context,
              onExport: (format) => _onExport(context, ref, format),
            ),
          ),
          _SettingsRow(
            key: const ValueKey('settings_delete_all_tile'),
            icon: Icons.delete_outline,
            title: 'Delete all data',
            color: semantic.negative,
            showChevron: false,
            onTap: () => _onDeleteAllData(context, ref),
          ),
        ],
      ),
      if (_showDebugTools) ...[
        const _SectionHeader('Developer'),
        _SettingsGroup(
          children: [
            _SettingsRow(
              key: const ValueKey('settings_debug_paste_tile'),
              icon: Icons.bug_report_outlined,
              title: 'Paste SMS (Debug)',
              onTap: () => context.push('/debug/paste-sms'),
            ),
          ],
        ),
      ],
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: const ValueKey('settings_screen'),
        backgroundColor: brand.page,
        body: largeText
            ? ListView(
                padding: WallyDock.scrollPadding(context),
                children: listChildren,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Expanded(
                    child: ListView(
                      padding: WallyDock.scrollPadding(context),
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
    final semantic = WallyTheme.semanticOf(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(
          title,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// One inset card of rows, with hairlines between them.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return WallyCard(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const WallyCardDivider(indent: 56),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon, {this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      child: Icon(
        icon,
        size: 22,
        color: color ?? WallyTheme.semanticOf(context).mutedText,
      ),
    );
  }
}

/// A one-line settings row: plain icon, title, the current value on the
/// right. A second line appears only to name a state worth knowing.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.color,
    this.enabled = true,
    this.showChevron = true,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? color;
  final bool enabled;
  final bool showChevron;
  final VoidCallback? onTap;

  /// Text scale at which the value moves under the title (A11Y-5).
  static const double _stackedTextScale = 1.5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final textColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
            color: enabled ? color : semantic.mutedText,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ],
        if (stacked && trailing != null) ...[
          const SizedBox(height: 4),
          trailing!,
        ],
      ],
    );

    final row = InkWell(
      onTap: enabled ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, showChevron ? 12 : 16, 8),
          child: Row(
            children: [
              _RowIcon(icon, color: color),
              const SizedBox(width: 16),
              Expanded(child: textColumn),
              if (!stacked && trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: semantic.mutedText),
              ],
            ],
          ),
        ),
      ),
    );
    // A row that is itself the control reads as one phrase. A row holding its
    // own button (capture's Turn on) is still its own node, so its text never
    // attaches to the card and swallows the rows around it.
    return onTap == null
        ? Semantics(container: true, child: row)
        : MergeSemantics(child: row);
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile.adaptive(
      contentPadding: const EdgeInsets.only(left: 16, right: 12),
      secondary: _RowIcon(icon),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
