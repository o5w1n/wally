import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../domain/sort_service.dart';
import 'wally_input_border.dart';

/// Brand tokens from one green hue (169°) and Fibonacci saturation/brightness
/// steps: 89/34 deep in light mode, 55/89 bright in dark mode. Dark surfaces are
/// neutral near-black. Roughly 60% page and cards, 30% green, 10% [accent].
@immutable
class WallyBrandPalette extends ThemeExtension<WallyBrandPalette> {
  final Color deepGreen;
  final Color butter;
  final Color blush;
  final Color charcoal;
  final Color paper;
  final Color surface;
  final Color ink;
  final Color mutedInk;
  final Color onButterMuted;
  final Color onBlushMuted;
  final Color onGreenInk;
  final Color onGreenMuted;
  final Color primaryFill;
  final Color onPrimaryFill;
  final Color stepBadgeBg;
  final Color subtleTrack;
  final Color subtleBorder;

  /// Surfaces that float above the page: the dock, and cards from V2 on.
  final Color raisedSurface;

  /// The page under cards: plain white in light mode, where cards are told
  /// apart by [WallyTheme.cardOutline], and near-black in dark mode.
  final Color page;

  /// A quiet fill inside a card or sheet: a text field, a chosen row.
  final Color inset;

  /// The orange 10% as text and small icons: fees, counts, running low (also
  /// through [WallySemanticColors.warning]). Dark enough to read on white.
  final Color accent;

  /// The same orange as a filled shape: the quick-log +, To sort discs and
  /// badges, Sort buttons. Too bright for text on white, so it always carries
  /// [onAccentFill].
  final Color accentFill;
  final Color onAccentFill;

  const WallyBrandPalette({
    required this.deepGreen,
    required this.butter,
    required this.blush,
    required this.charcoal,
    required this.paper,
    required this.surface,
    required this.ink,
    required this.mutedInk,
    required this.onButterMuted,
    required this.onBlushMuted,
    required this.onGreenInk,
    required this.onGreenMuted,
    required this.primaryFill,
    required this.onPrimaryFill,
    required this.stepBadgeBg,
    required this.subtleTrack,
    required this.subtleBorder,
    required this.raisedSurface,
    required this.page,
    required this.inset,
    required this.accent,
    required this.accentFill,
    required this.onAccentFill,
  });

