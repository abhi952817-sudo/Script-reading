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

  test('does not invoke native processing for Original', () async {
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

  test('sends selected preset and file paths to Android exporter', () async {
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
    expect(received?.method, 'applyFilter');
    expect(received?.arguments, {
      'inputPath': '/private/recording.mp4',
      'outputPath': '/private/filtered.mp4',
      'preset': 'warm',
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
}
