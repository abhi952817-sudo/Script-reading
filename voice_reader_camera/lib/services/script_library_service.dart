import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// A locally stored text script shown in the user's Script Book.
class SavedScript {
  const SavedScript({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.wordCount,
    required this.lineCount,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int wordCount;
  final int lineCount;

  factory SavedScript.fromJson(Map<String, dynamic> json) {
    return SavedScript(
      id: json['id'] as String,
      title: json['title'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      wordCount: (json['wordCount'] as num).toInt(),
      lineCount: (json['lineCount'] as num).toInt(),
    );
  }

  Map<String, Object> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'wordCount': wordCount,
        'lineCount': lineCount,
      };
}

/// File-backed script library. Script bodies stay in app-private storage;
/// only small metadata records are kept in the JSON index.
class ScriptLibraryService {
  ScriptLibraryService({
    Future<Directory> Function()? documentsDirectoryProvider,
    int Function()? timestampProvider,
  })  : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory,
        _timestampProvider =
            timestampProvider ?? _defaultTimestamp;

  final Future<Directory> Function() _documentsDirectoryProvider;
  final int Function() _timestampProvider;
  int _allocationSequence = 0;

  static int _defaultTimestamp() => DateTime.now().microsecondsSinceEpoch;

  Future<Directory> getScriptsDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory('${documents.path}/scripts');
    await directory.create(recursive: true);
    return directory;
  }

  File _scriptFile(Directory directory, String id) {
    _validateId(id);
    return File('${directory.path}/$id.txt');
  }

  File _indexFile(Directory directory) =>
      File('${directory.path}/library.json');

  void _validateId(String id) {
    if (!RegExp(r'^script_[0-9]+_[0-9]+$').hasMatch(id)) {
      throw ArgumentError.value(id, 'id', 'Invalid saved-script identifier.');
    }
  }

  Future<List<SavedScript>> listScripts() async {
    final directory = await getScriptsDirectory();
    await _recoverDirectoryWrites(directory);
    final index = _indexFile(directory);
    await _recoverInterruptedWrite(index);
    final byId = <String, SavedScript>{};
    var rebuildIndex = !await index.exists();

    if (!rebuildIndex) {
      try {
        final decoded = jsonDecode(await index.readAsString());
        if (decoded is! List) {
          await _preserveCorruptIndex(index);
          rebuildIndex = true;
        } else {
          for (final entry in decoded) {
            if (entry is! Map) {
              rebuildIndex = true;
              continue;
            }
            try {
              final script = SavedScript.fromJson(
                Map<String, dynamic>.from(entry),
              );
              _validateId(script.id);
              final body = _scriptFile(directory, script.id);
              await _recoverInterruptedWrite(body);
              if (await body.exists()) {
                final previous = byId[script.id];
                if (previous == null) {
                  byId[script.id] = script;
                } else {
                  rebuildIndex = true;
                  if (script.updatedAt.isAfter(previous.updatedAt)) {
                    byId[script.id] = script;
                  }
                }
              } else {
                rebuildIndex = true;
              }
            } on FormatException {
              rebuildIndex = true;
            } on TypeError {
              rebuildIndex = true;
            } on ArgumentError {
              rebuildIndex = true;
            }
          }
        }
      } on FormatException {
        await _preserveCorruptIndex(index);
        rebuildIndex = true;
      }
    }

    // Body files hold the script text; recover valid files omitted by the index.
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final filename = entity.uri.pathSegments.isEmpty
          ? ''
          : entity.uri.pathSegments.last;
      final match = RegExp(r'^(script_[0-9]+_[0-9]+)\.txt$')
          .firstMatch(filename);
      if (match == null) continue;

      final id = match.group(1)!;
      if (byId.containsKey(id)) continue;

      try {
        final body = _scriptFile(directory, id);
        await _recoverInterruptedWrite(body);
        if (!await body.exists()) continue;
        final contents = await body.readAsString();
        if (contents.trim().isEmpty) continue;
        byId[id] = _metadataForRecoveredScript(id, contents);
        rebuildIndex = true;
      } on FileSystemException {
        // A body that disappeared or cannot be read is not recoverable.
      } on FormatException {
        // Ignore body files that are not valid UTF-8 text.
      } on ArgumentError {
        // Ignore IDs whose timestamps cannot be represented by DateTime.
      }
    }

    final scripts = byId.values.toList()
      ..sort((a, b) {
        final updated = b.updatedAt.compareTo(a.updatedAt);
        return updated != 0 ? updated : b.id.compareTo(a.id);
      });

    if (rebuildIndex) {
      await _writeIndex(directory, scripts);
    }
    return List.unmodifiable(scripts);
  }
  SavedScript _metadataForRecoveredScript(String id, String contents) {
    final timestamp = int.parse(id.split('_')[1]);
    final recoveredAt = DateTime.fromMicrosecondsSinceEpoch(
      timestamp,
      isUtc: true,
    );
    final firstLine = contents
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => 'Untitled Script');

