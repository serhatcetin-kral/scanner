import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  File journal(String name) => File('${root.path}/$name');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('legacy-journal-test-');
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await root.delete(recursive: true);
  });

  test('empty inventory has no unresolved evidence', () async {
    final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
    expect(result.protectedPaths, isEmpty);
    expect(result.reasons, isEmpty);
    expect(result.deferCollection, isFalse);
  });

  test('valid and interrupted journals protect union and preserve exact bytes', () async {
    final primary = utf8.encode('[ "doc/partial.png", "doc/missing.png" ]\n');
    final temporary = utf8.encode('["doc/old.png", "doc/partial.png"]');
    await journal('cleanup.json').writeAsBytes(primary);
    await journal('cleanup.json.tmp').writeAsBytes(temporary);
    for (var i = 0; i < 2; i++) {
      final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
      expect(result.protectedPaths, {'doc/partial.png', 'doc/missing.png', 'doc/old.png'});
      expect(result.evidenceBytes['cleanup.json'], primary);
      expect(result.evidenceBytes['cleanup.json.tmp'], temporary);
      expect(result.reasons, hasLength(2));
      expect(result.deferCollection, isFalse);
      expect(await journal('cleanup.json').readAsBytes(), primary);
      expect(await journal('cleanup.json.tmp').readAsBytes(), temporary);
    }
  });

  test('mixed entries retain bounded paths while deferring uncertain collection', () async {
    final bytes = utf8.encode('["doc/good.png", 5, "../bad", "other/good.png"]');
    await journal('cleanup.json').writeAsBytes(bytes);
    final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
    expect(result.protectedPaths, {'doc/good.png', 'other/good.png'});
    expect(result.deferCollection, isTrue);
    expect(result.reasons.single, contains('malformed'));
    expect(await journal('cleanup.json').readAsBytes(), bytes);
  });

  for (final bytes in [<int>[], <int>[255], utf8.encode('["doc/torn')]) {
    test('invalid journal bytes defer collection and remain intact: $bytes', () async {
      await journal('cleanup.json.tmp').writeAsBytes(bytes);
      final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
      expect(result.deferCollection, isTrue);
      expect(result.evidenceBytes['cleanup.json.tmp'], bytes);
      expect(await journal('cleanup.json.tmp').readAsBytes(), bytes);
    });
  }

  test('typed evidence retains exact envelope and protects embedded journal', () async {
    const name = 'legacy-journal-evidence.v1.0123456789abcdef0123456789abcdef.json';
    final raw = utf8.encode('[ "doc/archive.png" ]\n');
    final envelope = utf8.encode(jsonEncode({'version': 1, 'source': 'cleanup.json.tmp', 'bytes': base64Encode(raw)}));
    await journal(name).writeAsBytes(envelope);
    final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
    expect(result.protectedPaths, {'doc/archive.png'});
    expect(result.evidenceBytes[name], envelope);
    expect(result.deferCollection, isFalse);
    expect(await journal(name).readAsBytes(), envelope);
  });

  test('invalid typed and non-regular evidence defer collection', () async {
    const name = 'legacy-journal-evidence.v1.0123456789abcdef0123456789abcdef.json';
    await journal(name).writeAsString('{"version":1,"source":"cleanup.json","bytes":"%%%"}');
    await Directory('${root.path}/cleanup.json').create();
    final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
    expect(result.deferCollection, isTrue);
    expect(result.reasons, hasLength(2));
    expect(await journal(name).exists(), isTrue);
  });

  test('unknown typed evidence version blocks inspection safely', () async {
    final file = await journal('legacy-journal-evidence.v2.other').writeAsString('evidence');
    final result = await DocumentStorageService.inspectLegacyJournalsForTesting();
    expect(result.deferCollection, isTrue);
    expect(await file.readAsString(), 'evidence');
  });
}
