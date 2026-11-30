import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'document_storage_service.dart';
import 'scanner_session_discovery.dart';

enum StorageInventoryCategory {
  activePage,
  recoveryPage,
  exportedPdf,
  exportedImage,
  extractedImage,
  temporary,
  transaction,
  metadata,
  recoveryRecord,
  applicationFile,
  possibleScannerOutput,
  scannerSession,
  unknown,
}

class StorageInventoryFile {
  const StorageInventoryFile(this.path, this.bytes, this.category, {this.modified, this.scannerPage});
  final String path;
  final int bytes;
  final StorageInventoryCategory category;
  final DateTime? modified;
  final ScannerDiscoveredPage? scannerPage;
}

/// Byte totals are lower bounds when [issues] is not empty. Symbolic links and
/// missing or unreadable entries are not counted; no file contents are decoded.
class StorageInventory {
  StorageInventory(List<StorageInventoryFile> files, List<String> issues)
      : files = List.unmodifiable(files), issues = List.unmodifiable(issues);
  final List<StorageInventoryFile> files;
  final List<String> issues;
  bool get complete => issues.isEmpty;
  int get totalBytes => files.fold(0, (total, file) => total + file.bytes);
  List<StorageInventoryFile> filesIn(StorageInventoryCategory category) =>
      files.where((file) => file.category == category).toList(growable: false);
  int bytesIn(StorageInventoryCategory category) => filesIn(category)
      .fold(0, (total, file) => total + file.bytes);
}

