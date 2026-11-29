import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  String? failure;
  var writes = 0;
  const id = '0123456789abcdef0123456789abcdef';
  String metadata(String page) => jsonEncode([{'id': 'doc', 'name': 'doc', 'createdAt': '2020-01-01T00:00:00.000', 'pagePaths': ['doc/$page']}]);
  Map<String, dynamic> manifest({String phase = 'metadata-prepared', int revision = 3}) => {
    'operation': 'replace', 'documentId': 'doc', 'plannedPages': ['doc/new.png'],
    'retirementPages': ['doc/old.png'], 'before': metadata('old.png'),
    'intended': metadata('new.png'), 'phase': phase, 'revision': revision,
  };
  File artifact() => File('${root.path}/transaction.v1.$id.json');
  File primary() => File('${root.path}/documents.json');
  File page(String name) => File('${root.path}/doc/$name');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('transaction-reconcile-');
    await Directory('${root.path}/doc').create();
    await page('old.png').writeAsBytes([1, 2]);
    await page('new.png').writeAsBytes([3]);
    await primary().writeAsString(metadata('old.png'));
    failure = null;
    writes = 0;
    await DocumentStorageService.configureForTesting(root, fault: (event) async {
      if (event == 'retirementTempCreated') writes++;
      if (event == failure) throw FileSystemException('injected');
    });
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await root.delete(recursive: true);
  });

  test('pending exact before state preserves partial pages and intent', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    final evidence = await artifact().readAsBytes();
    for (var i = 0; i < 3; i++) {
      expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('pending'));
      expect(await page('new.png').readAsBytes(), [3]);
      expect(await page('old.png').readAsBytes(), [1, 2]);
      expect(await artifact().readAsBytes(), evidence);
      expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
    }
  });

  test('exact intended commit registers candidates once and preserves evidence and pages', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    await primary().writeAsString(metadata('new.png'));
    final evidence = await artifact().readAsBytes();
    for (var i = 0; i < 3; i++) {
      expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('commit confirmed'));
      expect(await DocumentStorageService.readRetirementCandidatesForTesting(), {'doc/old.png'});
      expect(await artifact().readAsBytes(), evidence);
      expect(await page('old.png').readAsBytes(), [1, 2]);
      expect(await page('new.png').readAsBytes(), [3]);
    }
    expect(writes, 1);
  });

  test('legitimate monotonic phase revision is accepted and reconciled', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(phase: 'validated', revision: 2), id: id);
    final next = {...manifest(), 'version': 1, 'id': id};
    final temp = await File('${artifact().path}.tmp').writeAsString(jsonEncode(next));
    await primary().writeAsString(metadata('new.png'));
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('commit confirmed'));
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), {'doc/old.png'});
    expect(await temp.exists(), isTrue);
    await DocumentStorageService.collectGarbage();
    expect(await page('new.png').exists(), isTrue);
  });

  test('conflicting intent and malformed evidence block reconciliation', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    await primary().writeAsString(metadata('new.png'));
    final changed = {...manifest(phase: 'committed', revision: 4), 'version': 1, 'id': id, 'retirementPages': ['doc/different.png']};
    final temp = await File('${artifact().path}.tmp').writeAsString(jsonEncode(changed));
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('Recovery required'));
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
    await temp.writeAsString('{');
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('Recovery required'));
    expect(await page('old.png').exists(), isTrue);
  });

  test('interrupted candidate publication retains all evidence and reports recovery', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    await primary().writeAsString(metadata('new.png'));
    failure = 'retirementReadback';
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('Recovery required'));
    final temp = File('${root.path}/retirement-candidates.v1.json.tmp');
    final before = await temp.readAsBytes();
    failure = null;
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('Recovery required'));
    expect(await temp.readAsBytes(), before);
    expect(await artifact().exists(), isTrue);
    expect(await page('old.png').readAsBytes(), [1, 2]);
  });

  test('ambiguous metadata, early phase and malformed legacy journal do not register', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(phase: 'copying', revision: 1), id: id);
    await primary().writeAsString(metadata('new.png'));
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('pending'));
    await primary().writeAsString('[]');
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('pending'));
    await File('${root.path}/cleanup.json.tmp').writeAsString('{');
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('legacy'));
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
  });

  test('missing staged page prevents retirement registration', () async {
    await DocumentStorageService.createTransactionManifestForTesting(manifest(), id: id);
    await primary().writeAsString(metadata('new.png'));
    await page('new.png').delete();
    expect((await DocumentStorageService.reconcileTransactionsForTesting()).join(), contains('missing or empty'));
    expect(await DocumentStorageService.readRetirementCandidatesForTesting(), isEmpty);
    expect(await page('old.png').readAsBytes(), [1, 2]);
  });
}
