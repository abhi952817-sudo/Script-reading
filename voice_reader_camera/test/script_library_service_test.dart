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

  test('restores the previous script body when the metadata index cannot be committed',
      () async {
    final service = createService();
    final original = await service.saveScript(
      'Original body stays intact.',
      title: 'Original title',
    );
    final blockedIndexTemp =
        Directory('${temporaryDirectory.path}/scripts/library.json.tmp');
    await blockedIndexTemp.create();

    await expectLater(
      service.saveScript(
        'Uncommitted replacement body.',
        id: original.id,
        title: 'Replacement title',
      ),
      throwsA(isA<FileSystemException>()),
    );

    expect(await service.loadScript(original.id), 'Original body stays intact.');
    expect((await service.listScripts()).single.title, 'Original title');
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

  test('repairs stale metadata after a delete index write fails', () async {
    final service = createService();
    final saved = await service.saveScript('Delete this body', title: 'Delete me');
    final scriptsDirectory = Directory('${temporaryDirectory.path}/scripts');
    final blockedIndexTemp = Directory('${scriptsDirectory.path}/library.json.tmp');
    await blockedIndexTemp.create();

    await expectLater(
      service.deleteScript(saved.id),
      throwsA(isA<FileSystemException>()),
    );
    expect(await File('${scriptsDirectory.path}/${saved.id}.txt').exists(), isFalse);

    await blockedIndexTemp.delete();
    expect(await service.listScripts(), isEmpty);
    expect(
      jsonDecode(await File('${scriptsDirectory.path}/library.json').readAsString()),
      isEmpty,
    );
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

  test('recovers saved scripts and preserves a backup when the index is corrupt',
      () async {
    final service = createService();
    final saved = await service.saveScript(
      'Morning update\nRecover this saved script.',
      title: 'Morning News',
    );
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    await index.writeAsString('{truncated json', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, saved.id);
    expect(recovered.single.title, 'Morning update');
    expect(await service.loadScript(saved.id),
        'Morning update\nRecover this saved script.');
    expect(await File('${index.path}.corrupt').readAsString(),
        '{truncated json');
    expect(jsonDecode(await index.readAsString()), isA<List<dynamic>>());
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
    expect(jsonDecode(await index.readAsString()), isA<List<dynamic>>());
    expect(jsonDecode(await index.readAsString()), hasLength(1));
  });

  test('deduplicates repeated metadata rows while repairing the index', () async {
    final service = createService();
    final saved = await service.saveScript('One saved body', title: 'One script');
    final index = File('${temporaryDirectory.path}/scripts/library.json');
    final row = (jsonDecode(await index.readAsString()) as List).single;
    await index.writeAsString(jsonEncode([row, row]), flush: true);

    final listed = await service.listScripts();

    expect(listed, hasLength(1));
    expect(listed.single.id, saved.id);
    expect(jsonDecode(await index.readAsString()), hasLength(1));
  });

  test('skips invalid UTF-8 orphan files while recovering valid scripts', () async {
    final service = createService();
    final scriptsDirectory = Directory('${temporaryDirectory.path}/scripts');
    await scriptsDirectory.create(recursive: true);
    final invalid = File('${scriptsDirectory.path}/script_888_0.txt');
    await invalid.writeAsBytes([0xFF, 0xFE, 0xFF], flush: true);
    final valid = File('${scriptsDirectory.path}/script_888_1.txt');
    await valid.writeAsString('Valid recovered title\nValid body', flush: true);
    final index = File('${scriptsDirectory.path}/library.json');
    await index.writeAsString('[]', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, 'script_888_1');
    expect(await valid.exists(), isTrue);
    expect(await invalid.exists(), isTrue);
    expect(jsonDecode(await index.readAsString()), hasLength(1));
  });

  test('recovers orphan body files when the metadata index is missing', () async {
    final service = createService();
    final scriptsDirectory = Directory(temporaryDirectory.path + '/scripts');
    await scriptsDirectory.create(recursive: true);
    final orphan = File(scriptsDirectory.path + '/script_778_0.txt');
    await orphan.writeAsString('Missing index recovery', flush: true);

    final recovered = await service.listScripts();

    expect(recovered, hasLength(1));
    expect(recovered.single.id, 'script_778_0');
    expect(await service.loadScript('script_778_0'), 'Missing index recovery');
    expect(await File(scriptsDirectory.path + '/library.json').exists(), isTrue);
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
}
