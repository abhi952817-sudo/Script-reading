import 'dart:io';

import 'package:flutter/services.dart';

import '../models/reader_settings.dart';
import '../models/script_token.dart';
import 'matched_clip_planner.dart';
import 'script_loader_service.dart';
import 'strict_line_matcher_service.dart';
import '../utils/text_normalizer.dart';

class MatchedRecordingExportResult {
  const MatchedRecordingExportResult({
    required this.acceptedLineCount,
    required this.rejectedAttemptCount,
    required this.pendingWordCount,
    required this.originalRetained,
    this.videoPath,
    this.audioPath,
  });

  final int acceptedLineCount;
  final int rejectedAttemptCount;
  final int pendingWordCount;
  final bool originalRetained;
  final String? videoPath;
  final String? audioPath;
}

class _TimedWord {
  const _TimedWord(this.text, this.timestampMs);
  final String text;
  final int timestampMs;
}

/// Orchestrates on-device recognition, the existing strict line matcher,
/// accepted-window planning, and synchronized Android media export.
class MatchedRecordingProcessorService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/matched_recording');
  final ScriptLoaderService _scriptLoader = ScriptLoaderService();
  final StrictLineMatcherService _lineMatcher = const StrictLineMatcherService();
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
    final segments = <List<_TimedWord>>[];
    for (final rawSegment in segmentsValue) {
      if (rawSegment is! List) continue;
      final words = <_TimedWord>[];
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
        words.add(_TimedWord(normalized.single, timestamp.round()));
      }
      if (words.isNotEmpty) segments.add(words);
    }
    if (segments.isEmpty) {
      throw PlatformException(
        code: 'WORD_TIMESTAMPS_UNAVAILABLE',
        message: 'No word-level timestamps were returned. The original recording was kept.',
      );
    }

    final tokens = _scriptLoader.parseFromString(scriptText);
    if (tokens.isEmpty) throw ArgumentError('The script contains no readable words.');
    final acceptedLines = <AcceptedLineTiming>[];
    final pending = <_TimedWord>[];
    var cursor = 0;
    var rejectedAttempts = 0;

    for (final segment in segments) {
      if (cursor >= tokens.length) break;
      pending.addAll(segment);
      final transcript = pending.map((word) => word.text).join(' ');
      final probe = _lineMatcher.matchNextLine(
        transcript: transcript,
        tokens: tokens,
        currentIndex: cursor,
        isFinal: false,
      );
      final expected = probe.expectedWords;
      final actual = pending.map((word) => TextNormalizer.clean(word.text))
          .where((word) => word.isNotEmpty).toList(growable: false);
      final isPrefix = actual.length <= expected.length &&
          actual.asMap().entries.every((entry) => entry.value == expected[entry.key]);
      if (isPrefix && actual.length < expected.length) {
        continue;
      }
      final finalMatch = _lineMatcher.matchNextLine(
        transcript: transcript,
        tokens: tokens,
        currentIndex: cursor,
        isFinal: true,
      );
      if (finalMatch.status == StrictLineMatchStatus.accepted) {
        final firstMs = pending.first.timestampMs;
        // RecognitionPart exposes the word start, not its duration. A small
        // fixed tail protects the final syllable; configured post-roll is
        // applied independently after this boundary.
        final lastMs = pending.last.timestampMs + 500;
        if (firstMs >= 0 && lastMs > firstMs) {
          acceptedLines.add(AcceptedLineTiming(
            lineIndex: cursor,
            startMs: firstMs,
            endMs: lastMs,
          ));
          cursor = finalMatch.lineEndIndex;
        }
      } else {
        rejectedAttempts++;
      }
      pending.clear();
    }

    if (acceptedLines.isEmpty) return null;
    final durationMs = (recognition['durationMs'] as num?)?.toInt();
    if (durationMs == null || durationMs <= 0) {
      throw PlatformException(
        code: 'AUDIO_DURATION_UNAVAILABLE',
        message: 'The source audio duration could not be verified. The original recording was kept.',
      );
    }
    final windows = _clipPlanner.planAcceptedWindows(
      acceptedLines: acceptedLines,
      preRollMs: preRollMs,
      postRollMs: postRollMs,
    ).map((window) => <String, Object>{
      'startMs': window.startMs.clamp(0, durationMs),
      'endMs': window.endMs.clamp(0, durationMs),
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
      rejectedAttemptCount: rejectedAttempts,
      pendingWordCount: pending.length,
      originalRetained: exported['originalRetained'] as bool? ?? true,
      videoPath: videoPath,
      audioPath: audioPath,
    );
  }
}
