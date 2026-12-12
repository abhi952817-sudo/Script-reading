import 'dart:io';

import 'package:record/record.dart';

import 'recording_file_store.dart';

abstract interface class SimpleVoiceRecordingClient {
  Future<void> start();
  Future<File> stopAndSave();
  Future<void> cancel();
  Future<void> dispose();
}

/// Records a user's own narration in Simple Reading and saves it privately
/// into the same recordings folder used by the Saved Recordings gallery.
class SimpleVoiceRecordingService implements SimpleVoiceRecordingClient {
  SimpleVoiceRecordingService({
    AudioRecorder? recorder,
    RecordingFileStore? fileStore,
  })  : _recorder = recorder ?? AudioRecorder(),
        _fileStore = fileStore ?? RecordingFileStore();

  final AudioRecorder _recorder;
  final RecordingFileStore _fileStore;
  String? _activePath;
  bool _disposed = false;

  bool get isRecording => _activePath != null;

  Future<void> start() async {
    if (_disposed) throw StateError('Voice recorder has already been disposed.');
    if (_activePath != null) throw StateError('A voice recording is already active.');

    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      throw StateError('Microphone permission is required to record your voice.');
    }
    if (!await _recorder.isEncoderSupported(AudioEncoder.aacLc)) {
      throw UnsupportedError('AAC audio recording is not supported on this device.');
    }

    // Keep an unfinished take out of the visible gallery. It is promoted
    // atomically to the recordings root only after stop verifies the file.
    final path = await _fileStore.createProcessingFilePath(
      prefix: 'simple_voice_recording',
      extension: 'm4a',
    );
    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 44100,
          numChannels: 1,
          bitRate: 64000,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
        path: path,
      );
      _activePath = path;
    } catch (_) {
      final partial = File(path);
      if (await partial.exists()) {
        try {
          await partial.delete();
        } on FileSystemException {
          // Preserve the original start error if cleanup cannot complete.
        }
      }
      rethrow;
    }
  }

  Future<File> stopAndSave() async {
    final path = _activePath;
    if (path == null) throw StateError('There is no active voice recording.');

    await _recorder.stop();
    final file = File(path);
    if (!await file.exists() || await file.length() <= 0) {
      _activePath = null;
      if (await file.exists()) {
        try {
          await file.delete();
        } on FileSystemException {
          // Keep the finalization error if cleanup is unavailable.
        }
      }
      throw FileSystemException('The voice recording is empty or could not be saved.', path);
    }

    final outputPath = await _fileStore.createOutputFilePath(
      prefix: 'simple_voice_recording',
      extension: 'm4a',
    );
    try {
      final saved = await file.rename(outputPath);
      _activePath = null;
      if (await saved.length() <= 0) {
        throw FileSystemException('The saved voice recording is empty.', saved.path);
      }
      return saved;
    } catch (_) {
      _activePath = null;
      rethrow;
    }
  }

  Future<void> cancel() async {
    final path = _activePath;
    if (path == null) return;
    try {
      await _recorder.cancel();
    } finally {
      _activePath = null;
      final file = File(path);
      if (await file.exists()) {
        try {
          await file.delete();
        } on FileSystemException {
          // Best-effort cleanup of an explicitly cancelled take.
        }
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    if (_activePath != null) {
      try {
        await stopAndSave();
      } catch (_) {
        try {
          await cancel();
        } catch (_) {
          // Release the platform recorder even if finalization failed.
        }
      }
    }
    _disposed = true;
    await _recorder.dispose();
  }
}
