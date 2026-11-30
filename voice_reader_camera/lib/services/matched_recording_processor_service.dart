import 'dart:io';

import 'package:flutter/services.dart';

import '../models/reader_settings.dart';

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

/// Bridges the Android on-device speech-timing and synchronized clip exporter.
/// The source recording is file-backed; no full video is retained in Dart RAM.
class MatchedRecordingProcessorService {
  static const MethodChannel _channel =
      MethodChannel('com.voicereader/matched_recording');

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

    final response = await _channel.invokeMapMethod<String, dynamic>(
      'processMatchedRecording',
      <String, Object>{
        'inputPath': inputPath,
        'scriptText': scriptText,
        'localeId': localeId,
        'preRollMs': preRollMs.clamp(0, 5000),
        'postRollMs': postRollMs.clamp(0, 5000),
        'retainOriginalRecording': retainOriginalRecording,
        'filterPreset': filterPreset.name,
      },
    );
    if (response == null) {
      throw StateError('Android matched-recording processor returned no result.');
    }

    final status = response['status'] as String? ?? 'error';
    if (status == 'no_matches') return null;
    if (status != 'success') {
      throw PlatformException(
        code: response['code'] as String? ?? 'MATCHED_EXPORT_FAILED',
        message: response['message'] as String? ??
            'The device could not verify and export matched clips.',
      );
    }

    final videoPath = response['videoPath'] as String?;
    final audioPath = response['audioPath'] as String?;
    if (videoPath == null || audioPath == null) {
      throw StateError('Matched export did not return both video and clean audio.');
    }
    final video = File(videoPath);
    final audio = File(audioPath);
    if (!await video.exists() || await video.length() == 0 ||
        !await audio.exists() || await audio.length() == 0) {
      throw StateError('The matched video or clean-audio output is incomplete.');
    }

    return MatchedRecordingExportResult(
      acceptedLineCount: (response['acceptedLineCount'] as num?)?.toInt() ?? 0,
      rejectedAttemptCount: (response['rejectedAttemptCount'] as num?)?.toInt() ?? 0,
      pendingWordCount: (response['pendingWordCount'] as num?)?.toInt() ?? 0,
      originalRetained: response['originalRetained'] as bool? ?? true,
      videoPath: videoPath,
      audioPath: audioPath,
    );
  }
}
