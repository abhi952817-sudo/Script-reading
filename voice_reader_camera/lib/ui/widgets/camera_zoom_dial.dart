import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Compact, gesture-driven semicircular zoom control for the camera preview.
class CameraZoomDial extends StatefulWidget {
  const CameraZoomDial({
    super.key,
    required this.value,
    required this.minimumZoom,
    required this.supportedMaximumZoom,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final double value;
  final double minimumZoom;
  final double supportedMaximumZoom;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  State<CameraZoomDial> createState() => _CameraZoomDialState();
}

class _CameraZoomDialState extends State<CameraZoomDial> {
  late double _latestValue = widget.value;

  @override
  void didUpdateWidget(covariant CameraZoomDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _latestValue = widget.value;
    }
  }

  double _valueAt(Offset point, Size size) {
    if (size.width <= 0) return widget.minimumZoom;
    // The dial is a left-to-right zoom scale drawn as a semicircle. Mapping
    // against the full width makes the control predictable for both slow
    // drags and short taps, including touch points near the arc endpoints.
    final minimum = widget.minimumZoom;
    final maximum = widget.supportedMaximumZoom;
    if (!minimum.isFinite || !maximum.isFinite || maximum <= minimum) {
      return minimum.isFinite ? minimum : 1.0;
    }
    final fraction = (point.dx / size.width).clamp(0.0, 1.0).toDouble();
    return minimum + fraction * (maximum - minimum);
  }

  void _update(Offset point, Size size) {
    _latestValue = _valueAt(point, size);
    widget.onChanged(_latestValue);
  }

  @override
  Widget build(BuildContext context) {
    final width = math.min(340.0, MediaQuery.sizeOf(context).width - 24.0);
    final size = Size(width, 190);
    return SizedBox(
      width: size.width,
      height: size.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        onTapDown: (details) => _update(details.localPosition, size),
        onTapUp: (details) {
          _update(details.localPosition, size);
          widget.onChangeEnd(_latestValue);
        },
        onPanStart: (details) => _update(details.localPosition, size),
        onPanUpdate: (details) => _update(details.localPosition, size),
        onPanEnd: (_) => widget.onChangeEnd(_latestValue),
        child: CustomPaint(
          painter: _CameraZoomDialPainter(
            value: widget.value,
            minimumZoom: widget.minimumZoom,
            supportedMaximumZoom: widget.supportedMaximumZoom,
          ),
        ),
      ),
    );
  }
}

class _CameraZoomDialPainter extends CustomPainter {
  const _CameraZoomDialPainter({
    required this.value,
    required this.minimumZoom,
    required this.supportedMaximumZoom,
  });

  final double value;
  final double minimumZoom;
  final double supportedMaximumZoom;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.91);
    final radius = math.min(size.width * 0.43, size.height * 0.72);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFF8EA2B2).withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    for (var i = 0; i <= 90; i++) {
      final zoomRange = (supportedMaximumZoom - minimumZoom).clamp(0.0, double.infinity);
      final level = minimumZoom + (i / 90.0) * zoomRange;
      final major = i % 10 == 0;
      final angle = math.pi - (i / 90.0) * math.pi;
      final innerRadius = radius - (major ? 17.0 : 8.0);
      final start = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy - innerRadius * math.sin(angle),
      );
      final end = Offset(
        center.dx + radius * math.cos(angle),
        center.dy - radius * math.sin(angle),
      );
      final enabled = zoomRange > 0;
      final selected = level <= value + 0.001;
      final tickPaint = Paint()
        ..color = !enabled
            ? const Color(0xFF647381).withValues(alpha: 0.45)
            : selected
                ? const Color(0xFF91D8F5)
                : const Color(0xFFB9C8D2).withValues(alpha: 0.75)
        ..strokeWidth = major ? 2.3 : 1.15
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(start, end, tickPaint);

      if (major) {
        final labelPoint = Offset(
          center.dx + (radius - 31) * math.cos(angle),
          center.dy - (radius - 31) * math.sin(angle),
        );
        final label = TextPainter(
          text: TextSpan(
            text: '${level.roundToDouble() == level ? level.toStringAsFixed(0) : level.toStringAsFixed(1)}×',
            style: TextStyle(
              color: enabled ? const Color(0xFFF4F7FA) : const Color(0xFF71808C),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(
          canvas,
          Offset(labelPoint.dx - label.width / 2, labelPoint.dy - label.height / 2),
        );
      }
    }

    final zoomRange = supportedMaximumZoom - minimumZoom;
    final pointerFraction = zoomRange <= 0
        ? 0.0
        : ((value - minimumZoom) / zoomRange).clamp(0.0, 1.0);
    final pointerAngle = math.pi - pointerFraction * math.pi;
    final pointer = Offset(
      center.dx + (radius + 1) * math.cos(pointerAngle),
      center.dy - (radius + 1) * math.sin(pointerAngle),
    );
    canvas.drawCircle(pointer, 5.5, Paint()..color = const Color(0xFF91D8F5));
    canvas.drawCircle(
      pointer,
      5.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final valuePainter = TextPainter(
      text: TextSpan(
        text: '${value.toStringAsFixed(1)}×',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 25,
          fontWeight: FontWeight.w700,
          shadows: [Shadow(color: Colors.black87, blurRadius: 5)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    valuePainter.paint(
      canvas,
      Offset(center.dx - valuePainter.width / 2, center.dy - 48),
    );
    final caption = TextPainter(
      text: const TextSpan(
        text: 'ZOOM',
        style: TextStyle(
          color: Color(0xFFD0DCE5),
          fontSize: 9,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    caption.paint(
      canvas,
      Offset(center.dx - caption.width / 2, center.dy - 23),
    );
  }

  @override
  bool shouldRepaint(covariant _CameraZoomDialPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.minimumZoom != minimumZoom ||
      oldDelegate.supportedMaximumZoom != supportedMaximumZoom;
}


/// Full-screen zoom overlay. Touches outside the dial and system Back dismiss
/// only the overlay; the camera route and its reading/recording state stay put.
class CameraZoomOverlay extends StatelessWidget {
  const CameraZoomOverlay({
    super.key,
    required this.dial,
    required this.bottomPadding,
    required this.onDismiss,
  });

  final Widget dial;
  final double bottomPadding;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDismiss();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismiss,
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.78),
              child: const SizedBox.expand(),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomPadding),
              child: dial,
            ),
          ),
        ],
      ),
    );
  }
}
