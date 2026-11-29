import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

int crc(List<int> bytes) {
  var value = 0xffffffff;
  for (final b in bytes) {
    value ^= b;
    for (var i = 0; i < 8; i++) {
      value = (value >> 1) ^ ((value & 1) == 1 ? 0xedb88320 : 0);
    }
  }
  return (value ^ 0xffffffff) & 0xffffffff;
}

List<int> chunk(String name, List<int> data) {
  final type = ascii.encode(name);
  final out = Uint8List(12 + data.length);
  final view = ByteData.sublistView(out);
  view.setUint32(0, data.length);
  out.setRange(4, 8, type);
  out.setRange(8, 8 + data.length, data);
  view.setUint32(8 + data.length, crc([...type, ...data]));
  return out;
}

List<int> inflatedPng(int inflated) {
  final ihdr = Uint8List(13);
  final view = ByteData.sublistView(ihdr);
  view.setUint32(0, 1);
  view.setUint32(4, 1);
  ihdr[8] = 8;
  ihdr[9] = 2;
  return [
    137, 80, 78, 71, 13, 10, 26, 10,
    ...chunk('IHDR', ihdr),
    ...chunk('IDAT', zlib.encode(List<int>.filled(inflated, 0))),
    ...chunk('IEND', []),
  ];
}

void main() {
  late Directory sandbox;
  late Directory root;
  late File source;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('image-payload-');
    root = await Directory('${sandbox.path}/library').create();
    source = await File('${sandbox.path}/source.png').writeAsBytes(img.encodePng(img.Image(width: 2, height: 2)));
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  test('excess PNG inflation is invalid and cannot rotate backup', () async {
    await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [source.path]);
    final doc = await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [source.path]);
    final backup = File('${root.path}/documents.json.bak');
    final backupBytes = await backup.readAsBytes();
    final bomb = inflatedPng(1024 * 1024);
    await File(doc.pagePaths.single).writeAsBytes(bomb);
    expect((await DocumentStorageService.inspectPageValidation())[doc.pagePaths.single], ImageValidationStatus.invalid);
    await DocumentStorageService.saveDocument(name: 'third', sourceImagePaths: [source.path]);
    expect(await backup.readAsBytes(), backupBytes);
    expect(await File(doc.pagePaths.single).readAsBytes(), bomb);
  });

  test('short PNG inflation and bad IDAT checksum are invalid', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final page = File(doc.pagePaths.single);
    await page.writeAsBytes(inflatedPng(2));
    expect((await DocumentStorageService.inspectPageValidation())[page.path], ImageValidationStatus.invalid);
    final bad = inflatedPng(4);
    bad[bad.length - 13] ^= 1;
    await page.writeAsBytes(bad);
    expect((await DocumentStorageService.inspectPageValidation())[page.path], ImageValidationStatus.invalid);
  });

  test('truncated PNG zlib trailer is invalid even when scanlines are complete', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final original = inflatedPng(4);
    final idatLength = ByteData.sublistView(Uint8List.fromList(original)).getUint32(33);
    final compressed = original.sublist(41, 41 + idatLength - 4);
    final truncated = [...original.sublist(0, 33), ...chunk('IDAT', compressed), ...chunk('IEND', [])];
    await File(doc.pagePaths.single).writeAsBytes(truncated);
    expect((await DocumentStorageService.inspectPageValidation())[doc.pagePaths.single], ImageValidationStatus.invalid);
  });

  test('missing PNG end chunk and truncated JPEG are invalid', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final page = File(doc.pagePaths.single);
    final png = img.encodePng(img.Image(width: 2, height: 2));
    await page.writeAsBytes(png.sublist(0, png.length - 12));
    expect((await DocumentStorageService.inspectPageValidation())[page.path], ImageValidationStatus.invalid);
    final jpeg = img.encodeJpg(img.Image(width: 2, height: 2));
    await page.writeAsBytes(jpeg.sublist(0, jpeg.length - 2));
    expect((await DocumentStorageService.inspectPageValidation())[page.path], ImageValidationStatus.invalid);
  });

  test('staged excessive inflation fails without changing committed metadata', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final primary = File('${root.path}/documents.json');
    final before = await primary.readAsBytes();
    final bad = await File('${sandbox.path}/bomb.png').writeAsBytes(inflatedPng(1024 * 1024));
    await expectLater(DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [bad.path]),
      throwsA(isA<ImageValidationException>().having((e) => e.status, 'status', ImageValidationStatus.invalid)));
    expect(await primary.readAsBytes(), before);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
    final manifests = (await root.list().toList()).where((e) => e.path.contains('transaction.v1.') && e.path.endsWith('.json')).toList();
    expect(manifests, hasLength(1));
    final record = jsonDecode(await File(manifests.single.path).readAsString());
    expect(await File('${root.path}/${record['plannedPages'].first}').exists(), isTrue);
    expect(await bad.readAsBytes(), inflatedPng(1024 * 1024));
  });

  test('staged incomplete JPEG fails while preserving original', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final jpeg = img.encodeJpg(img.Image(width: 2, height: 2));
    final truncated = await File('${sandbox.path}/short.jpg').writeAsBytes(jpeg.sublist(0, jpeg.length - 2));
    await expectLater(DocumentStorageService.updateDocumentPages(document: doc, sourceImagePaths: [truncated.path]),
      throwsA(isA<ImageValidationException>().having((e) => e.status, 'status', ImageValidationStatus.invalid)));
    expect((await DocumentStorageService.loadDocuments()).single.id, doc.id);
    expect(await File(doc.pagePaths.single).exists(), isTrue);
  });

  test('oversized decoded pixel budget is resource-limited before decoder', () async {
    final doc = await DocumentStorageService.saveDocument(name: 'doc', sourceImagePaths: [source.path]);
    final jpeg = img.encodeJpg(img.Image(width: 2, height: 2));
    for (var i = 0; i < jpeg.length - 9; i++) {
      if (jpeg[i] == 0xff && jpeg[i + 1] == 0xc0) {
        jpeg[i + 5] = 0x17; jpeg[i + 6] = 0x70; // 6000
        jpeg[i + 7] = 0x27; jpeg[i + 8] = 0x10; // 10000
        break;
      }
    }
    await File(doc.pagePaths.single).writeAsBytes(jpeg);
    expect((await DocumentStorageService.inspectPageValidation())[doc.pagePaths.single], ImageValidationStatus.resourceLimited);
    expect(await File(doc.pagePaths.single).readAsBytes(), jpeg);
  });
}
