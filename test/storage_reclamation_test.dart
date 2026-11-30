import 'dart:async';
import 'dart:io';

import 'package:document_scanner/l10n/app_localizations.dart';
import 'package:document_scanner/screens/storage_management_screen.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('collector reports verified removals, failures, protections and retry', () async {
    final box = await Directory.systemTemp.createTemp('reclaim-report-');
    final root = await Directory('${box.path}/library').create();
    final source = await File('${box.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    var fail = false;
    try {
      await DocumentStorageService.configureForTesting(root, fault: (point) async {
        if (fail && point == 'cleanupDelete') throw const FileSystemException('injected');
      });
      final old = await DocumentStorageService.saveDocument(name: 'old', sourceImagePaths: [source.path]);
      final active = await DocumentStorageService.updateDocumentPages(document: old, sourceImagePaths: [source.path]);
      final protected = await DocumentStorageService.reclaimStorage();
      expect(protected.files, 0);
      expect(protected.incomplete, isFalse);
      expect(await File(old.pagePaths.single).exists(), isTrue);
      final unknown = await File('${root.path}/${old.id}/unknown.png').writeAsBytes([3, 4]);
      fail = true;
      await DocumentStorageService.renameDocument(document: active, newName: 'renamed');
      final failed = await DocumentStorageService.reclaimStorage();
      expect(failed.files, 0);
      expect(failed.bytes, 0);
      expect(failed.incomplete, isTrue);
      expect(await File(old.pagePaths.single).exists(), isTrue);
      final authority = (await root.list().toList()).whereType<File>().singleWhere((f) => f.path.contains('retirement-authority.'));
      final expectedBytes = await File(old.pagePaths.single).length() + await authority.length();
      fail = false;
      final success = await DocumentStorageService.reclaimStorage();
      expect(success.files, 2);
      expect(success.bytes, expectedBytes);
      expect(success.incomplete, isFalse);
      expect(await File(old.pagePaths.single).exists(), isFalse);
      expect(await File(active.pagePaths.single).exists(), isTrue);
      expect(await unknown.exists(), isTrue);
      final repeat = await DocumentStorageService.reclaimStorage();
      expect(repeat.files, 0);
      expect(repeat.bytes, 0);
    } finally {
      await DocumentStorageService.configureForTesting(null);
      await box.delete(recursive: true);
    }
  });

  test('invalid recovery evidence reports incomplete and preserves files', () async {
    final box = await Directory.systemTemp.createTemp('reclaim-evidence-');
    final root = await Directory('${box.path}/library').create();
    final source = await File('${box.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    try {
      await DocumentStorageService.configureForTesting(root);
      final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
      await File('${root.path}/documents.recovery.123.json').writeAsString('{');
      final result = await DocumentStorageService.reclaimStorage();
      expect(result.incomplete, isTrue);
      expect(result.files, 0);
      expect(await File(doc.pagePaths.single).exists(), isTrue);
    } finally {
      await DocumentStorageService.configureForTesting(null);
      await box.delete(recursive: true);
    }
  });

  testWidgets('requires confirmation, prevents duplicate requests and refreshes', (tester) async {
    final pending = Completer<StorageReclamationResult>();
    var calls = 0, inventories = 0;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: StorageManagementScreen(
        loadInventory: () async { inventories++; return StorageInventory([], []); },
        reclaimStorage: () { calls++; return pending.future; },
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Free Up Storage'));
    await tester.pumpAndSettle();
    expect(find.text('Checking and reclaiming storage…'), findsNothing);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Free Up Storage')).onPressed, isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Free Up Storage')).onPressed, isNotNull);
    await tester.tap(find.text('Free Up Storage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Free up'));
    await tester.pump();
    expect(calls, 1);
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Checking and reclaiming storage…'));
    expect(button.onPressed, isNull);
    pending.complete(const StorageReclamationResult(files: 2, bytes: 1500, incomplete: false));
    await tester.pumpAndSettle();
    expect(find.text('Reclaimed 2 files (1.5 KB).'), findsOneWidget);
    expect(inventories, 2);
  });
}
