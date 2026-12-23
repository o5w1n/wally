import 'package:material_ui/material_ui.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import 'wally_theme.dart';

/// Shared category colour resolver backed by each category's stored DB `colorHex`.
///
/// The stored hex is an identity, not the drawn colour: Wally's own hexes map
/// to a deep shade in light mode and a bright one in dark mode. Any other
/// colour is drawn as stored.
abstract final class CategoryColors {
  static const Map<String, ({Color light, Color dark})> _pairByHex = {
    // Swatches people can pick (categoryColorPalette), or could in older
    // versions (the last two).
    '#044035': (light: Color(0xFF0A5749), dark: Color(0xFF66E3CC)),
    '#10B981': (light: Color(0xFF0F8C4E), dark: Color(0xFF66E3A5)),
    '#F4B942': (light: Color(0xFF8C6B0F), dark: Color(0xFFFFDA73)),
    '#3B8296': (light: Color(0xFF0F718C), dark: Color(0xFF66C8E3)),
    '#8E6BBF': (light: Color(0xFF5F3F8C), dark: Color(0xFFB696E3)),
    '#C9956B': (light: Color(0xFF8C623F), dark: Color(0xFFE3B996)),
    '#0D9488': (light: Color(0xFF0F8C8C), dark: Color(0xFF14B8B8)),
    '#EC4899': (light: Color(0xFF8C0F4E), dark: Color(0xFFE366A5)),
    '#F59E0B': (light: Color(0xFF8C430F), dark: Color(0xFFE39A66)),
    // Built-in categories. In light mode every pair stays apart under the common
    // kinds of colour blindness (theme_palette_test.dart). Their own hexes, so
    // these never repaint a swatch someone picked.
    '#006640': (light: Color(0xFF006640), dark: Color(0xFF66E3CC)),
    '#AA6F00': (light: Color(0xFFAA6F00), dark: Color(0xFFFFDA73)),
    '#009BCF': (light: Color(0xFF009BCF), dark: Color(0xFF66C8E3)),
    '#703388': (light: Color(0xFF703388), dark: Color(0xFFB696E3)),
    '#7668AA': (light: Color(0xFF7668AA), dark: Color(0xFF6668E3)),
    '#009159': (light: Color(0xFF009159), dark: Color(0xFF90E366)),
    '#8385FF': (light: Color(0xFF8385FF), dark: Color(0xFF6696E3)),
    '#B63985': (light: Color(0xFFB63985), dark: Color(0xFFE366A5)),
    '#DD66BC': (light: Color(0xFFDD66BC), dark: Color(0xFFE366E3)),
    '#7E4A00': (light: Color(0xFF7E4A00), dark: Color(0xFFE3B996)),
    '#8C9C00': (light: Color(0xFF8C9C00), dark: Color(0xFFC4E366)),
    '#1053B2': (light: Color(0xFF1053B2), dark: Color(0xFF64748B)),
    '#00A098': (light: Color(0xFF00A098), dark: Color(0xFF14B8B8)),
    '#6B7280': (light: Color(0xFF81868C), dark: Color(0xFFA9AFB8)),
    '#D97706': (light: Color(0xFFB84810), dark: Color(0xFFC4713A)),
    '#16A34A': (light: Color(0xFF0A5716), dark: Color(0xFF66E37B)),
    '#F28C38': (light: Color(0xFFF28C38), dark: Color(0xFFE39A66)),
  };

  static String _normalizeHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '').toUpperCase();
    return '#$cleaned';
  }

  /// Resolves the category slice / badge fill for [colorHex] in [brightness].
  static Color resolveFill(
    String colorHex,
    Brightness brightness, {
    Color fallback = const Color(0xFF64748B),
  }) {
    final normalized = _normalizeHex(colorHex);
    final pair = _pairByHex[normalized];
    if (pair != null) {
      return brightness == Brightness.dark ? pair.dark : pair.light;
    }
    if (brightness == Brightness.dark) {
      final parsed = parseHexColor(colorHex, fallback: fallback);
      if (parsed.computeLuminance() < 0.14) {
        return HSLColor.fromColor(parsed).withLightness(0.55).toColor();
      }
      return parsed;
    }
    return parseHexColor(colorHex, fallback: fallback);
  }

  /// [resolveFill] for the Spending page, where unsorted money is grey: there
  /// it is a gap in the picture, not a category with a colour of its own.
  static Color resolveSpendingFill(Category category, Brightness brightness) {
    return resolveFill(
      category.id == DefaultCategoryIds.notSortedYet
          ? _unsortedHex
          : category.colorHex,
      brightness,
    );
  }

  static const String _unsortedHex = '#6B7280';

  /// Resolves a contrast-checked (>= 3:1) icon colour for [colorHex] on its 14% tint.
  static Color resolveIconColor(
    String colorHex,
    Color surface,
    Brightness brightness,
  ) {
    return legibleIconColor(
      resolveFill(colorHex, brightness),
      surface,
      brightness,
    );
  }

  /// Adjusts [accent] until it reaches >= 4.5:1 WCAG AA text contrast on [surface].
  static Color legibleTextColor(
    Color accent,
    Color surface,
    Brightness brightness,
  ) {
    final target = brightness == Brightness.dark
        ? WallyBrandPalette.light.paper
        : WallyBrandPalette.light.charcoal;
    var candidate = accent;
    for (
      var step = 1;
      step <= 12 && _contrastRatio(candidate, surface) < 4.5;
      step++
    ) {
      candidate = Color.lerp(accent, target, step / 12)!;
    }
    return candidate;
  }

  static double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
  }
}

/// Swatch hex to the colour name TalkBack reads (A11Y-2, CON-4 non-coral).
const Map<String, String> categoryColorPalette = {
  '#10B981': 'Green',
  '#044035': 'Deep green',
  '#F4B942': 'Gold',
  '#3B8296': 'Ocean',
  '#8E6BBF': 'Lavender',
  '#C9956B': 'Sand',
  '#0D9488': 'Teal',
  '#64748B': 'Slate',
};

/// Generic icon used when creating a category quickly from the sort sheet (§7.5).
const String defaultCustomCategoryIcon = 'category';

/// Returns the first colour in [categoryColorPalette] not currently used in
/// [usedHexes], falling back to the first palette swatch.
String pickUnusedCategoryColor(Iterable<String> usedHexes) {
  final normalized = usedHexes.map((hex) => hex.trim().toUpperCase()).toSet();
  for (final hex in categoryColorPalette.keys) {
    if (!normalized.contains(hex.toUpperCase())) {
      return hex;
    }
  }
  return categoryColorPalette.keys.first;
}
