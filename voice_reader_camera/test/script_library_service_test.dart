import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:voice_reader_camera/services/script_library_service.dart';

void main() {
  late Directory temporaryDirectory;
  late int timestamp;

  ScriptLibraryService createService() => ScriptLibraryService(
        documentsDirectoryProvider: () async => temporaryDirectory,
        timestampProvider: () => timestamp++,
      );

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'ak_script_library_test_',
    );
    timestamp = 1000;
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('saves script text and metadata into the local library', () async {
    final service = createService();

    final saved = await service.saveScript(
      'Morning update\nToday we review the plan.',
      title: 'Morning News',
    );

    expect(saved.title, 'Morning News');
    expect(saved.wordCount, 7);
    expect(saved.lineCount, 2);
    expect(await service.loadScript(saved.id),
        'Morning update\nToday we review the plan.');

    final listed = await service.listScripts();
    expect(listed, hasLength(1));
    expect(listed.single.id, saved.id);
    expect(listed.single.title, 'Morning News');
  });

  test('updates an existing entry without changing its identity or creation time',
      () async {
    final service = createService();
    final first = await service.saveScript(
      'First version of the script',
      title: 'Draft',
    );

    final updated = await service.saveScript(
      'Second version\nWith another line',
      id: first.id,
      title: 'Final Draft',
    );

    expect(updated.id, first.id);
    expect(updated.createdAt, first.createdAt);
    expect(updated.title, 'Final Draft');
    expect(updated.wordCount, 5);
    expect(updated.lineCount, 2);
    expect(await service.listScripts(), hasLength(1));
    expect(await service.loadScript(first.id), 'Second version\nWith another line');
  });

  test('lists newest saved scripts first and deletes only the selected entry',
      () async {
    final service = createService();
    final first = await service.saveScript('First script', title: 'First');
    final second = await service.saveScript('Second script', title: 'Second');

    expect((await service.listScripts()).map((item) => item.id),
        [second.id, first.id]);

    expect(await service.deleteScript(first.id), isTrue);
    expect(await service.deleteScript(first.id), isFalse);
    expect((await service.listScripts()).map((item) => item.id), [second.id]);
    expect(await service.loadScript(second.id), 'Second script');
  });

  test('derives a safe title from the first non-empty line', () async {
    final service = createService();
    final saved = await service.saveScript('\n\nA long first line\nSecond line');

    expect(saved.title, 'A long first line');
  });

  test('rejects empty scripts and unknown update identifiers', () async {
    final service = createService();

    await expectLater(
      service.saveScript('  \n  '),
      throwsArgumentError,
    );
    await expectLater(
      service.saveScript('valid text', id: 'script_900_0'),
      throwsArgumentError,
    );
    expect(await service.listScripts(), isEmpty);
  });

  test('a new service instance can reopen the same local library', () async {
    final service = createService();
    final saved = await service.saveScript(
      'This script survives service recreation.',
      title: 'Persistent',
    );

    final nextService = ScriptLibraryService(
      documentsDirectoryProvider: () async => temporaryDirectory,
      // Simulate a timestamp collision after an app/service restart.
      timestampProvider: () => 1000,
    );

    expect((await nextService.listScripts()).single.id, saved.id);
    expect(await nextService.loadScript(saved.id),
        'This script survives service recreation.');

    final second = await nextService.saveScript(
      'A second script must not replace the first file.',
      title: 'Second',
    );
    expect(second.id, isNot(saved.id));
    expect(await nextService.listScripts(), hasLength(2));
    expect(await nextService.loadScript(saved.id),
        'This script survives service recreation.');
    expect(
      await nextService.loadScript(second.id),
      'A second script must not replace the first file.',
    );
  });

  test('recovers orphan body files when the metadata index is valid', () async {
    final service = createService();
    final scriptsDirectory = Directory('${temporaryDirectory.path}/scripts');
    await scriptsDirectory.create(recursive: true);
    final orphan = File('${scriptsDirectory.path}/script_777_0.txt');
    await orphan.writeAsString('Recovered title\nSecond line here', flush: true);
    final index = File('${scriptsDirectory.path}/library.json');
    await index.writeAsString('[]', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, 'script_777_0');
    expect(recovered.single.title, 'Recovered title');
    expect(recovered.single.wordCount, 5);
    expect(recovered.single.lineCount, 2);
    expect(await service.loadScript('script_777_0'),
        'Recovered title\nSecond line here');
    expect(jsonDecode(await index.readAsString()), hasLength(1));
  });

  test('recovers orphan body files when the metadata index is missing', () async {
    final service = createService();
    final scriptsDirectory = Directory('${temporaryDirectory.path}/scripts');
    await scriptsDirectory.create(recursive: true);
    final orphan = File('${scriptsDirectory.path}/script_778_0.txt');
    await orphan.writeAsString('Missing index recovery', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, 'script_778_0');
    expect(await service.loadScript('script_778_0'), 'Missing index recovery');
    expect(await File('${scriptsDirectory.path}/library.json').exists(), isTrue);
  });

  test('preserves and rebuilds a corrupt metadata index from saved bodies', () async {
    final service = createService();
    final saved = await service.saveScript(
      'Recover this body after index corruption.',
      title: 'Recoverable',
    );
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    await index.writeAsString('{truncated json', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, saved.id);
    expect(await service.loadScript(saved.id),
        'Recover this body after index corruption.');
    expect(await File('${index.path}.corrupt').readAsString(),
        '{truncated json');
    expect(jsonDecode(await index.readAsString()), hasLength(1));
  });


  test('deduplicates repeated metadata rows and persists the repaired index', () async {
    final service = createService();
    final saved = await service.saveScript(
      'One body with one canonical metadata record.',
      title: 'Canonical',
    );
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    final originalRows = jsonDecode(await index.readAsString()) as List<dynamic>;
    await index.writeAsString(
      jsonEncode([originalRows.single, originalRows.single]),
      flush: true,
    );

    final listed = await service.listScripts();
    final persistedRows = jsonDecode(await index.readAsString()) as List<dynamic>;

    expect(listed, hasLength(1));
    expect(listed.single.id, saved.id);
    expect(persistedRows, hasLength(1));
  });

  test('restores valid index backup when promoted index is partial', () async {
    final service = createService();
    final saved = await service.saveScript(
      'The original body is available for index recovery.',
      title: 'Custom Original Title',
    );
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    final backup = File('${index.path}.bak');
    await index.rename(backup.path);
    await index.writeAsString('{"partial":', flush: true);

    final listed = await service.listScripts();

    expect(listed, hasLength(1));
    expect(listed.single.id, saved.id);
    expect(listed.single.title, 'Custom Original Title');
    expect(await index.exists(), isTrue);
    expect(await backup.exists(), isFalse);
  });

  test('restores the committed index after an interrupted replacement', () async {
    final service = createService();
    final saved = await service.saveScript(
      'Index recovery must retain the saved script.',
      title: 'Index Recovery',
    );
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    final backup = File('${index.path}.bak');
    final temporary = File('${index.path}.tmp');
    await index.rename(backup.path);
    await temporary.writeAsString('partial index', flush: true);

    final listed = await service.listScripts();

    expect(listed, hasLength(1));
    expect(listed.single.id, saved.id);
    expect(await index.exists(), isTrue);
    expect(await backup.exists(), isFalse);
    expect(await temporary.exists(), isFalse);
  });

  test('restores the committed script body after an interrupted replacement', () async {
    final service = createService();
    const original = 'The original script body must survive.';
    final saved = await service.saveScript(original, title: 'Body Recovery');
    final directory = Directory('${temporaryDirectory.path}/scripts');
    final body = File('${directory.path}/${saved.id}.txt');
    final backup = File('${body.path}.bak');
    final temporary = File('${body.path}.tmp');
    await body.rename(backup.path);
    await temporary.writeAsString('partial replacement body', flush: true);

    final loaded = await service.loadScript(saved.id);

    expect(loaded, original);
    expect(await body.exists(), isTrue);
    expect(await backup.exists(), isFalse);
    expect(await temporary.exists(), isFalse);
  });

  test('keeps the committed body and removes a stale backup after replacement', () async {
    final service = createService();
    final saved = await service.saveScript('First version', title: 'Body Commit');
    final directory = Directory('${temporaryDirectory.path}/scripts');
    final body = File('${directory.path}/${saved.id}.txt');
    final backup = File('${body.path}.bak');
    await body.writeAsString('Committed replacement', flush: true);
    await backup.writeAsString('Obsolete prior body', flush: true);

    final loaded = await service.loadScript(saved.id);

    expect(loaded, 'Committed replacement');
    expect(await backup.exists(), isFalse);
  });

}
