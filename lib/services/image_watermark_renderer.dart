
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../models/watermark_settings.dart';
import 'watermark_service.dart';

class ImageWatermarkRenderer {
  const ImageWatermarkRenderer._();

  static Future<img.Image> apply({
    required img.Image image,
    required WatermarkSettings settings,
  }) async {
    if (!WatermarkService.shouldApply(settings)) {
      return image;
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final width = image.width.toDouble();
    final height = image.height.toDouble();

    final sourceBytes = img.encodePng(image);
    final codec = await ui.instantiateImageCodec(
      sourceBytes,
    );
    final frame = await codec.getNextFrame();
    final sourceImage = frame.image;

    try {
      canvas.drawImage(
        sourceImage,
        Offset.zero,
        Paint(),
      );

      final fontSize =
      WatermarkService.fontSizeForWidth(
        width,
        settings.textSize,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: settings.text.trim(),
          style: TextStyle(
            color: WatermarkService.effectiveColor(
              settings,
            ),
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      );

      textPainter.layout();

      final center = Offset(width / 2, height / 2);

      switch (settings.position) {
        case WatermarkPosition.diagonal:
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(-0.78539816339);
          textPainter.paint(
            canvas,
            Offset(
              -textPainter.width / 2,
              -textPainter.height / 2,
            ),
          );
          canvas.restore();
          break;

        case WatermarkPosition.center:
          textPainter.paint(
            canvas,
            Offset(
              (width - textPainter.width) / 2,
              (height - textPainter.height) / 2,
            ),
          );
          break;

        case WatermarkPosition.top:
          textPainter.paint(
            canvas,
            Offset(
              (width - textPainter.width) / 2,
              height * 0.05,
            ),
          );
          break;

        case WatermarkPosition.bottom:
          textPainter.paint(
            canvas,
            Offset(
              (width - textPainter.width) / 2,
              height * 0.95 - textPainter.height,
            ),
          );
          break;
      }

      final picture = recorder.endRecording();
      final outputImage = await picture.toImage(
        image.width,
        image.height,
      );

      try {
        final byteData = await outputImage.toByteData(
          format: ui.ImageByteFormat.png,
        );

        if (byteData == null) {
          throw StateError(
            'Could not render image watermark.',
          );
        }

        final result = img.decodePng(
          byteData.buffer.asUint8List(),
        );

        if (result == null) {
          throw StateError(
            'Could not decode watermarked image.',
          );
        }

        return result;
      } finally {
        outputImage.dispose();
        picture.dispose();
      }
    } finally {
      sourceImage.dispose();
      codec.dispose();
    }
  }
}