  static const light = WallyBrandPalette(
    deepGreen: Color(0xFF0A5749),
    butter: Color(0xFFFFD67C),
    blush: Color(0xFFFFE5E5),
    charcoal: Color(0xFF04211C),
    paper: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF06362D),
    mutedInk: Color(0xFF27574E),
    onButterMuted: Color(0xFF3F3A2C),
    onBlushMuted: Color(0xFF4A3838),
    onGreenInk: Color(0xFFF2FFFD),
    onGreenMuted: Color(0xFFC5E3DE),
    primaryFill: Color(0xFF0A5749),
    onPrimaryFill: Color(0xFFF2FFFD),
    stepBadgeBg: Color(0xFFC5E3DE),
    subtleTrack: Color(0xFFD1E3E0),
    subtleBorder: Color(0xFF5D8C84),
    raisedSurface: Color(0xFFFFFFFF),
    page: Color(0xFFFFFFFF),
    inset: Color(0xFFF2F5F4),
    accent: Color(0xFF8C430F),
    accentFill: Color(0xFFF28C38),
    onAccentFill: Color(0xFF2A1303),
  );

  static const dark = WallyBrandPalette(
    deepGreen: Color(0xFF0A5749),
    butter: Color(0xFFFFD67C),
    blush: Color(0xFFFFE5E5),
    charcoal: Color(0xFF04211C),
    paper: Color(0xFFF2FFFD),
    surface: Color(0xFF0A0A0A),
    ink: Color(0xFFF5F5F5),
    mutedInk: Color(0xFFADADAD),
    onButterMuted: Color(0xFF3F3A2C),
    onBlushMuted: Color(0xFF4A3838),
    onGreenInk: Color(0xFFF2FFFD),
    onGreenMuted: Color(0xFFC5E3DE),
    primaryFill: Color(0xFF66E3CC),
    onPrimaryFill: Color(0xFF04211C),
    stepBadgeBg: Color(0xFF2A2A2A),
    subtleTrack: Color(0xFF2A2A2A),
    subtleBorder: Color(0xFF808080),
    raisedSurface: Color(0xFF191919),
    page: Color(0xFF0A0A0A),
    inset: Color(0xFF0A0A0A),
    accent: Color(0xFFE39A66),
    accentFill: Color(0xFFE39A66),
    onAccentFill: Color(0xFF211004),
  );

  @override
  WallyBrandPalette copyWith({
    Color? deepGreen,
    Color? butter,
    Color? blush,
    Color? charcoal,
    Color? paper,
    Color? surface,
    Color? ink,
    Color? mutedInk,
    Color? onButterMuted,
    Color? onBlushMuted,
    Color? onGreenInk,
    Color? onGreenMuted,
    Color? primaryFill,
    Color? onPrimaryFill,
    Color? stepBadgeBg,
    Color? subtleTrack,
    Color? subtleBorder,
    Color? raisedSurface,
    Color? page,
    Color? inset,
    Color? accent,
    Color? accentFill,
    Color? onAccentFill,
  }) {
    return WallyBrandPalette(
      deepGreen: deepGreen ?? this.deepGreen,
      butter: butter ?? this.butter,
      blush: blush ?? this.blush,
      charcoal: charcoal ?? this.charcoal,
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      mutedInk: mutedInk ?? this.mutedInk,
      onButterMuted: onButterMuted ?? this.onButterMuted,
      onBlushMuted: onBlushMuted ?? this.onBlushMuted,
      onGreenInk: onGreenInk ?? this.onGreenInk,
      onGreenMuted: onGreenMuted ?? this.onGreenMuted,
      primaryFill: primaryFill ?? this.primaryFill,
      onPrimaryFill: onPrimaryFill ?? this.onPrimaryFill,
      stepBadgeBg: stepBadgeBg ?? this.stepBadgeBg,
      subtleTrack: subtleTrack ?? this.subtleTrack,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      raisedSurface: raisedSurface ?? this.raisedSurface,
      page: page ?? this.page,
      inset: inset ?? this.inset,
      accent: accent ?? this.accent,
      accentFill: accentFill ?? this.accentFill,
      onAccentFill: onAccentFill ?? this.onAccentFill,
    );
  }

  @override
  WallyBrandPalette lerp(
    covariant ThemeExtension<WallyBrandPalette>? other,
    double t,
  ) {
    if (other is! WallyBrandPalette) return this;
    return WallyBrandPalette(
      deepGreen: Color.lerp(deepGreen, other.deepGreen, t)!,
      butter: Color.lerp(butter, other.butter, t)!,
      blush: Color.lerp(blush, other.blush, t)!,
      charcoal: Color.lerp(charcoal, other.charcoal, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t)!,
      onButterMuted: Color.lerp(onButterMuted, other.onButterMuted, t)!,
      onBlushMuted: Color.lerp(onBlushMuted, other.onBlushMuted, t)!,
      onGreenInk: Color.lerp(onGreenInk, other.onGreenInk, t)!,
      onGreenMuted: Color.lerp(onGreenMuted, other.onGreenMuted, t)!,
      primaryFill: Color.lerp(primaryFill, other.primaryFill, t)!,
      onPrimaryFill: Color.lerp(onPrimaryFill, other.onPrimaryFill, t)!,
      stepBadgeBg: Color.lerp(stepBadgeBg, other.stepBadgeBg, t)!,
      subtleTrack: Color.lerp(subtleTrack, other.subtleTrack, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      raisedSurface: Color.lerp(raisedSurface, other.raisedSurface, t)!,
      page: Color.lerp(page, other.page, t)!,
      inset: Color.lerp(inset, other.inset, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentFill: Color.lerp(accentFill, other.accentFill, t)!,
      onAccentFill: Color.lerp(onAccentFill, other.onAccentFill, t)!,
    );
  }
}

/// Text-safe semantic colour tokens verified for WCAG AA contrast (CON-4, A11Y-3).
@immutable
class WallySemanticColors extends ThemeExtension<WallySemanticColors> {
  final Color positive;
  final Color positiveContainer;
  final Color onPositiveContainer;
  final Color negative;
  final Color negativeContainer;
  final Color onNegativeContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color mutedText;

  const WallySemanticColors({
    required this.positive,
    required this.positiveContainer,
    required this.onPositiveContainer,
    required this.negative,
    required this.negativeContainer,
    required this.onNegativeContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.mutedText,
  });

  static const light = WallySemanticColors(
    positive: Color(0xFF0A5728),
    positiveContainer: Color(0xFFD1FAE5),
    onPositiveContainer: Color(0xFF064E3B),
    negative: Color(0xFF8C0F24),
    negativeContainer: Color(0xFFFEE2E2),
    onNegativeContainer: Color(0xFF7F1D1D),
    warning: Color(0xFF8C430F),
    warningContainer: Color(0xFFFBE6D6),
    onWarningContainer: Color(0xFF6B320A),
    mutedText: Color(0xFF27574E),
  );

  static const dark = WallySemanticColors(
    positive: Color(0xFF66E398),
    positiveContainer: Color(0xFF064E3B),
    onPositiveContainer: Color(0xFFD1FAE5),
    negative: Color(0xFFE3667B),
    negativeContainer: Color(0xFF7F1D1D),
    onNegativeContainer: Color(0xFFFEE2E2),
    warning: Color(0xFFE39A66),
    warningContainer: Color(0xFF6B320A),
    onWarningContainer: Color(0xFFFBE6D6),
    mutedText: Color(0xFFADADAD),
  );

  @override
  WallySemanticColors copyWith({
    Color? positive,
    Color? positiveContainer,
    Color? onPositiveContainer,
    Color? negative,
    Color? negativeContainer,
    Color? onNegativeContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? mutedText,
  }) {
    return WallySemanticColors(
      positive: positive ?? this.positive,
      positiveContainer: positiveContainer ?? this.positiveContainer,
      onPositiveContainer: onPositiveContainer ?? this.onPositiveContainer,
      negative: negative ?? this.negative,
      negativeContainer: negativeContainer ?? this.negativeContainer,
      onNegativeContainer: onNegativeContainer ?? this.onNegativeContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      mutedText: mutedText ?? this.mutedText,
    );
  }

  @override
  WallySemanticColors lerp(
    covariant ThemeExtension<WallySemanticColors>? other,
    double t,
  ) {
    if (other is! WallySemanticColors) return this;
    return WallySemanticColors(
      positive: Color.lerp(positive, other.positive, t)!,
      positiveContainer: Color.lerp(
        positiveContainer,
        other.positiveContainer,
        t,
      )!,
      onPositiveContainer: Color.lerp(
        onPositiveContainer,
        other.onPositiveContainer,
        t,
      )!,
      negative: Color.lerp(negative, other.negative, t)!,
      negativeContainer: Color.lerp(
        negativeContainer,
        other.negativeContainer,
        t,
      )!,
      onNegativeContainer: Color.lerp(
        onNegativeContainer,
        other.onNegativeContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
    );
  }
}

/// Application Material 3 light & dark themes.
/// The selected pill in a segmented track. On dark, the raised surface is
/// too close to the track, so it lifts toward the ink.
Color segmentPillColor(BuildContext context) {
  final brand = WallyTheme.brandOf(context);
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(brand.raisedSurface, brand.ink, 0.16)!
      : brand.raisedSurface;
}

/// One type scale: Montserrat in three weights. The face is already wide, so
/// body text has no extra tracking and large text is drawn slightly tighter.
abstract final class WallyType {
  static const TextStyle button = TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    // Centres the label in its button.
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Text-only buttons, a step quieter than a filled one beside them.
  static final TextStyle quietButton = button.copyWith(
    fontWeight: FontWeight.w500,
  );

  static const TextTheme textTheme = TextTheme(
    displaySmall: TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w600,
      height: 1.1,
      letterSpacing: -0.8,
    ),
    headlineLarge: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w600,
      height: 1.15,
      letterSpacing: -0.6,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.2,
      letterSpacing: -0.4,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.25,
      letterSpacing: -0.3,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: -0.2,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.4,
      letterSpacing: 0,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.4,
      letterSpacing: 0,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.45,
      letterSpacing: 0,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.4,
      letterSpacing: 0,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.35,
      letterSpacing: 0,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.4,
      letterSpacing: 0,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.35,
      letterSpacing: 0,
    ),
    labelSmall: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.35,
      letterSpacing: 0,
    ),
  );
}

