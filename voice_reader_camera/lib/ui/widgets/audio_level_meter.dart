import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A compact visual meter fed by the active speech-recognition input stream.
/// It does not open, record or process a second microphone stream.
class AudioLevelMeter extends StatelessWidget {
  const AudioLevelMeter({
    super.key,
    required this.level,
    required this.isActive,
  });

  final ValueListenable<double> level;
  final bool isActive;

  static double normalizeRecognizerLevel(double value) {
    if (!value.isFinite) return 0;
    // Android SpeechRecognizer reports its RMS level as a relative dB value.
    // This maps the common -2..10 recognition range to the visual arc; it is
    // deliberately not labelled as calibrated dB/SPL.
    return ((value + 2) / 12).clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (!isActive) return const SizedBox.shrink();

    return SizedBox(
      key: const ValueKey('camera-audio-level-meter'),
      height: 104,
      child: ValueListenableBuilder<double>(
        valueListenable: level,
        builder: (context, currentLevel, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Audio level',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Center(
                  child: CustomPaint(
                    size: const Size(250, 82),
                    painter: _AudioLevelArcPainter(
                      level: normalizeRecognizerLevel(currentLevel),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AudioLevelArcPainter extends CustomPainter {
  const _AudioLevelArcPainter({required this.level});

  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 5);
    final outerRadius = math.min(size.width * 0.43, size.height - 8).toDouble();
    final rings = <({double inset, Color color})>[
      (inset: 0.0, color: const Color(0xFFE65B55)),
      (inset: 10.0, color: const Color(0xFF35B878)),
      (inset: 20.0, color: const Color(0xFF4D9BE8)),
      (inset: 30.0, color: const Color(0xFFF0C64E)),
    ];

    for (final ring in rings) {
      final radius = outerRadius - ring.inset;
      if (radius <= 8) continue;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final paint = Paint()
        ..color = ring.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, math.pi, -math.pi, false, paint);
    }

    final needleAngle = math.pi - (level * math.pi);
    final needleLength = outerRadius - 8;
    final tip = Offset(
      center.dx + math.cos(needleAngle) * needleLength,
      center.dy - math.sin(needleAngle) * needleLength,
    );
    final needle = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, needle);
    canvas.drawCircle(center, 4.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _AudioLevelArcPainter oldDelegate) =>
      oldDelegate.level != level;
}
