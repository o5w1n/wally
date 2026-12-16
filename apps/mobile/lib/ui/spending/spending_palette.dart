import 'package:material_ui/material_ui.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../theme/wally_theme.dart';

/// Category tint palette from `motion-spec.md` §2 (`CON-4`).
///
/// Coral/red stays reserved for over-budget (`< 0`); Amber stays reserved for
/// Fees, To Sort, and Unrecognised. Known default category IDs map directly to
/// the Light/Dark spec fills so existing on-device DBs also render cleanly.
abstract final class SpendingCategoryPalette {
  static const Map<String, Color> _lightByDefaultId = {
    DefaultCategoryIds.foodMarket: Color(0xFF044035),
    DefaultCategoryIds.transportFuel: Color(0xFFF4B942),
    DefaultCategoryIds.utilitiesBills: Color(0xFF3B8296),
    DefaultCategoryIds.airtimeData: Color(0xFF8E6BBF),
    DefaultCategoryIds.familyGifts: Color(0xFFC9956B),
    DefaultCategoryIds.healthPharmacy: Color(0xFF2F7D6E),
    DefaultCategoryIds.rentHousing: Color(0xFF4C6B8A),
    DefaultCategoryIds.diningOut: Color(0xFFB97A45),
    DefaultCategoryIds.shopping: Color(0xFF9D6B9E),
    DefaultCategoryIds.entertainment: Color(0xFF2A8C82),
    DefaultCategoryIds.savingsInvestments: Color(0xFF3D7A5A),
    DefaultCategoryIds.loanRepayments: Color(0xFF64748B),
    DefaultCategoryIds.notSortedYet: Color(0xFF8A795D),
  };

  static const Map<String, Color> _darkByDefaultId = {
    DefaultCategoryIds.foodMarket: Color(0xFF149A7E),
    DefaultCategoryIds.transportFuel: Color(0xFFFFD67C),
    DefaultCategoryIds.utilitiesBills: Color(0xFF5CA8BE),
    DefaultCategoryIds.airtimeData: Color(0xFFA78BFA),
    DefaultCategoryIds.familyGifts: Color(0xFFE0AE84),
    DefaultCategoryIds.healthPharmacy: Color(0xFF38A89D),
    DefaultCategoryIds.rentHousing: Color(0xFF7DA1C4),
    DefaultCategoryIds.diningOut: Color(0xFFD99B66),
    DefaultCategoryIds.shopping: Color(0xFFC694C7),
    DefaultCategoryIds.entertainment: Color(0xFF4DB8AC),
    DefaultCategoryIds.savingsInvestments: Color(0xFF5EAB82),
    DefaultCategoryIds.loanRepayments: Color(0xFF94A3B8),
    DefaultCategoryIds.notSortedYet: Color(0xFFB8A88C),
  };

  static const List<Color> _extraLight = [
    Color(0xFF2F7D6E),
    Color(0xFF7B5EA7),
    Color(0xFFC88A36),
    Color(0xFF4C6B8A),
    Color(0xFF3D7A5A),
  ];

  static const List<Color> _extraDark = [
    Color(0xFF38A89D),
    Color(0xFF9F7AEA),
    Color(0xFFE6B566),
    Color(0xFF7DA1C4),
    Color(0xFF5EAB82),
  ];

  /// Returns the slice and icon-tint fill for [category] in [brightness].
  static Color sliceColorFor(
    Category category,
    Brightness brightness, {
    int fallbackIndex = 0,
  }) {
    final mapped = brightness == Brightness.dark
        ? _darkByDefaultId[category.id]
        : _lightByDefaultId[category.id];
    if (mapped != null) return mapped;

    final extras = brightness == Brightness.dark ? _extraDark : _extraLight;
    final parsed = parseHexColor(
      category.colorHex,
      fallback: extras[fallbackIndex % extras.length],
    );
    final hsl = HSLColor.fromColor(parsed);
    final isCoral = hsl.saturation > 0.30 && (hsl.hue < 18 || hsl.hue > 342);
    final isAmberWarning =
        hsl.hue >= 24 &&
        hsl.hue <= 44 &&
        hsl.saturation > 0.65 &&
        hsl.lightness < 0.45;
    if (isCoral || isAmberWarning) {
      return extras[fallbackIndex % extras.length];
    }

    if (brightness == Brightness.dark && parsed.computeLuminance() < 0.14) {
      return hsl.withLightness(0.55).toColor();
    }
    return parsed;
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
