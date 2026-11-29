import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('transaction-archives-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/page.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root);
  });

  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  test('repeated successful saves and updates do not create recovery archives', () async {
    for (var i = 0; i < 3; i++) {
      var doc = await DocumentStorageService.saveDocument(
        name: 'document $i', sourceImagePaths: [source.path]);
      for (var j = 0; j < 2; j++) {
        doc = await DocumentStorageService.updateDocumentPages(
          document: doc, sourceImagePaths: [source.path]);
      }
    }
    final entries = await root.list().toList();
    expect(entries.where((e) => e.path.contains('documents.recovery.')), isEmpty);
    expect(entries.where((e) => e.path.contains('transaction.v1.')), isEmpty);
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), hasLength(6));
  });

  test('degraded previous primary is archived and healthy backup retained', () async {
    final first = await DocumentStorageService.saveDocument(
      name: 'first', sourceImagePaths: [source.path]);
    await DocumentStorageService.saveDocument(
      name: 'second', sourceImagePaths: [source.path]);
    final backup = File('${root.path}/documents.json.bak');
    final beforeBackup = await backup.readAsBytes();
    await File(first.pagePaths.single).delete();
    final degradedPrimary = await File('${root.path}/documents.json').readAsBytes();
    await DocumentStorageService.saveDocument(
      name: 'third', sourceImagePaths: [source.path]);
    expect(await backup.readAsBytes(), beforeBackup);
    final entries = await root.list().toList();
    expect(entries.where((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json')), isEmpty);
    final archives = entries.where((e) => e.path.contains('documents.recovery.')).toList();
    expect(archives, hasLength(1));
    expect(await File(archives.single.path).readAsBytes(), degradedPrimary);
  });
}
