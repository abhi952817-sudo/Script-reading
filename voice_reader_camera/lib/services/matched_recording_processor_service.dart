import 'dart:io';

import 'package:flutter/services.dart';

import '../models/reader_settings.dart';
import 'matched_clip_planner.dart';
import 'live_matched_recording_service.dart';
import 'live_camera2_recording_service.dart';
import 'recording_file_store.dart';
import 'video_filter_export_service.dart';

class MatchedRecordingExportResult {
  const MatchedRecordingExportResult({
    required this.acceptedLineCount,
    required this.rejectedAttemptCount,
    required this.pendingWordCount,
    required this.originalRetained,
    this.videoPath,
    this.audioPath,
    this.originalSourcePath,
    this.matchingComplete = true,
    this.matchingError,
  });

  final int acceptedLineCount;
  final int rejectedAttemptCount;
  final int pendingWordCount;
  final bool originalRetained;
  final String? videoPath;
  final String? audioPath;
  final String? originalSourcePath;
  final bool matchingComplete;
  final String? matchingError;
}

/// Orchestrates on-device recognition, the existing strict line matcher,
/// accepted-window planning, and synchronized Android media export.
class MatchedRecordingProcessorService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/matched_recording');
  final MatchedClipPlanner _clipPlanner = const MatchedClipPlanner();
  final RecordingFileStore _recordingFileStore = RecordingFileStore();
  final VideoFilterExportService _videoFilterExportService =
      VideoFilterExportService();

  /// Joins CameraX audio/video clips captured before and after live lens
  /// switches. Media3 normalizes each clip to the first clip's oriented frame
  /// size and preserves the audio track from every segment.
  ///
  /// Source segments are deleted only after the final MP4 (and optional filter
  /// export) has been verified.
  Future<String> mergeCameraXSegments({
    required List<String> segmentPaths,
    required String segmentDirectoryPath,
    required CameraFilterPreset filterPreset,
    List<CameraFilterPreset>? segmentFilterPresets,
    CameraAspectRatio aspectRatio = CameraAspectRatio.source,
    CameraCropMode cropMode = CameraCropMode.fit,
  }) async {
    if (segmentPaths.isEmpty) {
      throw ArgumentError('At least one completed camera segment is required.');
    }
    final segmentFiles = segmentPaths.map((path) => File(path)).toList(growable: false);
    for (final file in segmentFiles) {
      if (!await file.exists() || await file.length() <= 0) {
        throw FileSystemException('A camera switch segment is missing or empty.', file.path);
      }
    }

    final effectivePresets = segmentFilterPresets ??
        List<CameraFilterPreset>.filled(segmentPaths.length, filterPreset);
    if (effectivePresets.length != segmentPaths.length) {
      throw ArgumentError('Every camera segment must have exactly one filter preset.');
    }

    // Each recording segment keeps the filter that was active when it was
    // captured. Processing segments separately preserves mid-recording filter
    // changes instead of applying only the final selected preset to the whole
    // merged video.
    final mergePaths = <String>[];
    for (var index = 0; index < segmentPaths.length; index++) {
      final preset = effectivePresets[index];
      if (preset == CameraFilterPreset.none &&
          aspectRatio == CameraAspectRatio.source) {
        mergePaths.add(segmentPaths[index]);
        continue;
      }
      final processedPath =
          '$segmentDirectoryPath/filtered_segment_$index.mp4';
      await _videoFilterExportService.applyCaptureProfile(
        inputPath: segmentPaths[index],
        outputPath: processedPath,
        preset: preset,
        aspectRatio: aspectRatio,
        cropMode: cropMode,
      );
      final processed = File(processedPath);
      if (!await processed.exists() || await processed.length() <= 0) {
        throw StateError('Camera segment $index filter export produced no usable output.');
      }
      mergePaths.add(processedPath);
    }

    final outputPath = await _recordingFileStore.createOutputFilePath(
      prefix: 'camera_switch',
      extension: 'mp4',
    );
    final merged = await _channel.invokeMapMethod<String, dynamic>(
      'mergeCameraXSegments',
      <String, Object>{
        'segmentPaths': mergePaths,
        'outputPath': outputPath,
      },
    );
    if (merged == null || merged['status'] != 'success') {
      throw PlatformException(
        code: merged?['code'] as String? ?? 'CAMERA_SEGMENT_MERGE_FAILED',
        message: merged?['message'] as String? ??
            'CameraX clips could not be joined. All source segments were preserved.',
      );
    }

    final output = File(merged['outputPath'] as String? ?? outputPath);
    if (!await output.exists() || await output.length() <= 0) {
      throw StateError('Media3 reported completion without a usable merged recording.');
    }

    try {
      final directory = Directory(segmentDirectoryPath);
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException {
      // The verified final recording is durable; temporary cleanup is best effort.
    }
    return output.path;
  }

  /// Muxes the silent camera file with the separate AudioRecord source, then
  /// exports only the accepted live-matched windows. Inputs are deleted only
  /// after the synchronized A/V source has been verified.
  Future<MatchedRecordingExportResult> processLive({
    required List<LiveVideoSegment> videoSegments,
    required String segmentDirectoryPath,
    required String audioPath,
    required int audioOffsetUs,
    required LiveMatchedRecordingService liveSession,
    required int preRollMs,
    required int postRollMs,
    required bool retainOriginalRecording,
    required CameraFilterPreset filterPreset,
    CameraAspectRatio aspectRatio = CameraAspectRatio.source,
    CameraCropMode cropMode = CameraCropMode.fit,
  }) async {
    if (videoSegments.isEmpty) {
      throw StateError('The rolling camera buffer returned no video segments.');
    }
    final audioSource = File(audioPath);
    if (!await audioSource.exists() || await audioSource.length() <= 0) {
      throw FileSystemException('The live microphone source is missing or empty.', audioPath);
    }
    for (final segment in videoSegments) {
      final file = File(segment.path);
      if (!await file.exists() || await file.length() <= 0) {
        throw FileSystemException(
          'A pinned rolling video segment is missing or empty.',
          segment.path,
        );
      }
    }

    final sourcePath = await _recordingFileStore.createOutputFilePath(
      prefix: 'live_original',
      extension: 'mp4',
    );
    final merged = await _channel.invokeMapMethod<String, dynamic>(
      'mergeVideoSegmentsWithAudio',
      <String, Object>{
        'segments': videoSegments.map((segment) => segment.toMap()).toList(growable: false),
        'audioPath': audioPath,
        'outputPath': sourcePath,
        'audioOffsetUs': audioOffsetUs,
      },
    );
    if (merged == null || merged['status'] != 'success') {
      throw PlatformException(
        code: merged?['code'] as String? ?? 'LIVE_SEGMENT_MUX_FAILED',
        message: merged?['message'] as String? ??
            'The retained Camera2 segments and microphone audio could not be synchronized. All source segments were preserved.',
      );
    }

    final combinedPath = merged['outputPath'] as String? ?? sourcePath;
    final combined = File(combinedPath);
    final durationMs = (merged['durationMs'] as num?)?.toInt();
    if (!await combined.exists() ||
        await combined.length() <= 0 ||
        durationMs == null ||
        durationMs <= 0) {
      throw StateError(
        'The synchronized Camera2 segment source could not be verified. Original segment and audio files were preserved.',
      );
    }

    // Never delete segment/audio inputs until the combined source and both
    // matched outputs have been verified. This is the recovery checkpoint.
    Future<void> cleanupRawInputs() async {
      try {
        final directory = Directory(segmentDirectoryPath);
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } on FileSystemException {
        // The combined source is durable; leftover cache data can be cleaned later.
      }
      try {
        if (await audioSource.exists()) await audioSource.delete();
      } on FileSystemException {
        // Keep the verified combined media even if best-effort temp cleanup fails.
      }
    }

    // Retain complete lines accepted before a later recognizer/provider error.
    // The failed/pending tail is closed as excluded by finishAlignment().
    final timelineOriginMs = videoSegments.first.startMs;
    final alignmentDurationMs = durationMs + timelineOriginMs;
    final alignment = liveSession.finishAlignment(
      mediaDurationMs: alignmentDurationMs,
    );
    final acceptedLines = alignment.acceptedLines;
    if (acceptedLines.isEmpty) {
      await cleanupRawInputs();
      return MatchedRecordingExportResult(
        acceptedLineCount: 0,
        rejectedAttemptCount: alignment.rejectedAttemptCount,
        pendingWordCount: alignment.pendingWordCount,
        originalRetained: true,
        originalSourcePath: combinedPath,
        matchingComplete: !liveSession.hasFailed,
        matchingError: liveSession.failureMessage,
      );
    }

    final plannedWindows = _clipPlanner.planAcceptedWindows(
      acceptedLines: acceptedLines,
      preRollMs: preRollMs,
      postRollMs: postRollMs,
      excludedRanges: alignment.excludedRanges
          .map((range) => ExcludedClipRange(
                startMs: range.startMs,
                endMs: range.endMs,
              ))
          .toList(growable: false),
    );
    final windows = plannedWindows
        .map((window) => <String, Object>{
              'startMs': (window.startMs - timelineOriginMs).clamp(0, durationMs).toInt(),
              'endMs': (window.endMs - timelineOriginMs).clamp(0, durationMs).toInt(),
            })
        .where((window) =>
            (window['endMs'] as int) > (window['startMs'] as int))
        .toList(growable: false);

    if (windows.isEmpty) {
      await cleanupRawInputs();
      return MatchedRecordingExportResult(
        acceptedLineCount: acceptedLines.length,
        rejectedAttemptCount: alignment.rejectedAttemptCount,
        pendingWordCount: alignment.pendingWordCount,
        originalRetained: true,
        originalSourcePath: combinedPath,
        matchingComplete: !liveSession.hasFailed,
        matchingError: liveSession.failureMessage,
      );
    }

    final exported = await _channel.invokeMapMethod<String, dynamic>(
      'exportMatchedClips',
      <String, Object?>{
        'inputPath': combinedPath,
        'windows': windows,
        'filterPreset': filterPreset.name,
        'retainOriginalRecording': retainOriginalRecording,
        'aspectRatio': aspectRatio.ratio,
        'cropMode': cropMode.name,
      },
    );
    if (exported == null || exported['status'] != 'success') {
      throw PlatformException(
        code: exported?['code'] as String? ?? 'MATCHED_EXPORT_FAILED',
        message: (exported?['message'] as String?) ??
            'Matched video and clean audio could not both be exported. The synchronized source was preserved at $combinedPath.',
      );
    }

    final videoPath = exported['videoPath'] as String?;
    final matchedAudioPath = exported['audioPath'] as String?;
    if (videoPath == null || matchedAudioPath == null) {
      throw StateError('Matched export did not return both video and clean audio files.');
    }
    final matchedVideo = File(videoPath);
    final matchedAudio = File(matchedAudioPath);
    if (!await matchedVideo.exists() ||
        await matchedVideo.length() <= 0 ||
        !await matchedAudio.exists() ||
        await matchedAudio.length() <= 0) {
      throw StateError(
        'Matched outputs are incomplete. The synchronized source was preserved at $combinedPath.',
      );
    }

    await cleanupRawInputs();
    return MatchedRecordingExportResult(
      acceptedLineCount: acceptedLines.length,
      rejectedAttemptCount: alignment.rejectedAttemptCount,
      pendingWordCount: alignment.pendingWordCount,
      originalRetained: exported['originalRetained'] as bool? ?? retainOriginalRecording,
      videoPath: videoPath,
      audioPath: matchedAudioPath,
      originalSourcePath: retainOriginalRecording ? combinedPath : null,
      matchingComplete: !liveSession.hasFailed,
      matchingError: liveSession.failureMessage,
    );
  }

}
