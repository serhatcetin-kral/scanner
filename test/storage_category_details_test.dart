import 'dart:io';

import 'package:document_scanner/l10n/app_localizations.dart';
import 'package:document_scanner/screens/storage_management_screen.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  testWidgets('details show a safe name, size, date and reason without paths', (tester) async {
    final file = StorageInventoryFile('/private/secret/scan.png', 1024,
        StorageInventoryCategory.activePage, modified: DateTime(2024, 2, 3, 10));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: StorageManagementScreen(loadInventory: () async => StorageInventory([file], [])),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved document pages'));
    await tester.pumpAndSettle();
    expect(find.text('scan.png'), findsOneWidget);
    expect(find.text('1.0 KB'), findsOneWidget);
    expect(find.textContaining('Feb 3, 2024'), findsOneWidget);
    expect(find.text('Referenced by the current document library.'), findsOneWidget);
    expect(find.textContaining('/private'), findsNothing);
    expect(find.textContaining('/secret'), findsNothing);
  });

  testWidgets('empty category and incomplete results stay visible in Turkish', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: StorageManagementScreen(loadInventory: () async => StorageInventory([], ['/private'])),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydedilmiş belge sayfaları'));
    await tester.pumpAndSettle();
    expect(find.text('Bu kategoride dosya yok.'), findsOneWidget);
    expect(find.textContaining('Envanter eksik'), findsOneWidget);
    expect(find.textContaining('/private'), findsNothing);
  });

  test('recognizes record names without treating other files as known', () async {
    final box = await Directory.systemTemp.createTemp('category-details-');
    final docs = await Directory('${box.path}/docs').create();
    final root = await Directory('${docs.path}/scanned_documents').create();
    final temp = await Directory('${box.path}/temp').create();
    final src = await File('${box.path}/image.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    try {
      await DocumentStorageService.configureForTesting(root);
      await DocumentStorageService.saveDocument(name: 'a', sourceImagePaths: [src.path]);
      final other = await File('${root.path}/unrecognized.dat').writeAsString('data');
      final result = await StorageInventoryService.inspect(documentsDirectory: docs, temporaryDirectory: temp);
      expect(result.filesIn(StorageInventoryCategory.metadata).single.path, '${root.path}/documents.json');
      expect(result.filesIn(StorageInventoryCategory.recoveryRecord).single.path, '${root.path}/documents.json.bak');
      expect(result.filesIn(StorageInventoryCategory.unknown).any((f) => f.path == other.path && f.modified != null), isTrue);
      expect(await other.readAsString(), 'data');
    } finally {
      await DocumentStorageService.configureForTesting(null);
      await box.delete(recursive: true);
    }
  });
}