/// Android's own page change (predictive back included), at Wally's pace.
class _WallyPageTransitionsBuilder
    extends PredictiveBackPageTransitionsBuilder {
  const _WallyPageTransitionsBuilder();

  @override
  Duration get transitionDuration => WallyMotion.slow;

  @override
  Duration get reverseTransitionDuration => WallyMotion.standard;
}

abstract final class WallyTheme {
  static ThemeData light() => _build(
    Brightness.light,
    WallyBrandPalette.light,
    WallySemanticColors.light,
  );

  static ThemeData dark() =>
      _build(Brightness.dark, WallyBrandPalette.dark, WallySemanticColors.dark);

  /// The hairline that lifts a white card off the white page. Dark cards are
  /// already lighter than theirs.
  static BorderSide cardOutline(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? BorderSide.none
      : BorderSide(color: brandOf(context).ink.withValues(alpha: 0.12));

  static ThemeData _build(
    Brightness brightness,
    WallyBrandPalette brand,
    WallySemanticColors semantic,
  ) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: brand.deepGreen,
          brightness: brightness,
          surface: brand.surface,
        ).copyWith(
          primary: brand.primaryFill,
          onPrimary: brand.onPrimaryFill,
          error: semantic.negative,
          onError: brand.onPrimaryFill,
          surface: brand.surface,
          onSurface: brand.ink,
          onSurfaceVariant: brand.mutedInk,
          outlineVariant: brand.subtleTrack,
          // The seed would tint Material's dialogs and menus green.
          surfaceContainerLow: brand.raisedSurface,
          surfaceContainer: brand.raisedSurface,
          surfaceContainerHigh: brand.raisedSurface,
          surfaceContainerHighest: isDark ? brand.subtleTrack : null,
        );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Montserrat',
      textTheme: WallyType.textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: _WallyPageTransitionsBuilder()},
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(textStyle: WallyType.button),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(textStyle: WallyType.button),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: WallyType.quietButton),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: brand.surface,
      cardTheme: CardThemeData(
        elevation: 0,
        color: brand.raisedSurface,
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: brand.subtleTrack, thickness: 1),
      // A11Y-1: badge counts at the 12sp floor (Material's default is 11sp).
      badgeTheme: const BadgeThemeData(
        textStyle: TextStyle(
          fontFamily: 'Montserrat',
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      // A11Y-1: labels and field metadata at 14sp (Material uses 12sp).
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: brand.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: brand.primaryFill.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? brand.primaryFill
                : brand.mutedInk,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 14,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? brand.primaryFill
                : brand.mutedInk,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brand.inset,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: WallyInputBorder(
          borderSide: BorderSide(color: brand.subtleBorder),
        ),
        enabledBorder: WallyInputBorder(
          borderSide: BorderSide(color: brand.subtleBorder),
        ),
        disabledBorder: WallyInputBorder(
          borderSide: BorderSide(color: brand.subtleTrack),
        ),
        focusedBorder: WallyInputBorder(
          borderSide: BorderSide(color: brand.primaryFill, width: 2),
        ),
        errorBorder: WallyInputBorder(
          borderSide: BorderSide(color: semantic.negative),
        ),
        focusedErrorBorder: WallyInputBorder(
          borderSide: BorderSide(color: semantic.negative, width: 2),
        ),
        hintStyle: TextStyle(color: brand.mutedInk),
        helperStyle: const TextStyle(fontSize: 14),
        errorStyle: const TextStyle(
          fontSize: 14,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      // Plain ripple over Material 3's InkSparkle: quieter, and cheaper on
      // low-end phones (MOB-3).
      splashFactory: InkRipple.splashFactory,
      // Every sheet shows it can be dragged away.
      // Floating, so the bar rides above the dock and the + instead of
      // spanning the screen behind them.
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: brand.raisedSurface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: brand.subtleBorder.withValues(alpha: 0.45),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      extensions: [semantic, brand],
    );
  }

  static WallySemanticColors semanticOf(BuildContext context) {
    return Theme.of(context).extension<WallySemanticColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? WallySemanticColors.dark
            : WallySemanticColors.light);
  }

  static WallyBrandPalette brandOf(BuildContext context) {
    return Theme.of(context).extension<WallyBrandPalette>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? WallyBrandPalette.dark
            : WallyBrandPalette.light);
  }
}

