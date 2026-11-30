import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory box, root, sessionDir;
  late File original;
  late ScannerSession session;
  late Map<String, String> destinations;
  String? failure;
  const id = '12345678-1234-1234-1234-123456789abc';
  const name = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png';

  setUp(() async {
    box = await Directory.systemTemp.createTemp('scanner-intent-');
    root = await Directory('${box.path}/library').create();
    final support = await Directory('${box.path}/support').create();
    sessionDir = await Directory('${support.path}/scanner_sessions/v1/$id').create(recursive: true);
    original = await File('${sessionDir.path}/$name').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await File('${sessionDir.path}/manifest.json').writeAsString(jsonEncode({
      'version': 1, 'producer': 'flutter_doc_scanner.ios', 'sessionId': id, 'files': [name],
    }));
    session = await ScannerSessionService.read([original.path], supportDirectory: support);
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (failure == point) throw const FileSystemException('injected');
    });
    final document = await DocumentStorageService.saveDocument(name: 'test', sourceImagePaths: [original.path], scannerSessions: [session]);
    destinations = {original.path: document.pagePaths.single};
  });
  tearDown(() async {
    failure = null;
    await DocumentStorageService.configureForTesting(null);
    await box.delete(recursive: true);
  });
  Future<void> publish() => DocumentStorageService.publishScannerCleanupIntent(session: session, destinations: destinations);
  Future<void> verify() => DocumentStorageService.verifyScannerCleanupIntent(session: session, destinations: destinations);
  Future<File> intent() async => (await root.list().where((e) => e.path.contains('scanner-cleanup-intent.') && e.path.endsWith('.json')).toList()).cast<File>().single;

  test('publishes and verifies bound evidence without removing originals', () async {
    await publish();
    await verify();
    final data = jsonDecode(await (await intent()).readAsString()) as Map;
    expect(data['version'], 1);
    expect(data['sessionIdentity'], session.identity);
    expect((data['entries'] as List).single['original'], name);
    expect(await original.exists(), isTrue);
    await expectLater(publish(), throwsFormatException);
  });

  test('interrupted publication preserves temporary evidence and blocks retry', () async {
    failure = 'scannerIntentPublish';
    await expectLater(publish(), throwsA(isA<FileSystemException>()));
    failure = null;
    await expectLater(publish(), throwsFormatException);
    await expectLater(verify(), throwsFormatException);
    expect(await original.exists(), isTrue);
  });

  test('malformed or substituted intent is rejected', () async {
    await publish();
    final file = await intent();
    final value = jsonDecode(await file.readAsString()) as Map;
    value['version'] = 2;
    await file.writeAsString(jsonEncode(value));
    await expectLater(verify(), throwsFormatException);
  });

  test('path traversal and incomplete mappings are rejected', () async {
    await expectLater(DocumentStorageService.publishScannerCleanupIntent(session: session, destinations: {original.path: '${root.path}/../escape'}), throwsFormatException);
    await expectLater(DocumentStorageService.publishScannerCleanupIntent(session: session, destinations: {}), throwsFormatException);
  });

  test('active operation and session lease prevent publication', () async {
    final guard = await ScannerOperationGuard.acquire();
    await expectLater(publish(), throwsStateError);
    await guard.release();
    final lease = await ScannerSessionLeaseRegistry.acquire(session);
    await expectLater(publish(), throwsStateError);
    await lease.release();
    await publish();
  });
}
