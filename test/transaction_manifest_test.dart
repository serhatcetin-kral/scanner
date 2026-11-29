import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  String? failure;
  Map<String, dynamic> manifest() => {
    'operation': 'save',
    'documentId': 'doc',
    'plannedPages': ['doc/page_1.png', 'doc/page_2.png'],
    'retirementPages': <String>[],
    'before': '[]',
    'intended': '[]',
    'phase': 'prepared',
    'revision': 0,
  };

  setUp(() async {
    root = await Directory.systemTemp.createTemp('transaction-manifest-test-');
    failure = null;
    await DocumentStorageService.configureForTesting(
      root,
      fault: (operation) async {
        if (operation == failure) throw FileSystemException('injected');
      },
    );
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await root.delete(recursive: true);
  });

  test(
    'publishes distinct versioned manifests with all planned paths',
    () async {
      final first =
          await DocumentStorageService.createTransactionManifestForTesting(
            manifest(),
          );
      final second =
          await DocumentStorageService.createTransactionManifestForTesting(
            manifest(),
          );
      expect(first, isNot(second));
      final value =
          await DocumentStorageService.readTransactionManifestForTesting(first);
      expect(value['version'], 1);
      expect(value['id'], first);
      expect(value['plannedPages'], ['doc/page_1.png', 'doc/page_2.png']);
      expect(
        await File('${root.path}/transaction.v1.$first.json.tmp').exists(),
        isFalse,
      );
    },
  );

  test(
    'rejects unsafe paths and malformed metadata before creating files',
    () async {
      for (final path in [
        '../page.png',
        'doc/../page.png',
        '/doc/page.png',
        'doc/a\\b',
      ]) {
        await expectLater(
          DocumentStorageService.createTransactionManifestForTesting(
            manifest()..['plannedPages'] = [path],
          ),
          throwsFormatException,
        );
      }
      await expectLater(
        DocumentStorageService.createTransactionManifestForTesting(
          manifest()..['before'] = '{',
        ),
        throwsFormatException,
      );
      expect(await root.list().isEmpty, isTrue);
    },
  );

  test('collision preserves existing manifest and temp evidence', () async {
    const id = '0123456789abcdef0123456789abcdef';
    final target = File('${root.path}/transaction.v1.$id.json');
    await target.writeAsString('existing');
    await expectLater(
      DocumentStorageService.createTransactionManifestForTesting(
        manifest(),
        id: id,
      ),
      throwsStateError,
    );
    expect(await target.readAsString(), 'existing');
    await target.delete();
    final temp = File('${target.path}.tmp');
    await temp.writeAsString('interrupted');
    await expectLater(
      DocumentStorageService.createTransactionManifestForTesting(
        manifest(),
        id: id,
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await temp.readAsString(), 'interrupted');
  });

  for (final checkpoint in [
    'manifestTempCreated',
    'manifestWritten',
    'manifestFlushed',
    'manifestReadback',
    'manifestRename',
  ]) {
    test('preserves temporary evidence after $checkpoint failure', () async {
      const id = '0123456789abcdef0123456789abcdef';
      failure = checkpoint;
      await expectLater(
        DocumentStorageService.createTransactionManifestForTesting(
          manifest(),
          id: id,
        ),
        throwsA(isA<FileSystemException>()),
      );
      final temp = File('${root.path}/transaction.v1.$id.json.tmp');
      final bytes = await temp.readAsBytes();
      failure = null;
      await expectLater(
        DocumentStorageService.createTransactionManifestForTesting(
          manifest(),
          id: id,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await temp.readAsBytes(), bytes);
      expect(
        await File('${root.path}/transaction.v1.$id.json').exists(),
        isFalse,
      );
    });
  }

  test(
    'reader rejects torn and wrong-identity evidence without altering it',
    () async {
      const id = '0123456789abcdef0123456789abcdef';
      final file = File('${root.path}/transaction.v1.$id.json');
      for (final contents in [
        '{',
        '{"version":1,"id":"bad"}',
        String.fromCharCode(255),
      ]) {
        await file.writeAsString(contents);
        await expectLater(
          DocumentStorageService.readTransactionManifestForTesting(id),
          throwsFormatException,
        );
        expect(await file.readAsString(), contents);
      }
    },
  );
}