/// Renders integer pesewas with `FontFeature.tabularFigures()` and optional balance blur (CON-1, CUS-2).
class WallyMoneyText extends StatelessWidget {
  const WallyMoneyText(
    this.pesewas, {
    super.key,
    this.blurred = false,
    this.style,
    this.showSign = false,
    this.trimZeroDecimals = false,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.smallPesewas = false,
  });

  final int pesewas;
  final bool blurred;
  final TextStyle? style;
  final bool showSign;
  final bool trimZeroDecimals;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Sets the pesewas smaller than the cedis (`GH₵47` then a small `.78`),
  /// for hero figures. Display only: the spoken label and plain text stay
  /// exact.
  final bool smallPesewas;

  /// The width this figure needs on one line at the current text size, so a
  /// layout can move it to its own line before it breaks in the middle.
  static double widthOf(
    BuildContext context,
    int pesewas, {
    bool blurred = false,
    bool showSign = false,
    TextStyle? style,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: _format(pesewas, blurred: blurred, showSign: showSign),
        style: DefaultTextStyle.of(context).style
            .merge(_tabular(context, style)),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  static String _format(
    int pesewas, {
    required bool blurred,
    required bool showSign,
    bool trimZeroDecimals = false,
  }) => blurred
      ? 'GH₵ ••••'
      : Money.formatGhs(
          pesewas,
          showSign: showSign,
          trimZeroDecimals: trimZeroDecimals,
        );

  static TextStyle _tabular(BuildContext context, TextStyle? style) =>
      (style ?? Theme.of(context).textTheme.bodyLarge ?? const TextStyle())
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  @override
  Widget build(BuildContext context) {
    final formatted = _format(
      pesewas,
      blurred: blurred,
      showSign: showSign,
      trimZeroDecimals: trimZeroDecimals,
    );
    final baseStyle = _tabular(context, style);
    final semanticsLabel = blurred ? 'amount hidden' : spokenCedis(pesewas);
    final point = formatted.lastIndexOf('.');
    if (!smallPesewas || blurred || point < 0) {
      return Text(
        formatted,
        semanticsLabel: semanticsLabel,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        style: baseStyle,
      );
    }
    // Smaller pesewas on the same baseline. Raised numerator digits left the
    // point stranded below them.
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: formatted.substring(0, point)),
          TextSpan(
            text: formatted.substring(point),
            style: TextStyle(fontSize: (baseStyle.fontSize ?? 16) * 0.6),
          ),
        ],
      ),
      semanticsLabel: semanticsLabel,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      style: baseStyle,
    );
  }
}

