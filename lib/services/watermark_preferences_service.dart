
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/watermark_settings.dart';

class WatermarkPreferencesService {
  static const String _prefix = 'watermark_';

  static Future<void> save(WatermarkSettings settings) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('${_prefix}enabled', settings.enabled);
    await prefs.setString('${_prefix}text', settings.text);
    await prefs.setString(
      '${_prefix}position',
      settings.position.name,
    );
    await prefs.setString(
      '${_prefix}textSize',
      settings.textSize.name,
    );
    await prefs.setInt(
      '${_prefix}color',
      settings.color.toARGB32(),
    );
    await prefs.setDouble(
      '${_prefix}opacity',
      settings.opacity,
    );
  }

  static Future<WatermarkSettings> load() async {
    final prefs = await SharedPreferences.getInstance();

    final positionName = prefs.getString('${_prefix}position');
    final textSizeName = prefs.getString('${_prefix}textSize');

    return WatermarkSettings(
      enabled: prefs.getBool('${_prefix}enabled') ?? false,
      text: prefs.getString('${_prefix}text') ?? '',
      position: WatermarkPosition.values.firstWhere(
            (value) => value.name == positionName,
        orElse: () => WatermarkPosition.diagonal,
      ),
      textSize: WatermarkTextSize.values.firstWhere(
            (value) => value.name == textSizeName,
        orElse: () => WatermarkTextSize.medium,
      ),
      color: switch (prefs.getInt('${_prefix}color')) {
        final value when value == Colors.black.toARGB32() => Colors.black,
        final value when value == Colors.red.toARGB32() => Colors.red,
        final value when value == Colors.blue.toARGB32() => Colors.blue,
        final value when value == Colors.green.toARGB32() => Colors.green,
        _ => Colors.grey,
      },
      opacity: (prefs.getDouble('${_prefix}opacity') ?? 0.25)
          .clamp(0.0, 1.0),
    );
  }
}
