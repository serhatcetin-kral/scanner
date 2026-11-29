import 'dart:convert';
import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  String? action;
  var injected = false;
  var verificationChunks = 0;

  Future<File> stagedFile() async {
    final manifest = (await root.list().toList()).singleWhere(
      (e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json'));
    final record = jsonDecode(await File(manifest.path).readAsString());
    return File('${root.path}/${record['plannedPages'].first}');
  }

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('staged-verify-');
    root = await Directory('${sandbox.path}/library').create();
    final image = img.Image(width: 320, height: 320);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        image.setPixelRgb(x, y, (x * 31 + y * 17) % 256, (x * y) % 256, (x * 13 + y * 7) % 256);
      }
    }
    source = await File('${sandbox.path}/source.png').writeAsBytes(img.encodePng(image));
    await DocumentStorageService.configureForTesting(root, fault: (point) async {
      if (point == 'pageVerificationChunk') verificationChunks++;
      if (injected) return;
      if (point == 'pageCopyFlushed' && (action == 'truncate' || action == 'corrupt')) {
        injected = true;
        final file = await stagedFile();
        final bytes = await file.readAsBytes();
        if (action == 'truncate') {
          await file.writeAsBytes(bytes.sublist(0, bytes.length - 1), flush: true);
        } else {
          bytes[bytes.length ~/ 2] ^= 1;
          await file.writeAsBytes(bytes, flush: true);
        }
      } else if (point == 'pageCopyChunk' && action == 'sourceChange') {
        injected = true;
        final bytes = await source.readAsBytes();
        bytes[bytes.length ~/ 2] ^= 1;
        await source.writeAsBytes(bytes, flush: true);
      } else if (point == 'pageVerificationChunk' && action == 'interrupt') {
        injected = true;
        throw const FileSystemException('verification interrupted');
      }
    });
  });
  tearDown(() async {
    action = null;
    injected = false;
    verificationChunks = 0;
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  test('successful saves and replacements independently read back staged pages', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final updated = await DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [source.path]);
    expect(verificationChunks, greaterThanOrEqualTo(4));
    expect(await File(updated.pagePaths.single).readAsBytes(), await source.readAsBytes());
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

  test('save corruption leaves initialized metadata and staged evidence', () async {
    action = 'corrupt';
    await expectLater(
      DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]),
      throwsFormatException,
    );
    expect(jsonDecode(await File('${root.path}/documents.json').readAsString()), isEmpty);
    expect(await (await stagedFile()).exists(), isTrue);
    expect(await source.exists(), isTrue);
  });

  for (final kind in ['truncate', 'corrupt', 'sourceChange', 'interrupt']) {
    test('$kind prevents metadata commit and preserves staged evidence', () async {
      final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
      final metadata = File('${root.path}/documents.json');
      final before = await metadata.readAsBytes();
      final original = await File(doc.pagePaths.single).readAsBytes();
      final backup = File('${root.path}/documents.json.bak');
      final backupBefore = await backup.readAsBytes();
      action = kind;
      await expectLater(
        DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [source.path]),
        throwsA(kind == 'interrupt' ? isA<FileSystemException>() : isA<FormatException>()),
      );
      expect(injected, isTrue);
      expect(await metadata.readAsBytes(), before);
      expect(await backup.readAsBytes(), backupBefore);
      expect(await File(doc.pagePaths.single).readAsBytes(), original);
      final staged = await stagedFile();
      expect(await staged.exists(), isTrue);
      await DocumentStorageService.collectGarbage();
      expect(await staged.exists(), isTrue);
      expect((await root.list().toList()).where((e) => e.path.contains('transaction.v1.')), isNotEmpty);
    });
  }
}
