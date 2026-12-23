import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/services.dart';

class LiveVideoSegment {
  const LiveVideoSegment({
    required this.path,
    required this.startMs,
    required this.endMs,
    required this.committed,
  });

  final String path;
  final int startMs;
  final int endMs;
  final bool committed;

  Map<String, Object> toMap() => <String, Object>{
        'path': path,
        'startMs': startMs,
        'endMs': endMs,
        'committed': committed,
      };

  factory LiveVideoSegment.fromMap(Map<dynamic, dynamic> map) {
    final path = map['path']?.toString();
    final start = (map['startMs'] as num?)?.toInt();
    final end = (map['endMs'] as num?)?.toInt();
    if (path == null || path.isEmpty || start == null || end == null ||
        start < 0 || end <= start) {
      throw FormatException('Android returned invalid rolling video segment metadata.');
    }
    return LiveVideoSegment(
      path: path,
      startMs: start,
      endMs: end,
      committed: map['committed'] == true,
    );
  }
}

class LiveCamera2Capabilities {
  const LiveCamera2Capabilities({
    required this.textureId,
    required this.width,
    required this.height,
    required this.minimumZoom,
    required this.maximumZoom,
    required this.minimumExposure,
    required this.maximumExposure,
    required this.exposureStep,
    required this.hasFlash,
    required this.rotationDegrees,
    required this.isFrontFacing,
    required this.videoStartElapsedRealtimeNanos,
  });

  final int textureId;
  final int width;
  final int height;
  final double minimumZoom;
  final double maximumZoom;
  final double minimumExposure;
  final double maximumExposure;
  final double exposureStep;
  final bool hasFlash;
  final int rotationDegrees;
  final bool isFrontFacing;
  final int videoStartElapsedRealtimeNanos;

  bool get swapsPreviewAxes => rotationDegrees == 90 || rotationDegrees == 270;
  double get aspectRatio {
    if (width <= 0 || height <= 0) return 16 / 9;
    return swapsPreviewAxes ? height / width : width / height;
  }
  bool get supportsZoom => maximumZoom > minimumZoom;
  bool get supportsExposure =>
      maximumExposure > minimumExposure && exposureStep > 0;

  /// Maps a tap in the rotated Flutter preview back into sensor-normalized
  /// coordinates expected by Camera2 metering regions.
  Offset sensorPointForPreview(Offset point) {
    if (!point.dx.isFinite || !point.dy.isFinite ||
        point.dx < 0 || point.dx > 1 || point.dy < 0 || point.dy > 1) {
      throw ArgumentError.value(point, 'point', 'Preview point must be normalized.');
    }
    switch ((rotationDegrees % 360 + 360) % 360) {
      case 90:
        return Offset(point.dy, 1 - point.dx);
      case 180:
        return Offset(1 - point.dx, 1 - point.dy);
      case 270:
        return Offset(1 - point.dy, point.dx);
      default:
        return point;
    }
  }
}

class LiveCamera2RecordingResult {
  const LiveCamera2RecordingResult({
    required this.videoStartElapsedRealtimeNanos,
    required this.durationMs,
    required this.segments,
    required this.totalSegmentCount,
    required this.deletedSegmentCount,
    required this.retainedOriginal,
    this.recordingError,
  });

  final int videoStartElapsedRealtimeNanos;
  final int durationMs;
  final List<LiveVideoSegment> segments;
  final int totalSegmentCount;
  final int deletedSegmentCount;
  final bool retainedOriginal;
  final String? recordingError;
}

/// Native Camera2 + MediaCodec disk-backed segment recorder used only for
/// Strict Live Matched Clips. Normal Video continues to use the CameraX service.
class LiveCamera2RecordingService {
  static const MethodChannel _methodChannel =
      MethodChannel('com.voicereader/live_camera2');
  static const EventChannel _eventChannel =
      EventChannel('com.voicereader/live_camera2_events');

