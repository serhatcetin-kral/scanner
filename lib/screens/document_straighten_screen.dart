
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class DocumentStraightenScreen extends StatefulWidget {
  final String imagePath;

  const DocumentStraightenScreen({
    super.key,
    required this.imagePath,
  });

  @override
  State<DocumentStraightenScreen> createState() =>
      _DocumentStraightenScreenState();
}

class _DocumentStraightenScreenState
    extends State<DocumentStraightenScreen> {
  double _angle = 0;
  bool _saving = false;

  Future<void> _applyRotation() async {
    if (_saving) return;

    if (_angle.abs() < 0.01) {
      Navigator.pop(context);
      return;
    }

    setState(() => _saving = true);

    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final decoded = img.decodeImage(bytes);

      if (decoded == null) {
        throw Exception('Unable to decode image');
      }

      final source = decoded.convert(numChannels: 4);

      final rotatedWithAlpha = img.copyRotate(
        source,
        angle: _angle,
      );

      final rotated = img.Image(
        width: rotatedWithAlpha.width,
        height: rotatedWithAlpha.height,
        numChannels: 3,
      );

      img.fill(
        rotated,
        color: img.ColorRgb8(255, 255, 255),
      );

      img.compositeImage(
        rotated,
        rotatedWithAlpha,
      );
      final directory = Directory(
        '${(await getTemporaryDirectory()).path}/document_page_edits',
      );

      await directory.create(recursive: true);

      final output = File(
        '${directory.path}/straightened_'
            '${DateTime.now().microsecondsSinceEpoch}.jpg',
      );

      await output.writeAsBytes(
        img.encodeJpg(rotated, quality: 95),
        flush: true,
      );

      if (!mounted) return;
      Navigator.pop(context, output.path);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not straighten the image.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Straighten Document'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                color: Colors.grey.shade200,
                width: double.infinity,
                child: Center(
                  child: ClipRect(
                    child: Transform.rotate(
                      angle: _angle * math.pi / 180,
                      child: Image.file(
                        File(widget.imagePath),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${_angle.toStringAsFixed(1)}°',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Slider(
              value: _angle,
              min: -15,
              max: 15,
              divisions: 300,
              label: '${_angle.toStringAsFixed(1)}°',
              onChanged: _saving
                  ? null
                  : (value) {
                setState(() => _angle = value);
              },
            ),
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() => _angle = 0),
              child: const Text('Reset'),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _applyRotation,
                      child: _saving
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                          : const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
