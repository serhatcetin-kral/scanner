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
    sandbox = await Directory.systemTemp.createTemp('production-transaction-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(
      root,
      fault: (point) async {
        if (point == fail) throw FileSystemException('Injected $point');
      },
    );
  });
  tearDown(() async {
    fail = null;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  test(
    'interrupted staging retains published ownership and copied pages',
    () async {
      await expectLater(
        DocumentStorageService.saveDocument(
          name: 'test',
          sourceImagePaths: [source.path, '${sandbox.path}/missing.png'],
        ),
        throwsFormatException,
      );
      final manifestFile = (await root.list().toList()).singleWhere(
        (e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json'),
      );
      final manifest = jsonDecode(await File(manifestFile.path).readAsString());
      expect(manifest['operation'], 'save');
      expect(manifest['plannedPages'], hasLength(2));
      final staged = File('${root.path}/${manifest['plannedPages'][0]}');
      expect(await staged.exists(), isTrue);
      await DocumentStorageService.collectGarbage();
      expect(await staged.exists(), isTrue);
      expect(await File(manifestFile.path).exists(), isTrue);
    },
  );

  test('manifest publication failure creates no staged page', () async {
    fail = 'manifestReadback';
    await expectLater(
      DocumentStorageService.saveDocument(
        name: 'test',
        sourceImagePaths: [source.path],
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect((await root.list().toList()).whereType<Directory>(), isEmpty);
    expect(
      (await root.list().toList()).any(
        (e) => e.path.endsWith('.json.tmp') && e.path.contains('transaction.'),
      ),
      isTrue,
    );
  });
  test('successful save and replacement transfer evidence and retain pages', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [source.path]);
    final replacement = await DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [source.path]);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), contains('${doc.id}/${doc.pagePaths.single.split('/').last}'));
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    expect(await File(replacement.pagePaths.single).exists(), isTrue);
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), isEmpty);
    expect((await root.list().toList()).where((e) => e.path.contains('documents.recovery.')), isEmpty);
  });

  test('failure before metadata commit retains metadata-prepared evidence', () async {
    fail = 'metadataCommit';
    // Initialize first so the injected failure targets the document commit.
    fail = null;
    await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    fail = 'metadataCommit';
    await expectLater(DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]), throwsA(isA<FileSystemException>()));
    final file = (await root.list().toList()).singleWhere((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json'));
    final record = jsonDecode(await File(file.path).readAsString());
    expect(record['phase'], 'metadata-prepared');
    expect((await DocumentStorageService.loadDocuments()).map((d) => d.name), ['first']);
  });

  test('post-commit retirement failure returns saved document and reconciles repeatedly', () async {
    fail = 'manifestRetire';
    final doc = await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [source.path]);
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    expect((await root.list().toList()).any((e) => e.path.contains('transaction.v1.')), isTrue);
    fail = null;
    await DocumentStorageService.reconcileTransactionsForTesting();
    await DocumentStorageService.reconcileTransactionsForTesting();
    expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), isEmpty);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

}
