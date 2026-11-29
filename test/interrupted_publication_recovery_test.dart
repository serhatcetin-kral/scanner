import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? fail;
  var revisionCount = 0;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('publication-recovery-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == 'revisionRename') revisionCount++;
      if (point == fail && (point != 'revisionRename' || revisionCount == 4)) {
        throw FileSystemException('Injected $point');
      }
    });
  });
  tearDown(() async {
    fail = null;
    revisionCount = 0;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<void> restart() async {
    await DocumentStorageService.configureForTesting(null);
    await DocumentStorageService.configureForTesting(root);
  }

  test('recovers a validated unpublished prepared manifest on next mutation', () async {
    fail = 'manifestReadback';
    await expectLater(DocumentStorageService.saveDocument(name: 'failed', sourceImagePaths: [source.path]), throwsA(isA<FileSystemException>()));
    final temp = (await root.list().toList()).singleWhere((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.tmp'));
    await restart();
    await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [source.path]);
    expect(await File(temp.path).exists(), isFalse);
    expect(await File(temp.path.substring(0, temp.path.length - 4)).exists(), isTrue);
    expect((await DocumentStorageService.loadDocuments()).single.name, 'saved');
  });

  test('recovers committed revision after restart and repeat mutation', () async {
    fail = 'revisionRename';
    final doc = await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [source.path]);
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.tmp')), hasLength(1));
    await restart();
    final renamed = await DocumentStorageService.renameDocument(document: doc, newName: 'renamed');
    await DocumentStorageService.renameDocument(document: renamed, newName: 'again');
    expect((await DocumentStorageService.loadDocuments()).single.name, 'again');
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.tmp')), isEmpty);
  });

  for (final checkpoint in ['retirementReadback', 'authorityWritten']) {
    test('recovers $checkpoint interruption idempotently after restart', () async {
      final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
      final second = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
      fail = checkpoint;
      await DocumentStorageService.deleteDocument(first);
      final original = await File(first.pagePaths.single).readAsBytes();
      expect((await root.list().toList()).where((e) => e.path.endsWith('.tmp') && (e.path.contains('retirement-candidates.') || e.path.contains('retirement-authority.'))), hasLength(1));
      await restart();
      final renamed = await DocumentStorageService.renameDocument(document: second, newName: 'next');
      await DocumentStorageService.renameDocument(document: renamed, newName: 'last');
      expect((await DocumentStorageService.loadDocuments()).single.name, 'last');
      expect((await root.list().toList()).where((e) => e.path.endsWith('.tmp') && (e.path.contains('retirement-candidates.') || e.path.contains('retirement-authority.'))), isEmpty);
      expect(original, isNotEmpty);
      expect(await source.exists(), isTrue);
    });
  }

  test('malformed authority temp remains intact and blocks mutation', () async {
    final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    final second = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
    fail = 'authorityWritten';
    await DocumentStorageService.deleteDocument(first);
    final temp = (await root.list().toList()).singleWhere((e) => e.path.contains('retirement-authority.') && e.path.endsWith('.tmp'));
    await File(temp.path).writeAsString('{');
    await restart();
    await expectLater(DocumentStorageService.renameDocument(document: second, newName: 'next'), throwsStateError);
    expect(await File(temp.path).readAsString(), '{');
    expect(await File(first.pagePaths.single).exists(), isTrue);
    expect(await File(second.pagePaths.single).exists(), isTrue);
  });
  test('conflicting candidate temp preserves both generations and blocks mutation', () async {
    final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    final second = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
    await DocumentStorageService.changeRetirementCandidatesForTesting(add: ['legacy/page.png']);
    final store = File('${root.path}/retirement-candidates.v1.json');
    final original = await store.readAsBytes();
    fail = 'retirementReadback';
    await DocumentStorageService.deleteDocument(first);
    final temp = File('${store.path}.tmp');
    await temp.writeAsString('{"version":1,"paths":[]}');
    await restart();
    await expectLater(DocumentStorageService.renameDocument(document: second, newName: 'next'), throwsStateError);
    expect(await temp.readAsString(), '{"version":1,"paths":[]}');
    expect(await store.readAsBytes(), original);
    expect(await File(first.pagePaths.single).exists(), isTrue);
  });

  test('failed recovery publication remains retryable on next mutation', () async {
    final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    final second = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
    fail = 'authorityWritten';
    await DocumentStorageService.deleteDocument(first);
    fail = 'authorityRecoveryRename';
    await expectLater(DocumentStorageService.renameDocument(document: second, newName: 'next'), throwsStateError);
    expect((await root.list().toList()).where((e) => e.path.contains('retirement-authority.') && e.path.endsWith('.tmp')), hasLength(1));
    fail = null;
    final renamed = await DocumentStorageService.renameDocument(document: second, newName: 'next');
    expect(renamed.name, 'next');
    expect((await root.list().toList()).where((e) => e.path.contains('retirement-authority.') && e.path.endsWith('.tmp')), isEmpty);
  });

}
