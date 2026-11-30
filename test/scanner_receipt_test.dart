import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory box, root, session, support;
  late File original, removed, gallery;
  late ScannerSession evidence;
  String? failure;
  const id = '12345678-1234-1234-1234-123456789abc';
  const first = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png';
  const second = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.png';
  Future<List<File>> receipts() async => (await root.list().toList()).whereType<File>().where((f) => f.path.contains('scanner-receipt.v1.') && f.path.endsWith('.json')).toList();
  setUp(() async {
    box = await Directory.systemTemp.createTemp('scanner-receipt-test-');
    root = await Directory('${box.path}/library').create();
    support = await Directory('${box.path}/support').create();
    session = await Directory('${support.path}/scanner_sessions/v1/$id').create(recursive: true);
    final image = img.encodePng(img.Image(width: 2, height: 2));
    original = await File('${session.path}/$first').writeAsBytes(image);
    removed = await File('${session.path}/$second').writeAsBytes(image);
    gallery = await File('${box.path}/gallery.png').writeAsBytes(image);
    await File('${session.path}/manifest.json').writeAsString(jsonEncode({'version': 1, 'producer': 'flutter_doc_scanner.ios', 'sessionId': id, 'files': [first, second]}));
    evidence = await ScannerSessionService.read([original.path, removed.path], supportDirectory: support);
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == failure) throw const FileSystemException('injected');
    });
  });
  tearDown(() async {
    failure = null;
    await DocumentStorageService.configureForTesting(null);
    await box.delete(recursive: true);
  });

  test('save binds only copied scanner inputs to committed pages and hashes', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [original.path, gallery.path], scannerSessions: [evidence]);
    final receipt = jsonDecode(await (await receipts()).single.readAsString()) as Map;
    expect(receipt['version'], 1);
    expect(receipt['primarySha256'], sha256.convert(await File('${root.path}/documents.json').readAsBytes()).toString());
    final entries = receipt['entries'] as List;
    expect(entries, hasLength(1));
    expect(entries.single['source'], first);
    expect(entries.single['sessionId'], id);
    expect(entries.single['sha256'], sha256.convert(await original.readAsBytes()).toString());
    expect(entries.single['destination'], '${doc.id}/${doc.pagePaths.first.split('/').last}');
    expect(await removed.exists(), isTrue);
    expect(await gallery.exists(), isTrue);
  });

  test('update records copied scanner page but not existing document page', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [gallery.path]);
    final updated = await DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [doc.pagePaths.first, original.path], scannerSessions: [evidence]);
    final entries = (jsonDecode(await (await receipts()).single.readAsString()) as Map)['entries'] as List;
    expect(entries, hasLength(1));
    expect(entries.single['destination'], '${doc.id}/${updated.pagePaths.last.split('/').last}');
  });

  test('edited scanner input yields no receipt for replaced original', () async {
    await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [gallery.path], scannerSessions: [evidence]);
    expect(await receipts(), isEmpty);
    expect(await original.exists(), isTrue);
  });

  test('failed save emits no receipt', () async {
    failure = 'pageVerification';
    await expectLater(DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [original.path], scannerSessions: [evidence]), throwsA(isA<FileSystemException>()));
    expect(await receipts(), isEmpty);
    expect(await original.exists(), isTrue);
  });

  test('interrupted receipt publication retains save and originals', () async {
    failure = 'scannerReceiptPublish';
    final doc = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [original.path], scannerSessions: [evidence]);
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    expect(await receipts(), isEmpty);
    expect((await root.list().toList()).any((f) => f.path.contains('scanner-receipt.') && f.path.endsWith('.tmp')), isTrue);
    expect(await original.exists(), isTrue);
  });

  test('changed manifest prevents receipt without failing committed save', () async {
    await File('${session.path}/manifest.json').writeAsString('{');
    final doc = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [original.path], scannerSessions: [evidence]);
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    expect(await receipts(), isEmpty);
    expect(await original.exists(), isTrue);
  });
}
