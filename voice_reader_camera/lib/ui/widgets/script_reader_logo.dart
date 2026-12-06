import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const String scriptReaderLogoAsset = 'assets/images/script_reader_logo.webp';
const String scriptReaderLogoHeroTag = 'script-reader-brand-logo';

Widget scriptReaderLogoFlightShuttleBuilder(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) {
      final progress = Curves.easeInOutCubic.transform(animation.value);
      final logoReveal = Curves.easeOutCubic
          .transform(((progress - 0.76) / 0.24).clamp(0.0, 1.0).toDouble());
      return Stack(
        key: const ValueKey<String>('script-reader-particle-flight'),
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          CustomPaint(
            painter: _LogoParticleFlightPainter(progress: progress),
          ),
          Opacity(
            opacity: logoReveal,
            child: Image.asset(
              scriptReaderLogoAsset,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              isAntiAlias: true,
              gaplessPlayback: true,
              semanticLabel: 'Script Reader logo',
            ),
          ),
        ],
      );
    },
  );
}

class ScriptReaderLogo extends StatelessWidget {
  const ScriptReaderLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Image.asset(
          scriptReaderLogoAsset,
          width: size,
          height: size,
          alignment: Alignment.center,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          isAntiAlias: true,
          gaplessPlayback: true,
          semanticLabel: 'Script Reader logo',
        ),
      );
}

class _LogoParticleFlightPainter extends CustomPainter {
  const _LogoParticleFlightPainter({required this.progress});

  final double progress;

  static const _palette = <Color>[
    Color(0xFF55D8FF),
    Color(0xFF8D78FF),
    Color(0xFFFF78C8),
    Color(0xFFFFD36E),
    Color(0xFF7CF0C5),
    Color(0xFFE9F7FF),
  ];

  // A unit star is shared by every particle. Canvas transforms position and
  // scale it, avoiding a new Path allocation on every animation frame.
  static final Path _starPath = Path()
    ..moveTo(0, -1.8)
    ..lineTo(0.48, -0.48)
    ..lineTo(1.8, 0)
    ..lineTo(0.48, 0.48)
    ..lineTo(0, 1.8)
    ..lineTo(-0.48, 0.48)
    ..lineTo(-1.8, 0)
    ..lineTo(-0.48, -0.48)
    ..close();

  static final Paint _haloPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;

  static final _particles = List<_LogoParticle>.generate(36, (index) {
    final random = math.Random(417 + index * 37);
    final angle = (index / 36) * math.pi * 2 +
        (random.nextDouble() - 0.5) * 0.48;
    final burstRadius = 0.16 + random.nextDouble() * 0.38;
    final targetRadius = 0.12 + random.nextDouble() * 0.31;
    final targetAngle = (index / 36) * math.pi * 2;
    final color = _palette[index % _palette.length];

    return _LogoParticle(
      burstX: math.cos(angle) * burstRadius,
      burstY: math.sin(angle) * burstRadius,
      targetX: math.cos(targetAngle) * targetRadius,
      targetY: math.sin(targetAngle) * targetRadius,
      size: 1.2 + random.nextDouble() * 2.2,
      phase: random.nextDouble() * 0.12,
      color: color,
      glowPaint: Paint()..color = color.withValues(alpha: 0.18),
      starPaint: Paint()..color = color,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || progress >= 0.995) return;

    final shortestSide = size.shortestSide;
    final burst = Curves.easeOutCubic
        .transform((progress / 0.43).clamp(0.0, 1.0).toDouble());
    final gather = Curves.easeInOutCubic
        .transform(((progress - 0.48) / 0.43).clamp(0.0, 1.0).toDouble());
    final center = Offset(size.width / 2, size.height / 2);

    for (final particle in _particles) {
      final x = particle.burstX * burst * (1 - gather) +
          particle.targetX * gather;
      final y = particle.burstY * burst * (1 - gather) +
          particle.targetY * gather;
      final twinkle = 0.62 + (0.38 * math.sin(
        (progress * 18 + particle.phase * 30) * math.pi,
      ).abs());
      final alpha = ((1 - (progress * 0.15)) * twinkle).clamp(0.0, 1.0).toDouble();
      final point = Offset(
        center.dx + (x * shortestSide),
        center.dy + (y * shortestSide),
      );
      final radius = particle.size * (0.72 + (0.28 * (1 - gather)));

      // A translucent halo avoids per-particle blur filters, which are
      // expensive on entry-level GPUs.
      particle.glowPaint.color =
          particle.color.withValues(alpha: alpha * 0.18);
      canvas.drawCircle(point, radius * 1.65, particle.glowPaint);

      particle.starPaint.color = particle.color.withValues(alpha: alpha);
      canvas
        ..save()
        ..translate(point.dx, point.dy)
        ..scale(radius)
        ..drawPath(_starPath, particle.starPaint)
        ..restore();
    }

    if (progress < 0.32 || progress > 0.92) return;
    final haloProgress = ((progress - 0.32) / 0.60).clamp(0.0, 1.0).toDouble();
    final haloRadius = shortestSide * (0.25 + haloProgress * 0.12);
    _haloPaint.color = const Color(0xFFB8EFFF)
        .withValues(alpha: 0.12 * (1 - haloProgress));
    canvas.drawCircle(center, haloRadius, _haloPaint);
  }

  @override
  bool shouldRepaint(covariant _LogoParticleFlightPainter oldDelegate) =>
      progress != oldDelegate.progress;
}

class _LogoParticle {
  const _LogoParticle({
    required this.burstX,
    required this.burstY,
    required this.targetX,
    required this.targetY,
    required this.size,
    required this.phase,
    required this.color,
    required this.glowPaint,
    required this.starPaint,
  });

  final double burstX;
  final double burstY;
  final double targetX;
  final double targetY;
  final double size;
  final double phase;
  final Color color;
  final Paint glowPaint;
  final Paint starPaint;
}