  StreamSubscription<dynamic>? _events;
  LiveCamera2Capabilities? _capabilities;
  bool _active = false;
  bool _storageCritical = false;
  String? _lastError;
  void Function(String message, bool critical)? onStorageEvent;

  bool get isActive => _active;
  bool get storageCritical => _storageCritical;
  String? get lastError => _lastError;
  LiveCamera2Capabilities? get capabilities => _capabilities;
  int? get textureId => _capabilities?.textureId;

  Future<Map<String, dynamic>?> _startNativeRecordingWithCleanupRetry({
    required bool useFrontCamera,
    required String segmentsDirectory,
    required bool retainOriginal,
    required int ringBufferMs,
  }) async {
    const maxAttempts = 100;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        return await _methodChannel.invokeMapMethod<String, dynamic>(
          'startRecording',
          <String, Object>{
            'useFrontCamera': useFrontCamera,
            'segmentsDirectory': segmentsDirectory,
            'retainOriginal': retainOriginal,
            'ringBufferMs': ringBufferMs,
          },
        );
      } on PlatformException catch (error) {
        if (error.code != 'CAMERA2_CLEANUP_PENDING' ||
            attempt == maxAttempts - 1) {
          rethrow;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    throw StateError('Camera2 cleanup did not finish in time to restart.');
  }

  Future<LiveCamera2Capabilities> startRecording({
    required bool useFrontCamera,
    required String segmentsDirectory,
    required bool retainOriginal,
    int ringBufferMs = 20000,
  }) async {
    if (_active) throw StateError('The native Camera2 recorder is already active.');
    if (segmentsDirectory.trim().isEmpty) {
      throw ArgumentError('A private segment directory is required.');
    }
    if (ringBufferMs < 10000 || ringBufferMs > 60000) {
      throw RangeError.range(ringBufferMs, 10000, 60000, 'ringBufferMs');
    }

    _lastError = null;
    _storageCritical = false;
    await _events?.cancel();
    _events = _eventChannel.receiveBroadcastStream().listen(
      _handleEvent,
      onError: (Object error) {
        _lastError = 'Camera2 event stream failed: $error';
      },
    );

    try {
      final data = await _startNativeRecordingWithCleanupRetry(
        useFrontCamera: useFrontCamera,
        segmentsDirectory: segmentsDirectory,
        retainOriginal: retainOriginal,
        ringBufferMs: ringBufferMs,
      );
      if (data == null) {
        throw StateError('Android did not return Camera2 recording capabilities.');
      }
      final textureId = (data['textureId'] as num?)?.toInt();
      final width = (data['width'] as num?)?.toInt();
      final height = (data['height'] as num?)?.toInt();
      final startNanos =
          (data['videoStartElapsedRealtimeNanos'] as num?)?.toInt();
      if (textureId == null || textureId < 0 ||
          width == null || width <= 0 ||
          height == null || height <= 0 ||
          startNanos == null || startNanos <= 0) {
        throw FormatException('Camera2 returned incomplete preview or recording metadata.');
      }
      final capabilities = LiveCamera2Capabilities(
        textureId: textureId,
        width: width,
        height: height,
        minimumZoom: (data['minimumZoom'] as num?)?.toDouble() ?? 1,
        maximumZoom: (data['maximumZoom'] as num?)?.toDouble() ?? 1,
        minimumExposure: (data['minimumExposure'] as num?)?.toDouble() ?? 0,
        maximumExposure: (data['maximumExposure'] as num?)?.toDouble() ?? 0,
        exposureStep: (data['exposureStep'] as num?)?.toDouble() ?? 0,
        hasFlash: data['hasFlash'] == true,
        rotationDegrees: (data['rotationDegrees'] as num?)?.toInt() ?? 0,
        isFrontFacing: data['isFrontFacing'] == true,
        videoStartElapsedRealtimeNanos: startNanos,
      );
      _capabilities = capabilities;
      _active = true;
      return capabilities;
    } catch (_) {
      _active = false;
      _capabilities = null;
      await _events?.cancel();
      _events = null;
      rethrow;
    }
  }

  void _handleEvent(dynamic event) {
    if (event is! Map) return;
    final type = event['type']?.toString() ?? '';
    if (type == 'storageWarning') {
      final message = event['message']?.toString() ?? 'Camera2 recording storage is low.';
      onStorageEvent?.call(message, false);
    } else if (type == 'storageCritical' ||
        type == 'cameraError' ||
        type == 'segmentError' ||
        type == 'encoderError') {
      _lastError = event['message']?.toString() ?? 'Native Camera2 recording failed.';
      _storageCritical = true;
      onStorageEvent?.call(_lastError!, true);
    }
  }

  /// Switches the active native Camera2 lens without stopping the shared
  /// encoder or resetting the strict recording timeline.
  Future<LiveCamera2Capabilities> switchCameraLens({
    required bool useFrontCamera,
  }) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    final data = await _methodChannel.invokeMapMethod<String, dynamic>(
      'switchCameraLens',
      <String, Object>{'useFrontCamera': useFrontCamera},
    );
    if (data == null) {
      throw StateError('Camera2 did not confirm the requested lens switch.');
    }
    final textureId = (data['textureId'] as num?)?.toInt();
    final width = (data['width'] as num?)?.toInt();
    final height = (data['height'] as num?)?.toInt();
    final startNanos =
        (data['videoStartElapsedRealtimeNanos'] as num?)?.toInt();
    if (textureId == null || textureId < 0 ||
        width == null || width <= 0 ||
        height == null || height <= 0 ||
        startNanos == null || startNanos <= 0) {
      throw FormatException('Camera2 returned incomplete lens-switch metadata.');
    }
    final capabilities = LiveCamera2Capabilities(
      textureId: textureId,
      width: width,
      height: height,
      minimumZoom: (data['minimumZoom'] as num?)?.toDouble() ?? 1,
      maximumZoom: (data['maximumZoom'] as num?)?.toDouble() ?? 1,
      minimumExposure: (data['minimumExposure'] as num?)?.toDouble() ?? 0,
      maximumExposure: (data['maximumExposure'] as num?)?.toDouble() ?? 0,
      exposureStep: (data['exposureStep'] as num?)?.toDouble() ?? 0,
      hasFlash: data['hasFlash'] == true,
      rotationDegrees: (data['rotationDegrees'] as num?)?.toInt() ?? 0,
      isFrontFacing: data['isFrontFacing'] == true,
      videoStartElapsedRealtimeNanos: startNanos,
    );
    if (capabilities.isFrontFacing != useFrontCamera) {
      throw FormatException('Camera2 did not activate the requested lens.');
    }
    _capabilities = capabilities;
    return capabilities;
  }

