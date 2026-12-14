import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../theme/wally_theme.dart';
import 'onboarding_illustrations.dart';
import 'wally_mascot_mark.dart';

class _WelcomeSlideSpec {
  const _WelcomeSlideSpec({
    required this.background,
    required this.titleColor,
    required this.bodyColor,
    required this.ctaBackground,
    required this.ctaForeground,
    required this.dotActiveColor,
    required this.dotInactiveColor,
    required this.lightStatusBar,
    required this.title,
    required this.body,
    required this.illustration,
  });

  final Color background;
  final Color titleColor;
  final Color bodyColor;
  final Color ctaBackground;
  final Color ctaForeground;
  final Color dotActiveColor;
  final Color dotInactiveColor;
  final bool lightStatusBar;
  final String title;
  final String body;
  final Widget illustration;
}

/// Four-slide full-bleed fluid welcome carousel (ONB-5, 01–04).
class WelcomeCarouselScreen extends StatefulWidget {
  const WelcomeCarouselScreen({super.key});

  @override
  State<WelcomeCarouselScreen> createState() => _WelcomeCarouselScreenState();
}

class _WelcomeCarouselScreenState extends State<WelcomeCarouselScreen> {
  late final PageController _pageController;
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onGetStarted() {
    context.go('/onboarding/disclosure');
  }

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final theme = Theme.of(context);
    final slides = <_WelcomeSlideSpec>[
      _WelcomeSlideSpec(
        background: brand.paper,
        titleColor: brand.charcoal,
        bodyColor: brand.onButterMuted,
        ctaBackground: brand.deepGreen,
        ctaForeground: brand.paper,
        dotActiveColor: brand.deepGreen,
        dotInactiveColor: brand.charcoal.withValues(alpha: 0.22),
        lightStatusBar: false,
        title: 'Your MoMo, sorted.',
        body: 'Every MTN MoMo alert turned into a clear daily ledger.',
        illustration: const Hero(
          tag: 'wally_onboarding_mascot',
          flightShuttleBuilder: wallyMascotHeroShuttle,
          child: WallyMascotMark(size: 112),
        ),
      ),
      _WelcomeSlideSpec(
        background: brand.butter,
        titleColor: brand.charcoal,
        bodyColor: brand.onButterMuted,
        ctaBackground: brand.deepGreen,
        ctaForeground: brand.paper,
        dotActiveColor: brand.deepGreen,
        dotInactiveColor: brand.charcoal.withValues(alpha: 0.25),
        lightStatusBar: false,
        title: 'Automatic from every alert',
        body:
            'No CSV exports or manual typing. Your MoMo history builds itself.',
        illustration: const WelcomeNotificationPose(size: 168),
      ),
      _WelcomeSlideSpec(
        background: brand.blush,
        titleColor: brand.charcoal,
        bodyColor: brand.onBlushMuted,
        ctaBackground: brand.deepGreen,
        ctaForeground: brand.paper,
        dotActiveColor: brand.deepGreen,
        dotInactiveColor: brand.charcoal.withValues(alpha: 0.25),
        lightStatusBar: false,
        title: 'Know your Safe\u2011to\u2011Spend',
        body: 'See your MoMo balance, fees, cash withdrawn, and what\'s left today.',
        illustration: const WelcomeChartCoinPose(size: 168),
      ),
      _WelcomeSlideSpec(
        background: brand.deepGreen,
        titleColor: brand.paper,
        bodyColor: brand.onGreenMuted,
        ctaBackground: brand.butter,
        ctaForeground: brand.charcoal,
        dotActiveColor: brand.butter,
        dotInactiveColor: brand.paper.withValues(alpha: 0.30),
        lightStatusBar: true,
        title: 'Private and offline',
        body: 'No accounts, no cloud, no internet permission. Your money stays on your phone.',
        illustration: const WelcomeShieldPose(size: 132),
      ),
    ];

    final current = slides[_pageIndex];
    final overlayStyle =
        (current.lightStatusBar
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        key: const ValueKey('onboarding_welcome_screen'),
        backgroundColor: current.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: Semantics(
                      label:
                          'Welcome slide ${_pageIndex + 1} of ${slides.length}',
                      child: ExcludeSemantics(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < slides.length; i++)
                              Container(
                                width: i == _pageIndex ? 24 : 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: i == _pageIndex
                                      ? current.dotActiveColor
                                      : current.dotInactiveColor,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: slides.length,
                      onPageChanged: (index) {
                        setState(() {
                          _pageIndex = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        final slide = slides[index];
                        return _WelcomeSlideBody(
                          slide: slide,
                          textTheme: theme.textTheme,
                          onGetStarted: _onGetStarted,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeSlideBody extends StatelessWidget {
  const _WelcomeSlideBody({
    required this.slide,
    required this.textTheme,
    required this.onGetStarted,
  });

  final _WelcomeSlideSpec slide;
  final TextTheme textTheme;
  final VoidCallback onGetStarted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, viewport) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (viewport.maxHeight - 32).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 160,
                        child: Center(child: slide.illustration),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        slide.title,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium?.copyWith(
                          fontSize: 28,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: slide.titleColor,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        slide.body,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyLarge?.copyWith(
                          fontSize: 16,
                          height: 1.45,
                          color: slide.bodyColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: FilledButton(
            key: const ValueKey('welcome_get_started_button'),
            onPressed: onGetStarted,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              backgroundColor: slide.ctaBackground,
              foregroundColor: slide.ctaForeground,
              textStyle: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Get started'),
          ),
        ),
      ],
    );
  }
}
