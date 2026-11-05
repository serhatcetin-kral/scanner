
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/watermark_settings.dart';
import 'watermark_service.dart';

class PdfWatermarkRenderer {
  const PdfWatermarkRenderer._();

  static Future<pw.Font> loadFont() async {
    final data = await rootBundle.load(
      'assets/fonts/NotoSans-Regular.ttf',
    );

    return pw.Font.ttf(data);
  }

  static pw.Widget build({
    required WatermarkSettings settings,
    required double pageWidth,
    required double pageHeight,
    required pw.Font font,
  }) {
    if (!WatermarkService.shouldApply(settings)) {
      return pw.SizedBox();
    }

   final opacity = WatermarkService.normalizedOpacity(settings);

    final color = PdfColor(
      1.0 - (1.0 - settings.color.r) * opacity,
      1.0 - (1.0 - settings.color.g) * opacity,
      1.0 - (1.0 - settings.color.b) * opacity,
    );
    final fontSize = WatermarkService.fontSizeForWidth(
      pageWidth,
      settings.textSize,
    );

    final watermarkText = pw.Text(
      settings.text,
      textAlign: pw.TextAlign.center,
      maxLines: 1,
      style: pw.TextStyle(
        font: font,
        fontSize: fontSize,
        color: color,
      ),
    );

    pw.Widget positioned;

    switch (settings.position) {
      case WatermarkPosition.diagonal:
        positioned = pw.Center(
          child: pw.Transform.rotate(
            angle: -0.6,
            child: watermarkText,
          ),
        );
        break;

      case WatermarkPosition.center:
        positioned = pw.Center(
          child: watermarkText,
        );
        break;

      case WatermarkPosition.top:
        positioned = pw.Align(
          alignment: pw.Alignment.topCenter,
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(top: 24),
            child: watermarkText,
          ),
        );
        break;

      case WatermarkPosition.bottom:
        positioned = pw.Align(
          alignment: pw.Alignment.bottomCenter,
          child: pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 24),
            child: watermarkText,
          ),
        );
        break;
    }


    return pw.SizedBox(
      width: pageWidth,
      height: pageHeight,
      child: positioned,
    );
  }
}
