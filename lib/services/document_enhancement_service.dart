
import 'package:image/image.dart' as img;

enum DocumentFilter {
  original,
  grayscale,
  blackAndWhite,
  enhanced,
}

class DocumentEnhancementService {
  static img.Image applyFilter({
    required img.Image image,
    required DocumentFilter filter,
  }) {
    switch (filter) {
      case DocumentFilter.original:
        return img.Image.from(image);

      case DocumentFilter.grayscale:
        return img.grayscale(img.Image.from(image));

      case DocumentFilter.blackAndWhite:
        final result = img.grayscale(img.Image.from(image));

        for (final pixel in result) {
          final brightness = pixel.r.toInt();
          final value = brightness >= 160 ? 255 : 0;

          pixel
            ..r = value
            ..g = value
            ..b = value;
        }

        return result;

      case DocumentFilter.enhanced:
        final result = img.adjustColor(
          img.Image.from(image),
          contrast: 1.2,
          brightness: 1.0,
          saturation: 1.0,
        );

        return result;
    }
  }
}
