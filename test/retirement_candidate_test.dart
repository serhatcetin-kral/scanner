import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  String? failure;
  var publications = 0;
  File store() => File('${root.path}/retirement-candidates.v1.json');
  File temp() => File('${store().path}.tmp');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('retirement-candidate-test-');
    failure = null;
    publications = 0;
    await DocumentStorageService.configureForTesting(root, fault: (checkpoint) async {
      if (checkpoint == 'retirementTempCreated') publications++;
      if (checkpoint == failure) throw FileSystemException('injected');
    });
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await root.delete(recursive: true);
  });

  test('batch registration and removal are idempotent and skip unchanged writes', () async {
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['a/1.png', 'b/2.png', 'a/1.png']);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), {'a/1.png', 'b/2.png'});
    final original = await store().readAsBytes();
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['b/2.png', 'a/1.png'], remove: ['c/missing.png']);
    expect(publications, 1);
    expect(await store().readAsBytes(), original);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['c/3.png'], remove: ['a/1.png', 'b/2.png']);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), {'c/3.png'});
    expect(publications, 2);
  });

  test('registration alone and garbage collection do not delete candidate pages', () async {
    await File('${root.path}/documents.json').writeAsString('[]');
    await Directory('${root.path}/doc').create();
    final page = await File('${root.path}/doc/page.png').writeAsBytes([1, 2]);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/page.png']);
    await DocumentStorageService.collectGarbage();
    expect(await page.readAsBytes(), [1, 2]);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), {'doc/page.png'});
  });

  test('invalid paths and contradictory changes do not create records', () async {
    for (final path in ['../file', '/doc/a', 'doc/../a', 'doc/a\\b', 'doc/']) {
      await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(add: [path]), throwsFormatException);
    }
    await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/a'], remove: ['doc/a']), throwsArgumentError);
    expect(await root.list().isEmpty, isTrue);
  });

  test('malformed store and interrupted temp are preserved and block updates', () async {
    for (final bytes in [<int>[255], utf8.encode('{'), utf8.encode('{"version":2,"paths":[]}'), utf8.encode('{"version":1,"paths":["../bad"]}')]) {
      await store().writeAsBytes(bytes);
      await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/a']), throwsFormatException);
      expect(await store().readAsBytes(), bytes);
    }
    await store().writeAsString('{"version":1,"paths":[]}');
    await temp().writeAsBytes([0, 255]);
    await expectLater(DocumentStorageService.readRetirementCandidatesForTesting(), throwsFormatException);
    await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(), throwsFormatException);
    expect(await temp().readAsBytes(), [0, 255]);
  });

  for (final checkpoint in ['retirementTempCreated', 'retirementWritten', 'retirementFlushed', 'retirementReadback', 'retirementRename']) {
    test('failure at $checkpoint retains prior store and temp evidence', () async {
      await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/old']);
      final before = await store().readAsBytes();
      failure = checkpoint;
      await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/new']), throwsA(isA<FileSystemException>()));
      final interrupted = await temp().readAsBytes();
      failure = null;
      await expectLater(DocumentStorageService.changeRetirementCandidatesForTesting(add: ['doc/new']), throwsFormatException);
      expect(await store().readAsBytes(), before);
      expect(await temp().readAsBytes(), interrupted);
    });
  }
}
