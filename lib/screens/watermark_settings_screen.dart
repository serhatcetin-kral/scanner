
import 'package:flutter/material.dart';

import '../models/watermark_settings.dart';

class WatermarkSettingsScreen extends StatefulWidget {
  final WatermarkSettings initialSettings;

  const WatermarkSettingsScreen({
    super.key,
    this.initialSettings = const WatermarkSettings(),
  });

  @override
  State<WatermarkSettingsScreen> createState() =>
      _WatermarkSettingsScreenState();
}

class _WatermarkSettingsScreenState
    extends State<WatermarkSettingsScreen> {
  late bool _enabled;
  late TextEditingController _textController;
  late WatermarkPosition _position;
  late WatermarkTextSize _textSize;
  late Color _color;
  late double _opacity;

  @override
  void initState() {
    super.initState();

    _enabled = widget.initialSettings.enabled;
    _position = widget.initialSettings.position;
    _textSize = widget.initialSettings.textSize;
    _color = widget.initialSettings.color;
    _opacity = widget.initialSettings.opacity.clamp(0.05, 1.0);

    _textController = TextEditingController(
      text: widget.initialSettings.text,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _saveSettings() {
    final settings = widget.initialSettings.copyWith(
      enabled: _enabled,
      text: _textController.text.trim(),
      position: _position,
      textSize: _textSize,
      color: _color,
      opacity: _opacity,
    );

    Navigator.pop(context, settings);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Watermark Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Enable Watermark'),
            subtitle: const Text(
              'Add a watermark to exported documents',
            ),
            value: _enabled,
            onChanged: (value) {
              setState(() {
                _enabled = value;
              });
            },
          ),

          const SizedBox(height: 16),

          TextField(
            controller: _textController,
            enabled: _enabled,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Watermark Text',
              hintText: 'Example: CONFIDENTIAL',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<WatermarkPosition>(
            initialValue: _position,
            decoration: const InputDecoration(
              labelText: 'Watermark Position',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: WatermarkPosition.diagonal,
                child: Text('Diagonal'),
              ),
              DropdownMenuItem(
                value: WatermarkPosition.center,
                child: Text('Center'),
              ),
              DropdownMenuItem(
                value: WatermarkPosition.top,
                child: Text('Top'),
              ),
              DropdownMenuItem(
                value: WatermarkPosition.bottom,
                child: Text('Bottom'),
              ),
            ],
            onChanged: _enabled
                ? (value) {
              if (value != null) {
                setState(() {
                  _position = value;
                });
              }
            }
                : null,
          ),

          const SizedBox(height: 24),

          DropdownButtonFormField<WatermarkTextSize>(
            initialValue: _textSize,
            decoration: const InputDecoration(
              labelText: 'Watermark Text Size',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: WatermarkTextSize.small,
                child: Text('Small'),
              ),
              DropdownMenuItem(
                value: WatermarkTextSize.medium,
                child: Text('Medium'),
              ),
              DropdownMenuItem(
                value: WatermarkTextSize.large,
                child: Text('Large'),
              ),
            ],
            onChanged: _enabled
                ? (value) {
              if (value != null) {
                setState(() {
                  _textSize = value;
                });
              }
            }
                : null,
          ),

          const SizedBox(height: 24),

          DropdownButtonFormField<Color>(
            initialValue: const [
              Colors.grey,
              Colors.black,
              Colors.red,
              Colors.blue,
              Colors.green,
            ].contains(_color)
                ? _color
                : Colors.grey,
            decoration: const InputDecoration(
              labelText: 'Watermark Color',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: Colors.grey,
                child: Text('Gray'),
              ),
              DropdownMenuItem(
                value: Colors.black,
                child: Text('Black'),
              ),
              DropdownMenuItem(
                value: Colors.red,
                child: Text('Red'),
              ),
              DropdownMenuItem(
                value: Colors.blue,
                child: Text('Blue'),
              ),
              DropdownMenuItem(
                value: Colors.green,
                child: Text('Green'),
              ),
            ],
            onChanged: _enabled
                ? (value) {
              if (value != null) {
                setState(() {
                  _color = value;
                });
              }
            }
                : null,
          ),

          const SizedBox(height: 24),

          const Text(
            'Watermark Opacity',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),

          Slider(
            value: _opacity,
            min: 0.05,
            max: 1.0,
            divisions: 19,
            label: '${(_opacity * 100).round()}%',
            onChanged: _enabled
                ? (value) {
              setState(() {
                _opacity = value;
              });
            }
                : null,
          ),

          Text(
            '${(_opacity * 100).round()}% opacity',
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 24),

          FilledButton(
            onPressed: _saveSettings,
            child: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}
