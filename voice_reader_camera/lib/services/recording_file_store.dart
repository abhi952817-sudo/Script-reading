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

  /// Creates an isolated directory for disk-backed rolling video segments.
  Future<String> createProcessingDirectoryPath({required String prefix}) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}  /// Temporary media is kept out of the saved-recordings top-level scan.
  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}$').hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid temporary file prefix.');
    }
    if (!RegExp(r'^[a-zA-Z0-9]{1,8}$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid file extension.');
    }
    final directory = await getRecordingsDirectory();
    final processing = Directory('${directory.path}/.processing');
    await processing.create(recursive: true);
    final stamp = _timestampProvider();
    return '${processing.path}/${prefix}_${stamp}.${extension.toLowerCase()}';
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
}).hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid processing directory prefix.');
    }
    final directory = await getRecordingsDirectory();
    final processing = Directory('${directory.path}/.processing');
    await processing.create(recursive: true);
    final path = Directory('${processing.path}/${prefix}_${_timestampProvider()}');
    await path.create();
    return path.path;
  }

  /// Reserves a unique final output path in the recording library root.
  Future<String> createOutputFilePath({
    required String prefix,
    required String extension,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}  /// Temporary media is kept out of the saved-recordings top-level scan.
  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}$').hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid temporary file prefix.');
    }
    if (!RegExp(r'^[a-zA-Z0-9]{1,8}$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid file extension.');
    }
    final directory = await getRecordingsDirectory();
    final processing = Directory('${directory.path}/.processing');
    await processing.create(recursive: true);
    final stamp = _timestampProvider();
    return '${processing.path}/${prefix}_${stamp}.${extension.toLowerCase()}';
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
}).hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid output prefix.');
    }
    if (!RegExp(r'^[a-zA-Z0-9]{1,8}  /// Temporary media is kept out of the saved-recordings top-level scan.
  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}$').hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid temporary file prefix.');
    }
    if (!RegExp(r'^[a-zA-Z0-9]{1,8}$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid file extension.');
    }
    final directory = await getRecordingsDirectory();
    final processing = Directory('${directory.path}/.processing');
    await processing.create(recursive: true);
    final stamp = _timestampProvider();
    return '${processing.path}/${prefix}_${stamp}.${extension.toLowerCase()}';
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
}).hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid output extension.');
    }
    final directory = await getRecordingsDirectory();
    final stamp = _timestampProvider();
    var attempt = 0;
    while (true) {
      final suffix = attempt == 0 ? '' : '_$attempt';
      final file = File('${directory.path}/${prefix}_${stamp}${suffix}.${extension.toLowerCase()}');
      if (!await file.exists() && !await File('${file.path}.partial').exists()) {
        return file.path;
      }
      attempt++;
    }
  }

  /// Creates an app-private work file under recordings/.processing.
  /// Temporary media is kept out of the saved-recordings top-level scan.
  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}$').hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Invalid temporary file prefix.');
    }
    if (!RegExp(r'^[a-zA-Z0-9]{1,8}$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid file extension.');
    }
    final directory = await getRecordingsDirectory();
    final processing = Directory('${directory.path}/.processing');
    await processing.create(recursive: true);
    final stamp = _timestampProvider();
    return '${processing.path}/${prefix}_${stamp}.${extension.toLowerCase()}';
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