/// Measured motion constants from the UX design brief (§5, `motion-spec.md` §4, A11Y-4).
abstract final class WallyMotion {
  /// A small state change: a pill, a tab, a crossfade, a sheet leaving.
  static const Duration quick = Duration(milliseconds: 180);

  /// Something arriving or resizing: a sheet, a row, a card. Pages leave in
  /// this time too, so going back is always faster than going in.
  static const Duration standard = Duration(milliseconds: 240);

  /// A whole screen changing: a pushed page, a welcome slide.
  static const Duration slow = Duration(milliseconds: 350);

  /// Money counting up and charts drawing in.
  static const Duration count = Duration(milliseconds: 550);

  /// One slow, fading sway of the onboarding cards.
  static const Duration drift = Duration(seconds: 12);

  static const Duration rowStagger = Duration(milliseconds: 35);
  static const Duration barStagger = Duration(milliseconds: 20);
  static const Duration pressDown = Duration(milliseconds: 90);
  static const SpringDescription pressSpring = SpringDescription(
    mass: 1,
    stiffness: 450,
    damping: 26,
  );
  static const Duration undoWindow = Duration(seconds: 5);
  static const Curve easeOut = Curves.easeOutCubic;

  /// Overshoots a little: the chosen chart slice lifting out.
  static const Curve lift = Curves.easeOutBack;

