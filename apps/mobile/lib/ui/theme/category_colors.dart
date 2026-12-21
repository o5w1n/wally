import 'package:material_ui/material_ui.dart';

import 'wally_theme.dart';

/// Shared category colour resolver backed by each category's stored DB `colorHex`.
///
/// Maps the six updated v4 default light hexes onto their Dark Mode pairs from
/// `motion-spec.md` §2 while keeping any user-chosen colour intact.
abstract final class CategoryColors {
  static const Map<String, Color> _darkVariantByLightHex = {
    '#044035': Color(0xFF149A7E),
    '#F4B942': Color(0xFFFFD67C),
    '#3B8296': Color(0xFF5CA8BE),
    '#8E6BBF': Color(0xFFA78BFA),
    '#C9956B': Color(0xFFE0AE84),
    '#2F7D6E': Color(0xFF38A89D),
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
    if (brightness == Brightness.dark) {
      final mappedDark = _darkVariantByLightHex[normalized];
      if (mappedDark != null) return mappedDark;

      final parsed = parseHexColor(colorHex, fallback: fallback);
      if (parsed.computeLuminance() < 0.14) {
        return HSLColor.fromColor(parsed).withLightness(0.55).toColor();
      }
      return parsed;
    }
    return parseHexColor(colorHex, fallback: fallback);
  }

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
