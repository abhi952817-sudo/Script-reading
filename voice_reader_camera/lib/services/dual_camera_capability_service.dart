import 'package:flutter/services.dart';

/// Device capability report for simultaneous front + rear camera operation.
///
/// A positive report means Android advertises a concurrent camera pair; it
/// does not mean the app's dual-camera capture/preview pipeline is implemented
/// or that every resolution/FPS combination can be opened together.
class DualCameraCapability {
  const DualCameraCapability({
    required this.supported,
    required this.apiLevel,
    required this.cameraCount,
    required this.frontCameraId,
    required this.backCameraId,
    required this.frontVideoSizes,
    required this.backVideoSizes,
    required this.reason,
    required this.captureImplemented,
  });

  final bool supported;
  final int apiLevel;
  final int cameraCount;
  final String? frontCameraId;
  final String? backCameraId;
  final List<CameraVideoSize> frontVideoSizes;
  final List<CameraVideoSize> backVideoSizes;
  final String reason;
  final bool captureImplemented;

  bool get canOfferDualCameraCapture =>
      supported && captureImplemented && frontCameraId != null && backCameraId != null;

  factory DualCameraCapability.fromMap(Map<Object?, Object?> map) {
    List<CameraVideoSize> sizes(Object? value) {
      if (value is! List) return const [];
      final parsed = <CameraVideoSize>[];
      for (final item in value.whereType<Map>()) {
        try {
          parsed.add(CameraVideoSize.fromMap(item));
        } on FormatException {
          // Ignore malformed individual size entries without discarding the
          // rest of a valid platform capability report.
        }
      }
      return List.unmodifiable(parsed);
    }

    final supported = map['supported'] == true;
    final frontId = map['frontCameraId']?.toString();
    final backId = map['backCameraId']?.toString();
    return DualCameraCapability(
      supported: supported && frontId != null && backId != null,
      apiLevel: (map['apiLevel'] as num?)?.toInt() ?? 0,
      cameraCount: (map['cameraCount'] as num?)?.toInt() ?? 0,
      frontCameraId: frontId,
      backCameraId: backId,
      frontVideoSizes: sizes(map['frontVideoSizes']),
      backVideoSizes: sizes(map['backVideoSizes']),
      reason: map['reason']?.toString() ?? 'Camera capability information is unavailable.',
      captureImplemented: map['captureImplemented'] == true,
    );
  }

  static const unsupported = DualCameraCapability(
    supported: false,
    apiLevel: 0,
    cameraCount: 0,
    frontCameraId: null,
    backCameraId: null,
    frontVideoSizes: [],
    backVideoSizes: [],
    reason: 'Concurrent camera capability has not been checked.',
    captureImplemented: false,
  );
}

class CameraVideoSize {
  const CameraVideoSize({required this.width, required this.height});

  final int width;
  final int height;

  factory CameraVideoSize.fromMap(Map<dynamic, dynamic> map) {
    final width = (map['width'] as num?)?.toInt();
    final height = (map['height'] as num?)?.toInt();
    if (width == null || height == null || width <= 0 || height <= 0) {
      throw const FormatException('Invalid concurrent-camera video size.');
    }
    return CameraVideoSize(width: width, height: height);
  }
}

class DualCameraCapabilityService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/camera_capabilities');

  Future<DualCameraCapability> inspect() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'inspectConcurrentCameras',
      );
      if (result == null) return DualCameraCapability.unsupported;
      return DualCameraCapability.fromMap(result);
    } on MissingPluginException {
      return DualCameraCapability.unsupported;
    } on PlatformException catch (error) {
      return DualCameraCapability(
        supported: false,
        apiLevel: 0,
        cameraCount: 0,
        frontCameraId: null,
        backCameraId: null,
        frontVideoSizes: const [],
        backVideoSizes: const [],
        reason: error.message ?? 'Android camera capability inspection failed.',
        captureImplemented: false,
      );
    }
  }
}
