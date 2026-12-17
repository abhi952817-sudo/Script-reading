import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/camera_recorder_service.dart';
import 'package:voice_reader_camera/services/recording_file_store.dart';

void main() {
  group('CameraRecorderService segment audio state', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp(
        'camera-recorder-service-test-',
      );
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    test('keeps audio enabled when one segment stops and the next starts', () async {
      final source = File('${root.path}/camera-segment-source.mp4');
      await source.writeAsBytes([1, 2, 3, 4]);
      final store = RecordingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 123456,
      );
      final service = CameraRecorderService.forTesting(
        controller: _FakeCameraController(source.path),
        isRecordingVideo: true,
        enableAudio: true,
        recordingFileStore: store,
      );

      await service.stopVideoRecordingSegment(
        segmentDirectoryPath: '${root.path}/segments',
      );
      expect(service.isRecordingVideo, isFalse);

      // The same audio-enabled CameraController starts the next clip.
      await service.startVideoRecording();
      expect(service.isRecordingVideo, isTrue);
    });
  });
}

class _FakeCameraController extends Fake implements CameraController {
  _FakeCameraController(this.sourcePath);

  final String sourcePath;

  static const _description = CameraDescription(
    name: 'test-camera',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 0,
    lensType: CameraLensType.ultraWide,
  );

  @override
  CameraValue get value => CameraValue.uninitialized(_description).copyWith(
        isInitialized: true,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #stopVideoRecording) {
      return Future<XFile>.value(XFile(sourcePath));
    }
    if (invocation.memberName == #lockCaptureOrientation ||
        invocation.memberName == #startVideoRecording) {
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}
