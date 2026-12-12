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
    final index = _indexFile(directory);
    if (!await index.exists()) return const [];

    dynamic decoded;
    try {
      decoded = jsonDecode(await index.readAsString());
      if (decoded is! List) {
        throw const FormatException('The local script index is invalid.');
      }
    } on FormatException {
      // Keep the user's script body files recoverable if the small metadata
      // index is truncated or corrupted by an interrupted write.
      return _recoverScriptsFromFiles(directory, index);
    }

    final scripts = <SavedScript>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      try {
        final script = SavedScript.fromJson(
          Map<String, dynamic>.from(entry),
        );
        _validateId(script.id);
        if (await _scriptFile(directory, script.id).exists()) {
          scripts.add(script);
        }
      } on FormatException {
        // Ignore an invalid metadata row without losing other saved scripts.
      } on TypeError {
        // Ignore an invalid metadata row without losing other saved scripts.
      } on ArgumentError {
        // Ignore an invalid metadata row without losing other saved scripts.
      }
    }
    // A body file can be flushed successfully while the following index
    // update fails. Recover orphaned scripts even when the JSON index itself
    // remains valid (for example, after low storage or process termination).
    final knownIds = scripts.map((script) => script.id).toSet();
    var recoveredOrphan = false;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!RegExp(r'^script_[0-9]+_[0-9]+\\.txt
    Directory directory,
    File damagedIndex,
  ) async {
    final recovered = <SavedScript>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!RegExp(r'^script_[0-9]+_[0-9]+\.txt$').hasMatch(name)) {
        continue;
      }
      final id = name.substring(0, name.length - 4);
      try {
        final contents = await entity.readAsString();
        final stat = await entity.stat();
        final firstLine = contents
            .split(RegExp(r'\r?\n'))
            .map((line) => line.trim())
            .firstWhere(
              (line) => line.isNotEmpty,
              orElse: () => 'Untitled Script',
            );
        recovered.add(
          SavedScript(
            id: id,
            title: _truncateTitle(firstLine),
            createdAt: stat.changed.toUtc(),
            updatedAt: stat.modified.toUtc(),
            wordCount: RegExp(r'\S+').allMatches(contents).length,
            lineCount: contents
                .split(RegExp(r'\r?\n'))
                .where((line) => line.trim().isNotEmpty)
                .length,
          ),
        );
      } on FileSystemException {
        // A file that cannot be read is not advertised as a usable script.
      }
    }

    recovered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    // Preserve the damaged index before rebuilding it from script body files.
    var backup = File(damagedIndex.path + '.corrupt');
    var suffix = 1;
    while (await backup.exists()) {
      backup = File(damagedIndex.path + '.corrupt.' + suffix.toString());
      suffix++;
    }
    await damagedIndex.copy(backup.path);
    await _writeIndex(directory, recovered);
    return List.unmodifiable(recovered);
  }

  Future<String> loadScript(String id) async {
    final directory = await getScriptsDirectory();
    final file = _scriptFile(directory, id);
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
    final temporary = File('${destination.path}.tmp');
    if (await temporary.exists()) await temporary.delete();
    await temporary.writeAsString(contents, flush: true);
    // Rename the fully flushed temporary file over the destination in one
    // filesystem operation. Deleting the destination first could permanently
    // lose the last good script/index if the rename then failed.
    await temporary.rename(destination.path);
  }
}
).hasMatch(name)) continue;
      final id = name.substring(0, name.length - 4);
      if (knownIds.contains(id)) continue;
      try {
        final contents = await entity.readAsString();
        final stat = await entity.stat();
        final firstLine = contents
            .split(RegExp(r'\\r?\\n'))
            .map((line) => line.trim())
            .firstWhere((line) => line.isNotEmpty, orElse: () => 'Untitled Script');
        scripts.add(SavedScript(
          id: id,
          title: _truncateTitle(firstLine),
          createdAt: stat.changed.toUtc(),
          updatedAt: stat.modified.toUtc(),
          wordCount: RegExp(r'\\S+').allMatches(contents).length,
          lineCount: contents.split(RegExp(r'\\r?\\n'))
              .where((line) => line.trim().isNotEmpty).length,
        ));
        knownIds.add(id);
        recoveredOrphan = true;
      } on FileSystemException {
        // Leave unreadable body files untouched and out of the visible list.
      }
    }
    if (recoveredOrphan) await _writeIndex(directory, scripts);
    scripts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(scripts);
  }

  Future<List<SavedScript>> _recoverScriptsFromFiles(
    Directory directory,
    File damagedIndex,
  ) async {
    final recovered = <SavedScript>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!RegExp(r'^script_[0-9]+_[0-9]+\.txt$').hasMatch(name)) {
        continue;
      }
      final id = name.substring(0, name.length - 4);
      try {
        final contents = await entity.readAsString();
        final stat = await entity.stat();
        final firstLine = contents
            .split(RegExp(r'\r?\n'))
            .map((line) => line.trim())
            .firstWhere(
              (line) => line.isNotEmpty,
              orElse: () => 'Untitled Script',
            );
        recovered.add(
          SavedScript(
            id: id,
            title: _truncateTitle(firstLine),
            createdAt: stat.changed.toUtc(),
            updatedAt: stat.modified.toUtc(),
            wordCount: RegExp(r'\S+').allMatches(contents).length,
            lineCount: contents
                .split(RegExp(r'\r?\n'))
                .where((line) => line.trim().isNotEmpty)
                .length,
          ),
        );
      } on FileSystemException {
        // A file that cannot be read is not advertised as a usable script.
      }
    }

    recovered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    // Preserve the damaged index before rebuilding it from script body files.
    var backup = File(damagedIndex.path + '.corrupt');
    var suffix = 1;
    while (await backup.exists()) {
      backup = File(damagedIndex.path + '.corrupt.' + suffix.toString());
      suffix++;
    }
    await damagedIndex.copy(backup.path);
    await _writeIndex(directory, recovered);
    return List.unmodifiable(recovered);
  }

  Future<String> loadScript(String id) async {
    final directory = await getScriptsDirectory();
    final file = _scriptFile(directory, id);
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
    final temporary = File('${destination.path}.tmp');
    if (await temporary.exists()) await temporary.delete();
    await temporary.writeAsString(contents, flush: true);
    // Rename the fully flushed temporary file over the destination in one
    // filesystem operation. Deleting the destination first could permanently
    // lose the last good script/index if the rename then failed.
    await temporary.rename(destination.path);
  }
}
