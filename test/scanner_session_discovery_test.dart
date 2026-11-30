import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/l10n/app_localizations.dart';
import 'package:document_scanner/screens/storage_management_screen.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/scanner_session_discovery.dart';
import 'package:document_scanner/services/scanner_session_service.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory box, docs, root, support, temp, session;
  late File first, second;
  const id = '12345678-1234-1234-1234-123456789abc';
  const a = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png';
  const b = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.png';
  setUp(() async {
    box = await Directory.systemTemp.createTemp('session-discovery-');
    docs = await Directory('${box.path}/docs').create();
    root = await Directory('${docs.path}/scanned_documents').create();
    temp = await Directory('${box.path}/temp').create();
    support = await Directory('${box.path}/support').create();
    session = await Directory('${support.path}/scanner_sessions/v1/$id').create(recursive: true);
    final bytes = img.encodePng(img.Image(width: 2, height: 2));
    first = await File('${session.path}/$a').writeAsBytes(bytes);
    second = await File('${session.path}/$b').writeAsBytes(bytes);
    await File('${session.path}/manifest.json').writeAsString(jsonEncode({'version': 1, 'producer': 'flutter_doc_scanner.ios', 'sessionId': id, 'files': [a,b]}));
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async { await DocumentStorageService.configureForTesting(null); await box.delete(recursive: true); });
  Future<StorageInventory> inspect() => StorageInventoryService.inspect(documentsDirectory: docs, temporaryDirectory: temp, supportDirectory: support, isIosForTesting: true);

  test('restart discovers saved and unsaved originals separately, counts session bytes', () async {
    final s = await ScannerSessionService.read([first.path, second.path], supportDirectory: support);
    await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [first.path], scannerSessions: [s]);
    await DocumentStorageService.configureForTesting(null);
    await DocumentStorageService.configureForTesting(root);
    final inv = await inspect();
    final files = inv.filesIn(StorageInventoryCategory.scannerSession);
    expect(files, hasLength(3));
    expect(files.singleWhere((f) => f.path == first.path).scannerPage!.status, ScannerPageStatus.saved);
    expect(files.singleWhere((f) => f.path == second.path).scannerPage!.status, ScannerPageStatus.possiblyUnsaved);
    expect(inv.bytesIn(StorageInventoryCategory.scannerSession), await first.length() + await second.length() + await File('${session.path}/manifest.json').length());
  });

  test('partial sessions and invalid receipt are uncertain and preserved', () async {
    await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [first.path]);
    await File('${root.path}/scanner-receipt.v1.bad.json').writeAsString('{');
    var inv = await inspect();
    expect(inv.filesIn(StorageInventoryCategory.scannerSession).singleWhere((f) => f.path == first.path).scannerPage!.status, ScannerPageStatus.uncertain);
    await second.delete();
    inv = await inspect();
    final page = inv.filesIn(StorageInventoryCategory.scannerSession).singleWhere((f) => f.path == first.path).scannerPage!;
    expect(page.status, ScannerPageStatus.uncertain);
    expect(page.session, isNull);
    expect(await first.exists(), isTrue);
  });

  testWidgets('preview and reopen a verified original', (tester) async {
    late StorageInventory inv;
    await tester.runAsync(() async {
      await DocumentStorageService.saveDocument(name: 'saved', sourceImagePaths: [first.path]);
      inv = await inspect();
    });
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: StorageManagementScreen(loadInventory: () async => inv)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Scanner Sessions'), 400, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Scanner Sessions'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unfinished crops', findRichText: true), findsWidgets);
    await tester.runAsync(() async {
      await tester.tap(find.text('Preview original').first);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Open in scan review').first);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Save Document'), findsWidgets);
    expect(await tester.runAsync(() => first.exists()), isTrue);
  });
}
