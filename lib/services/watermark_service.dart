import 'package:flutter/material.dart';

import '../models/watermark_settings.dart';

class WatermarkService {
  const WatermarkService._();

  static bool shouldApply(WatermarkSettings settings) {
    return settings.hasWatermark;
  }

  static double normalizedOpacity(WatermarkSettings settings) {
    return settings.opacity.clamp(0.0, 1.0);
  }

  static Color effectiveColor(WatermarkSettings settings) {
    return settings.color.withValues(alpha: normalizedOpacity(settings));
  }

  static double fontSizeForWidth(double pageWidth, WatermarkTextSize size) {
    final factor = switch (size) {
      WatermarkTextSize.small => 0.035,
      WatermarkTextSize.medium => 0.055,
      WatermarkTextSize.large => 0.075,
    };

    return (pageWidth * factor).clamp(12.0, 72.0);
  }
}
