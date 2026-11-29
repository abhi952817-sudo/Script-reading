import 'package:flutter/services.dart';

import '../models/reader_settings.dart';

class VideoFilterExportService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/video_filter');

  Future<String> applyFilter({
    required String inputPath,
    required String outputPath,
    required CameraFilterPreset preset,
  }) async {
    if (preset == CameraFilterPreset.none) return outputPath;

    final exportedPath = await _channel.invokeMethod<String>('applyFilter', {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'preset': preset.name,
    });
    if (exportedPath != outputPath) {
      throw StateError('Native video filter export did not confirm the expected output file');
    }
    return exportedPath!;
  }
}
