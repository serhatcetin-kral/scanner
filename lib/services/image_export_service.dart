
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/scanned_document.dart';
import '../models/watermark_settings.dart';
import 'image_watermark_renderer.dart';
enum ImageExportFormat {
  jpeg,
  png,
}

class ImageExportService {
  static Future<List<File>> exportImages({
    required ScannedDocument document,
    required ImageExportFormat format,
    WatermarkSettings watermarkSettings = const WatermarkSettings(),
    int jpegQuality = 85,
    int pngSizePercent = 100,
  }) async {
    final tempDirectory = await getTemporaryDirectory();

    final exportDirectory = Directory(
      '${tempDirectory.path}/image_exports/${document.id}',
    );

    // Remove old temporary exports.
    if (await exportDirectory.exists()) {
      await exportDirectory.delete(
        recursive: true,
      );
    }

    // Create a clean export directory.
    await exportDirectory.create(
      recursive: true,
    );

    final safeName = _safeFileName(
      document.name,
    );

    final exportedFiles = <File>[];

    for (int i = 0; i < document.pagePaths.length; i++) {
      final sourceFile = File(
        document.pagePaths[i],
      );

      if (!await sourceFile.exists()) {
        debugPrint(
          '[ImageExportService] '
              'Source file missing: ${sourceFile.path}',
        );
        continue;
      }

      final sourceBytes = await sourceFile.readAsBytes();

      final decodedImage = img.decodeImage(sourceBytes);

      if (decodedImage == null) {
        debugPrint(
          '[ImageExportService] '
              'Could not decode: ${sourceFile.path}',
        );
        continue;
      }

      final pageNumber = i + 1;
      final exportImage = await ImageWatermarkRenderer.apply(
        image: decodedImage,
        settings: watermarkSettings,
      );

      switch (format) {
      // JPEG
        case ImageExportFormat.jpeg:
          final jpegBytes = img.encodeJpg(
            exportImage,
            quality: jpegQuality.clamp(1, 100),
          );

          final jpegFile = File(
            '${exportDirectory.path}/'
                '${safeName}_page_$pageNumber.jpg',
          );

          await jpegFile.writeAsBytes(
            jpegBytes,
            flush: true,
          );

          debugPrint(
            '[ImageExportService] '
                'JPEG CREATED: ${jpegFile.path}',
          );

          debugPrint(
            '[ImageExportService] '
                'JPEG SIZE: '
                '${await jpegFile.length()} bytes',
          );

          exportedFiles.add(jpegFile);
          break;

      // PNG
        case ImageExportFormat.png:
          final sizePercent = pngSizePercent.clamp(1, 100);

          final img.Image pngImage;

          if (sizePercent == 100) {
            pngImage = exportImage;
          } else {
            pngImage = img.copyResize(
              exportImage,
              width: (exportImage.width * sizePercent / 100)
                  .round()
                  .clamp(1, exportImage.width),
              height: (exportImage.height * sizePercent / 100)
                  .round()
                  .clamp(1, exportImage.height),
              interpolation: img.Interpolation.average,
            );
          }

          final pngBytes = img.encodePng(
            pngImage,
            level: 6,
          );

          final pngFile = File(
            '${exportDirectory.path}/'
                '${safeName}_page_$pageNumber.png',
          );

          await pngFile.writeAsBytes(
            pngBytes,
            flush: true,
          );

          debugPrint(
            '[ImageExportService] '
                'PNG CREATED: ${pngFile.path}',
          );

          debugPrint(
            '[ImageExportService] '
                'PNG SIZE: '
                '${await pngFile.length()} bytes',
          );

          exportedFiles.add(pngFile);
          break;
      }
    }

    if (exportedFiles.isEmpty) {
      throw Exception(
        'No images could be exported.',
      );
    }

    return exportedFiles;
  }

  static String _safeFileName(String name) {
    var safeName = name.trim().replaceAll(
      RegExp(r'[\\/:*?"<>|]'),
      '_',
    );

    if (safeName.isEmpty) {
      safeName = 'Document';
    }

    return safeName;
  }
}
