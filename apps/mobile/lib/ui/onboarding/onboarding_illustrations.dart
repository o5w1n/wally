import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Screen 05 flat illustration: Butter shackle + Deep Green padlock (zero red, CON-4).
class DisclosurePadlockIllustration extends StatelessWidget {
  const DisclosurePadlockIllustration({super.key, this.size = 76});

  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(size, size),
        painter: _PadlockPainter(
          bodyColor: brand.deepGreen,
          shackleColor: brand.butter,
          keyholeColor: isDark ? brand.paper : brand.butter,
        ),
      ),
    );
  }
}

class _PadlockPainter extends CustomPainter {
  const _PadlockPainter({
    required this.bodyColor,
    required this.shackleColor,
    required this.keyholeColor,
  });

  final Color bodyColor;
  final Color shackleColor;
  final Color keyholeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 80.0;
    canvas.save();
    canvas.scale(s);

    final shackle = Paint()
      ..color = shackleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final arch = Path()
      ..moveTo(24, 34)
      ..lineTo(24, 24)
      ..arcToPoint(const Offset(56, 24), radius: const Radius.circular(16))
      ..lineTo(56, 34);
    canvas.drawPath(arch, shackle);

    canvas.drawRRect(
      RRect.fromLTRBR(14, 34, 66, 74, const Radius.circular(14)),
      Paint()..color = bodyColor,
    );
    canvas.drawCircle(const Offset(40, 51), 5.5, Paint()..color = keyholeColor);
    canvas.drawRRect(
      RRect.fromLTRBR(37, 53, 43, 63, const Radius.circular(3)),
      Paint()..color = keyholeColor,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PadlockPainter oldDelegate) =>
      oldDelegate.bodyColor != bodyColor ||
      oldDelegate.shackleColor != shackleColor ||
      oldDelegate.keyholeColor != keyholeColor;
}

/// Screen 06 flat illustration: Deep Green/Butter gear (zero red, CON-4).
class RestrictedGearIllustration extends StatelessWidget {
  const RestrictedGearIllustration({super.key, this.size = 76});

  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(size, size),
        painter: _GearPainter(
          outerColor: isDark ? brand.butter : brand.deepGreen,
          ringColor: isDark ? brand.deepGreen : brand.butter,
        ),
      ),
    );
  }
}

class _GearPainter extends CustomPainter {
  const _GearPainter({required this.outerColor, required this.ringColor});

  final Color outerColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerPaint = Paint()..color = outerColor;
    final rTooth = size.width * 0.44;
    final rBody = size.width * 0.34;
    final toothW = size.width * 0.16;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 4);
      canvas.drawRRect(
        RRect.fromLTRBR(
          -toothW / 2,
          -rTooth,
          toothW / 2,
          0,
          Radius.circular(toothW * 0.32),
        ),
        outerPaint,
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, rBody, outerPaint);
    canvas.drawCircle(
      Offset.zero,
      size.width * 0.17,
      Paint()..color = ringColor,
    );
    canvas.drawCircle(
      Offset.zero,
      size.width * 0.085,
      Paint()..color = outerColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GearPainter oldDelegate) =>
      oldDelegate.outerColor != outerColor ||
      oldDelegate.ringColor != ringColor;
}

/// Screen 08 flat illustration: Butter circle + Deep Green checkmark.
class PayoffCheckIllustration extends StatelessWidget {
  const PayoffCheckIllustration({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(size, size),
        painter: _CheckBadgePainter(
          circleColor: brand.butter,
          checkColor: brand.deepGreen,
        ),
      ),
    );
  }
}

class _CheckBadgePainter extends CustomPainter {
  const _CheckBadgePainter({
    required this.circleColor,
    required this.checkColor,
  });

  final Color circleColor;
  final Color checkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 72.0;
    canvas.save();
    canvas.scale(s);

    canvas.drawCircle(const Offset(36, 36), 34, Paint()..color = circleColor);
    final check = Path()
      ..moveTo(22, 37)
      ..lineTo(32, 47)
      ..lineTo(50, 27);
    canvas.drawPath(
      check,
      Paint()
        ..color = checkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CheckBadgePainter oldDelegate) =>
      oldDelegate.circleColor != circleColor ||
      oldDelegate.checkColor != checkColor;
}

/// Screen 09 flat illustration: Deep Green wallet + Butter coin.
class BudgetWalletCoinIllustration extends StatelessWidget {
  const BudgetWalletCoinIllustration({super.key, this.size = 68});

  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(size, size * 0.88),
        painter: _WalletCoinPainter(
          walletColor: brand.deepGreen,
          coinColor: brand.butter,
          dotColor: brand.paper,
        ),
      ),
    );
  }
}

class _WalletCoinPainter extends CustomPainter {
  const _WalletCoinPainter({
    required this.walletColor,
    required this.coinColor,
    required this.dotColor,
  });

  final Color walletColor;
  final Color coinColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 76.0;
    canvas.save();
    canvas.scale(s);

    canvas.drawCircle(const Offset(50, 18), 14, Paint()..color = coinColor);
    canvas.drawRRect(
      RRect.fromLTRBR(6, 20, 64, 62, const Radius.circular(14)),
      Paint()..color = walletColor,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(40, 33, 66, 49, const Radius.circular(8)),
      Paint()..color = coinColor,
    );
    canvas.drawCircle(const Offset(50, 41), 3.5, Paint()..color = walletColor);
    canvas.drawCircle(const Offset(18, 32), 2.5, Paint()..color = dotColor);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WalletCoinPainter oldDelegate) =>
      oldDelegate.walletColor != walletColor ||
      oldDelegate.coinColor != coinColor ||
      oldDelegate.dotColor != dotColor;
}
