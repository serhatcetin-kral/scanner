import 'dart:async';

import 'package:document_scanner/l10n/app_localizations.dart';
import 'package:document_scanner/screens/storage_management_screen.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Future<StorageInventory> Function() load, {Locale locale = const Locale('en'), ThemeData? theme}) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    theme: theme,
    home: StorageManagementScreen(loadInventory: load),
  );

  testWidgets('shows loading, category totals, incomplete warning and no paths', (tester) async {
    final pending = Completer<StorageInventory>();
    await tester.pumpWidget(app(() => pending.future));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(StorageInventory([
      const StorageInventoryFile('/secret/page.png', 1024, StorageInventoryCategory.activePage),
      const StorageInventoryFile('/secret/backup.png', 512, StorageInventoryCategory.recoveryPage),
      const StorageInventoryFile('/secret/export.pdf', 100, StorageInventoryCategory.exportedPdf),
      const StorageInventoryFile('/secret/export.jpg', 100, StorageInventoryCategory.exportedImage),
    ], ['/secret/unreadable']));
    await tester.pumpAndSettle();
    expect(find.text('1.7 KB'), findsOneWidget);
    expect(find.text('Inventory is incomplete. Some files or sizes could not be checked, so these totals may be lower than actual usage.'), findsOneWidget);
    expect(find.text('Saved document pages'), findsOneWidget);
    expect(find.text('Recovery-protected files'), findsOneWidget);
    expect(find.text('200 B · 2 files'), findsOneWidget);
    expect(find.textContaining('/secret'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
  });

  testWidgets('refresh and error retry load a new inventory', (tester) async {
    var calls = 0;
    Future<StorageInventory> load() async {
      calls++;
      if (calls == 1) throw Exception('/secret');
      return StorageInventory([], []);
    }
    await tester.pumpWidget(app(load));
    await tester.pumpAndSettle();
    expect(find.text('Storage usage could not be loaded. Please try again.'), findsOneWidget);
    expect(find.textContaining('/secret'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No files were found in the inventoried locations.'), findsOneWidget);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(calls, 3);
  });

  testWidgets('Turkish dark mode scrolls on a small screen', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app(() async => StorageInventory([], []),
        locale: const Locale('tr'), theme: ThemeData.dark()));
    await tester.pumpAndSettle();
    expect(find.text('Depolama Yönetimi'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Diğer dosyalar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
