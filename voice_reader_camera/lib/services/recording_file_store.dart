import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Moves camera-plugin cache output into a durable app-private directory.
class RecordingFileStore {
  RecordingFileStore({
    Future<Directory> Function()? documentsDirectoryProvider,
    int Function()? timestampProvider,
  })  : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory,
        _timestampProvider = timestampProvider ?? _defaultTimestamp;

  final Future<Directory> Function() _documentsDirectoryProvider;
  final int Function() _timestampProvider;

  static int _defaultTimestamp() => DateTime.now().microsecondsSinceEpoch;

  Future<Directory> getRecordingsDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory('${documents.path}/recordings');
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> persistRecording(File source) async {
    if (!await source.exists()) {
      throw FileSystemException('Camera temporary recording does not exist', source.path);
    }
    final sourceLength = await source.length();
    if (sourceLength <= 0) {
      throw FileSystemException('Camera temporary recording is empty', source.path);
    }

    final extension = _safeExtension(source.path);
    final directory = await getRecordingsDirectory();
    final timestamp = _timestampProvider();
    var attempt = 0;
    late File destination;
    late File partial;
    do {
      final suffix = attempt == 0 ? '' : '_$attempt';
      destination = File(
        '${directory.path}/recording_$timestamp$suffix.$extension',
      );
      partial = File('${destination.path}.partial');
      attempt++;
    } while (await destination.exists() || await partial.exists());

    try {
      await source.copy(partial.path);
      if (!await partial.exists() || await partial.length() != sourceLength) {
        throw FileSystemException('Recording copy verification failed', partial.path);
      }
      final saved = await partial.rename(destination.path);
      if (await saved.length() != sourceLength) {
        throw FileSystemException('Saved recording verification failed', saved.path);
      }
      try {
        await source.delete();
      } on FileSystemException {
        // A durable verified copy exists; temporary cleanup is best effort.
      }
      return saved;
    } catch (_) {
      if (await partial.exists()) {
        try {
          await partial.delete();
        } on FileSystemException {
          // Preserve the original source if cleanup is unavailable.
        }
      }
      rethrow;
    }
  }

  String _safeExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'mp4';
    final candidate = path.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,8}$').hasMatch(candidate) ? candidate : 'mp4';
  }
}
