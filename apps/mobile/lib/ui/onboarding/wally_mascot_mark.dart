import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';
import 'wally_logo_paths.dart';

/// Variant of the front card in the Wally mascot lockup.
///
/// Use [WallyCard3Variant.deepGreen] everywhere except Deep Green backgrounds,
/// where [WallyCard3Variant.paper] provides the solid Paper front card.
enum WallyCard3Variant { deepGreen, paper }

/// Pure vector layered Wally mascot mark built with transforms, clips, and fills only.
class WallyMascotMark extends StatelessWidget {
  const WallyMascotMark({
    super.key,
    this.size = 108,
    this.card3Variant = WallyCard3Variant.deepGreen,
    this.card3ColorOverride,
    this.card2ColorOverride,
    this.card1OffsetY = 0,
    this.card1Scale = 1,
    this.card1Opacity = 1,
    this.card2OffsetY = 0,
    this.card2Scale = 1,
    this.card2Opacity = 1,
    this.card3OffsetY = 0,
    this.card3Scale = 1,
    this.card3Opacity = 1,
    this.stackScaleX = 1,
    this.stackScaleY = 1,
    this.mascotPeekY = 0,
    this.showMascot = true,
    this.showCard3 = true,
    this.eyeOffsetX = 0,
    this.leftEyeScaleY = 1,
    this.rightEyeScaleY = 1,
  });

  final double size;
  final WallyCard3Variant card3Variant;
  final Color? card3ColorOverride;

  /// The charcoal middle card vanishes on a charcoal page; pass
  /// [card2OnDark] there.
  final Color? card2ColorOverride;
  final double card1OffsetY;
  final double card1Scale;
  final double card1Opacity;
  final double card2OffsetY;
  final double card2Scale;
  final double card2Opacity;
  final double card3OffsetY;
  final double card3Scale;
  final double card3Opacity;
  final double stackScaleX;
  final double stackScaleY;
  final double mascotPeekY;
  final bool showMascot;
  final bool showCard3;
  final double eyeOffsetX;
  final double leftEyeScaleY;
  final double rightEyeScaleY;

  static const Color card2OnDark = Color(0xFF565656);

  /// Middle-card colour for the current theme: `null` keeps charcoal.
  static Color? card2ColorFor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? card2OnDark : null;

  static const double aspectRatio =
      WallyLogoPaths.baseWidth / WallyLogoPaths.baseHeight;

  @override
  Widget build(BuildContext context) {
    final height = size / aspectRatio;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: height,
        child: CustomPaint(
          painter: _WallyMascotPainter(
            card3Variant: card3Variant,
            card3ColorOverride: card3ColorOverride,
            card2ColorOverride: card2ColorOverride,
            card1OffsetY: card1OffsetY,
            card1Scale: card1Scale,
            card1Opacity: card1Opacity,
            card2OffsetY: card2OffsetY,
            card2Scale: card2Scale,
            card2Opacity: card2Opacity,
            card3OffsetY: card3OffsetY,
            card3Scale: card3Scale,
            card3Opacity: card3Opacity,
            stackScaleX: stackScaleX,
            stackScaleY: stackScaleY,
            mascotPeekY: mascotPeekY,
            showMascot: showMascot,
            showCard3: showCard3,
            eyeOffsetX: eyeOffsetX,
            leftEyeScaleY: leftEyeScaleY,
            rightEyeScaleY: rightEyeScaleY,
          ),
        ),
      ),
    );
  }
}

/// Shared Hero shuttle crossfading Card 3 from Paper to Deep Green during flight.
Widget wallyMascotHeroShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final fromHero = fromHeroContext.widget as Hero;
  final startsPaper =
      fromHero.child is WallyMascotMark &&
      (fromHero.child as WallyMascotMark).card3Variant ==
          WallyCard3Variant.paper;
  return LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.maxWidth.isFinite ? constraints.maxWidth : 112.0;
      return AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final color = startsPaper
              ? Color.lerp(
                  const Color(0xFFFFFFFF),
                  WallyBrandPalette.light.deepGreen,
                  Curves.easeInOut.transform(animation.value),
                )
              : null;
          return WallyMascotMark(
            size: size,
            card3Variant: WallyCard3Variant.deepGreen,
            card3ColorOverride: color,
            card2ColorOverride: Color.lerp(
              const Color(0xFF242424),
              WallyMascotMark.card2ColorFor(context) ?? const Color(0xFF242424),
              animation.value,
            ),
          );
        },
      );
    },
  );
}