  /// Drawer curve: fast start, long settle. Used flipped for the exit, because
  /// a route's reverse curve runs backwards and an unflipped ease-out exits as
  /// an ease-in that only moves in its last frames.
  static const Curve drawer = Cubic(0.32, 0.72, 0, 1);

  static AnimationStyle sheetAnimationStyleOf(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return AnimationStyle.noAnimation;
    }
    return AnimationStyle(
      duration: standard,
      reverseDuration: quick,
      curve: drawer,
      reverseCurve: drawer.flipped,
    );
  }
}

/// Displays a 5-second Undo SnackBar and surfaces stale-undo notice if changed (REV-1, REV-2).
void showWallyUndoSnackBar(
  BuildContext context, {
  required String message,
  required Future<UndoResult> Function() onUndo,
}) {
  showWallyUndoSnackBarWithMessenger(
    ScaffoldMessenger.maybeOf(context),
    message: message,
    onUndo: onUndo,
  );
}

/// Displays a 5-second Undo SnackBar using a pre-captured [ScaffoldMessengerState].
void showWallyUndoSnackBarWithMessenger(
  ScaffoldMessengerState? messenger, {
  required String message,
  required Future<UndoResult> Function() onUndo,
}) {
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: WallyMotion.undoWindow,
      // Flutter persists any SnackBar with an action by default; REV-1 needs
      // the Undo window to actually close.
      persist: false,
      content: _WallyUndoSnackBarContent(
        message: message,
        duration: WallyMotion.undoWindow,
      ),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          HapticFeedback.lightImpact();
          final outcome = await onUndo();
          if (outcome == UndoResult.stale) {
            messenger.hideCurrentSnackBar();
            messenger.showSnackBar(
              const SnackBar(
                content: Text('This transaction changed. Edit it in Activity'),
              ),
            );
          }
        },
      ),
    ),
  );
}

class _WallyUndoSnackBarContent extends StatefulWidget {
  const _WallyUndoSnackBarContent({
    required this.message,
    required this.duration,
  });

  final String message;
  final Duration duration;

  @override
  State<_WallyUndoSnackBarContent> createState() =>
      _WallyUndoSnackBarContentState();
}