  Future<void> pinPendingWindow({
    required String id,
    required int startMs,
    required int endMs,
  }) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (id.isEmpty || startMs < 0 || endMs <= startMs) {
      throw ArgumentError('Pending clip window identity or timing is invalid.');
    }
    await _methodChannel.invokeMethod<void>(
      'pinPendingWindow',
      <String, Object>{'id': id, 'startMs': startMs, 'endMs': endMs},
    );
  }

  Future<void> acceptWindow({
    required String id,
    required int startMs,
    required int endMs,
  }) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (id.isEmpty || startMs < 0 || endMs <= startMs) {
      throw ArgumentError('Accepted clip window identity or timing is invalid.');
    }
    await _methodChannel.invokeMethod<void>(
      'acceptWindow',
      <String, Object>{'id': id, 'startMs': startMs, 'endMs': endMs},
    );
  }

  Future<void> releasePendingWindow({required String id}) async {
    if (!_active || id.isEmpty) return;
    await _methodChannel.invokeMethod<void>(
      'releasePendingWindow',
      <String, Object>{'id': id},
    );
  }

  /// Compatibility entry point for callers that already know a window is accepted.
  Future<void> commitWindow({
    required int startMs,
    required int endMs,
  }) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (startMs < 0 || endMs <= startMs) {
      throw ArgumentError('Accepted clip window is invalid.');
    }
    await acceptWindow(
      id: 'legacy-$startMs-$endMs',
      startMs: startMs,
      endMs: endMs,
    );
  }

  Future<void> setZoomLevel(double level) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (!level.isFinite) throw ArgumentError.value(level, 'level');
    await _methodChannel.invokeMethod<void>(
      'setZoomLevel',
      <String, Object>{'level': level},
    );
  }

  Future<void> setExposureOffset(double ev) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (!ev.isFinite) throw ArgumentError.value(ev, 'ev');
    await _methodChannel.invokeMethod<void>(
      'setExposureOffset',
      <String, Object>{'ev': ev},
    );
  }

  Future<void> focusAndExposeAt(Offset point) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    if (!point.dx.isFinite || !point.dy.isFinite ||
        point.dx < 0 || point.dx > 1 || point.dy < 0 || point.dy > 1) {
      throw ArgumentError.value(point, 'point', 'Metering point must be normalized.');
    }
    final sensorPoint = _capabilities!.sensorPointForPreview(point);
    await _methodChannel.invokeMethod<void>(
      'focusAndExposeAt',
      <String, Object>{'x': sensorPoint.dx, 'y': sensorPoint.dy},
    );
  }

  Future<void> setTorchEnabled(bool enabled) async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    await _methodChannel.invokeMethod<void>(
      'setTorchEnabled',
      <String, Object>{'enabled': enabled},
    );
  }

  Future<LiveCamera2RecordingResult> stopRecording() async {
    if (!_active) throw StateError('Camera2 recording is not active.');
    final data = await _methodChannel.invokeMapMethod<String, dynamic>('stopRecording');
    if (data == null) throw StateError('Camera2 did not return finalized video segments.');
    _active = false;

    final start = (data['videoStartElapsedRealtimeNanos'] as num?)?.toInt();
    final duration = (data['durationMs'] as num?)?.toInt();
    final rawSegments = data['segments'];
    if (start == null || start <= 0 || duration == null || duration <= 0 ||
        rawSegments is! List) {
      throw FormatException('Camera2 returned incomplete final segment metadata.');
    }
    final segments = rawSegments
        .whereType<Map>()
        .map(LiveVideoSegment.fromMap)
        .toList(growable: false);
    if (segments.isEmpty) {
      throw StateError('No finalized video segments remain in the rolling buffer.');
    }
    for (var i = 1; i < segments.length; i++) {
      if (segments[i].startMs < segments[i - 1].startMs) {
        throw StateError('Camera2 returned video segments out of chronological order.');
      }
    }

    final result = LiveCamera2RecordingResult(
      videoStartElapsedRealtimeNanos: start,
      durationMs: duration,
      segments: List.unmodifiable(segments),
      totalSegmentCount: (data['totalSegmentCount'] as num?)?.toInt() ?? segments.length,
      deletedSegmentCount: (data['deletedSegmentCount'] as num?)?.toInt() ?? 0,
      retainedOriginal: data['retainedOriginal'] == true,
      recordingError: data['recordingError']?.toString() ?? _lastError,
    );
    await _releasePreviewState();
    return result;
  }

  Future<void> _releasePreviewState() async {
    _capabilities = null;
    await _events?.cancel();
    _events = null;
  }

  Future<void> dispose() async {
    if (_active) {
      try {
        await stopRecording();
      } catch (_) {
        try {
          await _methodChannel.invokeMethod<void>('abortRecording');
        } catch (_) {}
        _active = false;
        _capabilities = null;
      }
    }
    await _releasePreviewState();
  }
}
