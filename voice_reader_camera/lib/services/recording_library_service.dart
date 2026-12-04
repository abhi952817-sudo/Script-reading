import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Lists and removes media files saved in the app-private recordings directory.
class RecordingLibraryService {
  RecordingLibraryService({
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirectoryProvider;

  Future<Directory> getRecordingsDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory('${documents.path}/recordings');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<List<File>> listRecordings() async {
    final directory = await getRecordingsDirectory();
    await _recoverInterruptedFilterExports(directory);
    final files = await directory
        .list(followLinks: false)
        .where((entry) => entry is File)
        .cast<File>()
        .where((file) {
          final extension = file.path.toLowerCase();
          return extension.endsWith('.mp4') ||
              extension.endsWith('.mov') ||
              extension.endsWith('.m4v');
        })
        .toList();

    final entries = <({File file, DateTime modified})>[];
    for (final file in files) {
      try {
        entries.add((file: file, modified: (await file.stat()).modified));
      } on FileSystemException {
        // A recording may be removed while the library is refreshing.
      }
    }
    entries.sort((a, b) => b.modified.compareTo(a.modified));
    return entries.map((entry) => entry.file).toList();
  }


  /// Restores the original if the app was interrupted during the final
  /// original-to-filtered file swap. Backup files are never shown as videos.
  Future<void> _recoverInterruptedFilterExports(Directory directory) async {
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File || !entry.path.endsWith('.original.tmp')) continue;
      final originalPath = entry.path.substring(
        0,
        entry.path.length - '.original.tmp'.length,
      );
      final original = File(originalPath);
      try {
        if (!await original.exists() || await original.length() == 0) {
          if (await original.exists()) await original.delete();
          await entry.rename(originalPath);
        } else {
          await entry.delete();
        }
      } on FileSystemException {
        // Leave the backup in place for the next library refresh if recovery
        // cannot complete because storage is temporarily unavailable.
      }
    }
  }

  /// Returns microphone voice recordings created from Simple Reading.
  Future<List<File>> listVoiceRecordings() async {
    final directory = await getRecordingsDirectory();
    return _listAudioFiles(
      directory,
      include: (name) => name.startsWith('simple_voice_recording_'),
    );
  }

  /// Returns separate clean-audio exports saved by Strict Matched Clips.
  /// Simple Reading voice takes are listed in their own gallery section.
  Future<List<File>> listAudioRecordings() async {
    final directory = await getRecordingsDirectory();
    return _listAudioFiles(
      directory,
      include: (name) => !name.startsWith('simple_voice_recording_'),
    );
  }

  Future<List<File>> _listAudioFiles(
    Directory directory, {
    required bool Function(String name) include,
  }) async {
    final entries = <({File file, DateTime modified})>[];
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File) continue;
      final path = entry.path.toLowerCase();
      final name = entry.uri.pathSegments.last;
      if (!path.endsWith('.m4a') && !path.endsWith('.aac') &&
          !path.endsWith('.mp3') && !path.endsWith('.wav')) continue;
      if (!include(name)) continue;
      try {
        final stat = await entry.stat();
        if (stat.size > 0) entries.add((file: entry, modified: stat.modified));
      } on FileSystemException {
        // Ignore files that are removed while the library is refreshing.
      }
    }
    entries.sort((a, b) => b.modified.compareTo(a.modified));
    return entries.map((entry) => entry.file).toList(growable: false);
  }

  Future<void> deleteRecording(File file) async {
    final directory = await getRecordingsDirectory();
    if (!await file.exists()) return;

    // Do not trust string-prefix checks: a path such as recordings/../file.mp4
    // starts with the recordings directory but resolves outside it.
    final entityType = await FileSystemEntity.type(
      file.path,
      followLinks: false,
    );
    if (entityType != FileSystemEntityType.file) {
      throw ArgumentError('Only regular files inside the recordings directory can be deleted');
    }

    final rootPath = await directory.resolveSymbolicLinks();
    final resolvedFilePath = await file.resolveSymbolicLinks();
    final resolvedParentPath = await File(resolvedFilePath).parent.resolveSymbolicLinks();
    if (resolvedParentPath != rootPath) {
      throw ArgumentError('The selected file is outside the recordings directory');
    }

    await File(resolvedFilePath).delete();
  }
}
