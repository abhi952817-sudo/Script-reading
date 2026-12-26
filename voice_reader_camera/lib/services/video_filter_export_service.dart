import 'package:flutter/services.dart';

import '../models/reader_settings.dart';

class VideoFilterExportService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/video_filter');

  Future<String> applyCaptureProfile({
    required String inputPath,
    required String outputPath,
    required CameraFilterPreset preset,
    required CameraAspectRatio aspectRatio,
    required CameraCropMode cropMode,
  }) async {
    if (preset == CameraFilterPreset.none && aspectRatio == CameraAspectRatio.source) {
      return inputPath;
    }
    final exportedPath = await _channel.invokeMethod<String>('applyCaptureProfile', {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'preset': preset.name,
      'aspectRatio': aspectRatio.ratio,
      'cropMode': cropMode.name,
    });
    if (exportedPath != outputPath) {
      throw StateError('Native capture-profile export did not confirm the expected output file');
    }
    return exportedPath!;
  }

  Future<String> applyPhotoFrame({
    required String inputPath,
    required String outputPath,
    required CameraAspectRatio aspectRatio,
    required CameraCropMode cropMode,
  }) async {
    if (aspectRatio == CameraAspectRatio.source) return inputPath;
    final exportedPath = await _channel.invokeMethod<String>('applyPhotoFrame', {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'aspectRatio': aspectRatio.ratio,
      'cropMode': cropMode.name,
    });
    if (exportedPath != outputPath) {
      throw StateError(
        'Native photo-frame export did not confirm the expected output file',
      );
    }
    return exportedPath!;
  }

  Future<String> applyFilter({
    required String inputPath,
    required String outputPath,
    required CameraFilterPreset preset,
  }) => applyCaptureProfile(
    inputPath: inputPath,
    outputPath: outputPath,
    preset: preset,
    aspectRatio: CameraAspectRatio.source,
    cropMode: CameraCropMode.fit,
  );
}