/// Draws ONLY Card 3 in solid Paper (#FFFFFF) in the same coordinate frame as [WallyMascotMark].
///
/// Splash wraps this overlay in the exact same circular reveal clipper as the Deep Green
/// background layer so Card 3 recolours smoothly in step with the wave edge.
class WallyCard3Overlay extends StatelessWidget {
  const WallyCard3Overlay({
    super.key,
    this.size = 108,
    this.card3OffsetY = 0,
    this.card3Scale = 1,
    this.card3Opacity = 1,
    this.stackScaleX = 1,
    this.stackScaleY = 1,
  });

  final double size;
  final double card3OffsetY;
  final double card3Scale;
  final double card3Opacity;
  final double stackScaleX;
  final double stackScaleY;

  @override
  Widget build(BuildContext context) {
    final height = size / WallyMascotMark.aspectRatio;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: height,
        child: CustomPaint(
          painter: _WallyCard3OverlayPainter(
            card3OffsetY: card3OffsetY,
            card3Scale: card3Scale,
            card3Opacity: card3Opacity,
            stackScaleX: stackScaleX,
            stackScaleY: stackScaleY,
          ),
        ),
      ),
    );
  }
}

class _WallyMascotPainter extends CustomPainter {
  _WallyMascotPainter({
    required this.card3Variant,
    required this.card3ColorOverride,
    required this.card2ColorOverride,
    required this.card1OffsetY,
    required this.card1Scale,
    required this.card1Opacity,
    required this.card2OffsetY,
    required this.card2Scale,
    required this.card2Opacity,
    required this.card3OffsetY,
    required this.card3Scale,
    required this.card3Opacity,
    required this.stackScaleX,
    required this.stackScaleY,
    required this.mascotPeekY,
    required this.showMascot,
    required this.showCard3,
    required this.eyeOffsetX,
    required this.leftEyeScaleY,
    required this.rightEyeScaleY,
  });

  final WallyCard3Variant card3Variant;
  final Color? card3ColorOverride;
  final Color? card2ColorOverride;
  final double card1OffsetY;
  final double card1Scale;
  final double card1Opacity;
  final double card2OffsetY;
  final double card2Scale;
  final double card2Opacity;
  final double card3OffsetY;
  final double card3Scale;
  final double card3Opacity;
  final double stackScaleX;
  final double stackScaleY;
  final double mascotPeekY;
  final bool showMascot;
  final bool showCard3;
  final double eyeOffsetX;
  final double leftEyeScaleY;
  final double rightEyeScaleY;

  static const Color _butter = Color(0xFFFFD67C);
  static const Color _charcoal = Color(0xFF242424);
  static const Color _blush = Color(0xFFFFE5E5);
  static final Color _deepGreen = WallyBrandPalette.light.deepGreen;
  static const Color _paper = Color(0xFFFFFFFF);

  static final Path _card1 = WallyLogoPaths.card1Path();
  static final Path _card2 = WallyLogoPaths.card2Path();
  static final Path _head = WallyLogoPaths.mascotHeadPath();
  static final Path _eyeL = WallyLogoPaths.eyeLeftPath();
  static final Path _eyeR = WallyLogoPaths.eyeRightPath();
  static final Path _card3 = WallyLogoPaths.card3Path();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / WallyLogoPaths.baseWidth;
    final sy = size.height / WallyLogoPaths.baseHeight;

    canvas.save();
    canvas.scale(sx, sy);

    // Whole-stack squash anchored at bottom center of Card 3
    canvas.translate(WallyLogoPaths.baseWidth / 2, WallyLogoPaths.baseHeight);
    canvas.scale(stackScaleX, stackScaleY);
    canvas.translate(-WallyLogoPaths.baseWidth / 2, -WallyLogoPaths.baseHeight);

    _drawTransformedLayer(
      canvas,
      path: _card1,
      color: _butter,
      offsetY: card1OffsetY / sy,
      scale: card1Scale,
      opacity: card1Opacity,
    );

    _drawTransformedLayer(
      canvas,
      path: _card2,
      color: card2ColorOverride ?? _charcoal,
      offsetY: card2OffsetY / sy,
      scale: card2Scale,
      opacity: card2Opacity,
    );

    if (showMascot) {
      // Mask mascot above the bottom base and behind Card 3 so it slides up cleanly
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(
          0,
          0,
          WallyLogoPaths.baseWidth,
          WallyLogoPaths.baseHeight,
        ),
      );
      canvas.translate(0, mascotPeekY / sy);
      canvas.drawPath(_head, Paint()..color = _blush);

      // Left eye (glance + blink)
      canvas.save();
      canvas.translate(eyeOffsetX / sx, 0);
      canvas.translate(
        WallyLogoPaths.leftEyeCenter.dx,
        WallyLogoPaths.leftEyeCenter.dy,
      );
      canvas.scale(1.0, leftEyeScaleY);
      canvas.translate(
        -WallyLogoPaths.leftEyeCenter.dx,
        -WallyLogoPaths.leftEyeCenter.dy,
      );
      canvas.drawPath(_eyeL, Paint()..color = _charcoal);
      canvas.restore();