class _WallyUndoSnackBarContentState extends State<_WallyUndoSnackBarContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.stop();
    } else if (!_started) {
      _started = true;
      _controller.reverse(from: 1.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // A bar pinned full under reduced motion would claim time that isn't
    // there, so it is hidden instead.
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(widget.message);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.message),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              key: const ValueKey('wally_undo_countdown_bar'),
              height: 3,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, _) => LinearProgressIndicator(
                  value: _controller.value,
                  backgroundColor: colors.onInverseSurface.withValues(
                    alpha: 0.2,
                  ),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    colors.inversePrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFF64748B)}) {
  final cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final value = int.tryParse('FF$cleaned', radix: 16);
    if (value != null) return Color(value);
  } else if (cleaned.length == 8) {
    final value = int.tryParse(cleaned, radix: 16);
    if (value != null) return Color(value);
  }
  return fallback;
}

IconData categoryIconData(String iconName) {
  return switch (iconName) {
    'shopping_basket' => Icons.shopping_basket_outlined,
    'directions_car' => Icons.directions_car_outlined,
    'bolt' => Icons.bolt_outlined,
    'cell_tower' => Icons.cell_tower_outlined,
    'home' => Icons.home_outlined,
    'local_pharmacy' => Icons.local_pharmacy_outlined,
    'restaurant' => Icons.restaurant_outlined,
    'shopping_bag' => Icons.shopping_bag_outlined,
    'movie' => Icons.movie_outlined,
    'card_giftcard' => Icons.card_giftcard_outlined,
    'savings' => Icons.savings_outlined,
    'account_balance' => Icons.account_balance_outlined,
    'payments' => Icons.payments_outlined,
    'swap_horiz' => Icons.swap_horiz,
    'receipt_long' => Icons.receipt_long_outlined,
    'arrow_downward' => Icons.arrow_downward,
    'person' => Icons.person_outline,
    'local_cafe' => Icons.local_cafe_outlined,
    'school' => Icons.school_outlined,
    'pets' => Icons.pets_outlined,
    'flight' => Icons.flight_outlined,
    'fitness_center' => Icons.fitness_center_outlined,
    'checkroom' => Icons.checkroom_outlined,
    'content_cut' => Icons.content_cut_outlined,
    'work' => Icons.work_outline,
    'church' => Icons.church_outlined,
    'child_care' => Icons.child_care_outlined,
    'sports_soccer' => Icons.sports_soccer_outlined,
    'build' => Icons.build_outlined,
    _ => Icons.category_outlined,
  };
}

/// Integer pesewas as a screen reader should say them: "1,250 cedis 50 pesewas".
String spokenCedis(int pesewas) {
  final abs = pesewas.abs();
  final cedis = abs ~/ 100;
  final rest = abs % 100;
  final cediText = Money.formatGhs(
    cedis * 100,
    trimZeroDecimals: true,
  ).replaceFirst('GH₵', '');
  final parts = [
    if (cedis > 0 || rest == 0) '$cediText ${cedis == 1 ? 'cedi' : 'cedis'}',
    if (rest > 0) '$rest ${rest == 1 ? 'pesewa' : 'pesewas'}',
  ];
  return '${pesewas < 0 ? 'minus ' : ''}${parts.join(' ')}';
}

/// [category] as an icon colour on its own 14% tint over [surface]: moved
/// toward black (light) or white (dark) until it reaches the 3:1 icon
/// contrast of A11Y-3. Fills keep the raw category colour.
Color legibleIconColor(Color category, Color surface, Brightness brightness) {
  final tint = Color.alphaBlend(category.withValues(alpha: 0.14), surface);
  final target = brightness == Brightness.dark ? Colors.white : Colors.black;
  var color = category;
  for (var step = 1; step <= 10 && _contrastRatio(color, tint) < 3; step++) {
    color = Color.lerp(category, target, step / 10)!;
  }
  return color;
}

/// [legibleIconColor] against the current theme's card colour.
Color categoryIconColor(BuildContext context, Color category) {
  final theme = Theme.of(context);
  return legibleIconColor(
    category,
    theme.cardTheme.color ?? theme.colorScheme.surface,
    theme.brightness,
  );
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}
