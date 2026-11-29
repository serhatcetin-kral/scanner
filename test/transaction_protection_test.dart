import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  const id = '0123456789abcdef0123456789abcdef';
  Map<String, dynamic> manifest() => {
    'operation': 'replace',
    'documentId': 'doc',
    'plannedPages': ['doc/partial.png'],
    'retirementPages': ['doc/old.png'],
    'before': '[]',
    'intended': '[]',
    'phase': 'prepared',
    'revision': 0,
  };
  File artifact() => File('${root.path}/transaction.v1.$id.json');
  File page(String name) => File('${root.path}/doc/$name');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('transaction-protection-');
    await Directory('${root.path}/doc').create();
    await File('${root.path}/documents.json').writeAsString('[]');
    await page('partial.png').writeAsBytes([1, 2, 3]);
    await page('old.png').writeAsBytes([4, 5]);
    await page('other.png').writeAsBytes([6]);
    await File('${root.path}/cleanup.json').writeAsString(jsonEncode([
      'doc/partial.png', 'doc/old.png', 'doc/other.png',
    ]));
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await root.delete(recursive: true);
  });

  for (final temp in [false, true]) {
    test('${temp ? 'temporary' : 'published'} evidence protects pages across repeated collection', () async {
      await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
      final evidence = temp ? await artifact().rename('${artifact().path}.tmp') : artifact();
      final bytes = await evidence.readAsBytes();
      for (var i = 0; i < 3; i++) {
        await DocumentStorageService.collectGarbage();
        expect(await page('partial.png').readAsBytes(), [1, 2, 3]);
        expect(await page('old.png').readAsBytes(), [4, 5]);
        expect(await evidence.readAsBytes(), bytes);
      }
      // A legacy journal entry is not verified retirement authority.
      expect(await page('other.png').exists(), isTrue);
    });
  }

  test('snapshots protect their page references', () async {
    final snapshot = jsonEncode([{'id': 'doc', 'name': 'x', 'createdAt': '2020-01-01T00:00:00.000', 'pagePaths': ['doc/other.png']}]);
    await DocumentStorageService.createTransactionManifestForTesting(manifest()..['before'] = snapshot, id: id);
    await DocumentStorageService.collectGarbage();
    expect(await page('other.png').readAsBytes(), [6]);
  });

  for (final contents in ['', '{', 'invalid utf8']) {
    test('invalid evidence defers all deletion: $contents', () async {
      final file = File('${artifact().path}.tmp');
      final bytes = contents == 'invalid utf8' ? <int>[255] : utf8.encode(contents);
      await file.writeAsBytes(bytes);
      for (var i = 0; i < 2; i++) {
        await expectLater(DocumentStorageService.collectGarbage(), throwsFormatException);
        expect(await page('other.png').readAsBytes(), [6]);
        expect(await file.readAsBytes(), bytes);
      }
      expect(await DocumentStorageService.inspectCleanupLimitation(), contains('transaction'));
    });
  }

  test('conflicting valid revisions defer deletion and retain both files', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    final original = await artifact().readAsString();
    final changed = jsonDecode(original) as Map<String, dynamic>;
    changed['revision'] = 1;
    final temp = File('${artifact().path}.tmp');
    await temp.writeAsString(jsonEncode(changed));
    await expectLater(DocumentStorageService.collectGarbage(), throwsFormatException);
    expect(await artifact().readAsString(), original);
    expect(await temp.readAsString(), jsonEncode(changed));
    expect(await page('other.png').exists(), isTrue);
  });

  test('non-regular and unknown transaction evidence defer collection', () async {
    final unknown = Directory('${root.path}/transaction.v2.unknown');
    await unknown.create();
    await expectLater(DocumentStorageService.collectGarbage(), throwsFormatException);
    expect(await page('other.png').exists(), isTrue);
    await unknown.delete();
    await Directory(artifact().path).create();
    await expectLater(DocumentStorageService.collectGarbage(), throwsFormatException);
    expect(await page('other.png').exists(), isTrue);
  });
}
