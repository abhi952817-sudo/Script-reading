import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/models/reader_settings.dart';
import 'package:voice_reader_camera/services/video_filter_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.voicereader/video_filter');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('does not invoke native processing for Original source output', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called = true;
      return null;
    });

    await VideoFilterExportService().applyFilter(
      inputPath: '/tmp/input.mp4',
      outputPath: '/tmp/output.mp4',
      preset: CameraFilterPreset.none,
    );

    expect(called, isFalse);
  });

  test('sends preset, source ratio and crop mode to Android capture-profile exporter', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return '/private/filtered.mp4';
    });

    final output = await VideoFilterExportService().applyFilter(
      inputPath: '/private/recording.mp4',
      outputPath: '/private/filtered.mp4',
      preset: CameraFilterPreset.warm,
    );

    expect(output, '/private/filtered.mp4');
    expect(received?.method, 'applyCaptureProfile');
    expect(received?.arguments, {
      'inputPath': '/private/recording.mp4',
      'outputPath': '/private/filtered.mp4',
      'preset': 'warm',
      'aspectRatio': null,
      'cropMode': 'fit',
    });
  });

  test('exports an aspect-ratio-only profile with no color filter', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return '/private/square.mp4';
    });

    final output = await VideoFilterExportService().applyCaptureProfile(
      inputPath: '/private/source.mp4',
      outputPath: '/private/square.mp4',
      preset: CameraFilterPreset.none,
      aspectRatio: CameraAspectRatio.square1x1,
      cropMode: CameraCropMode.fill,
    );

    expect(output, '/private/square.mp4');
    expect(received?.method, 'applyCaptureProfile');
    expect(received?.arguments, {
      'inputPath': '/private/source.mp4',
      'outputPath': '/private/square.mp4',
      'preset': 'none',
      'aspectRatio': 1.0,
      'cropMode': 'fill',
    });
  });

  test('surfaces native export errors to the caller', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'EXPORT_FAILED', message: 'codec unavailable');
    });

    expect(
      () => VideoFilterExportService().applyFilter(
        inputPath: '/private/recording.mp4',
        outputPath: '/private/filtered.mp4',
        preset: CameraFilterPreset.mono,
      ),
      throwsA(isA<PlatformException>()),
    );
  });
  test('sends selected frame ratio and Fit/Fill to still-photo exporter', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return '/private/photo-frame.jpg';
    });

    final output = await VideoFilterExportService().applyPhotoFrame(
      inputPath: '/private/source.jpg',
      outputPath: '/private/photo-frame.jpg',
      aspectRatio: CameraAspectRatio.portrait9x16,
      cropMode: CameraCropMode.fill,
    );

    expect(output, '/private/photo-frame.jpg');
    expect(received?.method, 'applyPhotoFrame');
    expect(received?.arguments, {
      'inputPath': '/private/source.jpg',
      'outputPath': '/private/photo-frame.jpg',
      'aspectRatio': 9 / 16,
      'cropMode': 'fill',
    });
  });

  test('does not process still photos in Original mode', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called = true;
      return null;
    });

    final output = await VideoFilterExportService().applyPhotoFrame(
      inputPath: '/private/source.jpg',
      outputPath: '/private/unused.jpg',
      aspectRatio: CameraAspectRatio.source,
      cropMode: CameraCropMode.fit,
    );

    expect(output, '/private/source.jpg');
    expect(called, isFalse);
  });


}
