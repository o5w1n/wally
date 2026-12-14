import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../theme/wally_theme.dart';
import 'wally_logo_paths.dart';
import 'wally_mascot_mark.dart';

/// Animated 3.2s first-launch Wally splash (00) handing off to Slide 01 via Hero.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _totalDuration = Duration(milliseconds: 3200);
  static const double _logoSize = 116.0;
  static const List<String> _letters = ['W', 'a', 'l', 'l', 'y'];

  late final AnimationController _controller;
  Timer? _reducedMotionTimer;
  bool _started = false;
  bool _completed = false;
  bool _reducedMotion = false;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _totalDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) {
      _controller.value = 1.0;
      _reducedMotionTimer = Timer(
        const Duration(milliseconds: 400),
        _finishSplash,
      );
    } else {
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _finishSplash();
        }
      });
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _reducedMotionTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _finishSplash() {
    if (_completed || !mounted) return;
    _completed = true;
    _reducedMotionTimer?.cancel();
    setState(() {
      _exiting = true;
    });
    ref.read(onboardingSplashCompletedProvider.notifier).markCompleted();
    context.go('/onboarding/welcome');
  }

  double _segment(int startMs, int endMs) {
    final tMs = _controller.value * _totalDuration.inMilliseconds;
    if (tMs <= startMs) return 0.0;
    if (tMs >= endMs) return 1.0;
    return (tMs - startMs) / (endMs - startMs);
  }

  double _landingProgress(int startMs, int endMs) {
    final raw = _segment(startMs, endMs);
    if (raw <= 0.0) return 0.0;
    if (raw >= 1.0) return 1.0;
    return const Cubic(0.34, 1.48, 0.64, 1.0).transform(raw);
  }

  double _squashWave(int downStart, int downEnd, int upEnd) {
    final tMs = _controller.value * _totalDuration.inMilliseconds;
    if (tMs < downStart || tMs > upEnd) return 0.0;
    if (tMs <= downEnd) {
      return Curves.easeOut.transform(
        (tMs - downStart) / (downEnd - downStart),
      );
    }
    return 1.0 - Curves.easeOut.transform((tMs - downEnd) / (upEnd - downEnd));
  }

  double _blinkScale(int closeStart, int midMs, int openEnd) {
    final tMs = _controller.value * _totalDuration.inMilliseconds;
    if (tMs < closeStart || tMs > openEnd) return 1.0;
    if (tMs <= midMs) {
      final t = Curves.easeIn.transform(
        (tMs - closeStart) / (midMs - closeStart),
      );
      return 1.0 - 0.92 * t;
    }
    final t = Curves.easeOut.transform((tMs - midMs) / (openEnd - midMs));
    return 0.08 + 0.92 * t;
  }

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final logoHeight = _logoSize / WallyMascotMark.aspectRatio;
    const gapHeight = 20.0;
    const wordmarkHeight = 42.0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final tMs = _controller.value * _totalDuration.inMilliseconds;
        final greenRevealFinished = tMs >= 2550;
        final overlayStyle =
            (tMs >= 2450
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
                .copyWith(statusBarColor: Colors.transparent);

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: Scaffold(
            key: const ValueKey('onboarding_splash_screen'),
            backgroundColor: brand.paper,
            body: Semantics(
              label: 'Wally intro animation. Tap to continue.',
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _finishSplash,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;
                    final contentHeight =
                        logoHeight + gapHeight + wordmarkHeight;
                    final contentTop = (h - contentHeight) / 2;
                    final logoLeft = (w - _logoSize) / 2;
                    final sx = _logoSize / WallyLogoPaths.baseWidth;
                    final sy = logoHeight / WallyLogoPaths.baseHeight;
                    final revealCenter = Offset(
                      logoLeft + WallyLogoPaths.mascotCenter.dx * sx,
                      contentTop + WallyLogoPaths.mascotCenter.dy * sy,
                    );
                    final maxRadius =
                        [
                          revealCenter.distance,
                          (Offset(w, 0) - revealCenter).distance,
                          (Offset(0, h) - revealCenter).distance,
                          (Offset(w, h) - revealCenter).distance,
                        ].reduce(math.max) *
                        1.05;

                    // 150-550ms Card 1, 450-850ms Card 2, 750-1150ms Card 3
                    final c1 = _landingProgress(150, 550);
                    final c2 = _landingProgress(450, 850);
                    final c3 = _landingProgress(750, 1150);

                    final c1Op = _segment(150, 210);
                    final c2Op = _segment(450, 510);
                    final c3Op = _segment(750, 810);

                    final sq = math.max(
                      _squashWave(680, 750, 860),
                      _squashWave(980, 1050, 1160),
                    );
                    final stackScaleX = 1.0 + 0.02 * sq;
                    final stackScaleY = 1.0 - 0.03 * sq;

                    // 1150-1450ms Mascot peeks up cleanly behind Card 3 (no ghost fade)
                    final showMascot = tMs >= 1150;
                    final peekEase = const Cubic(
                      0.34,
                      1.25,
                      0.64,
                      1.0,
                    ).transform(_segment(1150, 1450));
                    final mascotPeekY = 38.0 * (1.0 - peekEase);

                    // 1450-1750ms Glance left/right + 120ms blink
                    double eyeOffsetX = 0.0;
                    if (tMs >= 1450 && tMs < 1530) {
                      eyeOffsetX =
                          -3.2 * Curves.easeOut.transform(_segment(1450, 1530));
                    } else if (tMs >= 1530 && tMs < 1620) {
                      eyeOffsetX =
                          -3.2 +
                          6.4 *
                              Curves.easeInOut.transform(_segment(1530, 1620));
                    } else if (tMs >= 1620 && tMs < 1690) {
                      eyeOffsetX =
                          3.2 *
                          (1.0 -
                              Curves.easeOut.transform(_segment(1620, 1690)));
                    }

                    final blink = _blinkScale(1630, 1690, 1750);
                    final wink = _blinkScale(2800, 2870, 2950);
                    final leftEyeScaleY = blink;
                    final rightEyeScaleY = math.min(blink, wink);

                    // 1750-2550ms Circular reveals (Butter -> Blush -> Deep Green)
                    final butterR =
                        maxRadius *
                        Curves.easeOutCubic.transform(_segment(1750, 1950));
                    final blushR =
                        maxRadius *
                        Curves.easeOutCubic.transform(_segment(2030, 2230));
                    final greenR =
                        maxRadius *
                        Curves.easeOutCubic.transform(_segment(2310, 2550));

                    final card1OffsetY = 24.0 * (1.0 - c1);
                    final card2OffsetY = 24.0 * (1.0 - c2);
                    final card3OffsetY = 24.0 * (1.0 - c3);
                    final card1Scale = 0.72 + 0.28 * c1;
                    final card2Scale = 0.72 + 0.28 * c2;
                    final card3Scale = 0.72 + 0.28 * c3;
                    final wordmarkExitOpacity = _exiting
                        ? 0.0
                        : (_reducedMotion
                              ? 1.0
                              : (1.0 - _segment(3040, 3190)).clamp(0.0, 1.0));

                    Widget buildWordmark() {
                      return Opacity(
                        opacity: wordmarkExitOpacity,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < _letters.length; i++)
                              Builder(
                                builder: (_) {
                                  final start = 2550 + i * 40;
                                  final raw = _segment(start, start + 220);
                                  final op = (raw * 1.4).clamp(0.0, 1.0);
                                  final dy =
                                      16.0 *
                                      (1.0 -
                                          const Cubic(
                                            0.34,
                                            1.25,
                                            0.64,
                                            1.0,
                                          ).transform(raw));
                                  return Opacity(
                                    opacity: op,
                                    child: Transform.translate(
                                      offset: Offset(0, dy),
                                      child: Text(
                                        _letters[i],
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 32,
                                          height: 1.2,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.5,
                                          color: brand.paper,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      );
                    }

                    Widget buildMainLayer() {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Hero(
                              tag: 'wally_onboarding_mascot',
                              flightShuttleBuilder: wallyMascotHeroShuttle,
                              child: WallyMascotMark(
                                size: _logoSize,
                                card3Variant: greenRevealFinished
                                    ? WallyCard3Variant.paper
                                    : WallyCard3Variant.deepGreen,
                                card1OffsetY: card1OffsetY,
                                card1Scale: card1Scale,
                                card1Opacity: c1Op,
                                card2OffsetY: card2OffsetY,
                                card2Scale: card2Scale,
                                card2Opacity: c2Op,
                                card3OffsetY: card3OffsetY,
                                card3Scale: card3Scale,
                                card3Opacity: c3Op,
                                stackScaleX: stackScaleX,
                                stackScaleY: stackScaleY,
                                showMascot: showMascot,
                                mascotPeekY: mascotPeekY,
                                eyeOffsetX: eyeOffsetX,
                                leftEyeScaleY: leftEyeScaleY,
                                rightEyeScaleY: rightEyeScaleY,
                              ),
                            ),
                            const SizedBox(height: gapHeight),
                            SizedBox(
                              height: wordmarkHeight,
                              child: buildWordmark(),
                            ),
                          ],
                        ),
                      );
                    }

                    Widget buildOverlayLayer() {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            WallyCard3Overlay(
                              size: _logoSize,
                              card3OffsetY: card3OffsetY,
                              card3Scale: card3Scale,
                              card3Opacity: c3Op,
                              stackScaleX: stackScaleX,
                              stackScaleY: stackScaleY,
                            ),
                            const SizedBox(height: gapHeight),
                            const SizedBox(height: wordmarkHeight),
                          ],
                        ),
                      );
                    }

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: brand.paper),
                        if (butterR > 0)
                          ClipPath(
                            clipper: _CircularRevealClipper(
                              center: revealCenter,
                              radius: butterR,
                            ),
                            child: ColoredBox(color: brand.butter),
                          ),
                        if (blushR > 0)
                          ClipPath(
                            clipper: _CircularRevealClipper(
                              center: revealCenter,
                              radius: blushR,
                            ),
                            child: ColoredBox(color: brand.blush),
                          ),
                        if (greenR > 0)
                          ClipPath(
                            clipper: _CircularRevealClipper(
                              center: revealCenter,
                              radius: greenR,
                            ),
                            child: ColoredBox(color: brand.deepGreen),
                          ),
                        buildMainLayer(),
                        // Clip-synced solid Paper Card 3 ONLY while the Deep Green
                        // circle expands (2310-2550ms); dropped once WallyMascotMark
                        // switches to WallyCard3Variant.paper at 2550ms.
                        if (!_exiting &&
                            !greenRevealFinished &&
                            greenR > 0 &&
                            c3Op > 0)
                          ClipPath(
                            clipper: _CircularRevealClipper(
                              center: revealCenter,
                              radius: greenR,
                            ),
                            child: buildOverlayLayer(),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CircularRevealClipper extends CustomClipper<Path> {
  const _CircularRevealClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _CircularRevealClipper oldClipper) =>
      oldClipper.center != center || oldClipper.radius != radius;
}