    return SavedScript(
      id: id,
      title: _truncateTitle(firstLine),
      createdAt: recoveredAt,
      updatedAt: recoveredAt,
      wordCount: RegExp(r'\S+').allMatches(contents).length,
      lineCount: contents
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .length,
    );
  }

  Future<void> _preserveCorruptIndex(File index) async {
    var backup = File(index.path + '.corrupt');
    var suffix = 0;
    while (await backup.exists()) {
      backup = File(index.path + '.corrupt.' +
          _timestampProvider().toString() + '_' + suffix.toString());
      suffix++;
    }
    await index.rename(backup.path);
  }
  Future<String> loadScript(String id) async {
    final directory = await getScriptsDirectory();
    final file = _scriptFile(directory, id);
    await _recoverInterruptedWrite(file);
    if (!await file.exists()) {
      throw FileSystemException('Saved script was not found.', file.path);
    }
    return file.readAsString();
  }

  Future<SavedScript> saveScript(
    String text, {
    String? title,
    String? id,
  }) async {
    if (text.trim().isEmpty) {
      throw ArgumentError.value(text, 'text', 'Script text cannot be empty.');
    }

    final directory = await getScriptsDirectory();
    final existingScripts = await listScripts();
    SavedScript? existing;
    if (id != null) {
      _validateId(id);
      for (final script in existingScripts) {
        if (script.id == id) {
          existing = script;
          break;
        }
      }
      if (existing == null) {
        throw ArgumentError.value(id, 'id', 'Saved script does not exist.');
      }
    }

    final effectiveId = id ?? await _nextAvailableId(directory, existingScripts);
    final now = DateTime.now().toUtc();
    final firstLine = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => 'Untitled Script');
    final requestedTitle = title?.trim();
    final effectiveTitle = (requestedTitle == null || requestedTitle.isEmpty)
        ? (existing?.title ?? _truncateTitle(firstLine))
        : _truncateTitle(requestedTitle);

    final saved = SavedScript(
      id: effectiveId,
      title: effectiveTitle,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      wordCount: RegExp(r'\S+').allMatches(text).length,
      lineCount: text
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .length,
    );

    await _writeAtomically(_scriptFile(directory, effectiveId), text);
    final nextScripts = [
      saved,
      ...existingScripts.where((script) => script.id != effectiveId),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await _writeIndex(directory, nextScripts);
    return saved;
  }

  Future<void> clearAll() async {
    final directory = await getScriptsDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<bool> deleteScript(String id) async {
    _validateId(id);
    final directory = await getScriptsDirectory();
    final existingScripts = await listScripts();
    final exists = existingScripts.any((script) => script.id == id);
    if (!exists) return false;

    final file = _scriptFile(directory, id);
    if (await file.exists()) await file.delete();
    await _writeIndex(
      directory,
      existingScripts.where((script) => script.id != id).toList(),
    );
    return true;
  }

  Future<String> _nextAvailableId(
    Directory directory,
    List<SavedScript> existingScripts,
  ) async {
    final knownIds = existingScripts.map((script) => script.id).toSet();
    while (true) {
      final candidate = _nextId();
      if (knownIds.contains(candidate)) continue;
      if (await _scriptFile(directory, candidate).exists()) continue;
      return candidate;
    }
  }

  String _nextId() {
    final stamp = _timestampProvider();
    final sequence = _allocationSequence++;
    return 'script_${stamp}_$sequence';
  }

  String _truncateTitle(String value) {
    final title = value.trim();
    if (title.length <= 48) return title;
    return '${title.substring(0, 45).trimRight()}…';
  }

  Future<void> _writeIndex(
    Directory directory,
    List<SavedScript> scripts,
  ) async {
    await _writeAtomically(
      _indexFile(directory),
      jsonEncode(scripts.map((script) => script.toJson()).toList()),
    );
  }

  Future<void> _writeAtomically(File destination, String contents) async {
    await _recoverInterruptedWrite(destination);
    final temporary = File('${destination.path}.tmp');
    final backup = File('${destination.path}.bak');

    try {
      await temporary.writeAsString(contents, flush: true);
      if (await temporary.readAsString() != contents) {
        throw FileSystemException(
          'Temporary file verification failed.',
          temporary.path,
        );
      }
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }

    try {
      // Keep the previous file recoverable until the replacement is verified.
      if (await destination.exists()) {
        await destination.rename(backup.path);
      }
      await temporary.rename(destination.path);
      if (await destination.readAsString() != contents) {
        throw FileSystemException(
          'Committed file verification failed.',
          destination.path,
        );
      }
    } catch (_) {
      // Restore the previous version if promotion failed. If recovery itself
      // cannot complete, leave .bak intact for the next read to recover.
      try {
        if (await backup.exists()) {
          if (await destination.exists()) await destination.delete();
          await backup.rename(destination.path);
        }
      } catch (_) {
        // Preserve the original error and the backup recovery source.
      }
      rethrow;
    } finally {
      if (await temporary.exists()) {
        await temporary.delete();
      }
    }

    if (await backup.exists()) {
      try {
        await backup.delete();
      } on FileSystemException {
        // The committed file is valid; stale backup cleanup can retry on read.
      }
    }
  }

  Future<void> _recoverDirectoryWrites(Directory directory) async {
    final entries = await directory.list(followLinks: false).toList();
    for (final entry in entries) {
      if (entry is! File) continue;
      final path = entry.path;
      if (!path.endsWith('.bak') && !path.endsWith('.tmp')) continue;
      await _recoverInterruptedWrite(
        File(path.substring(0, path.length - 4)),
      );
    }
  }

  Future<bool> _isValidRecoveryDestination(File destination) async {
    try {
      final contents = await destination.readAsString();
      if (destination.path.endsWith('.json')) {
        final decoded = jsonDecode(contents);
        if (decoded is! List) return false;
        for (final entry in decoded) {
          if (entry is! Map) return false;
          final script = SavedScript.fromJson(
            Map<String, dynamic>.from(entry),
          );
          _validateId(script.id);
        }
        return true;
      }
      return contents.trim().isNotEmpty;
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    } on TypeError {
      return false;
    } on ArgumentError {
      return false;
    }
  }

  Future<void> _recoverInterruptedWrite(File destination) async {
    final temporary = File('${destination.path}.tmp');
    final backup = File('${destination.path}.bak');

    if (await backup.exists()) {
      if (await destination.exists()) {
        final destinationIsValid =
            await _isValidRecoveryDestination(destination);
        if (destinationIsValid) {
          // A verified replacement is committed; remove its stale rollback.
          await backup.delete();
        } else {
          // An invalid promoted file must not displace the last known-good copy.
          await destination.delete();
          await backup.rename(destination.path);
        }
      } else {
        await backup.rename(destination.path);
      }
    }

    if (await temporary.exists()) {
      try {
        await temporary.delete();
      } on FileSystemException {
        // A stale partial file is never promoted; leave it for the next pass.
      }
    }
  }
}