      // Right eye (glance + blink + wink)
      canvas.save();
      canvas.translate(eyeOffsetX / sx, 0);
      canvas.translate(
        WallyLogoPaths.rightEyeCenter.dx,
        WallyLogoPaths.rightEyeCenter.dy,
      );
      canvas.scale(1.0, rightEyeScaleY);
      canvas.translate(
        -WallyLogoPaths.rightEyeCenter.dx,
        -WallyLogoPaths.rightEyeCenter.dy,
      );
      canvas.drawPath(_eyeR, Paint()..color = _charcoal);
      canvas.restore();

      canvas.restore();
    }

    if (showCard3) {
      _drawTransformedLayer(
        canvas,
        path: _card3,
        color:
            card3ColorOverride ??
            (card3Variant == WallyCard3Variant.paper ? _paper : _deepGreen),
        offsetY: card3OffsetY / sy,
        scale: card3Scale,
        opacity: card3Opacity,
      );
    }

    canvas.restore();
  }

  void _drawTransformedLayer(
    Canvas canvas, {
    required Path path,
    required Color color,
    required double offsetY,
    required double scale,
    required double opacity,
  }) {
    final a = opacity.clamp(0.0, 1.0);
    if (a <= 0.001) return;
    final bounds = path.getBounds();
    final cx = bounds.center.dx;
    final cy = bounds.center.dy;
    canvas.save();
    canvas.translate(cx, cy + offsetY);
    canvas.scale(scale, scale);
    canvas.translate(-cx, -cy);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: a)
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WallyMascotPainter oldDelegate) {
    return oldDelegate.card3Variant != card3Variant ||
        oldDelegate.card3ColorOverride != card3ColorOverride ||
        oldDelegate.card2ColorOverride != card2ColorOverride ||
        oldDelegate.card1OffsetY != card1OffsetY ||
        oldDelegate.card1Scale != card1Scale ||
        oldDelegate.card1Opacity != card1Opacity ||
        oldDelegate.card2OffsetY != card2OffsetY ||
        oldDelegate.card2Scale != card2Scale ||
        oldDelegate.card2Opacity != card2Opacity ||
        oldDelegate.card3OffsetY != card3OffsetY ||
        oldDelegate.card3Scale != card3Scale ||
        oldDelegate.card3Opacity != card3Opacity ||
        oldDelegate.stackScaleX != stackScaleX ||
        oldDelegate.stackScaleY != stackScaleY ||
        oldDelegate.mascotPeekY != mascotPeekY ||
        oldDelegate.showMascot != showMascot ||
        oldDelegate.showCard3 != showCard3 ||
        oldDelegate.eyeOffsetX != eyeOffsetX ||
        oldDelegate.leftEyeScaleY != leftEyeScaleY ||
        oldDelegate.rightEyeScaleY != rightEyeScaleY;
  }
}

class _WallyCard3OverlayPainter extends CustomPainter {
  _WallyCard3OverlayPainter({
    required this.card3OffsetY,
    required this.card3Scale,
    required this.card3Opacity,
    required this.stackScaleX,
    required this.stackScaleY,
  });

  final double card3OffsetY;
  final double card3Scale;
  final double card3Opacity;
  final double stackScaleX;
  final double stackScaleY;

  static final Path _card3 = WallyLogoPaths.card3Path();

  @override
  void paint(Canvas canvas, Size size) {
    final a = card3Opacity.clamp(0.0, 1.0);
    if (a <= 0.001) return;
    final sx = size.width / WallyLogoPaths.baseWidth;
    final sy = size.height / WallyLogoPaths.baseHeight;
    final bounds = _card3.getBounds();

    canvas.save();
    canvas.scale(sx, sy);
    canvas.translate(WallyLogoPaths.baseWidth / 2, WallyLogoPaths.baseHeight);
    canvas.scale(stackScaleX, stackScaleY);
    canvas.translate(-WallyLogoPaths.baseWidth / 2, -WallyLogoPaths.baseHeight);
    canvas.translate(bounds.center.dx, bounds.center.dy + card3OffsetY / sy);
    canvas.scale(card3Scale, card3Scale);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    canvas.drawPath(
      _card3,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: a)
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WallyCard3OverlayPainter oldDelegate) {
    return oldDelegate.card3OffsetY != card3OffsetY ||
        oldDelegate.card3Scale != card3Scale ||
        oldDelegate.card3Opacity != card3Opacity ||
        oldDelegate.stackScaleX != stackScaleX ||
        oldDelegate.stackScaleY != stackScaleY;
  }
}
