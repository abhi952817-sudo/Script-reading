import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Lists and removes videos saved in the app-private recordings directory.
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

    files.sort((a, b) => b
        .statSync()
        .modified
        .compareTo(a.statSync().modified));
    return files;
  }

  Future<void> deleteRecording(File file) async {
    final directory = await getRecordingsDirectory();
    final rootPath = directory.absolute.path;
    final filePath = file.absolute.path;
    if (!filePath.startsWith('$rootPath${Platform.pathSeparator}')) {
      throw ArgumentError('The selected file is outside the recordings directory');
    }
    if (await file.exists()) {
      await file.delete();
    }
  }
}
