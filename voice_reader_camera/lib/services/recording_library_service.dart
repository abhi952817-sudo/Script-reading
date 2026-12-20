import 'dart:io';

import 'recording_file_store.dart';

enum RecordingRecoveryArtifactKind {
  liveCameraSegments,
  liveAudioSource,
  otherProcessingData,
}

/// Read-only inventory of one top-level item retained in recordings/.processing.
///
/// The inventory never deletes, moves or rewrites media. Strict Live matching
/// state (script cursor, accepted-word timings and alignment) is currently
/// in-memory, so retained source files alone cannot automatically resume a
/// matched-clip export after a process restart.
class RecordingRecoveryItem {
  const RecordingRecoveryItem({
    required this.name,
    required this.path,
    required this.kind,
    required this.isDirectory,
    required this.fileCount,
    required this.totalBytes,
    required this.lastModified,
    required this.containsPartialFiles,
    required this.scanComplete,
    required this.scannedEntityCount,
  });

  final String name;
  final String path;
  final RecordingRecoveryArtifactKind kind;
  final bool isDirectory;
  final int fileCount;
  final int totalBytes;
  final DateTime lastModified;
  final bool containsPartialFiles;
  final bool scanComplete;
  final int scannedEntityCount;

  /// A process-restarted Strict Live session cannot be resumed from source
  /// media alone because its accepted recognition/alignment state is not saved.
  bool get canResumeMatchedClipsAutomatically => false;

  String get recoveryNote => switch (kind) {
        RecordingRecoveryArtifactKind.liveCameraSegments =>
          'Camera2 source segments are retained. Strict Live accepted-word timing and session state are not persisted, so automatic matched-clip resume is unavailable.',
        RecordingRecoveryArtifactKind.liveAudioSource =>
          'Strict Live microphone source is retained. The matching transcript/timing state is not persisted, so automatic matched-clip resume is unavailable.',
        RecordingRecoveryArtifactKind.otherProcessingData =>
          'Temporary processing data is retained for review. It has not been deleted or modified.',
      };
}

class _ProcessingRecoverySummary {
  const _ProcessingRecoverySummary({
    required this.fileCount,
    required this.totalBytes,
    required this.lastModified,
    required this.containsPartialFiles,
    required this.scanComplete,
    required this.scannedEntityCount,
  });

  final int fileCount;
  final int totalBytes;
  final DateTime lastModified;
  final bool containsPartialFiles;
  final bool scanComplete;
  final int scannedEntityCount;
}

/// Interface for the saved-media screen; widget tests inject an in-memory store.
abstract interface class RecordingLibraryStore {
  Future<List<File>> listRecordings();
  Future<List<File>> listPhotos();
  Future<List<File>> listVoiceRecordings();
  Future<List<File>> listAudioRecordings();
  Future<void> deleteRecording(File file);
}

/// Lists and removes media files saved in the app-private recordings directory.
class RecordingLibraryService implements RecordingLibraryStore {
  RecordingLibraryService({
    Future<Directory> Function()? documentsDirectoryProvider,
    RecordingFileStore? fileStore,
  }) : _fileStore = fileStore ??
            RecordingFileStore(
              documentsDirectoryProvider: documentsDirectoryProvider,
            );

  final RecordingFileStore _fileStore;

  /// Uses the same canonical private recordings root as all save/export paths.
  Future<Directory> getRecordingsDirectory() =>
      _fileStore.getRecordingsDirectory();

