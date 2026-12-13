import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Moves camera-plugin cache output to durable app-private storage and
/// allocates private processing paths for live rolling recordings.
class RecordingFileStore {
  RecordingFileStore({
    Future<Directory> Function()? documentsDirectoryProvider,
    int Function()? timestampProvider,
    Future<int> Function(File file)? fileLengthReader,
  })  : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory,
        _timestampProvider = timestampProvider ?? _defaultTimestamp,
        _fileLengthReader = fileLengthReader ?? _readFileLength;

  final Future<Directory> Function() _documentsDirectoryProvider;
  final int Function() _timestampProvider;
  final Future<int> Function(File file) _fileLengthReader;
  int _allocationSequence = 0;

  static int _defaultTimestamp() => DateTime.now().microsecondsSinceEpoch;
  static Future<int> _readFileLength(File file) => file.length();

  String _nextAllocationStamp() {
    final stamp = _timestampProvider().toString();
    final sequence = _allocationSequence++;
    return sequence == 0 ? stamp : stamp + '_' + sequence.toString();
  }

  Future<Directory> getRecordingsDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory(documents.path + '/recordings');
    await directory.create(recursive: true);
    return directory;
  }

  Future<String> createProcessingDirectoryPath({required String prefix}) async {
    _validatePart(prefix, 'prefix', 40);
    final recordings = await getRecordingsDirectory();
    final processing = Directory(recordings.path + '/.processing');
    await processing.create(recursive: true);
    final stamp = _nextAllocationStamp();
    var attempt = 0;
    while (true) {
      final suffix = attempt == 0 ? '' : '_' + attempt.toString();
      final candidate = Directory(
        processing.path + '/' + prefix + '_' + stamp + suffix,
      );
      if (!await candidate.exists()) {
        await candidate.create();
        return candidate.path;
      }
      attempt++;
    }
  }

  Future<String> createProcessingFilePath({
    required String prefix,
    required String extension,
  }) async {
    _validatePart(prefix, 'prefix', 40);
    _validateExtension(extension);
    final recordings = await getRecordingsDirectory();
    final processing = Directory(recordings.path + '/.processing');
    await processing.create(recursive: true);
    final stamp = _nextAllocationStamp();
    var attempt = 0;
    while (true) {
      final suffix = attempt == 0 ? '' : '_' + attempt.toString();
      final candidate = File(
        processing.path + '/' + prefix + '_' + stamp + suffix +
            '.' + extension.toLowerCase(),
      );
      if (!await candidate.exists() && !await File(candidate.path + '.partial').exists()) {
        return candidate.path;
      }
      attempt++;
    }
  }

  /// Reserves a unique final output path in the visible recording-library root.
  Future<String> createOutputFilePath({
    required String prefix,
    required String extension,
  }) async {
    _validatePart(prefix, 'prefix', 40);
    _validateExtension(extension);
    final recordings = await getRecordingsDirectory();
    final stamp = _nextAllocationStamp();
    var attempt = 0;
    while (true) {
      final suffix = attempt == 0 ? '' : '_' + attempt.toString();
      final candidate = File(
        recordings.path + '/' + prefix + '_' + stamp + suffix +
            '.' + extension.toLowerCase(),
      );
      if (!await candidate.exists() && !await File(candidate.path + '.partial').exists()) {
        return candidate.path;
      }
      attempt++;
    }
  }

  /// Saves a still image produced by the active camera controller into the
  /// same app-private recordings library using a collision-safe .jpg filename.
  Future<File> persistPhoto(File source) async {
    if (!await source.exists()) {
      throw FileSystemException('Camera photo does not exist', source.path);
    }
    final length = await _fileLengthReader(source);
    if (length <= 0) {
      throw FileSystemException('Camera photo is empty', source.path);
    }
    final extension = _safeExtension(source.path);
    if (extension != 'jpg' && extension != 'jpeg' && extension != 'png') {
      throw ArgumentError.value(
        source.path,
        'source',
        'Only JPEG or PNG camera photos can be saved.',
      );
    }
    return persistRecordingToDirectory(
      source,
      await getRecordingsDirectory(),
      filePrefix: 'photo',
    );
  }

  Future<void> clearAllRecordings() async {
    final directory = await getRecordingsDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<File> persistRecording(File source) async {
    // Preserve the existing final-recording contract: missing/empty cache
    // outputs must not create the visible recordings directory.
    if (!await source.exists()) {
      throw FileSystemException('Camera temporary recording does not exist', source.path);
    }
    if (await _fileLengthReader(source) <= 0) {
      throw FileSystemException('Camera temporary recording is empty', source.path);
    }
    return persistRecordingToDirectory(
      source,
      await getRecordingsDirectory(),
      filePrefix: 'recording',
    );
  }

  /// Persists a completed camera segment into a caller-owned private directory.
  /// The same partial-file verification and atomic rename rules apply as for
  /// final recordings, but the segment stays outside the visible library.
  Future<File> persistRecordingToDirectory(
    File source,
    Directory directory, {
    String filePrefix = 'camera_segment',
  }) async {
    _validatePart(filePrefix, 'filePrefix', 40);
    if (!await source.exists()) {
      throw FileSystemException('Camera temporary recording does not exist', source.path);
    }
    final sourceLength = await _fileLengthReader(source);
    if (sourceLength <= 0) {
      throw FileSystemException('Camera temporary recording is empty', source.path);
    }
    await directory.create(recursive: true);

    final extension = _safeExtension(source.path);
    final timestamp = _timestampProvider();
    var attempt = 0;
    late File destination;
    late File partial;
    do {
      final suffix = attempt == 0 ? '' : '_' + attempt.toString();
      destination = File(
        directory.path + '/' + filePrefix + '_' + timestamp.toString() + suffix + '.' + extension,
      );
      partial = File(destination.path + '.partial');
      attempt++;
    } while (await destination.exists() || await partial.exists());

    File? renamedDestination;
    try {
      await source.copy(partial.path);
      if (!await partial.exists() ||
          await _fileLengthReader(partial) != sourceLength) {
        throw FileSystemException(
          'Recording segment copy verification failed',
          partial.path,
        );
      }
      final saved = await partial.rename(destination.path);
      renamedDestination = saved;
      if (await _fileLengthReader(saved) != sourceLength) {
        throw FileSystemException(
          'Saved recording segment verification failed',
          saved.path,
        );
      }
      try {
        await source.delete();
      } on FileSystemException {
        // A verified durable segment exists; temporary cleanup is best effort.
      }
      return saved;
    } catch (_) {
      // A failure after the atomic rename must not leave an unverified final
      // file visible in the library. Keep the original source for recovery.
      if (renamedDestination != null && await renamedDestination.exists()) {
        try {
          await renamedDestination.delete();
        } on FileSystemException {
          // Preserve diagnostics if storage does not allow cleanup.
        }
      }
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

  void _validatePart(String value, String name, int maxLength) {
    if (value.isEmpty || value.length > maxLength ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(value)) {
      throw ArgumentError.value(value, name, 'Invalid path component.');
    }
  }

  void _validateExtension(String extension) {
    if (extension.isEmpty || extension.length > 8 ||
        !RegExp(r'^[a-zA-Z0-9]+$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension', 'Invalid file extension.');
    }
  }

  String _safeExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'mp4';
    final candidate = path.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,8}$').hasMatch(candidate) ? candidate : 'mp4';
  }
}
