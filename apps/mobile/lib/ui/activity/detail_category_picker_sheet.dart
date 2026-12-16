import 'package:material_ui/material_ui.dart';

import '../../data/db/wally_database.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Category picker modal sheet used from TransactionDetailSheet.
class DetailCategoryPickerSheet extends StatelessWidget {
  const DetailCategoryPickerSheet({
    super.key,
    required this.categories,
    required this.currentCategoryId,
  });

  final List<Category> categories;
  final String currentCategoryId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                Text(
                  'Move category',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 8),
            for (final c in categories)
              InkWell(
                key: ValueKey('detail_pick_category_${c.slug}'),
                onTap: () => Navigator.of(context).pop(c),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: CategoryColors.resolveFill(
                            c.colorHex,
                            theme.brightness,
                          ).withValues(alpha: 0.14),
                          child: Icon(
                            categoryIconData(c.icon),
                            size: 20,
                            color: CategoryColors.resolveIconColor(
                              c.colorHex,
                              colors.surface,
                              theme.brightness,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            c.name,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: c.id == currentCategoryId
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (c.id == currentCategoryId)
                          Icon(Icons.check, color: colors.primary, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
