
import 'dart:io';
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
class DocumentCropStraightenScreen extends StatefulWidget {
  final String imagePath;

  const DocumentCropStraightenScreen({
    super.key,
    required this.imagePath,
  });

  @override
  State<DocumentCropStraightenScreen> createState() =>
      _DocumentCropStraightenScreenState();
}

class _DocumentCropStraightenScreenState
    extends State<DocumentCropStraightenScreen> {
  final CropController _cropController = CropController();

  Uint8List? _imageBytes;
  Uint8List? _originalImageBytes;

  double _angle = 0;
  bool _saving = false;
  bool _rotating = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();

      if (!mounted) return;

      setState(() {
        _originalImageBytes = bytes;
        _imageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not load the document.'),
        ),
      );
    }
  }

  Future<void> _saveCroppedImage(CropResult result) async {
    if (result is CropFailure) {
      if (!mounted) return;

      setState(() => _saving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not crop the document.'),
        ),
      );
      return;
    }

    if (result is CropSuccess) {
      try {
        final directory = Directory(
          '${(await getTemporaryDirectory()).path}/document_page_edits',
        );

        await directory.create(recursive: true);

        final output = File(
          '${directory.path}/cropped_'
              '${DateTime.now().microsecondsSinceEpoch}.png',
        );

        await output.writeAsBytes(
          result.croppedImage,
          flush: true,
        );

        if (!mounted) return;

        Navigator.pop(context, output.path);
      } catch (e) {
        if (!mounted) return;

        setState(() => _saving = false);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the cropped document.'),
          ),
        );
      }
    }
  }

  Future<void> _updateRotation(double angle) async {
    if (_rotating || _saving || _originalImageBytes == null) return;

    setState(() {
      _rotating = true;
      _angle = angle;
    });

    try {
      final decoded = img.decodeImage(_originalImageBytes!);

      if (decoded == null) {
        throw Exception('Could not decode image');
      }

      final source = decoded.convert(numChannels: 4);

      final rotated = img.copyRotate(
        source,
        angle: angle,
      );

      final rotatedBytes = Uint8List.fromList(
        img.encodePng(rotated),
      );

      if (!mounted) return;

      setState(() {
        _imageBytes = rotatedBytes;
      });

      _cropController.image = rotatedBytes;
    } catch (e) {
      debugPrint('Rotation error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not rotate the document.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _rotating = false;
        });
      }
    }
  }

  void _applyCrop() {
    if (_saving || _imageBytes == null) return;

    setState(() => _saving = true);
    _cropController.crop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crop Document'),
      ),
      body: SafeArea(
        child: _imageBytes == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Crop(
                  image: _imageBytes!,
                  controller: _cropController,
                  aspectRatio: null,
                  interactive: false,
                  onCropped: _saveCroppedImage,
                ),
              ),
            ),
            const SizedBox(height: 12),

            Text(
              'Straighten: ${_angle.toStringAsFixed(1)}°',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            Slider(
              value: _angle,
              min: -15,
              max: 15,
              divisions: 300,
              label: '${_angle.toStringAsFixed(1)}°',
              onChanged: _rotating || _saving
                  ? null
                  : (value) {
                _updateRotation(value);
              },
            ),

            TextButton(
              onPressed: _rotating || _saving
                  ? null
                  : () => _updateRotation(0),
              child: const Text('Reset Rotation'),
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
                      onPressed: _saving ? null : _applyCrop,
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

