import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/utils/app_foreground_state.dart';

void main() {
  group('AppForegroundState', () {
    test('treats an unknown initial lifecycle state as foreground', () {
      expect(AppForegroundState().isForeground, isTrue);
    });

    test('uses the supplied initial lifecycle state', () {
      expect(
        AppForegroundState(initialState: AppLifecycleState.paused).isForeground,
        isFalse,
      );
      expect(
        AppForegroundState(initialState: AppLifecycleState.resumed).isForeground,
        isTrue,
      );
    });

    test('only resumed state permits camera work', () {
      final state = AppForegroundState();
      for (final inactive in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
      ]) {
        state.update(inactive);
        expect(state.isForeground, isFalse, reason: '$inactive must block camera work');
      }
      state.update(AppLifecycleState.resumed);
      expect(state.isForeground, isTrue);
    });
  });
}
