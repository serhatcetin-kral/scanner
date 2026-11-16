import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../services/signature_extraction_service.dart';
class ExtractAreaScreen extends StatefulWidget {
  final String imagePath;

  const ExtractAreaScreen({super.key, required this.imagePath});

  @override
  State<ExtractAreaScreen> createState() => _ExtractAreaScreenState();
}

class _ExtractAreaScreenState extends State<ExtractAreaScreen> {
  String? _extractedImagePath;
  String? _recognizedText;
  bool _isRecognizing = false;

  Future<void> _selectArea() async {
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: widget.imagePath,
        compressFormat: ImageCompressFormat.png,
        compressQuality: 100,
        uiSettings: [
          IOSUiSettings(
            title: 'Select Area',
            aspectRatioLockEnabled: false,
            aspectRatioPickerButtonHidden: true,
          ),
          AndroidUiSettings(
            toolbarTitle: 'Select Area',
            lockAspectRatio: false,
            hideBottomControls: false,
          ),
        ],
      );

      if (!mounted || croppedFile == null) return;

      setState(() {
        _extractedImagePath = croppedFile.path;
        _recognizedText = null;
      });

      debugPrint('Extracted area: ${croppedFile.path}');
    } catch (e) {
      debugPrint('Extract Area error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not select area.')));
    }
  }

  Future<void> _shareExtractedImage() async {
    if (_extractedImagePath == null) return;

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(_extractedImagePath!)],
          text: 'Extracted image',
        ),
      );
    } catch (e) {
      debugPrint('Share extracted image error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not share extracted image.')),
      );
    }
  }

  Future<void> _saveExtractedImage() async {
    if (_extractedImagePath == null) return;

    try {
      final directory = await getApplicationDocumentsDirectory();

      final extractedDirectory = Directory(
        p.join(directory.path, 'extracted_images'),
      );

      if (!await extractedDirectory.exists()) {
        await extractedDirectory.create(recursive: true);
      }

      final fileName = 'extracted_${DateTime.now().microsecondsSinceEpoch}.png';

      final savedPath = p.join(extractedDirectory.path, fileName);

      await File(_extractedImagePath!).copy(savedPath);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Extracted image saved successfully.')),
      );

      debugPrint('Saved extracted image: $savedPath');
    } catch (e) {
      debugPrint('Save extracted image error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save extracted image.')),
      );
    }
  }

  Future<void> _recognizeExtractedText() async {
    if (_extractedImagePath == null || _isRecognizing) return;

    setState(() {
      _isRecognizing = true;
      _recognizedText = null;
    });

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final inputImage = InputImage.fromFilePath(_extractedImagePath!);

      final recognizedText = await textRecognizer.processImage(inputImage);

      if (!mounted) return;

      final text = recognizedText.text.trim();

      if (text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No text found in selected area.')),
        );
        return;
      }

      setState(() {
        _recognizedText = text;
      });

      debugPrint('Extracted OCR text: $text');

      await _showRecognizedTextDialog(text);
    } catch (e) {
      debugPrint('Extracted OCR error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not recognize text.')),
      );
    } finally {
      await textRecognizer.close();

      if (mounted) {
        setState(() {
          _isRecognizing = false;
        });
      }
    }
  }

  Future<void> _showRecognizedTextDialog(String text) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Recognized Text'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(child: SelectableText(text)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Close'),
            ),





            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));

                if (!dialogContext.mounted) return;

                Navigator.pop(dialogContext);

                if (!mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Text copied to clipboard.')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy Text'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _extractSignature() async {
    if (_extractedImagePath == null) return;

    try {
      final signaturePath =
      await SignatureExtractionService.createTransparentSignature(
        _extractedImagePath!,
      );

      if (!mounted) return;


      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Signature Preview'),
            content: SizedBox(
              width: double.maxFinite,
              height: 260,
              child: CustomPaint(
                painter: _CheckerboardPainter(),
                child: Image.file(
                  File(signaturePath),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),

              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);

                  await SharePlus.instance.share(
                    ShareParams(
                      files: [
                        XFile(
                          signaturePath,
                          mimeType: 'image/png',
                          name: 'signature.png',
                        ),
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.save_alt),
                label: const Text('Save to Files'),
              ),

              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await SharePlus.instance.share(
                    ShareParams(
                      files: [
                        XFile(signaturePath, mimeType: 'image/png'),
                      ],
                      text: 'Transparent signature',
                    ),
                  );
                },
                icon: const Icon(Icons.share),
                label: const Text('Share'),
              ),
            ],
          );
        },
      );

    } catch (e) {
      debugPrint('Signature extraction error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not extract signature.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Extract Area'), centerTitle: true),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: Image.file(
                      File(_extractedImagePath ?? widget.imagePath),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _isRecognizing ? null : _selectArea,
                      icon: const Icon(Icons.crop_free),
                      label: const Text('Select Area'),
                    ),
                  ),
                  if (_extractedImagePath != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _shareExtractedImage,
                        icon: const Icon(Icons.share),
                        label: const Text('Share Image'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _saveExtractedImage,
                        icon: const Icon(Icons.save_alt),
                        label: const Text('Save Image'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _isRecognizing
                            ? null
                            : _recognizeExtractedText,
                        icon: _isRecognizing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.text_fields),
                        label: Text(
                          _isRecognizing ? 'Recognizing...' : 'Recognize Text',
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _extractSignature,
                        icon: const Icon(Icons.draw_outlined),
                        label: const Text('Extract Signature'),
                      ),
                    ),

                    if (_recognizedText != null) ...[
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () =>
                            _showRecognizedTextDialog(_recognizedText!),
                        icon: const Icon(Icons.article_outlined),
                        label: const Text('View Recognized Text'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const squareSize = 16.0;

    final lightPaint = Paint()..color = Colors.white;
    final darkPaint = Paint()..color = Colors.grey.shade300;

    canvas.drawRect(
      Offset.zero & size,
      lightPaint,
    );

    for (double y = 0; y < size.height; y += squareSize) {
      for (double x = 0; x < size.width; x += squareSize) {
        final column = (x / squareSize).floor();
        final row = (y / squareSize).floor();

        if ((row + column) % 2 == 0) {
          canvas.drawRect(
            Rect.fromLTWH(x, y, squareSize, squareSize),
            darkPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
