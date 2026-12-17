import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/camera_filter_preset_queue.dart';

void main() {
  group('CameraFilterPresetQueue', () {
    test('runs rapid filter changes sequentially in request order', () async {
      final queue = CameraFilterPresetQueue();
      final firstGate = Completer<void>();
      final events = <String>[];

      final first = queue.enqueue(() async {
        events.add('first-start');
        await firstGate.future;
        events.add('first-finish');
      });
      final second = queue.enqueue(() async {
        events.add('second');
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['first-start']);
      firstGate.complete();
      await Future.wait([first, second]);

      expect(events, ['first-start', 'first-finish', 'second']);
    });

    test('continues processing after a failed filter change', () async {
      final queue = CameraFilterPresetQueue();
      var nextChangeRan = false;

      final failed = queue.enqueue(() async {
        throw StateError('simulated filter failure');
      });
      await expectLater(failed, throwsA(isA<StateError>()));

      await queue.enqueue(() async {
        nextChangeRan = true;
      });

      expect(nextChangeRan, isTrue);
    });
  });
}
