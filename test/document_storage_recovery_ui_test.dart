import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/main.dart';
import 'package:document_scanner/models/scanned_document.dart';
import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File primary;
  late File backup;
  String? failure;
  var reloads = 0;
  List<ScannedDocument> reloaded = [];
  Future<void>? pendingIo;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp(
      'document-recovery-ui-test-',
    );
    root = await Directory('${sandbox.path}/library').create();
    primary = File('${root.path}/documents.json');
    backup = File('${root.path}/documents.json.bak');
    failure = null;
    reloads = 0;
    reloaded = [];
    pendingIo = null;
    await DocumentStorageService.configureForTesting(
      root,
      fault: (operation) async {
        if (failure == operation) throw FileSystemException('Injected failure');
      },
    );
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<void> seed({bool unhealthy = false, bool empty = false}) async {
    final folder = await Directory('${root.path}/123').create();
    final page = File('${folder.path}/page_1.png');
    if (!unhealthy) {
      await page.writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    }
    await backup.writeAsString(
      jsonEncode(
        empty
            ? []
            : [
                {
                  'id': '123',
                  'name': 'Recovered receipt',
                  'createdAt': '2026-01-02T12:00:00.000',
                  'pagePaths': ['123/page_1.png'],
                },
              ],
      ),
    );
    await primary.writeAsBytes([255, 0, 254]);
  }

  // File operations must run outside Flutter's fake clock. Capture service
  // errors here so the widget, rather than runAsync's error reporter, handles
  // them. Track the work to prevent overlapping runAsync calls in test helpers.
  Future<T> realIo<T>(WidgetTester tester, Future<T> Function() action) async {
    T? value;
    Object? failure;
    StackTrace? failureStack;
    final work = tester.runAsync(() async {
      try {
        value = await action();
      } catch (error, stack) {
        failure = error;
        failureStack = stack;
      }
    });
    pendingIo = work;
    await work;
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
    return value as T;
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100; i++) {
      final work = pendingIo;
      if (work != null) {
        await work;
        if (identical(work, pendingIo)) pendingIo = null;
      }
      await tester.pump();
      if (pendingIo != null) continue;
      if (finder.evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        if (pendingIo != null) continue;
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    fail('Timed out waiting for $finder');
  }

  Future<void> mount(
    WidgetTester tester, {
    Future<void> Function()? retry,
    Future<void> Function()? refresh,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DocumentStorageRecoveryPanel(
            errorMessage: 'Unable to load saved documents.',
            onRetry: retry ?? () async {},
            inspectBackup: () =>
                realIo(tester, DocumentStorageService.previewMetadataRecovery),
            restoreBackup:
                ({
                  required preview,
                  required confirmed,
                  bool allowUnhealthyPages = false,
                }) async {
                  await realIo(
                    tester,
                    () => DocumentStorageService.restoreMetadataBackup(
                      preview: preview,
                      confirmed: confirmed,
                      allowUnhealthyPages: allowUnhealthyPages,
                    ),
                  );
                },
            onRestored: refresh ?? () async {
              reloads++;
              reloaded = await realIo(
                tester,
                DocumentStorageService.loadDocuments,
              );
            },
          ),
        ),
      ),
    );
    await waitFor(tester, find.byKey(const Key('backup-status')));
  }

  Future<void> preview(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('preview-backup')));
    await tester.pumpAndSettle();
  }

  Future<void> confirmation(WidgetTester tester) async {
    await preview(tester);
    await tester.tap(find.text('Continue to confirmation'));
    await tester.pumpAndSettle();
  }

  Future<void> acknowledge(WidgetTester tester, String key) async {
    final checkbox = find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
  }

  Future<void> restore(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('confirm-backup-restoration')));
    await tester.pumpAndSettle();
  }

  testWidgets('successful restoration with failed refresh reports refresh failure', (tester) async {
    await tester.runAsync(seed);
    await mount(tester, refresh: () async => throw StateError('refresh failed'));
    await confirmation(tester);
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await restore(tester);
    await waitFor(tester, find.textContaining('Backup restored, but the document list could not be refreshed'));
    expect(find.text('Backup restored.'), findsNothing);
  });

  testWidgets('missing and corrupt backups are reported without restoring', (
    tester,
  ) async {
    await mount(tester);
    expect(find.textContaining('No metadata backup was found'), findsOneWidget);
    expect(find.byKey(const Key('preview-backup')), findsNothing);
    await tester.runAsync(() async {
      await backup.writeAsString('{');
      await primary.writeAsString('damaged');
    });
    await tester.tap(find.text('Check backup again'));
    await waitFor(tester, find.textContaining('Backup could not be inspected'));
    expect(find.byKey(const Key('preview-backup')), findsNothing);
    expect(await tester.runAsync(primary.readAsString), 'damaged');
    expect(reloads, 0);
    await tester.pump();
  });

  testWidgets(
    'preview lists documents and stale-backup warning; cancel is read-only',
    (tester) async {
      await tester.runAsync(seed);
      await mount(tester);
      expect(find.textContaining('Backup available: 1'), findsOneWidget);
      await preview(tester);
      expect(find.text('Recovered receipt'), findsOneWidget);
      expect(find.textContaining('1 page(s)'), findsOneWidget);
      expect(find.textContaining('may be outdated'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(primary.readAsBytes), [255, 0, 254]);
      expect(reloads, 0);
    },
  );

  testWidgets(
    'restoration requires acknowledgement and preserves damaged metadata',
    (tester) async {
      await tester.runAsync(seed);
      await mount(tester);
      await confirmation(tester);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('confirm-backup-restoration')),
            )
            .onPressed,
        isNull,
      );
      await acknowledge(tester, 'acknowledge-outdated-backup');
      await restore(tester);
      await waitFor(tester, find.text('Backup restored.'));
      expect(reloads, 1);
      expect(reloaded.single.name, 'Recovered receipt');
      final archived = await tester.runAsync(
        () => root
            .list()
            .where((e) => e.path.contains('documents.recovery.'))
            .toList(),
      );
      expect(
        await tester.runAsync(() => File(archived!.single.path).readAsBytes()),
        [255, 0, 254],
      );
    },
  );

  testWidgets('cancel at confirmation never restores', (tester) async {
    await tester.runAsync(seed);
    await mount(tester);
    await confirmation(tester);
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(primary.readAsBytes), [255, 0, 254]);
    expect(reloads, 0);
  });

  testWidgets('partial recovery needs a separate acknowledgement', (
    tester,
  ) async {
    await tester.runAsync(() => seed(unhealthy: true));
    await mount(tester);
    await preview(tester);
    expect(find.textContaining('Partial recovery requires'), findsOneWidget);
    await tester.tap(find.text('Continue to confirmation'));
    await tester.pumpAndSettle();
    await acknowledge(tester, 'acknowledge-outdated-backup');
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('confirm-backup-restoration')),
          )
          .onPressed,
      isNull,
    );
    await acknowledge(tester, 'acknowledge-partial-recovery');
    await restore(tester);
    await waitFor(tester, find.text('Backup restored.'));
    expect(
      await tester.runAsync(DocumentStorageService.loadDocuments),
      hasLength(1),
    );
  });

  testWidgets('empty backup warns that restored library will be empty', (
    tester,
  ) async {
    await tester.runAsync(() => seed(empty: true));
    await mount(tester);
    await preview(tester);
    expect(
      find.textContaining('This backup contains no documents'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue to confirmation'));
    await tester.pumpAndSettle();
    expect(find.text('The restored library will be empty.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(reloads, 0);
  });

  testWidgets('stale preview fails safely and requires a fresh inspection', (
    tester,
  ) async {
    await tester.runAsync(seed);
    await mount(tester);
    await confirmation(tester);
    await tester.runAsync(() => backup.writeAsString('[]'));
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await restore(tester);
    await waitFor(tester, find.byKey(const Key('recovery-error')));
    expect(find.textContaining('Check the backup again'), findsOneWidget);
    expect(find.byKey(const Key('preview-backup')), findsNothing);
    expect(await tester.runAsync(primary.readAsBytes), [255, 0, 254]);
    expect(reloads, 0);
    await tester.tap(find.text('Check backup again'));
    await waitFor(tester, find.textContaining('Backup available: 0'));
  });

  testWidgets('restore I/O failure keeps damaged primary and allows retry', (
    tester,
  ) async {
    await tester.runAsync(seed);
    failure = 'restoreCommit';
    await mount(tester);
    await confirmation(tester);
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await restore(tester);
    await waitFor(tester, find.byKey(const Key('recovery-error')));
    expect(find.textContaining('Restoration failed'), findsOneWidget);
    expect(await tester.runAsync(primary.readAsBytes), [255, 0, 254]);
    expect(reloads, 0);
    failure = null;
    await tester.tap(find.text('Check backup again'));
    await waitFor(tester, find.byKey(const Key('preview-backup')));
    await confirmation(tester);
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await restore(tester);
    await waitFor(tester, find.text('Backup restored.'));
    expect(reloads, 1);
  });

  testWidgets('retry callback errors are visible and do not restore', (
    tester,
  ) async {
    await mount(
      tester,
      retry: () async => throw const FileSystemException('retry failed'),
    );
    await tester.tap(find.text('Retry loading documents'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Documents still could not be loaded'),
      findsOneWidget,
    );
    expect(reloads, 0);
  });

  testWidgets('recovery dialogs support narrow screens and larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() => seed(unhealthy: true));
    await mount(tester);
    await preview(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Continue to confirmation'));
    await tester.pumpAndSettle();
    await acknowledge(tester, 'acknowledge-outdated-backup');
    await acknowledge(tester, 'acknowledge-partial-recovery');
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('confirm-backup-restoration')),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(reloads, 0);
  });

  testWidgets('disposal during inspection does not set state after dispose', (
    tester,
  ) async {
    await tester.runAsync(seed);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DocumentStorageRecoveryPanel(
            errorMessage: 'Error',
            inspectBackup: () =>
                realIo(tester, DocumentStorageService.previewMetadataRecovery),
            onRetry: () async {},
            onRestored: () async {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await pendingIo;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
