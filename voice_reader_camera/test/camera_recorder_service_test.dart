import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/camera_recorder_service.dart';
import 'package:voice_reader_camera/services/recording_file_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const photoChannel = MethodChannel('com.voicereader/video_filter');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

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

    test('throws instead of silently skipping when the camera controller is uninitialized', () async {
      final store = RecordingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 123457,
      );
      final service = CameraRecorderService.forTesting(
        controller: _FakeCameraController(
          '${root.path}/uninitialized-camera.mp4',
          initialized: false,
        ),
        isRecordingVideo: false,
        enableAudio: true,
        recordingFileStore: store,
      );

      await expectLater(
        service.startVideoRecording(),
        throwsA(isA<StateError>()),
      );
      expect(service.isRecordingVideo, isFalse);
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

    test('preserves the first capture orientation across a rotated segment restart',
        () async {
      final source = File('${root.path}/camera-orientation-source.mp4');
      await source.writeAsBytes([1, 2, 3, 4]);
      final store = RecordingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 654321,
      );
      final camera = _FakeCameraController(source.path);
      final service = CameraRecorderService.forTesting(
        controller: camera,
        isRecordingVideo: false,
        enableAudio: true,
        recordingFileStore: store,
      );

      await service.startVideoRecording();
      expect(camera.lockRequests, [DeviceOrientation.portraitUp]);

      camera.deviceOrientation = DeviceOrientation.portraitDown;
      await service.stopVideoRecordingSegment(
        segmentDirectoryPath: '${root.path}/segments',
      );
      expect(service.isRecordingVideo, isFalse);

      camera.deviceOrientation = DeviceOrientation.landscapeLeft;
      await service.startVideoRecording();

      expect(
        camera.lockRequests,
        [DeviceOrientation.portraitUp, DeviceOrientation.portraitUp],
      );

      await service.stopVideoRecording();
    });
  });
  group('CameraRecorderService photo frame output', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp(
        'camera-photo-frame-test-',
      );
    });

    tearDown(() async {
      messenger.setMockMethodCallHandler(photoChannel, null);
      if (await root.exists()) await root.delete(recursive: true);
    });

    test('applies selected aspect ratio before saving the photo', () async {
      final store = RecordingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 987654,
      );
      final service = CameraRecorderService.forTesting(
        controller: _FakeCameraController('${root.path}/camera-source.jpg'),
        isRecordingVideo: false,
        enableAudio: false,
        recordingFileStore: store,
      );
      MethodCall? received;
      messenger.setMockMethodCallHandler(photoChannel, (call) async {
        received = call;
        final arguments = Map<Object?, Object?>.from(call.arguments as Map);
        final output = File(arguments['outputPath'] as String);
        await output.writeAsBytes([5, 6, 7, 8]);
        return output.path;
      });

      final savedPath = await service.takePhoto(
        aspectRatio: CameraAspectRatio.portrait9x16,
        cropMode: CameraCropMode.fill,
      );

      expect(received?.method, 'applyPhotoFrame');
      expect(received?.arguments, {
        'inputPath': '${root.path}/camera-source.jpg',
        'outputPath': '${root.path}/recordings/.processing/photo_frame_987654.jpg',
        'aspectRatio': 9 / 16,
        'cropMode': 'fill',
      });
      expect(await File(savedPath).readAsBytes(), [5, 6, 7, 8]);
      expect(service.lastPhotoProcessingWarning, isNull);
    });

    test('saves the original photo if the processing directory cannot be created', () async {
      final store = _FailingProcessingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 987656,
      );
      final service = CameraRecorderService.forTesting(
        controller: _FakeCameraController('${root.path}/camera-source.jpg'),
        isRecordingVideo: false,
        enableAudio: false,
        recordingFileStore: store,
      );

      final savedPath = await service.takePhoto(
        aspectRatio: CameraAspectRatio.square1x1,
        cropMode: CameraCropMode.fit,
      );

      expect(await File(savedPath).readAsBytes(), [1, 2, 3, 4]);
      expect(
        service.lastPhotoProcessingWarning,
        contains('original photo was saved instead'),
      );
    });

    test('saves the original photo with a warning if frame export fails', () async {
      final store = RecordingFileStore(
        documentsDirectoryProvider: () async => root,
        timestampProvider: () => 987655,
      );
      final service = CameraRecorderService.forTesting(
        controller: _FakeCameraController('${root.path}/camera-source.jpg'),
        isRecordingVideo: false,
        enableAudio: false,
        recordingFileStore: store,
      );
      messenger.setMockMethodCallHandler(photoChannel, (call) async {
        throw PlatformException(
          code: 'PHOTO_FRAME_FAILED',
          message: 'native processing unavailable',
        );
      });

      final savedPath = await service.takePhoto(
        aspectRatio: CameraAspectRatio.square1x1,
        cropMode: CameraCropMode.fit,
      );

      expect(await File(savedPath).readAsBytes(), [1, 2, 3, 4]);
      expect(
        service.lastPhotoProcessingWarning,
        contains('original photo was saved instead'),
      );
    });
  });

}

class _FailingProcessingFileStore extends RecordingFileStore {
  _FailingProcessingFileStore({
    required super.documentsDirectoryProvider,
    required super.timestampProvider,
  });

  @override
  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    throw const FileSystemException('processing directory unavailable');
  }
}

class _FakeCameraController extends Fake implements CameraController {
  _FakeCameraController(this.sourcePath, {this.initialized = true});

  final bool initialized;

  final String sourcePath;
  DeviceOrientation deviceOrientation = DeviceOrientation.portraitUp;
  final List<DeviceOrientation> lockRequests = [];
  int unlockCalls = 0;

  @override
  Future<XFile> takePicture() async {
    await File(sourcePath).writeAsBytes([1, 2, 3, 4]);
    return XFile(sourcePath);
  }

  static const _description = CameraDescription(
    name: 'test-camera',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 0,
    lensType: CameraLensType.ultraWide,
  );

  @override
  CameraValue get value => CameraValue.uninitialized(_description).copyWith(
        isInitialized: initialized,
        deviceOrientation: deviceOrientation,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #stopVideoRecording) {
      return Future<XFile>.value(XFile(sourcePath));
    }
    if (invocation.memberName == #lockCaptureOrientation) {
      final orientation = invocation.positionalArguments.isEmpty
          ? DeviceOrientation.portraitUp
          : invocation.positionalArguments.first as DeviceOrientation;
      lockRequests.add(orientation);
      return Future<void>.value();
    }
    if (invocation.memberName == #unlockCaptureOrientation) {
      unlockCalls++;
      return Future<void>.value();
    }
    if (invocation.memberName == #startVideoRecording) {
      return File(sourcePath).writeAsBytes([1, 2, 3, 4]).then<void>((_) {});
    }
    return super.noSuchMethod(invocation);
  }
}
