import 'package:material_ui/material_ui.dart';

/// Visible countdown with a direct action to cancel the pending capture.
class RecordingCountdownOverlay extends StatelessWidget {
  const RecordingCountdownOverlay({
    super.key,
    required this.secondsRemaining,
    required this.onCancel,
  });

  final int secondsRemaining;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('recording-countdown-overlay'),
          width: 88,
          height: 88,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.amberAccent, width: 2),
          ),
          child: Text(
            '$secondsRemaining',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 42,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Tooltip(
          message: 'Cancel recording countdown',
          child: TextButton(
            key: const ValueKey('recording-countdown-cancel'),
            onPressed: onCancel,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.black.withValues(alpha: 0.72),
              minimumSize: const Size(88, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: const Text('Cancel'),
          ),
        ),
      ],
    );
  }
}
