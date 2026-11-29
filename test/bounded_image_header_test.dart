import 'dart:io';
import 'dart:typed_data';

import 'package:document_scanner/services/document_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

int crc32(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0);
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

List<int> pngHeader(int width, int height) {
  final b = Uint8List(33);
  b.setRange(0, 8, [137, 80, 78, 71, 13, 10, 26, 10]);
  final data = ByteData.sublistView(b);
  data.setUint32(8, 13);
  b.setRange(12, 16, [73, 72, 68, 82]);
  data.setUint32(16, width);
  data.setUint32(20, height);
  b[24] = 8;
  b[25] = 2;
  data.setUint32(29, crc32(b.sublist(12, 29)));
  return b;
}

List<int> jpegHeader(int width, int height) => [
  0xff, 0xd8, 0xff, 0xc0, 0, 11, 8,
  height >> 8, height & 255, width >> 8, width & 255,
  1, 1, 0x11, 0,
];

void main() {
  late Directory sandbox;
  late Directory root;
  late File png;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('bounded-image-test-');
    root = await Directory('${sandbox.path}/library').create();
    png = await File('${sandbox.path}/normal.png').writeAsBytes(img.encodePng(img.Image(width: 3, height: 2)));
    await DocumentStorageService.configureForTesting(root);
  });
  tearDown(() async {
    await DocumentStorageService.configureForTesting(null);
    await sandbox.delete(recursive: true);
  });

  Future<void> expectRejected(List<int> bytes, ImageValidationStatus status) async {
    final source = await File('${sandbox.path}/bad.bin').writeAsBytes(bytes);
    await expectLater(
      DocumentStorageService.saveDocument(name: 'bad', sourceImagePaths: [source.path]),
      throwsA(isA<ImageValidationException>().having((e) => e.status, 'status', status)),
    );
    expect((await DocumentStorageService.loadDocuments()), isEmpty);
    expect(await source.readAsBytes(), bytes);
  }

  test('normal PNG and JPEG pages are decoded using content rather than filename', () async {
    final jpeg = await File('${sandbox.path}/photo.png').writeAsBytes(img.encodeJpg(img.Image(width: 4, height: 3)));
    await DocumentStorageService.saveDocument(name: 'png', sourceImagePaths: [png.path]);
    await DocumentStorageService.saveDocument(name: 'jpeg', sourceImagePaths: [jpeg.path]);
    expect((await DocumentStorageService.inspectPageValidation()).values,
      everyElement(ImageValidationStatus.decoded));
  });

  test('PNG excessive pixel count is rejected before metadata commit', () async {
    await expectRejected(pngHeader(20000, 20000), ImageValidationStatus.resourceLimited);
  });

  test('JPEG excessive dimension is rejected before metadata commit', () async {
    await expectRejected(jpegHeader(40000, 2), ImageValidationStatus.resourceLimited);
  });

  test('malformed PNG header is rejected distinctly', () async {
    final bytes = pngHeader(3, 2)..[29] ^= 1;
    await expectRejected(bytes, ImageValidationStatus.invalid);
  });

  test('malformed JPEG marker length is rejected distinctly', () async {
    await expectRejected([0xff, 0xd8, 0xff, 0xe1, 0, 1], ImageValidationStatus.invalid);
  });

  test('encoded size cap rejects sparse oversized source', () async {
    final huge = File('${sandbox.path}/huge.png');
    final handle = await huge.open(mode: FileMode.write);
    try {
      await handle.truncate(128 * 1024 * 1024 + 1);
    } finally {
      await handle.close();
    }
    await expectLater(DocumentStorageService.saveDocument(name: 'huge', sourceImagePaths: [huge.path]),
      throwsA(isA<ImageValidationException>().having((e) => e.status, 'status', ImageValidationStatus.resourceLimited)));
    expect((await DocumentStorageService.loadDocuments()), isEmpty);
    expect(await huge.length(), 128 * 1024 * 1024 + 1);
  });

  test('resource-limited existing page remains accessible and cannot rotate healthy backup', () async {
    final first = await DocumentStorageService.saveDocument(name: 'first', sourceImagePaths: [png.path]);
    await DocumentStorageService.saveDocument(name: 'second', sourceImagePaths: [png.path]);
    final backup = File('${root.path}/documents.json.bak');
    final originalBackup = await backup.readAsBytes();
    final bad = pngHeader(20000, 20000);
    await File(first.pagePaths.single).writeAsBytes(bad);
    expect((await DocumentStorageService.inspectPageValidation())[first.pagePaths.single], ImageValidationStatus.resourceLimited);
    await DocumentStorageService.saveDocument(name: 'third', sourceImagePaths: [png.path]);
    expect(await backup.readAsBytes(), originalBackup);
    expect(await File(first.pagePaths.single).readAsBytes(), bad);
    expect(await DocumentStorageService.loadDocuments(), hasLength(3));
  });

  test('unsupported input remains accessible and is classified separately', () async {
    final unknown = await File('${sandbox.path}/unknown.heic').writeAsBytes([8, 9, 10]);
    final doc = await DocumentStorageService.saveDocument(name: 'unknown', sourceImagePaths: [unknown.path]);
    expect((await DocumentStorageService.inspectPageValidation())[doc.pagePaths.single], ImageValidationStatus.unsupported);
    expect(await File(doc.pagePaths.single).readAsBytes(), [8, 9, 10]);
  });
}
