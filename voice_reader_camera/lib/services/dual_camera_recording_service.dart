import 'dart:async';

import 'package:flutter/services.dart';

enum DualCameraLayout {
  split('split'),
  pictureInPicture('pip');

  const DualCameraLayout(this.channelValue);

  final String channelValue;
}

class DualCameraPreview {
  const DualCameraPreview({
    required this.textureId,
    required this.width,
    required this.height,
    required this.frontCameraId,
    required this.backCameraId,
    required this.frontStreamWidth,
    required this.frontStreamHeight,
    required this.backStreamWidth,
    required this.backStreamHeight,
    required this.layout,
    required this.hasAudio,
    required this.videoStartElapsedRealtimeNanos,
  });

  final int textureId;
  final int width;
  final int height;
  final String frontCameraId;
  final String backCameraId;
  final int frontStreamWidth;
  final int frontStreamHeight;
  final int backStreamWidth;
  final int backStreamHeight;
  final DualCameraLayout layout;
  final bool hasAudio;
  final int videoStartElapsedRealtimeNanos;

  factory DualCameraPreview.fromMap(Map<Object?, Object?> map) {
    int requiredInt(String key) {
      final value = map[key];
      if (value is! num || value.toInt() < 0) {
        throw FormatException('Native dual-camera response has an invalid $key.');
      }
      return value.toInt();
    }

    String requiredString(String key) {
      final value = map[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('Native dual-camera response has an invalid $key.');
      }
      return value;
    }

    final rawLayout = map['layout'];
    final layout = DualCameraLayout.values.where(
      (value) => value.channelValue == rawLayout,
    );
    if (layout.isEmpty) {
      throw const FormatException('Native dual-camera response has an unknown layout.');
    }

    final hasAudio = map['hasAudio'] == true;

    return DualCameraPreview(
      textureId: requiredInt('textureId'),
      width: requiredInt('width'),
      height: requiredInt('height'),
      frontCameraId: requiredString('frontCameraId'),
      backCameraId: requiredString('backCameraId'),
      frontStreamWidth: requiredInt('frontStreamWidth'),
      frontStreamHeight: requiredInt('frontStreamHeight'),
      backStreamWidth: requiredInt('backStreamWidth'),
      backStreamHeight: requiredInt('backStreamHeight'),
      layout: layout.first,
      hasAudio: hasAudio,
      videoStartElapsedRealtimeNanos:
          requiredInt('videoStartElapsedRealtimeNanos'),
    );
  }
}

class DualCameraRecordingResult {
  const DualCameraRecordingResult({
    required this.path,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.frameCount,
    required this.layout,
    required this.hasAudio,
  });

  final String path;
  final int durationMs;
  final int width;
  final int height;
  final int frameCount;
  final DualCameraLayout layout;
  final bool hasAudio;

  factory DualCameraRecordingResult.fromMap(Map<Object?, Object?> map) {
    final path = map['path'];
    final rawLayout = map['layout'];
    final layout = DualCameraLayout.values.where(
      (value) => value.channelValue == rawLayout,
    );
    int number(String key) {
      final value = map[key];
      if (value is! num || value.toInt() < 0) {
        throw FormatException('Native dual-camera result has an invalid $key.');
      }
      return value.toInt();
    }

    if (path is! String || path.isEmpty || layout.isEmpty) {
      throw const FormatException('Native dual-camera result is incomplete.');
    }
    return DualCameraRecordingResult(
      path: path,
      durationMs: number('durationMs'),
      width: number('width'),
      height: number('height'),
      frameCount: number('frameCount'),
      layout: layout.first,
      hasAudio: map['hasAudio'] == true,
    );
  }
}

/// Flutter bridge for the one native owner that opens both cameras and composes
/// them through one EGL pipeline into one MP4 video track.
class DualCameraRecordingService {
  static const MethodChannel _methodChannel =
      MethodChannel('com.voicereader/dual_camera');
  static const EventChannel _eventChannel =
      EventChannel('com.voicereader/dual_camera_events');

  bool _active = false;
  bool _paused = false;
  Map<Object?, Object?>? _lastStopEvent;

  bool get isActive => _active;
  bool get isPaused => _paused;

  /// Retains the native stop result to close a race with a simultaneous Stop tap.
  Map<Object?, Object?>? get lastStopEvent => _lastStopEvent;

  Stream<Map<Object?, Object?>> get events =>
      _eventChannel.receiveBroadcastStream().where((event) => event is Map).map(
            (event) {
              final value = Map<Object?, Object?>.from(event as Map);
              if (value['type'] == 'stopped') {
                _lastStopEvent = Map<Object?, Object?>.unmodifiable(value);
                _active = false;
                _paused = false;
              }
              return value;
            },
          );

  Future<DualCameraPreview> startRecording({
    required String outputPath,
    DualCameraLayout layout = DualCameraLayout.split,
    double aspectRatio = 16 / 9,
    String cropMode = 'fit',
    double pipScale = 0.34,
    double pipHorizontalPosition = 0.98,
    double pipVerticalPosition = 0.98,
  }) async {
    if (_active) {
      throw StateError('A dual-camera recording is already active.');
    }
    if (outputPath.trim().isEmpty) {
      throw ArgumentError.value(outputPath, 'outputPath', 'Must not be empty.');
    }

    _lastStopEvent = null;
    final data = await _methodChannel.invokeMapMethod<String, dynamic>(
      'startRecording',
      <String, Object>{
        'outputPath': outputPath,
        'layout': layout.channelValue,
        'aspectRatio': aspectRatio,
        'cropMode': cropMode,
        'pipScale': pipScale,
        'pipX': pipHorizontalPosition,
        'pipY': pipVerticalPosition,
      },
    );
    if (data == null) {
      throw StateError('Android did not return a dual-camera preview texture.');
    }
    final preview = DualCameraPreview.fromMap(data);
    _active = true;
    _paused = false;
    return preview;
  }

  Future<void> pauseRecording() async {
    if (!_active || _paused) {
      throw StateError('The dual-camera recording is not currently running.');
    }
    await _methodChannel.invokeMethod<void>('pauseRecording');
    _paused = true;
  }

  Future<void> resumeRecording() async {
    if (!_active || !_paused) {
      throw StateError('The dual-camera recording is not currently paused.');
    }
    await _methodChannel.invokeMethod<void>('resumeRecording');
    _paused = false;
  }

  Future<DualCameraRecordingResult> stopRecording() async {
    if (!_active) {
      throw StateError('No dual-camera recording is active.');
    }
    final data = await _methodChannel.invokeMapMethod<String, dynamic>(
      'stopRecording',
    );
    if (data == null) {
      throw StateError('Android did not return a finalized dual-camera MP4.');
    }
    final result = DualCameraRecordingResult.fromMap(data);
    _lastStopEvent = null;
    _active = false;
    _paused = false;
    return result;
  }

  Future<void> close() async {
    await _methodChannel.invokeMethod<void>('close');
    _active = false;
    _paused = false;
  }
}
