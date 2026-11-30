import 'dart:io';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:document_scanner/services/storage_inventory_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory sandbox;
  late Directory docs;
  late Directory root;
  late Directory temp;
  late File source;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('storage-inventory-');
    docs = await Directory('${sandbox.path}/documents').create();
    root = await Directory('${docs.path}/scanned_documents').create();
    temp = await Directory('${sandbox.path}/temp').create();
    source = await File('${sandbox.path}/source.png')
        .writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<StorageInventory> inventory() => StorageInventoryService.inspect(
      documentsDirectory: docs, temporaryDirectory: temp);
  Future<File> put(String path, int length) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsBytes(List.filled(length, 7));
  }

  test('counts unique active and recovery pages without decoding', () async {
    final a = await DocumentStorageService.saveDocument(name: 'A', sourceImagePaths: [source.path]);
    final b = await DocumentStorageService.saveDocument(name: 'B', sourceImagePaths: [source.path]);
    await DocumentStorageService.deleteDocument(a);
    // Corruption must not cause a decode or alter the inventory.
    await File(b.pagePaths.single).writeAsBytes([1, 2, 3]);
    final result = await inventory();
    expect(result.complete, isTrue, reason: result.issues.join('\n'));
    expect(result.filesIn(StorageInventoryCategory.activePage).single.path, b.pagePaths.single);
    expect(result.bytesIn(StorageInventoryCategory.activePage), 3);
    expect(result.filesIn(StorageInventoryCategory.recoveryPage).single.path, a.pagePaths.single);
    expect(result.bytesIn(StorageInventoryCategory.recoveryPage), await source.length());
    expect(result.files.map((f) => f.path).toSet().length, result.files.length);
    expect(result.totalBytes, result.files.fold<int>(0, (sum, f) => sum + f.bytes));
    expect(await File(a.pagePaths.single).exists(), isTrue);
  });

  test('classifies exports, extraction, temporary, transaction and unknown files', () async {
    await DocumentStorageService.saveDocument(name: 'A', sourceImagePaths: [source.path]);
    await put('${docs.path}/exported_pdfs/a.pdf', 11);
    await put('${docs.path}/extracted_images/a.png', 12);
    await put('${temp.path}/image_exports/id/a.jpg', 13);
    await put('${temp.path}/document_page_edits/a.png', 14);
    await put('${docs.path}/other.dat', 15);
    await put('${root.path}/transaction.unknown', 16);
    final result = await inventory();
    expect(result.complete, isFalse);
    expect(result.bytesIn(StorageInventoryCategory.exportedPdf), 11);
    expect(result.bytesIn(StorageInventoryCategory.extractedImage), 12);
    expect(result.bytesIn(StorageInventoryCategory.exportedImage), 13);
    expect(result.bytesIn(StorageInventoryCategory.temporary), 14);
    expect(result.bytesIn(StorageInventoryCategory.transaction), 16);
    expect(result.filesIn(StorageInventoryCategory.unknown).any((f) => f.path.endsWith('other.dat')), isTrue);
    expect(await File('${root.path}/transaction.unknown').exists(), isTrue);
  });

  test('reports missing references and skips symlinks without following them', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'A', sourceImagePaths: [source.path]);
    await File(doc.pagePaths.single).delete();
    final outside = await put('${sandbox.path}/outside', 123);
    await Link('${docs.path}/link').create(outside.path);
    final result = await inventory();
    expect(result.complete, isFalse);
    expect(result.issues.any((s) => s.contains('Referenced page')), isTrue);
    expect(result.issues.any((s) => s.contains('Symbolic link')), isTrue);
    expect(result.files.any((f) => f.path == outside.path || f.path.endsWith('/link')), isFalse);
    expect(await outside.length(), 123);
  });

  test('corrupt recovery evidence makes classification incomplete', () async {
    await DocumentStorageService.saveDocument(name: 'A', sourceImagePaths: [source.path]);
    await File('${root.path}/documents.json.bak').writeAsString('{');
    final result = await inventory();
    expect(result.complete, isFalse);
    expect(result.issues.any((s) => s.contains('Protected references')), isTrue);
    expect(result.filesIn(StorageInventoryCategory.activePage), hasLength(1));
  });
}
