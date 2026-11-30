
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_doc_scanner/flutter_doc_scanner.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../models/scanned_document.dart';
import '../services/document_storage_service.dart';
import '../services/scanner_session_service.dart';

import 'document_filter_preview_screen.dart';
import 'document_straighten_screen.dart';
import 'package:flutter/services.dart';
class EditDocumentPagesScreen extends StatefulWidget {
  final ScannedDocument document;

  const EditDocumentPagesScreen({
    super.key,
    required this.document,
  });

  @override
  State<EditDocumentPagesScreen> createState() =>
      _EditDocumentPagesScreenState();
}

class _EditDocumentPagesScreenState
    extends State<EditDocumentPagesScreen> {
  late List<String> _imagePaths;
  final _scannerSessions = ScannerSessionTracker();
  final _leaseOwner = ScannerSessionLeaseOwner();

  final ImagePicker _imagePicker = ImagePicker();

  int _currentPage = 0;

  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _imagePaths =
    List<String>.from(widget.document.pagePaths);
  }


  @override
  void dispose() {
    _leaseOwner.dispose();
    super.dispose();
  }

  // ============================================================
  // FILTER CURRENT PAGE
  // ============================================================

  Future<void> _filterCurrentPage() => _leaseOwner.run(_filterCurrentPageImpl);

  Future<void> _filterCurrentPageImpl() async {
    if (_imagePaths.isEmpty || _editing || _saving) {
      return;
    }

    final currentIndex = _currentPage;
    final currentPath = _imagePaths[currentIndex];

    setState(() {
      _editing = true;
    });

    try {
      final filteredPath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => DocumentFilterPreviewScreen(
            imagePath: currentPath,
          ),
        ),
      );

      if (!mounted) return;

      if (filteredPath != null) {
        setState(() {
          _imagePaths[currentIndex] = filteredPath;
        });
      }
    } catch (e) {
      debugPrint('Filter current page error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not apply document filter.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }


  // ============================================================
  // CROP CURRENT PAGE
  // ============================================================



  Future<void> _cropCurrentPage() => _leaseOwner.run(_cropCurrentPageImpl);

  Future<void> _cropCurrentPageImpl() async {
    if (_imagePaths.isEmpty ||
        _editing ||
        _saving) {
      return;
    }

    final currentIndex = _currentPage;
    final currentPath = _imagePaths[currentIndex];

    setState(() {
      _editing = true;
    });

    try {

      if (Platform.isIOS) {
        const nativeCropChannel =
        MethodChannel('document_scanner/native_crop');

        final croppedPath =
        await nativeCropChannel.invokeMethod<String>(
          'cropImage',
          {'path': currentPath},
        );

        if (!mounted) return;

        if (croppedPath != null) {
          setState(() {
            _imagePaths[currentIndex] = croppedPath;
          });
        }

        return;
      }


      final croppedFile =
      await ImageCropper().cropImage(
        sourcePath: currentPath,
        compressFormat:
        ImageCompressFormat.jpg,
        compressQuality: 100,
        uiSettings: [
          IOSUiSettings(
            title: AppLocalizations.of(context)!.cropDocument,
            doneButtonTitle: AppLocalizations.of(context)!.done,
            cancelButtonTitle: AppLocalizations.of(context)!.cancel,
            resetButtonHidden: false,
            rotateButtonsHidden: false,
            aspectRatioPickerButtonHidden: true,
            aspectRatioLockEnabled: false,
          ),
          AndroidUiSettings(
            toolbarTitle: AppLocalizations.of(context)!.cropDocument,
            lockAspectRatio: false,
            hideBottomControls: false,
          ),
        ],
      );

      if (!mounted) {
        return;
      }

      if (croppedFile != null) {
        setState(() {
          _imagePaths[currentIndex] =
              croppedFile.path;
        });
      }
    } catch (e) {
      debugPrint(
        'Crop error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.cropImageFailed,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }

  // ============================================================
  // ROTATE CURRENT PAGE
  // ============================================================

  Future<void> _straightenCurrentPage() => _leaseOwner.run(_straightenCurrentPageImpl);

  Future<void> _straightenCurrentPageImpl() async {
    if (_imagePaths.isEmpty || _editing || _saving) {
      return;
    }

    final currentIndex = _currentPage;
    final currentPath = _imagePaths[currentIndex];

    final straightenedPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => DocumentStraightenScreen(
          imagePath: currentPath,
        ),
      ),
    );

    if (!mounted || straightenedPath == null) {
      return;
    }

    setState(() {
      _imagePaths[currentIndex] = straightenedPath;
    });
  }

  Future<void> _rotateCurrentPage() => _leaseOwner.run(_rotateCurrentPageImpl);

  Future<void> _rotateCurrentPageImpl() async {
    if (_imagePaths.isEmpty ||
        _editing ||
        _saving) {
      return;
    }

    final currentIndex = _currentPage;
    final currentPath = _imagePaths[currentIndex];

    setState(() {
      _editing = true;
    });

    try {
      final sourceFile = File(currentPath);

      final bytes =
      await sourceFile.readAsBytes();

      final decodedImage =
      img.decodeImage(bytes);

      if (decodedImage == null) {
        throw Exception(
          'Could not read image.',
        );
      }

      final rotatedImage = img.copyRotate(
        decodedImage,
        angle: 90,
      );

      final tempDirectory =
      await getTemporaryDirectory();

      final editDirectory = Directory(
        '${tempDirectory.path}/document_page_edits',
      );

      if (!await editDirectory.exists()) {
        await editDirectory.create(
          recursive: true,
        );
      }

      final rotatedFile = File(
        '${editDirectory.path}/'
            'rotated_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );

      await rotatedFile.writeAsBytes(
        img.encodeJpg(
          rotatedImage,
          quality: 100,
        ),
        flush: true,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _imagePaths[currentIndex] =
            rotatedFile.path;
      });
    } catch (e) {
      debugPrint(
        'Rotate error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.rotateImageFailed,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }

  // ============================================================
  // ADD PAGE MENU
  // ============================================================

  Future<void> _showAddPageOptions() async {
    if (_editing || _saving) {
      return;
    }

    final choice =
    await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding:
                const EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  16,
                ),
                child: Text(
                  AppLocalizations.of(context)!.addPage,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),

              ListTile(
                leading: const Icon(
                  Icons
                      .document_scanner_outlined,
                ),
                title: Text(AppLocalizations.of(context)!.scanNewPage),
                subtitle: Text(AppLocalizations.of(context)!.useDocumentScanner),
                onTap: () {
                  Navigator.pop(
                    sheetContext,
                    'camera',
                  );
                },
              ),

              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                ),
                title: Text(AppLocalizations.of(context)!.chooseFromPhotos),
                subtitle: Text(AppLocalizations.of(context)!.selectOneOrMorePhotos),
                onTap: () {
                  Navigator.pop(
                    sheetContext,
                    'gallery',
                  );
                },
              ),

              ListTile(
                leading: const Icon(
                  Icons.close,
                ),
                title: Text(AppLocalizations.of(context)!.cancel),
                onTap: () {
                  Navigator.pop(
                    sheetContext,
                  );
                },
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || choice == null) {
      return;
    }

    if (choice == 'camera') {
      await _addPagesFromScanner();
    } else if (choice == 'gallery') {
      await _addPagesFromGallery();
    }
  }

  // ============================================================
  // ADD PAGE FROM DOCUMENT SCANNER
  // ============================================================

  Future<void> _addPagesFromScanner() => _leaseOwner.run(_addPagesFromScannerImpl);

  Future<void> _addPagesFromScannerImpl() async {
    if (_editing || _saving) {
      return;
    }

    setState(() {
      _editing = true;
    });

    ScannerOperationGuard? scannerGuard;
    try {
      if (Platform.isIOS) scannerGuard = await ScannerOperationGuard.acquire();
      if (!mounted) return;
      final result =
      await FlutterDocScanner()
          .getScanDocuments();

      if (result == null) {
        return;
      }

      final newPages =
      List<String>.from(result);

      if (newPages.isEmpty) {
        return;
      }

      final acquired = await ScannerSessionLeaseRegistry.readAndAcquire(newPages);
      final scannerSession = acquired?.$1;
      _leaseOwner.add(acquired?.$2);
      if (acquired == null) {
        _leaseOwner.addGuard(scannerGuard);
      } else {
        await scannerGuard?.release();
      }
      scannerGuard = null;
      if (!mounted) {
        return;
      }

      setState(() {
        _scannerSessions.add(scannerSession);
        _imagePaths.addAll(
          newPages,
        );
      });
    } catch (e) {
      debugPrint(
        'Add scanner page error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.addScannedPageFailed,
          ),
        ),
      );
    } finally {
      await scannerGuard?.release();
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }

  // ============================================================
  // ADD PAGE FROM PHOTOS
  // ============================================================

  Future<void> _addPagesFromGallery() async {
    if (_editing || _saving) {
      return;
    }

    final l10n = AppLocalizations.of(context)!;

    setState(() {
      _editing = true;
    });

    try {
      final images =
      await _imagePicker.pickMultiImage(
        imageQuality: 100,
      );

      if (images.isEmpty) {
        return;
      }

      final newPages = <String>[];

      for (final image in images) {
        final croppedFile =
        await ImageCropper().cropImage(
          sourcePath: image.path,
          compressFormat:
          ImageCompressFormat.jpg,
          compressQuality: 100,
          uiSettings: [
            IOSUiSettings(
              title: l10n.cropDocument,
              doneButtonTitle: l10n.done,
              cancelButtonTitle: l10n.cancel,
              resetButtonHidden: false,
              rotateButtonsHidden: false,
              aspectRatioPickerButtonHidden:
              true,
              aspectRatioLockEnabled: false,
            ),
            AndroidUiSettings(
              toolbarTitle: l10n.cropDocument,
              lockAspectRatio: false,
              hideBottomControls: false,
              showCropGrid: true,
            ),
          ],
        );

        if (croppedFile != null) {
          newPages.add(
            croppedFile.path,
          );
        }
      }

      if (newPages.isEmpty ||
          !mounted) {
        return;
      }

      setState(() {
        _imagePaths.addAll(
          newPages,
        );
      });
    } catch (e) {
      debugPrint(
        'Add gallery page error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.addPhotoFailed,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE CURRENT PAGE
  // ============================================================

  Future<void> _deleteCurrentPage() async {
    if (_imagePaths.length <= 1 ||
        _editing ||
        _saving) {
      return;
    }

    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context)!.deletePageTitle),
          content: Text(AppLocalizations.of(context)!.deletePageMessage),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: Text(AppLocalizations.of(context)!.cancel),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: Text(AppLocalizations.of(context)!.delete),
            ),
          ],
        );
      },
    );

    if (confirmed != true ||
        !mounted) {
      return;
    }

    setState(() {
      _imagePaths.removeAt(
        _currentPage,
      );

      if (_currentPage >=
          _imagePaths.length) {
        _currentPage =
            _imagePaths.length - 1;
      }
    });
  }

  // ============================================================
  // REORDER PAGES
  // ============================================================

  Future<void> _reorderPages() => _leaseOwner.run(_reorderPagesImpl);

  Future<void> _reorderPagesImpl() async {
    if (_imagePaths.length < 2 ||
        _editing ||
        _saving) {
      return;
    }

    final reordered =
    await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _ReorderExistingPagesScreen(
              imagePaths: _imagePaths,
            ),
      ),
    );

    if (reordered == null ||
        !mounted) {
      return;
    }

    setState(() {
      _imagePaths =
      List<String>.from(
        reordered,
      );

      _currentPage = 0;
    });
  }

  // ============================================================
  // SAVE CHANGES
  // ============================================================

  Future<void> _saveChanges() => _leaseOwner.run(_saveChangesImpl);

  Future<void> _saveChangesImpl() async {
    if (_saving ||
        _editing ||
        _imagePaths.isEmpty) {
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final updatedDocument =
      await DocumentStorageService
          .updateDocumentPages(
        document: widget.document,
        sourceImagePaths: _imagePaths,
        scannerSessions: _scannerSessions.sessions,
      );

      if (!mounted) {
        return;
      }

      Navigator.pop(
        context,
        updatedDocument,
      );
    } catch (e) {
      debugPrint(
        'Save document changes error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.saveChangesFailed,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.editPages),
        centerTitle: true,
      ),

      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              itemCount: _imagePaths.length,
              onPageChanged: (index) {
                setState(() {
                  _currentPage = index;
                });
              },
              itemBuilder: (
                  context,
                  index,
                  ) {
                return Padding(
                  padding:
                  const EdgeInsets.all(
                    16,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color:
                      Colors.grey.shade100,
                      borderRadius:
                      BorderRadius.circular(
                        16,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius:
                      BorderRadius.circular(
                        16,
                      ),
                      child:
                      InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: Center(
                          child: Image.file(
                            File(
                              _imagePaths[
                              index],
                            ),
                            fit: BoxFit.contain,
                            errorBuilder: (
                                _,
                                _,
                                _,
                                ) {
                              return const Center(
                                child: Icon(
                                  Icons
                                      .broken_image_outlined,
                                  size: 60,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          Text(
            '${AppLocalizations.of(context)!.page} ${_currentPage + 1} / '
                '${_imagePaths.length}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(
            height: 12,
          ),

          Padding(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: Row(
              children: [
                Expanded(
                  child:
                  OutlinedButton.icon(
                    onPressed:
                    _editing || _saving
                        ? null
                        : _cropCurrentPage,
                    icon: const Icon(
                      Icons.crop,
                    ),
                    label: Text(AppLocalizations.of(context)!.crop),
                  ),
                ),

                const SizedBox(
                  width: 12,
                ),

                Expanded(
                  child:
                  OutlinedButton.icon(
                    onPressed:
                    _editing || _saving
                        ? null
                        : _rotateCurrentPage,
                    icon: const Icon(
                      Icons.rotate_right,
                    ),
                    label: Text(AppLocalizations.of(context)!.rotate),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _editing || _saving
                    ? null
                    : _filterCurrentPage,
                icon: const Icon(
                  Icons.tune,
                ),
                label: const Text(
                  'Filters',
                ),
              ),
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          Padding(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: Row(
              children: [
                Expanded(
                  child:
                  OutlinedButton.icon(
                    onPressed:
                    _editing || _saving
                        ? null
                        : _showAddPageOptions,
                    icon: const Icon(
                      Icons
                          .add_photo_alternate_outlined,
                    ),
                    label: Text(AppLocalizations.of(context)!.addPage),
                  ),
                ),

                const SizedBox(
                  width: 12,
                ),

                Expanded(
                  child:
                  OutlinedButton.icon(
                    onPressed:
                    _editing ||
                        _saving ||
                        _imagePaths
                            .length <
                            2
                        ? null
                        : _reorderPages,
                    icon: const Icon(
                      Icons.swap_vert,
                    ),
                    label: Text(AppLocalizations.of(context)!.reorder),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            height: 10,
          ),
          if (Platform.isIOS) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _editing || _saving
                      ? null
                      : _straightenCurrentPage,
                  icon: const Icon(Icons.tune),
                  label: const Text('Straighten'),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Padding(
            padding:
            const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                _editing ||
                    _saving ||
                    _imagePaths.length <=
                        1
                    ? null
                    : _deleteCurrentPage,
                icon: const Icon(
                  Icons.delete_outline,
                ),
                label: Text(AppLocalizations.of(context)!.deleteCurrentPage),
              ),
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          Padding(
            padding:
            const EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                onPressed:
                _editing || _saving
                    ? null
                    : _saveChanges,
                icon: _saving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(
                  Icons.save_outlined,
                ),
                label: Text(
                  _saving
                      ? AppLocalizations.of(context)!.savingChanges
                      : AppLocalizations.of(context)!.saveChanges,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// REORDER EXISTING PAGES SCREEN
// ============================================================

class _ReorderExistingPagesScreen
    extends StatefulWidget {
  final List<String> imagePaths;

  const _ReorderExistingPagesScreen({
    required this.imagePaths,
  });

  @override
  State<_ReorderExistingPagesScreen>
  createState() =>
      _ReorderExistingPagesScreenState();
}

class _ReorderExistingPagesScreenState
    extends State<_ReorderExistingPagesScreen> {
  late List<String> _pages;

  @override
  void initState() {
    super.initState();

    _pages =
    List<String>.from(
      widget.imagePaths,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.reorderPages),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(
                context,
                _pages,
              );
            },
            child: Text(AppLocalizations.of(context)!.done),
          ),
        ],
      ),

      body: ReorderableListView.builder(
        padding:
        const EdgeInsets.all(
          16,
        ),
        itemCount: _pages.length,
        onReorderItem: (
            oldIndex,
            newIndex,
            ) {
          setState(() {
            final page =
            _pages.removeAt(
              oldIndex,
            );

            _pages.insert(
              newIndex,
              page,
            );
          });
        },
        itemBuilder: (
            context,
            index,
            ) {
          final path = _pages[index];

          return Card(
            key: ValueKey(path),
            margin:
            const EdgeInsets.only(
              bottom: 12,
            ),
            child: ListTile(
              contentPadding:
              const EdgeInsets.all(
                8,
              ),
              leading: ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  8,
                ),
                child: Image.file(
                  File(path),
                  width: 60,
                  height: 75,
                  fit: BoxFit.cover,
                ),
              ),
              title: Text(
                '${AppLocalizations.of(context)!.page} ${index + 1}',
              ),
              subtitle: Text(AppLocalizations.of(context)!.dragToReorder),
              trailing:
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding:
                  EdgeInsets.all(
                    12,
                  ),
                  child: Icon(
                    Icons.drag_handle,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
