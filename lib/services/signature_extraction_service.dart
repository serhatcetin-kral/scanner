import 'dart:io';

import 'package:image/image.dart' as img;

class SignatureExtractionService {
  static Future<String> createTransparentSignature(
      String croppedImagePath,
      ) async {
    final bytes = await File(croppedImagePath).readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('Could not decode signature image.');
    }

    final result = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 4,
    );

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);

        final r = pixel.r.toDouble();
        final g = pixel.g.toDouble();
        final b = pixel.b.toDouble();

        // Estimate how dark the signature pixel is.

        final brightness = (r + g + b) / 3;

        // Remove white and light-gray paper backgrounds.
        // Preserve darker handwritten signature strokes.
        const backgroundThreshold = 215.0;
        const inkThreshold = 120.0;

        final alpha = brightness >= backgroundThreshold
            ? 0
            : brightness <= inkThreshold
            ? 255
            : ((backgroundThreshold - brightness) /
            (backgroundThreshold - inkThreshold) *
            255)
            .round()
            .clamp(0, 255);


        result.setPixelRgba(
          x,
          y,
          pixel.r.toInt(),
          pixel.g.toInt(),
          pixel.b.toInt(),
          alpha,
        );
      }
    }

    final directory = await Directory.systemTemp.createTemp(
      'signature_extraction_',
    );

    final outputFile = File(
      '${directory.path}/signature.png',
    );

    await outputFile.writeAsBytes(
      img.encodePng(result),
      flush: true,
    );

    return outputFile.path;
  }
}