class StorageInventoryService {
  /// Test directories must be inside the system temporary directory. The
  /// document storage test root is configured separately by its existing hook.
  static Future<StorageInventory> inspect({
    @visibleForTesting Directory? documentsDirectory,
    @visibleForTesting Directory? temporaryDirectory,
    @visibleForTesting bool? isIosForTesting,
    @visibleForTesting Directory? supportDirectory,
  }) async {
    if (isIosForTesting != null &&
        (documentsDirectory == null || temporaryDirectory == null)) {
      throw ArgumentError('Platform override requires temporary test directories.');
    }
    if (documentsDirectory != null || temporaryDirectory != null || supportDirectory != null) {
      final system = await Directory.systemTemp.resolveSymbolicLinks();
      for (final directory in [documentsDirectory, temporaryDirectory, supportDirectory]) {
        if (directory != null) {
          final resolved = await directory.resolveSymbolicLinks();
          if (!p.isWithin(system, resolved)) {
            throw ArgumentError('Inventory test directories must be temporary.');
          }
        }
      }
    }
    final documents = documentsDirectory ?? await getApplicationDocumentsDirectory();
    final temporary = temporaryDirectory ?? await getTemporaryDirectory();
    final isIos = isIosForTesting ?? Platform.isIOS;
    final support = !isIos ? null : supportDirectory ??
        (documentsDirectory != null || temporaryDirectory != null ? null : await getApplicationSupportDirectory());
    return DocumentStorageService.inspectStorageOwnership(
      (root, active, protected, ownershipIssues) async {
        final files = <StorageInventoryFile>[];
        final issues = <String>[...ownershipIssues];
        final seen = <String>{};
        final observedReferences = <String>{};
        final rootPath = p.normalize(root.absolute.path);
        final docsPath = p.normalize(documents.absolute.path);
        final tempPath = p.normalize(temporary.absolute.path);
        final systemTempPath = temporaryDirectory == null
            ? p.normalize(Directory.systemTemp.absolute.path)
            : tempPath;
        final activePaths = active.map(p.normalize).toSet();
        final protectedPaths = protected.map(p.normalize).toSet();
        final scannerRoot = support == null ? null : p.normalize(p.join(support.absolute.path, 'scanner_sessions', 'v1'));
        var scannerPages = <String, ScannerDiscoveredPage>{};
        if (support != null) {
          try {
            scannerPages = await ScannerSessionDiscovery.inspect(support: support, storageRoot: root,
                active: activePaths, ownershipComplete: ownershipIssues.isEmpty, testing: supportDirectory != null);
          } catch (_) {
            issues.add('Scanner session evidence could not be fully read.');
          }
        }

        StorageInventoryCategory classify(String path) {
          if (activePaths.contains(path)) return StorageInventoryCategory.activePage;
          if (protectedPaths.contains(path)) return StorageInventoryCategory.recoveryPage;
          if (scannerRoot != null && p.isWithin(scannerRoot, path)) return StorageInventoryCategory.scannerSession;
          if (p.dirname(path) == rootPath && p.basename(path).startsWith('transaction.')) {
            return StorageInventoryCategory.transaction;
          }
          if (p.dirname(path) == rootPath) {
            final name = p.basename(path);
            if ((isIosForTesting ?? Platform.isIOS) && name.startsWith('scanner-cleanup-intent.')) return StorageInventoryCategory.scannerSession;
            if (name == 'documents.json') return StorageInventoryCategory.metadata;
            if (name == 'documents.json.bak' || name == 'documents.json.tmp' ||
                name == 'documents.json.bak.tmp' ||
                RegExp(r'^documents\.recovery\.[0-9]+\.json$').hasMatch(name)) {
              return StorageInventoryCategory.recoveryRecord;
            }
            if (name == 'retirement-candidates.v1.json' ||
                name == 'retirement-candidates.v1.json.tmp' ||
                name == 'cleanup.json' || name == 'cleanup.json.tmp' ||
                RegExp(r'^retirement-authority\.v1\.[0-9a-f]{32}\.json(\.tmp)?$').hasMatch(name) ||
                RegExp(r'^legacy-journal-evidence\.v1\.[0-9a-f]{32}\.json$').hasMatch(name)) {
              return StorageInventoryCategory.applicationFile;
            }
          }
          if (p.isWithin(rootPath, path)) return StorageInventoryCategory.unknown;
          if ((isIosForTesting ?? Platform.isIOS) && p.dirname(path) == docsPath &&
              RegExp(r'^[0-9]{8}-[0-9]{6}(?:-(?:0|[1-9][0-9]*)\.png|-0\.jpg|\.pdf)$')
                  .hasMatch(p.basename(path))) {
            return StorageInventoryCategory.possibleScannerOutput;
          }
          final extension = p.extension(path).toLowerCase();
          if (p.isWithin(p.join(docsPath, 'exported_pdfs'), path) && extension == '.pdf') {
            return StorageInventoryCategory.exportedPdf;
          }
          if (p.isWithin(p.join(docsPath, 'extracted_images'), path) &&
              (extension == '.png' || extension == '.jpg' || extension == '.jpeg')) {
            return StorageInventoryCategory.extractedImage;
          }
          if (p.isWithin(p.join(tempPath, 'image_exports'), path) &&
              (extension == '.png' || extension == '.jpg' || extension == '.jpeg')) {
            return StorageInventoryCategory.exportedImage;
          }
          if (p.isWithin(tempPath, path) || p.isWithin(systemTempPath, path)) {
            return StorageInventoryCategory.temporary;
          }
          return StorageInventoryCategory.unknown;
        }

        Future<void> visit(String path) async {
          path = p.normalize(path);
          if (!seen.add(path)) return;
          try {
            final type = await FileSystemEntity.type(path, followLinks: false);
            if (type == FileSystemEntityType.notFound) return;
            if (type == FileSystemEntityType.link) {
              issues.add('Symbolic link skipped: $path');
              return;
            }
            if (type == FileSystemEntityType.directory) {
              await for (final entry in Directory(path).list(followLinks: false)) {
                await visit(entry.path);
              }
            } else if (type == FileSystemEntityType.file) {
              final stat = await File(path).stat();
              if (stat.type != FileSystemEntityType.file) {
                issues.add('File changed during inventory: $path');
                return;
              }
              files.add(StorageInventoryFile(path, stat.size, classify(path), modified: stat.modified, scannerPage: scannerPages[path]));
              if (activePaths.contains(path) || protectedPaths.contains(path)) {
                observedReferences.add(path);
              }
            } else {
              issues.add('Unsupported filesystem entry: $path');
            }
          } on FileSystemException catch (error) {
            issues.add('Cannot inspect $path: $error');
          }
        }

        await visit(docsPath);
        if (scannerRoot != null && support != null &&
            await FileSystemEntity.type(p.join(support.path, 'scanner_sessions'), followLinks: false) == FileSystemEntityType.directory) {
          await visit(scannerRoot);
        }
        // The test storage root need not live under the documents directory.
        if (rootPath != docsPath && !p.isWithin(docsPath, rootPath)) {
          await visit(rootPath);
        }
        // Only scan app-owned temporary locations, not arbitrary system temp.
        try {
          if (await FileSystemEntity.type(tempPath, followLinks: false) ==
              FileSystemEntityType.directory) {
            for (final name in ['image_exports', 'document_page_edits', 'review_edits']) {
              await visit(p.join(tempPath, name));
            }
            await for (final entry in Directory(tempPath).list(followLinks: false)) {
              final name = p.basename(entry.path);
              if (name.startsWith('document_filter_') ||
                  name.startsWith('signature_extraction_')) {
                await visit(entry.path);
              }
            }
          } else {
            issues.add('Temporary directory is unavailable: $tempPath');
          }
        } on FileSystemException catch (error) {
          issues.add('Cannot inspect temporary directory: $error');
        }
        if (systemTempPath != tempPath) {
          try {
            if (await FileSystemEntity.type(systemTempPath, followLinks: false) !=
                FileSystemEntityType.directory) {
              issues.add('System temporary directory is unavailable: $systemTempPath');
            } else {
              await for (final entry in Directory(systemTempPath).list(followLinks: false)) {
                final name = p.basename(entry.path);
                if (name.startsWith('document_filter_') ||
                    name.startsWith('signature_extraction_')) {
                  await visit(entry.path);
                }
              }
            }
          } on FileSystemException catch (error) {
            issues.add('Cannot inspect system temporary directory: $error');
          }
        }
        for (final path in {...activePaths, ...protectedPaths}) {
          if (!observedReferences.contains(path)) {
            issues.add('Referenced page is missing or unreadable: $path');
          }
        }
        return StorageInventory(files, issues);
      },
    );
  }
}
