import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_mobile/ui/today/today_hero.dart';

void main() {
  for (final (name, theme) in [
    ('light', WallyTheme.light()),
    ('dark', WallyTheme.dark()),
  ]) {
    test('$name fees, To sort and running low use the accent orange', () {
      final accent = theme.extension<WallyBrandPalette>()!.accent;
      final toSort = defaultCategorySeeds.firstWhere(
        (c) => c.id.value == DefaultCategoryIds.notSortedYet,
      );

      expect(theme.extension<WallySemanticColors>()!.warning, accent);
      expect(
        CategoryColors.resolveFill(toSort.colorHex.value, theme.brightness),
        accent,
      );
      expect(
        todayHeroFillColor(TodayHeroTone.butter, theme.brightness),
        accent,
      );
    });
  }

  test('dark surfaces are near-black with no colour cast', () {
    final theme = WallyTheme.dark();
    final brand = theme.extension<WallyBrandPalette>()!;
    final scheme = theme.colorScheme;
    for (final (label, color) in [
      ('page', brand.page),
      ('surface', brand.surface),
      ('raisedSurface', brand.raisedSurface),
      ('subtleTrack', brand.subtleTrack),
      ('stepBadgeBg', brand.stepBadgeBg),
      ('surfaceContainer', scheme.surfaceContainer),
      ('surfaceContainerHigh', scheme.surfaceContainerHigh),
      ('surfaceContainerHighest', scheme.surfaceContainerHighest),
    ]) {
      expect(
        HSVColor.fromColor(color).saturation,
        lessThan(0.05),
        reason: label,
      );
      expect(color.computeLuminance(), lessThan(0.03), reason: label);
    }
  });
}
