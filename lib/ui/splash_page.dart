import 'dart:async';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'auth_gate.dart';
import 'background.dart';

/// Splash portado de CCI SPS (`lib/home/splash_screen.dart`).
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  static const Duration _kTotalSplashTime = Duration(milliseconds: 4200);
  static const Duration _kExitFadeDuration = Duration(milliseconds: 320);

  late final AnimationController _intro;
  late final AnimationController _exitFade;
  late final Animation<double> _brandOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _brandSlideUp;
  late final Animation<double> _spsOpacity;
  late final Animation<double> _spsSlideFromBelow;
  late final Animation<double> _spsSpotlightReveal;
  late final Animation<double> _eventosOpacity;
  late final Animation<double> _eventosSlideFromBelow;
  late final Animation<double> _eventosSpotlightReveal;

  var _navigated = false;
  late final DateTime _startedAt;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();

    // Secuencia: marca → SPS (fade/slide + spotlight) → Eventos (misma animación).
    const introDuration = Duration(milliseconds: 3600);
    _intro = AnimationController(vsync: this, duration: introDuration);
    _exitFade = AnimationController(vsync: this, duration: _kExitFadeDuration);

    _logoScale = Tween<double>(begin: 1.42, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.26, curve: Curves.easeOutCubic),
      ),
    );
    _brandOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.02, 0.24, curve: Curves.easeOutCubic),
      ),
    );
    _brandSlideUp = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.26, 0.48, curve: Curves.easeInOutCubic),
      ),
    );

    // San Pedro Sula
    _spsOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.46, 0.58, curve: Curves.easeOutCubic),
      ),
    );
    _spsSlideFromBelow = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.46, 0.60, curve: Curves.easeOutCubic),
      ),
    );
    _spsSpotlightReveal = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.52, 0.74, curve: Curves.easeInOutCubic),
      ),
    );

    // Eventos: misma animación, justo después del spotlight de SPS.
    _eventosOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.74, 0.84, curve: Curves.easeOutCubic),
      ),
    );
    _eventosSlideFromBelow = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.74, 0.86, curve: Curves.easeOutCubic),
      ),
    );
    _eventosSpotlightReveal = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.80, 1.0, curve: Curves.easeInOutCubic),
      ),
    );

    _intro.forward();
    unawaited(_continueAfterBoot());
  }

  Future<void> _continueAfterBoot() async {
    if (!mounted || _navigated) return;

    final elapsed = DateTime.now().difference(_startedAt);
    final remaining = _kTotalSplashTime - elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
      if (!mounted || _navigated) return;
    }

    await _exitFade.forward();
    if (!mounted || _navigated) return;

    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const AuthGate(),
        transitionDuration: const Duration(milliseconds: 580),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return _SplashRouteKeyframes(animation: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    _exitFade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final titleStyle = cciTitulo(screenWidth).copyWith(
      fontSize: (cciTitulo(screenWidth).fontSize ?? 56) * 0.62,
      height: 1.05,
    );
    final subtitleStyle = cciSubtitulo(screenWidth).copyWith(
      fontSize: (cciSubtitulo(screenWidth).fontSize ?? 24) * 0.78,
      fontWeight: FontWeight.w400,
      color: CciColors.muted,
    );
    final eventosBaseStyle = TextStyle(
      fontFamily: kEventsScriptFamily,
      color: CciColors.eventsTeal.withValues(alpha: 0.72),
      fontSize: screenWidth * 0.11,
      height: 1,
    );
    final eventosHighlightStyle = eventosBaseStyle.copyWith(
      color: CciColors.eventsTeal,
    );

    final slidePixels = screenHeight * 0.078;
    final lineLift = screenHeight * 0.028;
    final spsNudgeUp = screenHeight * 0.048;

    return CciBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AnimatedBuilder(
          animation: Listenable.merge([_intro, _exitFade]),
          builder: (context, child) {
            final exitT = Curves.easeInOutCubic.transform(
              _exitFade.value.clamp(0.0, 1.0),
            );
            final shellOpacity = (1.0 - exitT).clamp(0.0, 1.0);
            final brandOpacity = _brandOpacity.value.clamp(0.0, 1.0);
            final slide = _brandSlideUp.value.clamp(0.0, 1.0);
            final spsOpacity = _spsOpacity.value.clamp(0.0, 1.0);
            final spsSlide = _spsSlideFromBelow.value.clamp(0.0, 1.0);
            final spsSpotlight = _spsSpotlightReveal.value.clamp(0.0, 1.0);
            final eventosOpacity = _eventosOpacity.value.clamp(0.0, 1.0);
            final eventosSlide = _eventosSlideFromBelow.value.clamp(0.0, 1.0);
            final eventosSpotlight = _eventosSpotlightReveal.value.clamp(
              0.0,
              1.0,
            );

            return Opacity(
              opacity: shellOpacity,
              child: SafeArea(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(0, -slide * slidePixels),
                        child: Opacity(
                          opacity: brandOpacity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Transform.scale(
                                scale: _logoScale.value.clamp(0.85, 2.0),
                                child: Image.asset(
                                  CciAssets.splashLogo,
                                  width: screenWidth * 0.55,
                                  height: screenWidth * 0.55,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Image.asset(
                                      CciAssets.logo,
                                      width: screenWidth * 0.55,
                                      height: screenWidth * 0.55,
                                      fit: BoxFit.contain,
                                    );
                                  },
                                ),
                              ),
                              SizedBox(height: screenHeight * 0.032),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: cciHorizontalPadding(screenWidth),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      'Centro Cristiano',
                                      style: titleStyle,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      softWrap: false,
                                    ),
                                    Text(
                                      'Internacional',
                                      style: titleStyle,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      softWrap: false,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.006),
                      SizedBox(
                        width: screenWidth * 0.78,
                        height: screenHeight * 0.05,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Opacity(
                              opacity: spsOpacity,
                              child: Transform.translate(
                                offset: Offset(
                                  0,
                                  -spsNudgeUp + spsSlide * lineLift,
                                ),
                                child: _SpotlightText(
                                  text: 'San Pedro Sula',
                                  baseStyle: subtitleStyle,
                                  highlightStyle: subtitleStyle.copyWith(
                                    color: CciColors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  reveal: spsSpotlight,
                                ),
                              ),
                            ),
                            Positioned(
                              right: screenWidth * 0.02,
                              bottom: screenHeight * 0.005,
                              child: Opacity(
                                opacity: eventosOpacity,
                                child: Transform.translate(
                                  offset: Offset(0, eventosSlide * lineLift),
                                  child: Transform.rotate(
                                    angle: -0.12,
                                    child: _SpotlightText(
                                      text: 'Eventos',
                                      baseStyle: eventosBaseStyle,
                                      highlightStyle: eventosHighlightStyle,
                                      reveal: eventosSpotlight,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SplashRouteKeyframes extends StatelessWidget {
  const _SplashRouteKeyframes({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  static double _dissolveIn(double t) {
    return Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
  }

  static double _kfScale(double t) {
    final u = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    return 0.985 + 0.015 * u;
  }

  static double _kfSlideRemain(double t) {
    final u = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    return (1.0 - u) * 0.65;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value.clamp(0.0, 1.0);
        final h = MediaQuery.of(context).size.height;
        return Opacity(
          opacity: _dissolveIn(t),
          child: Transform.translate(
            offset: Offset(0, 0.014 * h * _kfSlideRemain(t)),
            child: Transform.scale(
              scale: _kfScale(t),
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _SpotlightText extends StatelessWidget {
  const _SpotlightText({
    required this.text,
    required this.baseStyle,
    required this.highlightStyle,
    required this.reveal,
  });

  final String text;
  final TextStyle baseStyle;
  final TextStyle highlightStyle;
  final double reveal;

  @override
  Widget build(BuildContext context) {
    const beamWidth = 0.22;
    final center = (reveal * (1.0 + 2.0 * beamWidth)) - beamWidth;
    final left = (center - beamWidth).clamp(0.0, 1.0);
    final mid = center.clamp(0.0, 1.0);
    final right = (center + beamWidth).clamp(0.0, 1.0);
    final enter = ((center + beamWidth) / beamWidth).clamp(0.0, 1.0);
    final exit = ((1.0 + beamWidth - center) / beamWidth).clamp(0.0, 1.0);
    final highlightOpacity = (enter * exit).clamp(0.0, 1.0);

    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: 0.92,
          child: Text(
            text,
            style: baseStyle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.visible,
            softWrap: false,
          ),
        ),
        Opacity(
          opacity: highlightOpacity,
          child: ShaderMask(
            shaderCallback: (Rect bounds) {
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: const [
                  Colors.transparent,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [left, mid, right],
              ).createShader(bounds);
            },
            blendMode: BlendMode.srcIn,
            child: Text(
              text,
              style: highlightStyle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.visible,
              softWrap: false,
            ),
          ),
        ),
      ],
    );
  }
}
