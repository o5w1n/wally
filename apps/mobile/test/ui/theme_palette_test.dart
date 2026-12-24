import 'dart:math' as math;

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
    test('$name fees use the text orange, To sort discs the fill', () {
      final brand = theme.extension<WallyBrandPalette>()!;
      final toSort = defaultCategorySeeds.firstWhere(
        (c) => c.id.value == DefaultCategoryIds.notSortedYet,
      );

      expect(theme.extension<WallySemanticColors>()!.warning, brand.accent);
      expect(
        CategoryColors.resolveFill(toSort.colorHex.value, theme.brightness),
        brand.accentFill,
      );
      expect(
        todayHeroFillColor(TodayHeroTone.butter, theme.brightness),
        brand.accent,
      );
    });
  }

  test('light spend colours stay apart, with and without colour blindness', () {
    const notInRing = {
      DefaultCategoryIds.cash,
      DefaultCategoryIds.transfers,
      DefaultCategoryIds.fees,
      DefaultCategoryIds.income,
      DefaultCategoryIds.notSortedYet,
    };
    final fills = {
      for (final c in defaultCategorySeeds)
        if (!notInRing.contains(c.id.value))
          c.name.value: CategoryColors.resolveFill(
            c.colorHex.value,
            Brightness.light,
          ),
    };
    expect(fills, hasLength(12));

    final failures = <String>[];
    final names = fills.keys.toList();
    for (final (i, a) in names.indexed) {
      final onWhite = 1.05 / (fills[a]!.computeLuminance() + 0.05);
      if (onWhite < 3) failures.add('$a on white ${onWhite.toStringAsFixed(2)}');
      for (final b in names.skip(i + 1)) {
        for (final MapEntry(key: vision, value: (matrix, floor))
            in _visions.entries) {
          final d = _distance(fills[a]!, fills[b]!, matrix);
          if (d < floor) {
            failures.add('$a / $b, $vision ${d.toStringAsFixed(1)}');
          }
        }
      }
    }
    // Red means over budget and orange means it needs sorting.
    final (vision, _) = _visions['full colour']!;
    for (final (label, status) in [
      ('over budget', WallySemanticColors.light.negative),
      ('To sort', WallyBrandPalette.light.accentFill),
    ]) {
      for (final name in names) {
        final d = _distance(fills[name]!, status, vision);
        if (d < 12) failures.add('$name / $label ${d.toStringAsFixed(1)}');
      }
    }
    expect(failures, isEmpty);
  });

  test('a colour people can pick is never a built-in one', () {
    final builtIn = {for (final c in defaultCategorySeeds) c.colorHex.value};
    expect(builtIn.intersection(categoryColorPalette.keys.toSet()), isEmpty);
  });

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

/// Full-strength colour blindness (Machado et al. 2009, linear RGB) and the
/// smallest OKLab distance (x100) any two categories may have under it.
const _visions = <String, (List<double>, double)>{
  'full colour': ([1, 0, 0, 0, 1, 0, 0, 0, 1], 12),
  'protan': (
    [
      0.152286, 1.052583, -0.204868, //
      0.114503, 0.786281, 0.099216,
      -0.003882, -0.048116, 1.051998,
    ],
    6,
  ),
  'deutan': (
    [
      0.367322, 0.860646, -0.227968, //
      0.280085, 0.672501, 0.047413,
      -0.011820, 0.042940, 0.968881,
    ],
    6,
  ),
};

double _distance(Color a, Color b, List<double> vision) {
  final (l1, a1, b1) = _okLab(a, vision);
  final (l2, a2, b2) = _okLab(b, vision);
  return 100 *
      math.sqrt(
        math.pow(l1 - l2, 2) + math.pow(a1 - a2, 2) + math.pow(b1 - b2, 2),
      );
}

(double, double, double) _okLab(Color color, List<double> m) {
  double linear(double c) => c <= 0.04045
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  final (r0, g0, b0) = (linear(color.r), linear(color.g), linear(color.b));
  double seen(int row) =>
      (m[row] * r0 + m[row + 1] * g0 + m[row + 2] * b0).clamp(0.0, 1.0);
  final (r, g, b) = (seen(0), seen(3), seen(6));
  double root(double x) => math.pow(x, 1 / 3).toDouble();
  final l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final n = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    0.2104542553 * l + 0.7936177850 * n - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * n + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * n - 0.8086757660 * s,
  );
}
