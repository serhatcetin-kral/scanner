import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? fault;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('authority-test-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == fault) throw FileSystemException('Injected $point');
    });
  });
  tearDown(() async {
    fault = null;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<List<FileSystemEntity>> authorityFiles() async => (await root.list().toList())
      .where((e) => e.path.contains('retirement-authority.')).toList();

  test('confirmed delete publishes linked authority before retiring manifest', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final before = await File('${root.path}/documents.json').readAsString();
    await DocumentStorageService.deleteDocument(doc);
    final authority = jsonDecode(await File((await authorityFiles()).single.path).readAsString());
    final manifest = authority['manifest'];
    expect(authority['version'], 1);
    expect(manifest['id'], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(manifest['operation'], 'delete');
    expect(manifest['before'], before);
    expect(authority['verifiedPrimary'], await File('${root.path}/documents.json').readAsString());
    expect(manifest['retirementPages'], ['${doc.id}/${doc.pagePaths.single.split('/').last}']);
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), isEmpty);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

  test('failed delete retains manifest without authority or v1 candidate', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    fault = 'metadataCommit';
    await expectLater(DocumentStorageService.deleteDocument(doc), throwsA(isA<FileSystemException>()));
    fault = null;
    expect(await authorityFiles(), isEmpty);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), hasLength(1));
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

  test('confirmed replacement records authority independent of legacy candidates', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['unknown/page.png']);
    final updated = await DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [source.path]);
    final value = jsonDecode(await File((await authorityFiles()).single.path).readAsString());
    expect(value['manifest']['operation'], 'replace');
    expect(value['manifest']['retirementPages'], ['${doc.id}/${doc.pagePaths.single.split('/').last}']);
    expect(value['verifiedPrimary'], await File('${root.path}/documents.json').readAsString());
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), contains('unknown/page.png'));
    expect(await File(updated.pagePaths.single).exists(), isTrue);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

  test('interrupted authority publication retains evidence and prevents retirement', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    fault = 'authorityWritten';
    await DocumentStorageService.deleteDocument(doc);
    fault = null;
    final temp = (await authorityFiles()).single;
    final bytes = await File(temp.path).readAsBytes();
    expect(temp.path, endsWith('.tmp'));
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), hasLength(1));
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('Recovery required'));
    expect(await File(temp.path).readAsBytes(), bytes);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });
}
