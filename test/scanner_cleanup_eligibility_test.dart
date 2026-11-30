import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('document_scanner/file_identity');
  late Directory box, root, sessionDir;
  late File original;
  late ScannerSession session;
  late Map<String, String> destinations;
  String? failure;
  const id = '12345678-1234-1234-1234-123456789abc';
  const name = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png';

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final stat = await Process.run('stat', ['-f', '%d:%i:%l', call.arguments as String]);
      if (stat.exitCode != 0) throw PlatformException(code: 'INVALID_FILE');
      final parts = (stat.stdout as String).trim().split(':');
      return {'device': int.parse(parts[0]), 'inode': parts[1], 'links': int.parse(parts[2])};
    });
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await DocumentStorageService.configureForTesting(null);
    await box.delete(recursive: true);
  });
  Future<void> publish() => DocumentStorageService.publishScannerCleanupIntent(session: session, destinations: destinations);
  Future<void> verify() => DocumentStorageService.verifyScannerCleanupIntent(session: session, destinations: destinations);

  test('complete receipt is eligible and compatible with intent publication', () async {
    final eligible = await DocumentStorageService.inspectScannerCleanupEligibility(session);
    expect(eligible.eligible, isTrue, reason: eligible.reason);
    expect(eligible.destinations, destinations);
    await publish();
    await verify();
    expect(await original.exists(), isTrue);
  });

  test('active scanner operation and lease reject eligibility', () async {
    final guard = await ScannerOperationGuard.acquire();
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await guard.release();
    final lease = await ScannerSessionLeaseRegistry.acquire(session);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await lease.release();
  });

  test('stale or malformed receipt and unhealthy recovery fail closed', () async {
    final receipts = await root.list().where((e) => e.path.contains('scanner-receipt.')).toList();
    final receipt = File(receipts.single.path);
    final saved = await receipt.readAsString();
    final data = jsonDecode(saved) as Map;
    data['primarySha256'] = '0' * 64;
    await receipt.writeAsString(jsonEncode(data));
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await receipt.writeAsString('{');
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await receipt.writeAsString(saved);
    await File('${root.path}/documents.recovery.1.json').writeAsString('{');
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

  test('hard links and changed bytes are rejected', () async {
    final alias = '${box.path}/alias.png';
    final linked = await Process.run('ln', [original.path, alias]);
    expect(linked.exitCode, 0);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await File(alias).delete();
    await original.writeAsBytes([1, 2, 3]);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

  test('missing or symlinked originals are rejected', () async {
    final backup = '${box.path}/original.png';
    await original.rename(backup);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await Link(original.path).create(backup);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });
  test('interrupted intent and conflicting receipt are rejected', () async {
    await publish();
    final intent = (await root.list().where((e) => e.path.contains('scanner-cleanup-intent.') && e.path.endsWith('.json')).toList()).single;
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isTrue);
    await File('${intent.path}.tmp').writeAsString('interrupted');
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

  test('unsafe receipt destinations and changed primary are rejected', () async {
    final receipt = File((await root.list().where((e) => e.path.contains('scanner-receipt.')).toList()).single.path);
    final saved = await receipt.readAsString();
    final data = jsonDecode(saved) as Map;
    (data['entries'] as List).single['destination'] = '../outside';
    await receipt.writeAsString(jsonEncode(data));
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await receipt.writeAsString(saved);
    await File('${root.path}/documents.json').writeAsString('[]');
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

  test('mixed, duplicate and absent receipt evidence fail closed', () async {
    final receipt = File((await root.list().where((e) => e.path.contains('scanner-receipt.')).toList()).single.path);
    final saved = await receipt.readAsString();
    var data = jsonDecode(saved) as Map;
    (data['entries'] as List).add(Map.of((data['entries'] as List).single));
    await receipt.writeAsString(jsonEncode(data));
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    data = jsonDecode(saved) as Map;
    final other = Map.of((data['entries'] as List).single)..['sessionId'] = 'other';
    (data['entries'] as List).add(other);
    await receipt.writeAsString(jsonEncode(data));
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await receipt.delete();
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

  test('destination hardlink and interrupted storage evidence are rejected', () async {
    final alias = '${box.path}/destination-alias.png';
    expect((await Process.run('ln', [destinations.values.single, alias])).exitCode, 0);
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
    await File(alias).delete();
    await File('${root.path}/retirement-candidates.v1.json.tmp').writeAsString('{}');
    expect((await DocumentStorageService.inspectScannerCleanupEligibility(session)).eligible, isFalse);
  });

}
