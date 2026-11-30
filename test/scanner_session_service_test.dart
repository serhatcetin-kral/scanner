import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory box;
  late Directory support;
  const id = '12345678-1234-1234-1234-123456789abc';
  const secondId = '22345678-1234-1234-1234-123456789abc';
  const name = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png';
  const name2 = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.jpg';
  late Directory session;

  Future<void> manifest({String sessionId = id, Object version = 1, String producer = 'flutter_doc_scanner.ios', List<String> files = const [name, name2]}) async {
    await File('${session.path}/manifest.json').writeAsString(jsonEncode({
      'version': version, 'producer': producer, 'sessionId': sessionId, 'files': files,
    }));
  }
  setUp(() async {
    box = await Directory.systemTemp.createTemp('scanner-session-test-');
    support = await Directory('${box.path}/support').create();
    session = await Directory('${support.path}/scanner_sessions/v1/$id').create(recursive: true);
    await File('${session.path}/$name').writeAsBytes([1]);
    await File('${session.path}/$name2').writeAsBytes([2]);
    await manifest();
  });
  tearDown(() async => box.delete(recursive: true));
  Future<ScannerSession> read([List<String>? paths]) => ScannerSessionService.read(
    paths ?? ['${session.path}/$name', '${session.path}/$name2'], supportDirectory: support);

  test('overlapping leases release independently and duplicate release is harmless', () async {
    final evidence = await read();
    final first = await ScannerSessionLeaseRegistry.acquire(evidence);
    final second = await ScannerSessionLeaseRegistry.acquire(evidence);
    expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
    await first.release();
    await first.release();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
    await second.release();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('owner retains session through asynchronous work after disposal', () async {
    final evidence = await read();
    final owner = ScannerSessionLeaseOwner()..add(await ScannerSessionLeaseRegistry.acquire(evidence));
    final gate = Completer<void>();
    final work = owner.run(() async { await gate.future; });
    owner.dispose();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
    gate.complete();
    await work;
    // Drain queued releases.
    final marker = await ScannerSessionLeaseRegistry.acquire(evidence);
    await marker.release();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('failed revalidation does not acquire a lease', () async {
    final evidence = await read();
    await File('${session.path}/manifest.json').writeAsString('{');
    await expectLater(ScannerSessionLeaseRegistry.revalidateAndAcquire(evidence), throwsFormatException);
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('storage boundary observes leases and serializes release', () async {
    final evidence = await read();
    await DocumentStorageService.configureForTesting(box);
    try {
      final lease = await ScannerSessionLeaseRegistry.acquire(evidence);
      final entered = Completer<void>();
      final resume = Completer<void>();
      final inspection = DocumentStorageService.inspectStorageOwnership(
        (root, active, protected, issues) async {
          expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
          entered.complete();
          await resume.future;
          expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
        },
      );
      await entered.future;
      var released = false;
      final release = lease.release().then((_) => released = true);
      await Future<void>.delayed(Duration.zero);
      expect(released, isFalse);
      resume.complete();
      await inspection;
      await release;
      expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
    } finally {
      await DocumentStorageService.configureForTesting(null);
    }
  });

  test('failed navigation before route construction releases its lease', () async {
    final evidence = await read();
    final owner = ScannerSessionLeaseOwner()..add(await ScannerSessionLeaseRegistry.acquire(evidence));
    await expectLater(owner.guardNavigation(() async {
      throw StateError('navigation failed');
    }), throwsStateError);
    await DocumentStorageService.serializeScannerLease(() async {});
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('different session identities remain independently protected', () async {
    final first = await read();
    final secondDir = await Directory('${support.path}/scanner_sessions/v1/$secondId').create();
    await File('${secondDir.path}/$name').writeAsBytes([3]);
    await File('${secondDir.path}/manifest.json').writeAsString(jsonEncode({
      'version': 1, 'producer': 'flutter_doc_scanner.ios', 'sessionId': secondId, 'files': [name],
    }));
    final second = await ScannerSessionService.read(['${secondDir.path}/$name'], supportDirectory: support);
    final firstLease = await ScannerSessionLeaseRegistry.acquire(first);
    final secondLease = await ScannerSessionLeaseRegistry.acquire(second);
    await firstLease.release();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(first.identity)));
    expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(second.identity));
    await secondLease.release();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(second.identity)));
  });

  test('disposal during failing asynchronous work releases after it finishes', () async {
    final evidence = await read();
    final owner = ScannerSessionLeaseOwner()..add(await ScannerSessionLeaseRegistry.acquire(evidence));
    final gate = Completer<void>();
    final work = owner.run(() async {
      await gate.future;
      throw StateError('image operation failed');
    });
    final expectation = expectLater(work, throwsStateError);
    owner.dispose();
    owner.dispose();
    expect(ScannerSessionLeaseRegistry.protectedIdentities, contains(evidence.identity));
    gate.complete();
    await expectation;
    await DocumentStorageService.serializeScannerLease(() async {});
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('late acquisition after cancellation is released', () async {
    final evidence = await read();
    final owner = ScannerSessionLeaseOwner();
    final gate = Completer<void>();
    final operation = owner.run(() async {
      await gate.future;
      owner.add(await ScannerSessionLeaseRegistry.acquire(evidence));
    });
    owner.dispose();
    gate.complete();
    await operation;
    await DocumentStorageService.serializeScannerLease(() async {});
    expect(ScannerSessionLeaseRegistry.protectedIdentities, isNot(contains(evidence.identity)));
  });

  test('accepts exact manifest and retains independent session evidence through edits', () async {
    final first = await read();
    expect(first.id, id);
    final firstPaths = [...first.originalPaths];
    final tracker = ScannerSessionTracker()..add(first);
    final secondDir = await Directory('${support.path}/scanner_sessions/v1/$secondId').create();
    await File('${secondDir.path}/$name').writeAsBytes([3]);
    await File('${secondDir.path}/manifest.json').writeAsString(jsonEncode({'version': 1, 'producer': 'flutter_doc_scanner.ios', 'sessionId': secondId, 'files': [name]}));
    tracker.add(await ScannerSessionService.read(['${secondDir.path}/$name'], supportDirectory: support));
    tracker.add(first);
    final editable = [...first.originalPaths, '${box.path}/gallery.jpg', '${box.path}/saved-page.png'];
    editable.removeAt(0);
    editable[0] = '${box.path}/cropped.jpg';
    editable.shuffle();
    expect(tracker.sessions, hasLength(2));
    expect(first.originalPaths, firstPaths);
    expect(tracker.sessions.expand((s) => s.originalPaths), isNot(contains('${box.path}/gallery.jpg')));
    expect(await File(firstPaths.first).exists(), isTrue);
  });

  test('rejects mismatched, duplicate, partial and external returned paths', () async {
    await expectLater(read(['${session.path}/$name']), throwsFormatException);
    await expectLater(read(['${session.path}/$name', '${session.path}/$name']), throwsFormatException);
    await expectLater(read(['${box.path}/$name', '${session.path}/$name2']), throwsFormatException);
    expect(await File('${session.path}/$name').exists(), isTrue);
  });

  test('rejects invalid version, producer, identity and filenames', () async {
    for (final bad in [0, '1']) {
      await manifest(version: bad);
      await expectLater(read(), throwsFormatException);
    }
    await manifest(producer: 'other');
    await expectLater(read(), throwsFormatException);
    await manifest(sessionId: secondId);
    await expectLater(read(), throwsFormatException);
    await manifest(files: ['../$name', name2]);
    await expectLater(read(), throwsFormatException);
  });

  test('rejects unexpected entries and symlinked files or directories', () async {
    final extra = await File('${session.path}/pending.tmp').writeAsString('partial');
    await expectLater(read(), throwsFormatException);
    await extra.delete();
    await File('${session.path}/$name').delete();
    await Link('${session.path}/$name').create('${session.path}/$name2');
    await expectLater(read(), throwsFormatException);
    expect(await File('${session.path}/$name2').exists(), isTrue);
  });

  test('rejects malformed or symlinked manifest without modifying it', () async {
    final file = File('${session.path}/manifest.json');
    await file.writeAsString('{');
    await expectLater(read(), throwsA(isA<FormatException>()));
    expect(await file.readAsString(), '{');
    await file.delete();
    await Link(file.path).create('${session.path}/$name');
    await expectLater(read(), throwsFormatException);
  });

  test('rejects a symlinked session directory', () async {
    final original = session.path;
    await session.rename('${session.path}.moved');
    await Link(original).create('$original.moved');
    await expectLater(read(), throwsFormatException);
    expect(await File('$original.moved/$name').exists(), isTrue);
  });
}
