import 'dart:io';

import 'package:document_scanner/l10n/app_localizations.dart';
import 'package:document_scanner/screens/storage_management_screen.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('iOS root pattern only; Android, nested, malformed and symlink excluded', () async {
    final box = await Directory.systemTemp.createTemp('scanner-classify-');
    final docs = await Directory('${box.path}/docs').create();
    final root = await Directory('${docs.path}/scanned_documents').create();
    final temp = await Directory('${box.path}/temp').create();
    final source = await File('${box.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    try {
      await DocumentStorageService.configureForTesting(root);
      final active = await DocumentStorageService.saveDocument(name: 'active', sourceImagePaths: [source.path]);
      final old = await DocumentStorageService.saveDocument(name: 'old', sourceImagePaths: [source.path]);
      await DocumentStorageService.deleteDocument(old);
      final names = ['20261119-103100-0.png', '20261119-103100-2.png', '20261119-103100-0.jpg', '20261119-103100.pdf'];
      for (final name in names) { await File('${docs.path}/$name').writeAsString('unchanged'); }
      final nested = await Directory('${docs.path}/nested').create();
      await File('${nested.path}/${names.first}').writeAsString('nested');
      await File('${docs.path}/20261119-103100-01.png').writeAsString('unknown');
      await File('${docs.path}/20261119-103100-1.jpg').writeAsString('unknown');
      await Link('${docs.path}/20261119-103100-3.png').create(source.path);
      Future<StorageInventory> run(bool ios) => StorageInventoryService.inspect(
        documentsDirectory: docs, temporaryDirectory: temp, isIosForTesting: ios);
      final ios = await run(true);
      expect(ios.filesIn(StorageInventoryCategory.possibleScannerOutput).map((f) => f.path).toSet(), names.map((n) => '${docs.path}/$n').toSet());
      expect(ios.filesIn(StorageInventoryCategory.activePage).single.path, active.pagePaths.single);
      expect(ios.filesIn(StorageInventoryCategory.recoveryPage).single.path, old.pagePaths.single);
      expect(ios.filesIn(StorageInventoryCategory.unknown).any((f) => f.path == '${nested.path}/${names.first}'), isTrue);
      expect(ios.filesIn(StorageInventoryCategory.unknown).any((f) => f.path.endsWith('-01.png')), isTrue);
      expect(ios.issues.any((i) => i.contains('Symbolic link')), isTrue);
      expect((await run(false)).filesIn(StorageInventoryCategory.possibleScannerOutput), isEmpty);
      for (final name in names) { expect(await File('${docs.path}/$name').readAsString(), 'unchanged'); }
    } finally {
      await DocumentStorageService.configureForTesting(null);
      await box.delete(recursive: true);
    }
  });

  testWidgets('details explain uncertainty without exposing path', (tester) async {
    await tester.pumpWidget(MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: StorageManagementScreen(loadInventory: () async => StorageInventory([
        StorageInventoryFile('/private/20261119-103100-0.png', 1000,
          StorageInventoryCategory.possibleScannerOutput, modified: DateTime(2024, 1, 1)),
      ], [])),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Possible scanner leftovers'), 400, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Possible scanner leftovers'));
    await tester.pumpAndSettle();
    expect(find.text('20261119-103100-0.png'), findsOneWidget);
    expect(find.textContaining('original or unsaved scan'), findsOneWidget);
    expect(find.textContaining('/private'), findsNothing);
  });
}
