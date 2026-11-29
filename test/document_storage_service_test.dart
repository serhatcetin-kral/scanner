import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:document_scanner/services/document_storage_service.dart';

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? failure;
  Future<void> fault(String operation) async {
    if (operation == failure) throw FileSystemException('Injected $operation');
  }

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('document-storage-test-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    failure = null;
    await DocumentStorageService.configureForTesting(root, fault: fault);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<void> save(String name) async {
    await DocumentStorageService.saveDocument(
      name: name,
      sourceImagePaths: [source.path],
    );
  }

  File metadata() => File('${root.path}/documents.json');
  File backup() => File('${root.path}/documents.json.bak');

  test('invalid recovery archive is retained and blocks cleanup', () async {
    await save('A');
    final archive = await File('${root.path}/documents.recovery.123.json').writeAsString('{');
    expect(await DocumentStorageService.inspectCleanupLimitation(), contains('documents.recovery.123.json'));
    await expectLater(DocumentStorageService.collectGarbage(), throwsFormatException);
    expect(await archive.readAsString(), '{');
  });

  test('unverified images do not displace backup', () async {
    await save('A');
    await save('B');
    final before = await backup().readAsString();
    final current = (await DocumentStorageService.loadDocuments()).first;
    await File(current.pagePaths.single).writeAsBytes([1, 2, 3]);
    await save('C');
    expect(await backup().readAsString(), before);
    expect(await DocumentStorageService.inspectPageHealth(), isNotEmpty);
  });

  test('interrupted primary snapshot survives later metadata write', () async {
    await save('A');
    final temp = await File('${root.path}/documents.json.tmp').writeAsString('{');
    await save('B');
    expect(await temp.exists(), isFalse);
    final archives = await root.list().where((e) => e.path.contains('documents.recovery.')).toList();
    expect(archives, hasLength(1));
    expect(await File(archives.single.path).readAsString(), '{');
    expect(await DocumentStorageService.inspectCleanupLimitation(), contains('documents.recovery.'));
  });

  test('removal retains backup generation even when library is empty', () async {
    await save('A');
    final document = (await DocumentStorageService.loadDocuments()).single;
    await DocumentStorageService.deleteDocument(document);
    expect(await DocumentStorageService.loadDocuments(), isEmpty);
    expect(await File(document.pagePaths.single).exists(), isTrue);
    await DocumentStorageService.collectGarbage();
    expect(await File(document.pagePaths.single).exists(), isTrue);
  });

  test('empty library rotates backup on a later save', () async {
    await save('A');
    final existing = await metadata().readAsString();
    await backup().writeAsString(existing);
    final document = (await DocumentStorageService.loadDocuments()).single;
    await DocumentStorageService.deleteDocument(document);
    expect(await backup().readAsString(), existing);
    expect(await File(document.pagePaths.single).exists(), isTrue);
    await save('B');
    expect(await backup().readAsString(), '[]');
    expect(await File(document.pagePaths.single).exists(), isFalse);
  });

  test('backup temporary snapshot survives restoration of an old primary', () async {
    await save('A');
    await backup().writeAsString('[]');
    final temp = await File('${root.path}/documents.json.tmp').writeAsString('{');
    final preview = await DocumentStorageService.previewMetadataRecovery();
    await DocumentStorageService.restoreMetadataBackup(preview: preview, confirmed: true);
    expect(await temp.exists(), isFalse);
    final archives = await root.list().where((e) => e.path.contains('documents.recovery.')).toList();
    final values = await Future.wait(archives.map((e) => File(e.path).readAsString()));
    expect(values, contains('{'));
  });

  test(
    'delete protects backup pages until rotation, then collects them',
    () async {
      await save('A');
      final a = (await DocumentStorageService.loadDocuments()).single;
      await DocumentStorageService.deleteDocument(a);
      expect(await File(a.pagePaths.single).exists(), isTrue);
      expect(
        (await DocumentStorageService.inspectMetadataBackup()).single.id,
        a.id,
      );
      await save('B');
      expect(await File(a.pagePaths.single).exists(), isFalse);
    },
  );

  test(
    'missing page does not block healthy documents, repair or deletion',
    () async {
      await save('A');
      await save('B');
      final docs = await DocumentStorageService.loadDocuments();
      await File(docs.first.pagePaths.single).delete();
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
      expect(await DocumentStorageService.inspectPageHealth(), hasLength(1));
      final repaired = await DocumentStorageService.updateDocumentPages(
        document: docs.first,
        sourceImagePaths: [source.path],
      );
      expect(await File(repaired.pagePaths.single).exists(), isTrue);
      await File(repaired.pagePaths.single).delete();
      await DocumentStorageService.deleteDocument(repaired);
      expect(await DocumentStorageService.loadDocuments(), hasLength(1));
    },
  );

  test(
    'first copy failure leaves usable initialized index and retry succeeds',
    () async {
      failure = 'pageCopy';
      await expectLater(save('A'), throwsA(isA<FileSystemException>()));
      expect(jsonDecode(await metadata().readAsString()), isEmpty);
      failure = null;
      await save('B');
      expect((await DocumentStorageService.loadDocuments()).single.name, 'B');
    },
  );

  test(
    'interrupted empty initialization can be retried without staging',
    () async {
      failure = 'metadataCommit';
      await expectLater(save('A'), throwsA(isA<FileSystemException>()));
      expect(await metadata().exists(), isFalse);
      expect(await root.list().toList(), hasLength(1));
      failure = null;
      await save('B');
      expect((await DocumentStorageService.loadDocuments()).single.name, 'B');
    },
  );

  test(
    'failed multi-page staging remains protected without touching source',
    () async {
      await expectLater(
        DocumentStorageService.saveDocument(
          name: 'A',
          sourceImagePaths: [source.path, '${sandbox.path}/missing.png'],
        ),
        throwsFormatException,
      );
      final manifestFile = (await root.list().toList()).singleWhere(
        (e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json'),
      );
      final manifest = jsonDecode(await File(manifestFile.path).readAsString());
      final staged = File('${root.path}/${manifest['plannedPages'].first}');
      expect(await staged.exists(), isTrue);
      await DocumentStorageService.collectGarbage();
      expect(await staged.exists(), isTrue);
      expect(await File(manifestFile.path).exists(), isTrue);
      expect(await source.exists(), isTrue);
    },
  );

  test('updates protect prior generation until backup rotates', () async {
    await save('A');
    final old = (await DocumentStorageService.loadDocuments()).single;
    final updated = await DocumentStorageService.updateDocumentPages(
      document: old,
      sourceImagePaths: old.pagePaths,
    );
    expect(await File(old.pagePaths.single).exists(), isTrue);
    await DocumentStorageService.renameDocument(
      document: updated,
      newName: 'renamed',
    );
    expect(await File(old.pagePaths.single).exists(), isFalse);
    expect(await File(updated.pagePaths.single).exists(), isTrue);
  });

  test(
    'journal interruption before staging cannot publish or delete pages',
    () async {
      await save('A');
      final old = (await DocumentStorageService.loadDocuments()).single;
      failure = 'manifestReadback';
      await expectLater(
        DocumentStorageService.deleteDocument(old),
        throwsA(isA<FileSystemException>()),
      );
      expect(await File(old.pagePaths.single).exists(), isTrue);
      failure = null;
      expect((await DocumentStorageService.loadDocuments()).single.id, old.id);
    },
  );

  test('never initializes over existing user files', () async {
    await File('${root.path}/unknown.png').writeAsBytes([9]);
    await expectLater(save('A'), throwsFormatException);
    expect(await metadata().exists(), isFalse);
  });

  test(
    'interrupted commit preserves primary and archived staged pages',
    () async {
      await save('A');
      final before = await metadata().readAsString();
      failure = 'metadataCommit';
      await expectLater(save('B'), throwsA(isA<FileSystemException>()));
      expect(await metadata().readAsString(), before);
      failure = null;
      // Simulate restart: lose in-memory configuration, retain on-disk journal.
      await DocumentStorageService.configureForTesting(null);
      await DocumentStorageService.configureForTesting(root, fault: fault);
      // Valid interrupted metadata remains a protected recovery candidate.
      final staged = jsonDecode(
        await File('${root.path}/documents.json.tmp').readAsString(),
      ) as List;
      final stagedPath =
          '${root.path}/${(staged.first as Map)['pagePaths'][0]}';
      await DocumentStorageService.collectGarbage();
      expect(await File(stagedPath).exists(), isTrue);
      await save('C');
      // The preserved snapshot still references the staged generation.
      final archives = await root.list().where((e) => e.path.contains('documents.recovery.')).toList();
      expect(archives, isNotEmpty);
      expect(await File(archives.single.path).readAsString(), contains((staged.first as Map)['id'] as String));
      await DocumentStorageService.collectGarbage();
      expect(await File(stagedPath).exists(), isTrue);
    },
  );

  test('cleanup failure survives restart and does not undo metadata', () async {
    await save('A');
    final a = (await DocumentStorageService.loadDocuments()).single;
    await DocumentStorageService.deleteDocument(a);
    failure = 'cleanupDelete';
    await save('B');
    expect(await File(a.pagePaths.single).exists(), isTrue);
    expect((await DocumentStorageService.loadDocuments()).single.name, 'B');
    final authorities = (await root.list().toList())
        .where((e) => e.path.contains('retirement-authority.') && e.path.endsWith('.json'));
    expect(authorities, hasLength(1));
    await DocumentStorageService.configureForTesting(null);
    failure = null;
    await DocumentStorageService.configureForTesting(root, fault: fault);
    await DocumentStorageService.loadDocuments();
    expect(await File(a.pagePaths.single).exists(), isFalse);
  });

  test('unknown files survive collection and document deletion', () async {
    await save('A');
    final a = (await DocumentStorageService.loadDocuments()).single;
    final unknown = await File('${root.path}/${a.id}/notes.txt')
        .writeAsString('keep');
    await DocumentStorageService.deleteDocument(a);
    await save('B');
    await DocumentStorageService.collectGarbage();
    expect(await unknown.readAsString(), 'keep');
  });

  test(
    'restoration requires confirmation and preserves damaged bytes',
    () async {
      await save('A');
      await save('B');
      await metadata().writeAsBytes([255, 0, 254], flush: true);
      final preview = await DocumentStorageService.previewMetadataRecovery();
      expect(preview.documents.single.name, 'A');
      await expectLater(
        DocumentStorageService.restoreMetadataBackup(
          preview: preview,
          confirmed: false,
        ),
        throwsStateError,
      );
      await DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
      );
      expect((await DocumentStorageService.loadDocuments()).single.name, 'A');
      final archives = await root
          .list()
          .where((e) => e.path.contains('documents.recovery.'))
          .toList();
      expect(await File(archives.single.path).readAsBytes(), [255, 0, 254]);
    },
  );

  test('stale recovery preview cannot overwrite changed metadata', () async {
    await save('A');
    await save('B');
    final preview = await DocumentStorageService.previewMetadataRecovery();
    await save('C');
    await expectLater(
      DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
      ),
      throwsStateError,
    );
    expect(await DocumentStorageService.loadDocuments(), hasLength(3));
  });

  test(
    'interrupted restore leaves primary unchanged and backup usable',
    () async {
      await save('A');
      await save('B');
      final before = await metadata().readAsString();
      final preview = await DocumentStorageService.previewMetadataRecovery();
      failure = 'restoreCommit';
      await expectLater(
        DocumentStorageService.restoreMetadataBackup(
          preview: preview,
          confirmed: true,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await metadata().readAsString(), before);
      failure = null;
      await DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
      );
      expect(await DocumentStorageService.loadDocuments(), hasLength(1));
    },
  );

  test('invalid backup disables collection; missing primary is never auto restored', () async {
    await save('A');
    await save('B');
    await backup().writeAsString('{');
    await expectLater(
      DocumentStorageService.collectGarbage(),
      throwsFormatException,
    );
    await metadata().delete();
    await expectLater(
      DocumentStorageService.loadDocuments(),
      throwsFormatException,
    );
  });

  test('missing backup page is reported and restoration rejected', () async {
    await save('A');
    await save('B');
    final a = (await DocumentStorageService.inspectMetadataBackup()).single;
    await File(a.pagePaths.single).delete();
    final preview = await DocumentStorageService.previewMetadataRecovery();
    expect(preview.unhealthyPages, hasLength(1));
    await expectLater(
      DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
      ),
      throwsFormatException,
    );
  });

  test(
    'legacy iOS and Android absolute paths resolve in current root',
    () async {
      await save('A');
      final original = (await DocumentStorageService.loadDocuments()).single;
      for (final prefix in [
        '/var/mobile/Containers/old/Documents',
        '/data/user/0/old/app_flutter',
      ]) {
        final records = jsonDecode(await metadata().readAsString()) as List;
        (records.single as Map)['pagePaths'] = [
          '$prefix/scanned_documents/${original.id}/page_1.png',
        ];
        await metadata().writeAsString(jsonEncode(records));
        expect(
          (await DocumentStorageService.loadDocuments()).single.pagePaths,
          original.pagePaths,
        );
      }
    },
  );

  test(
    'partial recovery needs separate acknowledgement and permits repair',
    () async {
      await save('A');
      await save('B');
      await save('C');
      final docs = await DocumentStorageService.inspectMetadataBackup();
      await File(docs.first.pagePaths.single).delete();
      await metadata().writeAsString('{');
      final preview = await DocumentStorageService.previewMetadataRecovery();
      await DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
        allowUnhealthyPages: true,
      );
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
      await DocumentStorageService.updateDocumentPages(
        document: docs.first,
        sourceImagePaths: [source.path],
      );
      expect(await DocumentStorageService.inspectPageHealth(), isEmpty);
    },
  );

  test('missing primary can be restored only by confirmed recovery', () async {
    await save('A');
    await save('B');
    await metadata().delete();
    await expectLater(
      DocumentStorageService.loadDocuments(),
      throwsFormatException,
    );
    final preview = await DocumentStorageService.previewMetadataRecovery();
    await DocumentStorageService.restoreMetadataBackup(
      preview: preview,
      confirmed: true,
    );
    expect((await DocumentStorageService.loadDocuments()).single.name, 'A');
  });

  test(
    'torn temporary metadata preserves primary and disables collection',
    () async {
      await save('A');
      final before = await metadata().readAsString();
      await File('${root.path}/documents.json.tmp').writeAsString('[{');
      expect(await DocumentStorageService.loadDocuments(), hasLength(1));
      expect(await metadata().readAsString(), before);
      await expectLater(
        DocumentStorageService.collectGarbage(),
        throwsFormatException,
      );
      await save('B');
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
    },
  );

  test(
    'preserved valid primary protects newer pages after restoring old backup',
    () async {
      await save('A');
      await save('B');
      final b = (await DocumentStorageService.loadDocuments()).first;
      final preview = await DocumentStorageService.previewMetadataRecovery();
      await DocumentStorageService.restoreMetadataBackup(
        preview: preview,
        confirmed: true,
      );
      await save('C');
      await save('D');
      await DocumentStorageService.collectGarbage();
      expect(await File(b.pagePaths.single).exists(), isTrue);
    },
  );

  test('collection waits for active staging transaction', () async {
    await save('A');
    final entered = Completer<void>();
    final release = Completer<void>();
    await DocumentStorageService.configureForTesting(
      root,
      fault: (operation) async {
        if (operation == 'pageCopy') {
          entered.complete();
          await release.future;
        }
      },
    );
    final saving = save('B');
    await entered.future;
    final collecting = DocumentStorageService.collectGarbage();
    release.complete();
    await saving;
    await collecting;
    final docs = await DocumentStorageService.loadDocuments();
    expect(docs, hasLength(2));
    for (final d in docs) {
      expect(await File(d.pagePaths.single).exists(), isTrue);
    }
  });

  test('collection never follows symlinked document directories', () async {
    await save('A');
    final a = (await DocumentStorageService.loadDocuments()).single;
    await DocumentStorageService.deleteDocument(a);
    final moved = await Directory('${root.path}/${a.id}')
        .rename('${sandbox.path}/moved');
    await Link('${root.path}/${a.id}').create(moved.path);
    await save('B');
    await DocumentStorageService.collectGarbage();
    expect(await File('${moved.path}/page_1.png').exists(), isTrue);
  });

  test('torn first empty-index write can be safely retried', () async {
    await File('${root.path}/documents.json.tmp').writeAsString('[');
    await save('A');
    expect((await DocumentStorageService.loadDocuments()).single.name, 'A');
  });

  test(
    'collection on a fresh library does not create blocking artifacts',
    () async {
      await DocumentStorageService.collectGarbage();
      expect(await root.list().isEmpty, isTrue);
      await save('A');
      expect(await DocumentStorageService.loadDocuments(), hasLength(1));
    },
  );

  for (final healthProblem in ['missing', 'empty', 'corrupt']) {
    for (final unrelatedOperation in ['save', 'rename']) {
      test(
        '$unrelatedOperation after $healthProblem current page preserves healthy backup',
        () async {
          await save('A');
          final original =
              (await DocumentStorageService.loadDocuments()).single;
          final updated = await DocumentStorageService.updateDocumentPages(
            document: original,
            sourceImagePaths: [source.path],
          );
          final healthyBackup = await backup().readAsString();
          if (healthProblem == 'missing') {
            await File(updated.pagePaths.single).delete();
          } else if (healthProblem == 'empty') {
            await File(updated.pagePaths.single).writeAsBytes([]);
          } else {
            await File(updated.pagePaths.single).writeAsBytes([1, 2, 3]);
          }
          for (var i = 0; i < 2; i++) {
            if (unrelatedOperation == 'save') {
              await save('B$i');
            } else {
              await DocumentStorageService.renameDocument(
                document: updated,
                newName: 'renamed$i',
              );
            }
            await DocumentStorageService.collectGarbage();
            expect(await backup().readAsString(), healthyBackup);
            expect(
              await File(original.pagePaths.single).readAsBytes(),
              await source.readAsBytes(),
            );
          }
          final preview =
              await DocumentStorageService.previewMetadataRecovery();
          expect(preview.unhealthyPages, isEmpty);
          await DocumentStorageService.restoreMetadataBackup(
            preview: preview,
            confirmed: true,
          );
          expect(
            (await DocumentStorageService.loadDocuments()).single.pagePaths,
            original.pagePaths,
          );
        },
      );
    }
  }

  test(
    'repair does not overwrite last healthy backup with pre-repair degradation',
    () async {
      await save('A');
      final original = (await DocumentStorageService.loadDocuments()).single;
      final updated = await DocumentStorageService.updateDocumentPages(
        document: original,
        sourceImagePaths: [source.path],
      );
      final before = await backup().readAsString();
      await File(updated.pagePaths.single).delete();
      final repaired = await DocumentStorageService.updateDocumentPages(
        document: updated,
        sourceImagePaths: [source.path],
      );
      expect(await backup().readAsString(), before);
      expect(await File(original.pagePaths.single).exists(), isTrue);
      await DocumentStorageService.renameDocument(
        document: repaired,
        newName: 'healthy',
      );
      expect(
        (await DocumentStorageService.inspectMetadataBackup()).single.pagePaths,
        repaired.pagePaths,
      );
      expect(await File(original.pagePaths.single).exists(), isFalse);
    },
  );

  test(
    'deleting degraded document retains its healthy recovery generation',
    () async {
      await save('A');
      final original = (await DocumentStorageService.loadDocuments()).single;
      final updated = await DocumentStorageService.updateDocumentPages(
        document: original,
        sourceImagePaths: [source.path],
      );
      await File(updated.pagePaths.single).delete();
      await DocumentStorageService.deleteDocument(updated);
      expect(await DocumentStorageService.loadDocuments(), isEmpty);
      expect(
        (await DocumentStorageService.inspectMetadataBackup()).single.pagePaths,
        original.pagePaths,
      );
      expect(await File(original.pagePaths.single).exists(), isTrue);
    },
  );

  test(
    'all retained snapshots protect their distinct page generations',
    () async {
      await save('A');
      final first = (await DocumentStorageService.loadDocuments()).single;
      await File('${root.path}/documents.recovery.1.json')
          .writeAsString(await metadata().readAsString());
      final second = await DocumentStorageService.updateDocumentPages(
        document: first,
        sourceImagePaths: [source.path],
      );
      await File('${root.path}/documents.recovery.2.json')
          .writeAsString(await metadata().readAsString());
      final third = await DocumentStorageService.updateDocumentPages(
        document: second,
        sourceImagePaths: [source.path],
      );
      await DocumentStorageService.renameDocument(
        document: third,
        newName: 'third',
      );
      await DocumentStorageService.collectGarbage();
      for (final document in [first, second, third]) {
        expect(await File(document.pagePaths.single).exists(), isTrue);
      }
    },
  );

  test(
    'corrupt recovery archive defers collection and reports preserved evidence',
    () async {
      await save('A');
      final original = (await DocumentStorageService.loadDocuments()).single;
      final updated = await DocumentStorageService.updateDocumentPages(
        document: original,
        sourceImagePaths: [source.path],
      );
      final archive = await File('${root.path}/documents.recovery.123.json')
          .writeAsBytes([255, 0]);
      await DocumentStorageService.renameDocument(
        document: updated,
        newName: 'renamed',
      );
      await save('B');
      await expectLater(
        DocumentStorageService.collectGarbage(),
        throwsA(anyOf(isA<FormatException>(), isA<FileSystemException>())),
      );
      expect(
        await DocumentStorageService.inspectCleanupLimitation(),
        contains('documents.recovery.123.json'),
      );
      expect(
        await File(original.pagePaths.single).readAsBytes(),
        await source.readAsBytes(),
      );
      expect(await archive.readAsBytes(), [255, 0]);
      await DocumentStorageService.configureForTesting(null);
      await DocumentStorageService.configureForTesting(root, fault: fault);
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
      expect(await File(original.pagePaths.single).exists(), isTrue);
    },
  );

  test(
    'interrupted healthy backup rotation preserves primary and prior backup',
    () async {
      await save('A');
      await save('B');
      final beforePrimary = await metadata().readAsString();
      final beforeBackup = await backup().readAsString();
      failure = 'backupCommit';
      await expectLater(save('C'), throwsA(isA<FileSystemException>()));
      expect(await metadata().readAsString(), beforePrimary);
      expect(await backup().readAsString(), beforeBackup);
      failure = null;
      expect(await DocumentStorageService.inspectCleanupLimitation(), isNull);
      await DocumentStorageService.collectGarbage();
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
    },
  );

  test(
    'unsupported images remain accessible without displacing healthy backup',
    () async {
      await save('A');
      final original = (await DocumentStorageService.loadDocuments()).single;
      final unknown = await File('${sandbox.path}/unknown.heic')
          .writeAsBytes([8, 9, 10]);
      await DocumentStorageService.updateDocumentPages(
        document: original,
        sourceImagePaths: [unknown.path],
      );
      final before = await backup().readAsString();
      await save('B');
      expect(await DocumentStorageService.loadDocuments(), hasLength(2));
      expect(await DocumentStorageService.inspectPageHealth(), hasLength(1));
      expect(await backup().readAsString(), before);
      expect(await File(original.pagePaths.single).exists(), isTrue);
    },
  );

  test('concurrent saves serialize without losing records', () async {
    await Future.wait(List.generate(8, (i) => save('D$i')));
    expect(await DocumentStorageService.loadDocuments(), hasLength(8));
  });
}
