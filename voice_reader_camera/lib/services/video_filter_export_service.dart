import 'package:flutter/services.dart';

import '../models/reader_settings.dart';

class VideoFilterExportService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/video_filter');

  Future<void> applyFilter({
    required String inputPath,
    required String outputPath,
    required CameraFilterPreset preset,
  }) async {
    if (preset == CameraFilterPreset.none) return;

    await _channel.invokeMethod<void>('applyFilter', {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'preset': preset.name,
    });
  }
}
