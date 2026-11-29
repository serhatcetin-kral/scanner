import 'dart:convert';
import 'dart:io';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? fail;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('authority-reclaim-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == fail) throw FileSystemException('injected');
    });
  });
  tearDown(() async {
    fail = null;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });
  Future<List<FileSystemEntity>> authorities() async => (await root.list().toList()).where((e) => e.path.contains('retirement-authority.')).toList();

  test('backup protects retired page until rotation then authority is retired', () async {
    final old = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final next = await DocumentStorageService.updateDocumentPages(document: old, sourceImagePaths: [source.path]);
    expect(await File(old.pagePaths.single).exists(), isTrue);
    expect(await authorities(), hasLength(1));
    await DocumentStorageService.renameDocument(document: next, newName: 'renamed');
    expect(await File(old.pagePaths.single).exists(), isFalse);
    expect(await authorities(), isEmpty);
    expect(await File(next.pagePaths.single).exists(), isTrue);
    expect(await source.exists(), isTrue);
  });

  test('failed deletion retains authority and retries after restart', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    await DocumentStorageService.deleteDocument(doc);
    fail = 'cleanupDelete';
    await DocumentStorageService.saveDocument(name: 'new', sourceImagePaths: [source.path]);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    expect(await authorities(), hasLength(1));
    fail = null;
    await DocumentStorageService.configureForTesting(null);
    await DocumentStorageService.configureForTesting(root);
    await DocumentStorageService.collectGarbage();
    expect(await File(doc.pagePaths.single).exists(), isFalse);
    expect(await authorities(), isEmpty);
  });

  test('legacy journal protects its path and v1 candidates cannot authorize deletion', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final relative = '${doc.id}/${doc.pagePaths.single.split('/').last}';
    await DocumentStorageService.deleteDocument(doc);
    final unknown = await File('${root.path}/${doc.id}/unknown.png').writeAsBytes([7]);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['${doc.id}/unknown.png']);
    await File('${root.path}/cleanup.json').writeAsString(jsonEncode([relative]));
    await DocumentStorageService.saveDocument(name: 'new', sourceImagePaths: [source.path]);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    expect(await unknown.exists(), isTrue);
    expect(await authorities(), hasLength(1));
  });

  test('page symlink remains untouched with authority retained', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    await DocumentStorageService.deleteDocument(doc);
    await File(doc.pagePaths.single).delete();
    await Link(doc.pagePaths.single).create(source.path);
    await DocumentStorageService.saveDocument(name: 'new', sourceImagePaths: [source.path]);
    expect(await FileSystemEntity.type(doc.pagePaths.single, followLinks: false), FileSystemEntityType.link);
    expect(await source.exists(), isTrue);
    expect(await authorities(), hasLength(1));
  });
  test('unresolved transaction protects a retired page until evidence is resolved', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final next = await DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [source.path]);
    final relative = '${doc.id}/${doc.pagePaths.single.split('/').last}';
    await DocumentStorageService.createTransactionManifestForTesting({
      'documentId': doc.id, 'operation': 'replace', 'phase': 'prepared', 'revision': 0,
      'before': '[]', 'intended': '[]', 'plannedPages': [relative], 'retirementPages': <String>[],
    });
    await DocumentStorageService.renameDocument(document: next, newName: 'renamed');
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    expect(await authorities(), hasLength(1));
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), hasLength(1));
  });

  test('a legacy-protected page does not block other verified retirements', () async {
    final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    final second = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
    await DocumentStorageService.deleteDocument(first);
    await File('${root.path}/cleanup.json').writeAsString(jsonEncode(['${first.id}/${first.pagePaths.single.split('/').last}']));
    await DocumentStorageService.deleteDocument(second);
    await DocumentStorageService.saveDocument(name: 'third', sourceImagePaths: [source.path]);
    expect(await File(first.pagePaths.single).exists(), isTrue);
    expect(await File(second.pagePaths.single).exists(), isFalse);
    expect(await authorities(), hasLength(1));
  });

}
