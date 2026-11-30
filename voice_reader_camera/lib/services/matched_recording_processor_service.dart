import 'dart:io';

import 'package:flutter/services.dart';

import '../models/reader_settings.dart';
import 'matched_clip_planner.dart';
import 'matched_line_alignment_service.dart';
import 'live_matched_recording_service.dart';
import 'script_loader_service.dart';
import '../utils/text_normalizer.dart';

class MatchedRecordingExportResult {
  const MatchedRecordingExportResult({
    required this.acceptedLineCount,
    required this.rejectedAttemptCount,
    required this.pendingWordCount,
    required this.originalRetained,
    this.videoPath,
    this.audioPath,
    this.originalSourcePath,
  });

  final int acceptedLineCount;
  final int rejectedAttemptCount;
  final int pendingWordCount;
  final bool originalRetained;
  final String? videoPath;
  final String? audioPath;
  final String? originalSourcePath;
}

/// Orchestrates on-device recognition, the existing strict line matcher,
/// accepted-window planning, and synchronized Android media export.
class MatchedRecordingProcessorService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/matched_recording');
  final ScriptLoaderService _scriptLoader = ScriptLoaderService();
  final MatchedLineAlignmentService _lineAlignment =
      const MatchedLineAlignmentService();
  final MatchedClipPlanner _clipPlanner = const MatchedClipPlanner();

  Future<MatchedRecordingExportResult?> process({
    required String inputPath,
    required String scriptText,
    required String localeId,
    required int preRollMs,
    required int postRollMs,
    required bool retainOriginalRecording,
    required CameraFilterPreset filterPreset,
  }) async {
    if (scriptText.trim().isEmpty) {
      throw ArgumentError('Load a script before using Strict Matched Clips.');
    }
    final source = File(inputPath);
    if (!await source.exists() || await source.length() == 0) {
      throw FileSystemException('The source recording is missing or empty.', inputPath);
    }

    final recognition = await _channel.invokeMapMethod<String, dynamic>(
      'recognizeRecording',
      <String, Object>{'inputPath': inputPath, 'localeId': localeId},
    );
    if (recognition == null) {
      throw StateError('Android on-device recognizer returned no result.');
    }
    final segmentsValue = recognition['segments'];
    if (segmentsValue is! List || segmentsValue.isEmpty) {
      throw PlatformException(
        code: 'WORD_TIMESTAMPS_UNAVAILABLE',
        message: 'The installed on-device speech service did not provide reliable word timestamps. The original recording was kept.',
      );
    }
    final segments = <TimedRecognitionSegment>[];
    for (final rawSegment in segmentsValue) {
      if (rawSegment is! List) continue;
      final words = <TimedRecognitionWord>[];
      for (final rawWord in rawSegment) {
        if (rawWord is! Map) continue;
        final text = rawWord['text']?.toString() ?? '';
        final timestamp = rawWord['timestampMs'];
        if (timestamp is! num) continue;
        final normalized = TextNormalizer.tokenizeWords(text)
            .map(TextNormalizer.clean)
            .where((word) => word.isNotEmpty)
            .toList(growable: false);
        // A multi-word recognition part has no per-word timing. Fail closed
        // rather than inventing offsets for its individual words.
        if (normalized.length != 1) {
          if (normalized.isNotEmpty) {
            throw PlatformException(
              code: 'WORD_LEVEL_TIMING_UNAVAILABLE',
              message: 'The device grouped multiple words into one timestamped recognition part. The original recording was kept.',
            );
          }
          continue;
        }
        words.add(TimedRecognitionWord(
          text: normalized.single,
          timestampMs: timestamp.round(),
        ));
      }
      if (words.isNotEmpty) segments.add(TimedRecognitionSegment(words));
    }
    if (segments.isEmpty) {
      throw PlatformException(
        code: 'WORD_TIMESTAMPS_UNAVAILABLE',
        message: 'No word-level timestamps were returned. The original recording was kept.',
      );
    }

    final tokens = _scriptLoader.parseFromString(scriptText);
    if (tokens.isEmpty) throw ArgumentError('The script contains no readable words.');
    final durationMs = (recognition['durationMs'] as num?)?.toInt();
    if (durationMs == null || durationMs <= 0) {
      throw PlatformException(
        code: 'AUDIO_DURATION_UNAVAILABLE',
        message: 'The source audio duration could not be verified. The original recording was kept.',
      );
    }
    final alignment = _lineAlignment.align(
      scriptTokens: tokens,
      segments: segments,
      mediaDurationMs: durationMs,
    );
    final acceptedLines = alignment.acceptedLines;
    if (acceptedLines.isEmpty) return null;
    final windows = _clipPlanner.planAcceptedWindows(
      acceptedLines: acceptedLines,
      preRollMs: preRollMs,
      postRollMs: postRollMs,
      excludedRanges: alignment.excludedRanges.map((range) => ExcludedClipRange(
        startMs: range.startMs,
        endMs: range.endMs,
      )).toList(growable: false),
    ).map((window) => <String, Object>{
      'startMs': window.startMs.clamp(0, durationMs).toInt(),
      'endMs': window.endMs.clamp(0, durationMs).toInt(),
    }).where((window) => (window['endMs'] as int) > (window['startMs'] as int))
      .toList(growable: false);
    if (windows.isEmpty) return null;

    final exported = await _channel.invokeMapMethod<String, dynamic>(
      'exportMatchedClips',
      <String, Object>{
        'inputPath': inputPath,
        'windows': windows,
        'filterPreset': filterPreset.name,
        'retainOriginalRecording': retainOriginalRecording,
      },
    );
    if (exported == null || exported['status'] != 'success') {
      throw PlatformException(
        code: exported?['code'] as String? ?? 'MATCHED_EXPORT_FAILED',
        message: exported?['message'] as String? ??
            'Matched video and clean audio could not both be exported. The original recording was kept.',
      );
    }
    final videoPath = exported['videoPath'] as String?;
    final audioPath = exported['audioPath'] as String?;
    if (videoPath == null || audioPath == null) {
      throw StateError('Matched export did not return both output files.');
    }
    final video = File(videoPath);
    final audio = File(audioPath);
    if (!await video.exists() || await video.length() <= 0 ||
        !await audio.exists() || await audio.length() <= 0) {
      throw StateError('Matched video or clean-audio output is incomplete.');
    }

    return MatchedRecordingExportResult(
      acceptedLineCount: acceptedLines.length,
      rejectedAttemptCount: alignment.rejectedAttemptCount,
      pendingWordCount: alignment.pendingWordCount,
      originalRetained: exported['originalRetained'] as bool? ?? true,
      videoPath: videoPath,
      audioPath: audioPath,
    );
  }

  /// Muxes the silent camera file with the separate AudioRecord source, then
  /// exports only the accepted live-matched windows. Inputs are deleted only
  /// after the synchronized A/V source has been verified.
  Future<MatchedRecordingExportResult> processLive({
    required String inputVideoPath,
    required String audioPath,
    required int audioOffsetUs,
    required LiveMatchedRecordingService liveSession,
    required int preRollMs,
    required int postRollMs,
    required bool retainOriginalRecording,
    required CameraFilterPreset filterPreset,
  }) async {
    final videoSource = File(inputVideoPath);
    final audioSource = File(audioPath);
    if (!await videoSource.exists() ||
        await videoSource.length() <= 0 ||
        !await audioSource.exists() ||
        await audioSource.length() <= 0) {
      throw FileSystemException(
        'The video-only camera source or live microphone source is missing.',
        inputVideoPath,
      );
    }

    final dot = inputVideoPath.lastIndexOf('.');
    final sourcePath = dot > inputVideoPath.lastIndexOf('/')
        ? '${inputVideoPath.substring(0, dot)}_live_original.mp4'
        : '${inputVideoPath}_live_original.mp4';

    final muxed = await _channel.invokeMapMethod<String, dynamic>(
      'mergeSilentVideoWithAudio',
      <String, Object>{
        'videoPath': inputVideoPath,
        'audioPath': audioPath,
        'outputPath': sourcePath,
        'audioOffsetUs': audioOffsetUs,
      },
    );
    if (muxed == null || muxed['status'] != 'success') {
      throw PlatformException(
        code: muxed?['code'] as String? ?? 'LIVE_AV_MUX_FAILED',
        message: muxed?['message'] as String? ??
            'The full camera video and microphone audio could not be synchronized. Both source files were kept.',
      );
    }

    final combinedPath = muxed['outputPath'] as String? ?? sourcePath;
    final combined = File(combinedPath);
    final durationMs = (muxed['durationMs'] as num?)?.toInt();
    if (!await combined.exists() ||
        await combined.length() <= 0 ||
        durationMs == null ||
        durationMs <= 0) {
      throw StateError(
        'The synchronized original A/V source could not be verified. Separate source files were preserved.',
      );
    }

    // The muxed file is now the durable original; only now remove its inputs.
    for (final temporary in [videoSource, audioSource]) {
      try {
        if (await temporary.exists()) await temporary.delete();
      } on FileSystemException {
        // A verified combined original exists; stale temporary files are safe.
      }
    }

    if (liveSession.hasFailed) {
      return MatchedRecordingExportResult(
        acceptedLineCount: liveSession.acceptedLineCount,
        rejectedAttemptCount: liveSession.rejectedAttemptCount,
        pendingWordCount: liveSession.pendingWordCount,
        originalRetained: true,
        originalSourcePath: combinedPath,
      );
    }

    final alignment = liveSession.finishAlignment(mediaDurationMs: durationMs);
    final acceptedLines = alignment.acceptedLines;
    if (acceptedLines.isEmpty) {
      return MatchedRecordingExportResult(
        acceptedLineCount: 0,
        rejectedAttemptCount: alignment.rejectedAttemptCount,
        pendingWordCount: alignment.pendingWordCount,
        originalRetained: true,
        originalSourcePath: combinedPath,
      );
    }

    final windows = _clipPlanner.planAcceptedWindows(
      acceptedLines: acceptedLines,
      preRollMs: preRollMs,
      postRollMs: postRollMs,
      excludedRanges: alignment.excludedRanges
          .map((range) => ExcludedClipRange(
                startMs: range.startMs,
                endMs: range.endMs,
              ))
          .toList(growable: false),
    ).map((window) => <String, Object>{
          'startMs': window.startMs.clamp(0, durationMs).toInt(),
          'endMs': window.endMs.clamp(0, durationMs).toInt(),
        }).where((window) =>
            (window['endMs'] as int) > (window['startMs'] as int))
        .toList(growable: false);

    if (windows.isEmpty) {
      return MatchedRecordingExportResult(
        acceptedLineCount: acceptedLines.length,
        rejectedAttemptCount: alignment.rejectedAttemptCount,
        pendingWordCount: alignment.pendingWordCount,
        originalRetained: true,
        originalSourcePath: combinedPath,
      );
    }

    final exported = await _channel.invokeMapMethod<String, dynamic>(
      'exportMatchedClips',
      <String, Object>{
        'inputPath': combinedPath,
        'windows': windows,
        'filterPreset': filterPreset.name,
        'retainOriginalRecording': retainOriginalRecording,
      },
    );
    if (exported == null || exported['status'] != 'success') {
      throw PlatformException(
        code: exported?['code'] as String? ?? 'MATCHED_EXPORT_FAILED',
        message: (exported?['message'] as String?) ??
            'Matched outputs could not both be verified. The full original is retained at $combinedPath.',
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
        'Matched outputs are incomplete. The full original is retained at $combinedPath.',
      );
    }

    return MatchedRecordingExportResult(
      acceptedLineCount: acceptedLines.length,
      rejectedAttemptCount: alignment.rejectedAttemptCount,
      pendingWordCount: alignment.pendingWordCount,
      originalRetained: exported['originalRetained'] as bool? ?? true,
      videoPath: videoPath,
      audioPath: matchedAudioPath,
      originalSourcePath: retainOriginalRecording ? combinedPath : null,
    );
  }

}
