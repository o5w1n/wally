import 'package:material_ui/material_ui.dart';

import '../../data/db/wally_database.dart';
import '../theme/wally_theme.dart';
import 'transaction_row.dart';
import 'wally_sheet.dart';

/// Opens the category list and returns the one tapped. Row keys are
/// `${keyPrefix}_<slug>`.
Future<Category?> showCategoryPickerSheet(
  BuildContext context, {
  required String title,
  required List<Category> categories,
  required String? currentCategoryId,
  required String keyPrefix,
}) {
  return showWallySheet<Category>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WallySheetHeader(
            leading: WallySheetDismissButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
            title: title,
          ),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final c in categories)
                    CategoryChoiceRow(
                      key: ValueKey('${keyPrefix}_${c.slug}'),
                      leading: CategoryDisc(category: c),
                      label: c.name,
                      selected: c.id == currentCategoryId,
                      onTap: () => Navigator.of(sheetContext).pop(c),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One choice in a category list: a disc, the name, and a check when it is
/// the current one. The selected row also sits on the deeper page colour.
class CategoryChoiceRow extends StatelessWidget {
  const CategoryChoiceRow({
    super.key,
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? brand.inset : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.check, size: 20, color: brand.ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
