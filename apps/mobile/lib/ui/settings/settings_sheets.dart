import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';

/// Opens the Theme mode picker sheet (`System`, `Light`, `Dark`).
Future<void> showThemePickerSheet(
  BuildContext context,
  WidgetRef ref,
  String currentMode,
) {
  return showWallySheet<void>(
    context: context,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final brand = WallyTheme.brandOf(sheetContext);
      final semantic = WallyTheme.semanticOf(sheetContext);
      final options = const <(String, String, IconData)>[
        ('system', 'System', Icons.brightness_auto_outlined),
        ('light', 'Light', Icons.light_mode_outlined),
        ('dark', 'Dark', Icons.dark_mode_outlined),
      ];
      return Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 0,
          bottom: 24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WallySheetHeader(
                leading: WallySheetDismissButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                title: 'Theme',
              ),
              const SizedBox(height: 8),
              for (final (value, label, icon) in options)
                InkWell(
                  key: ValueKey('settings_theme_option_$value'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(databaseProvider).appStateDao.setThemeMode(value);
                    Navigator.of(sheetContext).pop();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 8,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: brand.primaryFill.withValues(
                              alpha: 0.14,
                            ),
                            child: Icon(
                              icon,
                              size: 20,
                              color: legibleIconColor(
                                brand.primaryFill,
                                theme.cardTheme.color ??
                                    theme.colorScheme.surface,
                                theme.brightness,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              label,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: value == currentMode
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (value == currentMode)
                            Icon(
                              Icons.check,
                              color: brand.primaryFill,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'Follows your device setting or pins Wally to Light or Dark.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens the Export ledger format sheet (`CSV`, `JSON`).
Future<void> showExportLedgerSheet(
  BuildContext parentContext, {
  required Future<void> Function(String format) onExport,
}) {
  return showWallySheet<void>(
    context: parentContext,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final brand = WallyTheme.brandOf(sheetContext);
      final semantic = WallyTheme.semanticOf(sheetContext);
      final cardBg = theme.cardTheme.color ?? theme.colorScheme.surface;

      return Padding(
        key: const ValueKey('settings_export_sheet'),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 0,
          bottom: 24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WallySheetHeader(
                leading: WallySheetDismissButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                title: 'Export data',
              ),
              const SizedBox(height: 8),
              Center(
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: brand.deepGreen,
                  child: Icon(
                    Icons.description_outlined,
                    size: 28,
                    color: brand.onGreenInk,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Export your ledger',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Nothing leaves this phone until you share it.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'The file shows names, amounts, balances and notes, and may '
                'include phone numbers. Anyone you send it to can read it.',
                key: const ValueKey('settings_export_warning'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              ListTile(
                key: const ValueKey('settings_export_csv_tile'),
                minVerticalPadding: 12,
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: brand.primaryFill.withValues(alpha: 0.14),
                  child: Icon(
                    Icons.table_chart_outlined,
                    size: 20,
                    color: legibleIconColor(
                      brand.primaryFill,
                      cardBg,
                      theme.brightness,
                    ),
                  ),
                ),
                title: const Text('Export ledger (CSV)'),
                subtitle: const Text(
                  'Open in Excel, Numbers, or Google Sheets',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onExport('csv');
                },
              ),
              const Divider(height: 1, indent: 72),
              ListTile(
                key: const ValueKey('settings_export_json_tile'),
                minVerticalPadding: 12,
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: brand.primaryFill.withValues(alpha: 0.14),
                  child: Icon(
                    Icons.data_object,
                    size: 20,
                    color: legibleIconColor(
                      brand.primaryFill,
                      cardBg,
                      theme.brightness,
                    ),
                  ),
                ),
                title: const Text('Export ledger (JSON)'),
                subtitle: const Text('Full structured ledger backup'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onExport('json');
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
