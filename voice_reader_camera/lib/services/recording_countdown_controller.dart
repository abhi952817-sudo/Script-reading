import 'dart:async';

/// Owns a camera self-timer's visible value and completion/cancellation result.
/// The camera screen supplies foreground state and a UI-change callback.
class RecordingCountdownController {
  Timer? _timer;
  Completer<bool>? _completer;
  int? _remainingSeconds;

  int? get remainingSeconds => _remainingSeconds;
  bool get isActive => _completer != null;

  Future<bool> start({
    required int seconds,
    required bool Function() isForeground,
    required void Function() onChanged,
  }) {
    if (seconds <= 0) return Future<bool>.value(isForeground());
    final running = _completer;
    if (running != null) return running.future;
    if (!isForeground()) return Future<bool>.value(false);

    final completer = Completer<bool>();
    _completer = completer;
    _remainingSeconds = seconds;
    onChanged();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isForeground()) {
        _finish(false, onChanged: onChanged);
        return;
      }
      final next = (_remainingSeconds ?? 1) - 1;
      if (next <= 0) {
        _finish(true, onChanged: onChanged);
      } else {
        _remainingSeconds = next;
        onChanged();
      }
    });
    return completer.future;
  }

  /// Cancels pending capture and clears the visible countdown value.
  void cancel({void Function()? onChanged}) {
    _finish(false, onChanged: onChanged);
  }

  /// Releases any pending timer/future without notifying a disposed widget.
  void dispose() {
    _finish(false);
  }

  void _finish(bool result, {void Function()? onChanged}) {
    _timer?.cancel();
    _timer = null;
    _remainingSeconds = null;
    final completer = _completer;
    _completer = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
    onChanged?.call();
  }
}
