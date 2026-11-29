import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? failure;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('retirement-authority-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == failure) throw FileSystemException('Injected $point');
    });
  });

  tearDown(() async {
    failure = null;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  test('failed document deletion creates no authority or candidate and keeps page intact', () async {
    final doc = await DocumentStorageService.saveDocument(
      name: 'document', sourceImagePaths: [source.path]);
    final relative = '${doc.id}/${doc.pagePaths.single.split('/').last}';
    failure = 'metadataCommit';
    await expectLater(DocumentStorageService.deleteDocument(doc),
        throwsA(isA<FileSystemException>()));
    failure = null;
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isNot(contains(relative)));
    expect((await root.list().toList()).where((e) => e.path.contains('retirement-authority.')), isEmpty);
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    await DocumentStorageService.collectGarbage();
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isNot(contains(relative)));
  });

  test('replacement authority permits collection after backup rotation', () async {
    final doc = await DocumentStorageService.saveDocument(
      name: 'document', sourceImagePaths: [source.path]);
    final updated = await DocumentStorageService.updateDocumentPages(
      document: doc, sourceImagePaths: [source.path]);
    final relative = '${doc.id}/${doc.pagePaths.single.split('/').last}';
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), contains(relative));
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), isEmpty);
    expect((await root.list().toList()).where((e) => e.path.contains('retirement-authority.')), hasLength(1));
    await DocumentStorageService.renameDocument(document: updated, newName: 'renamed');
    await DocumentStorageService.collectGarbage();
    expect(await File(doc.pagePaths.single).exists(), isFalse);
    expect((await root.list().toList()).where((e) => e.path.contains('retirement-authority.')), isEmpty);
    expect(await File(updated.pagePaths.single).exists(), isTrue);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), contains(relative));
  });
}
