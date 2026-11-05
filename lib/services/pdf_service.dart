
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/scanned_document.dart';
import '../models/watermark_settings.dart';
import 'pdf_watermark_renderer.dart';
import 'watermark_service.dart';

class PdfService {
  static Future<File> createPdf(
      ScannedDocument document, {
        WatermarkSettings watermarkSettings =
        const WatermarkSettings(),
      }) async {
    final pdf = pw.Document();

    final applyWatermark =
    WatermarkService.shouldApply(watermarkSettings);

    // Load the font only when a watermark is requested.
    final pw.Font? watermarkFont = applyWatermark
        ? await PdfWatermarkRenderer.loadFont()
        : null;

    for (final imagePath in document.pagePaths) {
      final imageFile = File(imagePath);

      if (!await imageFile.exists()) {
        continue;
      }

      final imageBytes = await imageFile.readAsBytes();
      final decoded = img.decodeImage(imageBytes);

      if (decoded == null) {
        continue;
      }

      final image = pw.MemoryImage(imageBytes);

      // Preserve the original scanned image proportions.
      final imageWidth = decoded.width.toDouble();
      final imageHeight = decoded.height.toDouble();

      final scaleX = PdfPageFormat.a4.width / imageWidth;
      final scaleY = PdfPageFormat.a4.height / imageHeight;
      final scale = scaleX < scaleY ? scaleX : scaleY;

      final pageWidth = imageWidth * scale;
      final pageHeight = imageHeight * scale;

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(pageWidth, pageHeight),
          margin: pw.EdgeInsets.zero,
          build: (context) {
            final scannedImage = pw.SizedBox(
              width: pageWidth,
              height: pageHeight,
              child: pw.Image(
                image,
                fit: pw.BoxFit.fill,
              ),
            );

            // Preserve the existing export behavior.
            if (!applyWatermark || watermarkFont == null) {
              return scannedImage;
            }

            // Overlay the watermark without editing the image.
            return pw.Stack(
              children: [
                scannedImage,
                PdfWatermarkRenderer.build(
                  settings: watermarkSettings,
                  pageWidth: pageWidth,
                  pageHeight: pageHeight,
                  font: watermarkFont,
                ),
              ],
            );
          },
        ),
      );
    }

    final directory =
    await getApplicationDocumentsDirectory();

    final pdfDirectory = Directory(
      '${directory.path}/exported_pdfs',
    );

    if (!await pdfDirectory.exists()) {
      await pdfDirectory.create(recursive: true);
    }

    final safeName = _safeFileName(document.name);

    final pdfFile = File(
      '${pdfDirectory.path}/$safeName.pdf',
    );

    await pdfFile.writeAsBytes(
      await pdf.save(),
      flush: true,
    );

    return pdfFile;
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