  /// Lists retained top-level items in the private processing area without
  /// changing them. This is intentionally an inventory, not an auto-recovery
  /// or cleanup operation: incomplete source media must never be deleted just
  /// because the app was restarted.
  ///
  /// Symlinks are ignored and each item scan is bounded so a damaged or
  /// unexpectedly large folder cannot keep the library screen busy forever.
  Future<List<RecordingRecoveryItem>> listProcessingRecoveryItems() async {
    final recordings = await getRecordingsDirectory();
    final processing = Directory('${recordings.path}/.processing');
    final rootType = await FileSystemEntity.type(
      processing.path,
      followLinks: false,
    );
    if (rootType != FileSystemEntityType.directory) {
      return const <RecordingRecoveryItem>[];
    }

    final items = <RecordingRecoveryItem>[];
    await for (final entry in processing.list(followLinks: false)) {
      final type = await FileSystemEntity.type(
        entry.path,
        followLinks: false,
      );
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.directory) {
        continue;
      }

      final summary = await _summarizeProcessingItem(entry);
      final name = entry.path
          .split(Platform.pathSeparator)
          .where((part) => part.isNotEmpty)
          .last;
      final kind = name.startsWith('live_camera_')
          ? RecordingRecoveryArtifactKind.liveCameraSegments
          : name.startsWith('live_audio_')
              ? RecordingRecoveryArtifactKind.liveAudioSource
              : RecordingRecoveryArtifactKind.otherProcessingData;
      items.add(RecordingRecoveryItem(
        name: name,
        path: entry.path,
        kind: kind,
        isDirectory: type == FileSystemEntityType.directory,
        fileCount: summary.fileCount,
        totalBytes: summary.totalBytes,
        lastModified: summary.lastModified,
        containsPartialFiles: summary.containsPartialFiles,
        scanComplete: summary.scanComplete,
        scannedEntityCount: summary.scannedEntityCount,
      ));
    }

    items.sort((a, b) => b.lastModified.compareTo(a.lastModified));
    return List<RecordingRecoveryItem>.unmodifiable(items);
  }

  Future<_ProcessingRecoverySummary> _summarizeProcessingItem(
    FileSystemEntity root,
  ) async {
    const maxScannedEntities = 10000;
    final pending = <FileSystemEntity>[root];
    var fileCount = 0;
    var totalBytes = 0;
    var lastModified = DateTime.fromMillisecondsSinceEpoch(0);
    var containsPartialFiles = false;
    var scannedEntityCount = 0;
    var scanComplete = true;

    while (pending.isNotEmpty) {
      if (scannedEntityCount >= maxScannedEntities) {
        scanComplete = false;
        break;
      }
      final current = pending.removeLast();
      scannedEntityCount++;

      final type = await FileSystemEntity.type(
        current.path,
        followLinks: false,
      );
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.directory) {
        continue;
      }

      try {
        final stat = await current.stat();
        if (stat.modified.isAfter(lastModified)) {
          lastModified = stat.modified;
        }

        if (type == FileSystemEntityType.file) {
          fileCount++;
          totalBytes += stat.size;
          final lowerPath = current.path.toLowerCase();
          if (lowerPath.endsWith('.partial') ||
              lowerPath.endsWith('.tmp')) {
            containsPartialFiles = true;
          }
          continue;
        }

        await for (final child
            in Directory(current.path).list(followLinks: false)) {
          final childType = await FileSystemEntity.type(
            child.path,
            followLinks: false,
          );
          if (childType != FileSystemEntityType.file &&
              childType != FileSystemEntityType.directory) {
            continue;
          }
          if (scannedEntityCount + pending.length >= maxScannedEntities) {
            scanComplete = false;
            break;
          }
          pending.add(child);
        }
      } on FileSystemException {
        // Keep the item visible even when a file disappears or cannot be read.
        scanComplete = false;
      }
    }

    if (pending.isNotEmpty) scanComplete = false;
    return _ProcessingRecoverySummary(
      fileCount: fileCount,
      totalBytes: totalBytes,
      lastModified: lastModified,
      containsPartialFiles: containsPartialFiles,
      scanComplete: scanComplete,
      scannedEntityCount: scannedEntityCount,
    );
  }

  /// Returns still photos captured by the camera and saved in the same
  /// private media directory as videos and audio.
  Future<List<File>> listPhotos() async {
    final directory = await getRecordingsDirectory();
    final entries = <({File file, DateTime modified})>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final path = entity.path.toLowerCase();
      final name = entity.uri.pathSegments.last.toLowerCase();
      if (!name.startsWith('photo_') ||
          (!path.endsWith('.jpg') &&
              !path.endsWith('.jpeg') &&
              !path.endsWith('.png'))) {
        continue;
      }
      try {
        final stat = await entity.stat();
        if (stat.size > 0) {
          entries.add((file: entity, modified: stat.modified));
        }
      } on FileSystemException {
        // A photo may be removed while the gallery is refreshing.
      }
    }
    entries.sort((a, b) => b.modified.compareTo(a.modified));
    return entries.map((entry) => entry.file).toList(growable: false);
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
