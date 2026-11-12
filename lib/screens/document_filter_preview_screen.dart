
import 'dart:io';


import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../services/document_enhancement_service.dart';

Uint8List _processDocumentFilter(
    (Uint8List, DocumentFilter, int) args,
    ) {
  final (imageBytes, filter, quality) = args;

  final decoded = img.decodeImage(imageBytes);

  if (decoded == null) {
    throw Exception('Unable to decode image');
  }

  final filtered = DocumentEnhancementService.applyFilter(
    image: decoded,
    filter: filter,
  );

  return Uint8List.fromList(
    img.encodeJpg(filtered, quality: quality),
  );
}
class DocumentFilterPreviewScreen extends StatefulWidget {
  final String imagePath;

  const DocumentFilterPreviewScreen({
    super.key,
    required this.imagePath,
  });

  @override
  State<DocumentFilterPreviewScreen> createState() =>
      _DocumentFilterPreviewScreenState();
}

class _DocumentFilterPreviewScreenState
    extends State<DocumentFilterPreviewScreen> {
  DocumentFilter _selectedFilter = DocumentFilter.original;

  img.Image? _originalImage;
  Uint8List? _previewBytes;
  bool _loading = true;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final decoded = img.decodeImage(bytes);

      if (decoded == null) {
        throw Exception('Unable to decode image');
      }

      if (!mounted) return;

      setState(() {
        _originalImage = decoded;
        _previewBytes = bytes;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Filter preview load error: $e');

      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _selectFilter(DocumentFilter filter) async {
    if (_originalImage == null || _processing) return;

    setState(() {
      _selectedFilter = filter;
      _processing = true;
    });

    try {
      final imageBytes = await File(widget.imagePath).readAsBytes();

      final bytes = await compute(
        _processDocumentFilter,
        (imageBytes, filter, 90),
      );

      if (!mounted) return;

      setState(() {
        _previewBytes = bytes;
      });
    } catch (e) {
      debugPrint('Filter preview error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  Future<void> _applyFilter() async {
    if (_processing || _originalImage == null) return;

    if (_selectedFilter == DocumentFilter.original) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _processing = true;
    });

    try {
      final imageBytes = await File(widget.imagePath).readAsBytes();

      final filteredBytes = await compute(
        _processDocumentFilter,
        (imageBytes, _selectedFilter, 95),
      );

      final directory = await Directory.systemTemp.createTemp(
        'document_filter_',
      );

      final file = File('${directory.path}/filtered.jpg');

      await file.writeAsBytes(
        filteredBytes,
        flush: true,
      );

      if (!mounted) return;

      Navigator.pop(context, file.path);
    } catch (e) {
      debugPrint('Apply filter error: $e');

      if (mounted) {
        setState(() {
          _processing = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not apply filter.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Filters'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _previewBytes == null
          ? const Center(child: Text('Could not load image.'))
          : Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Image.memory(
                    _previewBytes!,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          if (_processing)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),
          SizedBox(
            height: 80,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: DocumentFilter.values.map((filter) {
                final selected = _selectedFilter == filter;

                return Padding(
                  padding: const EdgeInsets.all(6),
                  child: ChoiceChip(
                    label: Text(
                      switch (filter) {
                        DocumentFilter.original => 'Original',
                        DocumentFilter.grayscale => 'Grayscale',
                        DocumentFilter.blackAndWhite => 'Black & White',
                        DocumentFilter.enhanced => 'Enhanced',
                      },
                    ),
                    selected: selected,
                    onSelected: _processing
                        ? null
                        : (_) => _selectFilter(filter),
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _processing ? null : _applyFilter,
                child: const Text('Apply Filter'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
