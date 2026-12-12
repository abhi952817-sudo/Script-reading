import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/app_ads_service.dart';
import '../widgets/script_reader_logo.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.showBannerAd = true});

  final bool showBannerAd;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _cameraStart = 0.14;
  static const _micStart = 0.34;
  static const _bookStart = 0.54;
  static const _sparkleStart = 0.74;

  late final AnimationController _controller;
  bool _openingHome = false;
  int _lastSoundCue = 0;
  Timer? _navigationFallback;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )
      ..addListener(_playCueAtMilestone)
      ..addStatusListener(_handleAnimationStatus);
    _controller.forward();
    // Never leave the user trapped on Splash if an animation callback is
    // interrupted by lifecycle or scheduler behavior.
    _navigationFallback = Timer(const Duration(milliseconds: 4500), () {
      if (mounted) unawaited(_openHome());
    });
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      unawaited(_openHome());
    }
  }

  void _playCueAtMilestone() {
    final progress = _controller.value;
    final cue = progress >= _sparkleStart ? 4
        : progress >= _bookStart ? 3
        : progress >= _micStart ? 2
        : progress >= _cameraStart ? 1 : 0;
    if (cue <= _lastSoundCue || cue == 0) return;
    _lastSoundCue = cue;
    unawaited(SystemSound.play(
      cue == 4 ? SystemSoundType.alert : SystemSoundType.click,
    ));
    unawaited(HapticFeedback.selectionClick());
  }

  double _pulse(double start) {
    const length = 0.18;
    final local = ((_controller.value - start) / length).clamp(0.0, 1.0);
    if (local == 0 || local == 1) return 0;
    return math.sin(local * math.pi);
  }

  Future<void> _openHome() async {
    if (!mounted || _openingHome) return;
    _openingHome = true;
    _navigationFallback?.cancel();
    // Do not hold the Hero transition while the local launch counter is saved.
    // The App Open ad is still shown only when it is already loaded and eligible.
    unawaited(
      AppAdsService.instance.markAppLaunchSuccessful().catchError((Object error) {
        debugPrint('Could not persist successful launch count: $error');
      }),
    );
    // Startup navigation must not wait for an ad SDK callback. The ad
    // service itself decides whether a loaded, eligible ad can be shown.
    unawaited(
      AppAdsService.instance.showAppOpenOnStartup().catchError((Object error) {
        debugPrint('Startup ad was skipped safely: $error');
        return false;
      }),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement<void, void>(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 880),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, animation, secondaryAnimation) =>
              HomeScreen(showBannerAd: widget.showBannerAd),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final eased = CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOutCubic,
            );
            final slide = Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(eased);
            return FadeTransition(
              opacity: eased,
              child: SlideTransition(position: slide, child: child),
            );
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    _navigationFallback?.cancel();
    _controller
      ..removeListener(_playCueAtMilestone)
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.12, curve: Curves.easeOutCubic),
    );
    final introScale = Tween<double>(begin: 0.86, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.14, curve: Curves.easeOutBack),
      ),
    );
    final rise = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.14, curve: Curves.easeOutCubic),
    ));

    return Scaffold(
      backgroundColor: const Color(0xFF07091F),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.18),
            radius: 1.2,
            colors: [Color(0xFF17133E), Color(0xFF0B0D2D), Color(0xFF07091F)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SizedBox.expand(
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              child: Hero(
                tag: scriptReaderLogoHeroTag,
                flightShuttleBuilder: scriptReaderLogoFlightShuttleBuilder,
                child: ScriptReaderLogo(
                  key: const ValueKey<String>('splash-brand-logo'),
                  size: 220,
                ),
              ),
              builder: (context, child) {
                final camera = _pulse(_cameraStart);
                final microphone = _pulse(_micStart);
                final book = _pulse(_bookStart);
                final activePulse = math.max(camera, math.max(microphone, book));
                final alignment = camera >= microphone && camera >= book
                    ? const Alignment(-0.42, -0.42)
                    : microphone >= book
                        ? const Alignment(0.48, 0.40)
                        : const Alignment(-0.20, 0.48);
                final sparkle = ((_controller.value - _sparkleStart) / 0.16)
                    .clamp(0.0, 1.0);

                return FadeTransition(
                  opacity: fade,
                  child: SlideTransition(
                    position: rise,
                    child: Transform.scale(
                      scale: introScale.value,
                      child: Transform.scale(
                        alignment: alignment,
                        scale: 1 + (activePulse * 0.17),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            child!,
                            IgnorePointer(
                              child: CustomPaint(
                                key: const ValueKey<String>('script-reader-particle-flight'),
                                size: const Size(220, 220),
                                painter: _LogoFeatureEffectsPainter(
                                  camera: camera,
                                  microphone: microphone,
                                  book: book,
                                  sparkle: sparkle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoFeatureEffectsPainter extends CustomPainter {
  const _LogoFeatureEffectsPainter({
    required this.camera,
    required this.microphone,
    required this.book,
    required this.sparkle,
  });

  final double camera;
  final double microphone;
  final double book;
  final double sparkle;

  @override
  void paint(Canvas canvas, Size size) {
    final features = <(Offset, double)>[
      (Offset(size.width * 0.29, size.height * 0.29), camera),
      (Offset(size.width * 0.72, size.height * 0.66), microphone),
      (Offset(size.width * 0.34, size.height * 0.70), book),
    ];
    for (final (center, pulse) in features) {
      if (pulse <= 0) continue;
      final radius = 17 + (pulse * 13);
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0x66A9F7FF).withValues(alpha: 0.42 * pulse),
            const Color(0x00A9F7FF).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, glow);
      canvas.drawCircle(
        center,
        radius * 0.72,
        Paint()
          ..color = const Color(0xFFB8F7FF).withValues(alpha: 0.58 * pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }

    if (sparkle <= 0) return;
    final points = <Offset>[
      Offset(size.width * 0.16, size.height * 0.30),
      Offset(size.width * 0.82, size.height * 0.24),
      Offset(size.width * 0.82, size.height * 0.76),
      Offset(size.width * 0.22, size.height * 0.82),
      Offset(size.width * 0.52, size.height * 0.10),
      Offset(size.width * 0.91, size.height * 0.51),
    ];
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final phase = (sparkle - (i * 0.07)).clamp(0.0, 1.0);
      if (phase <= 0) continue;
      final radius = 2.0 + (phase * 3.2);
      final starPaint = Paint()
        ..color = const Color(0xFFE3FAFF).withValues(alpha: phase);
      canvas.drawCircle(
        point,
        radius * 2.4,
        Paint()
          ..color = const Color(0xFFE3FAFF).withValues(alpha: phase * 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      final star = Path()
        ..moveTo(point.dx, point.dy - radius * 1.8)
        ..lineTo(point.dx + radius * 0.42, point.dy - radius * 0.42)
        ..lineTo(point.dx + radius * 1.8, point.dy)
        ..lineTo(point.dx + radius * 0.42, point.dy + radius * 0.42)
        ..lineTo(point.dx, point.dy + radius * 1.8)
        ..lineTo(point.dx - radius * 0.42, point.dy + radius * 0.42)
        ..lineTo(point.dx - radius * 1.8, point.dy)
        ..lineTo(point.dx - radius * 0.42, point.dy - radius * 0.42)
        ..close();
      canvas.drawPath(star, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LogoFeatureEffectsPainter oldDelegate) =>
      camera != oldDelegate.camera ||
      microphone != oldDelegate.microphone ||
      book != oldDelegate.book ||
      sparkle != oldDelegate.sparkle;
}
