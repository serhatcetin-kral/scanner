import 'dart:async';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('operation registration is ordered with storage and overlaps safely', () async {
    final entered = Completer<void>();
    final resume = Completer<void>();
    final storage = DocumentStorageService.serializeScannerLease(() async {
      entered.complete();
      await resume.future;
      expect(ScannerOperationGuard.active, isFalse);
    });
    await entered.future;
    final pending = ScannerOperationGuard.acquire();
    resume.complete();
    await storage;
    final first = await pending;
    final second = await ScannerOperationGuard.acquire();
    await DocumentStorageService.serializeScannerLease(() async {
      expect(ScannerOperationGuard.active, isTrue);
    });
    var cleaned = false;
    expect(await ScannerOperationGuard.runCleanup(() async { cleaned = true; }), isFalse);
    expect(cleaned, isFalse);
    await first.release();
    await first.release();
    expect(ScannerOperationGuard.active, isTrue);
    await second.release();
    expect(ScannerOperationGuard.active, isFalse);
    expect(await ScannerOperationGuard.runCleanup(() async { cleaned = true; }), isTrue);
    expect(cleaned, isTrue);
  });

  test('owner retains unknown handoff until disposal and in-flight work ends', () async {
    final guard = await ScannerOperationGuard.acquire();
    final owner = ScannerSessionLeaseOwner();
    final resume = Completer<void>();
    final work = owner.run(() async {
      owner.addGuard(guard);
      await resume.future;
    });
    owner.dispose();
    expect(ScannerOperationGuard.active, isTrue);
    resume.complete();
    await work;
    await DocumentStorageService.serializeScannerLease(() async {});
    expect(ScannerOperationGuard.active, isFalse);
  });
}
