import 'package:flutter/material.dart';

enum WatermarkPosition { diagonal, center, top, bottom }

enum WatermarkTextSize { small, medium, large }

class WatermarkSettings {
  final bool enabled;
  final String text;
  final WatermarkPosition position;
  final WatermarkTextSize textSize;
  final Color color;
  final double opacity;

  const WatermarkSettings({
    this.enabled = false,
    this.text = '',
    this.position = WatermarkPosition.diagonal,
    this.textSize = WatermarkTextSize.medium,
    this.color = Colors.grey,
    this.opacity = 0.25,
  });

  bool get hasWatermark => enabled && text.trim().isNotEmpty;

  WatermarkSettings copyWith({
    bool? enabled,
    String? text,
    WatermarkPosition? position,
    WatermarkTextSize? textSize,
    Color? color,
    double? opacity,
  }) {
    return WatermarkSettings(
      enabled: enabled ?? this.enabled,
      text: text ?? this.text,
      position: position ?? this.position,
      textSize: textSize ?? this.textSize,
      color: color ?? this.color,
      opacity: opacity ?? this.opacity,
    );
  }
}
