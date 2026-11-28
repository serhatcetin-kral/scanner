import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/scanned_document.dart';

// Decode one page at a time away from the UI isolate. Decoder allocations are
// not hard-bounded; malformed or unsupported pages remain unhealthy.
Future<bool> _pageIsHealthy(String path) async {
  try {
    final file = File(path);
    if (!await file.exists() || await file.length() == 0) return false;
    return img.decodeImage(await file.readAsBytes()) != null;
  } catch (_) {
    return false;
  }
}

/// A preview is deliberately bound to both files, so confirmation cannot restore
/// a different backup (or overwrite a changed primary) after inspection.
class MetadataRecoveryPreview {
  final List<ScannedDocument> documents;
  final List<String> unhealthyPages;
  final String _backup;
  final String? _primary;
  MetadataRecoveryPreview._(
    this.documents,
    this.unhealthyPages,
    this._backup,
    this._primary,
  );
}

class DocumentStorageService {
  static Directory? _testRoot;
  static Future<void> Function(String operation)? _testFault;

  /// Tests must supply an isolated directory underneath the system temp folder.
  @visibleForTesting
  static Future<void> configureForTesting(
    Directory? root, {
    Future<void> Function(String operation)? fault,
  }) async {
    await _tail;
    if (root != null) {
      final temp = await Directory.systemTemp.resolveSymbolicLinks();
      final resolved = await root.resolveSymbolicLinks();
      if (!resolved.startsWith('$temp/')) {
        throw ArgumentError('Temporary directory required.');
      }
    }
    _testRoot = root;
    _testFault = fault;
  }

  static Future<void> _checkpoint(String operation) async {
    await _testFault?.call(operation);
  }

  static const String _documentsFolderName = 'scanned_documents';
  static const String _metadataFileName = 'documents.json';
  static const String _metadataBackupFileName = 'documents.json.bak';
  static const String _metadataTempFileName = 'documents.json.tmp';

  // Serialize reads and complete read-modify-write operations in this isolate.
  static Future<void> _tail = Future<void>.value();

  static Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then<T>((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return result;
  }

  static Future<Directory> _getDocumentsFolder() async {
    if (_testRoot != null) return _testRoot!;
    final appDirectory = await getApplicationDocumentsDirectory();
    final directory = Directory('${appDirectory.path}/$_documentsFolderName');
    await directory.create(recursive: true);
    return directory;
  }

  static bool _safeComponent(String value) =>
      value.trim().isNotEmpty &&
      value != '.' &&
      value != '..' &&
      !value.contains('/') &&
      !value.contains('\\') &&
      !value.contains(':') &&
      !value.contains('\u0000');

  static bool _isAbsolutePath(String path) =>
      path.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path);

  static String _fileName(String path) =>
      path.replaceAll('\\', '/').split('/').last;

  static String _relativePage(String id, String path) {
    final normalized = path.replaceAll('\\', '/');
    final relative = _isAbsolutePath(path)
        ? '$id/${_fileName(path)}'
        : normalized;
    final parts = relative.split('/');
    if (parts.length != 2 || parts.first != id || !_safeComponent(parts.last)) {
      throw const FormatException('Invalid document page path.');
    }
    return relative;
  }

  static List<ScannedDocument> _decode(String contents, Directory root) {
    final decoded = jsonDecode(contents);
    if (decoded is! List) {
      throw const FormatException('Document metadata must be a list.');
    }
    final ids = <String>{};
    final documents = <ScannedDocument>[];
    for (final item in decoded) {
      if (item is! Map ||
          item['id'] is! String ||
          item['name'] is! String ||
          item['createdAt'] is! String ||
          item['pagePaths'] is! List) {
        throw const FormatException('Invalid document metadata record.');
      }
      final id = item['id'] as String;
      if (!_safeComponent(id) || !ids.add(id)) {
        throw const FormatException('Invalid or duplicate document ID.');
      }
      final paths = item['pagePaths'] as List;
      if (paths.isEmpty) {
        throw const FormatException('Document must contain at least one page.');
      }
      final resolved = <String>[];
      for (final path in paths) {
        if (path is! String || path.trim().isEmpty) {
          throw const FormatException('Invalid or empty document page path.');
        }
        resolved.add('${root.path}/${_relativePage(id, path)}');
      }
      documents.add(
        ScannedDocument(
          id: id,
          name: item['name'] as String,
          createdAt: DateTime.parse(item['createdAt'] as String),
          pagePaths: resolved,
        ),
      );
    }
    documents.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return documents;
  }

  static Future<void> _verifyPages(List<ScannedDocument> documents) async {
    for (final document in documents) {
      for (final path in document.pagePaths) {
        final file = File(path);
        if (!await file.exists() || await file.length() == 0) {
          throw const FormatException(
            'A saved document page is missing or empty.',
          );
        }
      }
    }
  }

  static Future<List<ScannedDocument>> loadDocuments() => _serialized(() async {
    final root = await _getDocumentsFolder();
    final documents = await _loadUnlocked(root);
    if (await File('${root.path}/$_metadataFileName').exists()) {
      await _bestEffortCleanup(root);
    }
    return documents;
  });

  static Future<List<ScannedDocument>> _loadUnlocked(Directory root) async {
    final file = File('${root.path}/$_metadataFileName');
    if (!await file.exists()) {
      if (await _canInitialize(root)) return <ScannedDocument>[];
      throw const FormatException(
        'Document metadata is missing. Recovery is required.',
      );
    }
    final documents = _decode(await file.readAsString(), root);
    return documents;
  }

  // The only recoverable pre-initialization artifact is our empty temporary
  // index (including a torn prefix of its exact [] encoding). Any directory, backup, journal, or unknown file requires recovery.
  static Future<bool> _canInitialize(Directory root) async {
    final entries = await root.list(followLinks: false).toList();
    if (entries.isEmpty) return true;
    if (entries.length != 1 ||
        _fileName(entries.single.path) != _metadataTempFileName ||
        await FileSystemEntity.type(entries.single.path, followLinks: false) !=
            FileSystemEntityType.file) {
      return false;
    }
    try {
      final contents = await File(entries.single.path).readAsString();
      return '[]'.startsWith(contents);
    } on FormatException {
      return false;
    }
  }

  static String _encode(List<ScannedDocument> documents) => jsonEncode([
    for (final document in documents)
      {
        'id': document.id,
        'name': document.name,
        'createdAt': document.createdAt.toIso8601String(),
        'pagePaths': [
          for (final path in document.pagePaths)
            '${document.id}/${_fileName(path)}',
        ],
      },
  ]);

  // Preserve any pre-existing transaction snapshot byte-for-byte before reuse.
  // Recovery archives are already part of the protected reference set. An
  // undecodable snapshot conservatively pauses all cleanup.
  static Future<void> _preserveInterruptedTemp(File temp, Directory root) async {
    if (await FileSystemEntity.type(temp.path, followLinks: false) == FileSystemEntityType.notFound) return;
    if (await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.file) {
      throw FileSystemException('Temporary snapshot is not a regular file.', temp.path);
    }
    var id = DateTime.now().microsecondsSinceEpoch;
    var archive = File('${root.path}/documents.recovery.$id.json');
    while (await FileSystemEntity.type(archive.path, followLinks: false) != FileSystemEntityType.notFound) {
      archive = File('${root.path}/documents.recovery.${++id}.json');
    }
    final original = await temp.readAsBytes();
    await archive.writeAsBytes(original, flush: true);
    if (!listEquals(original, await archive.readAsBytes())) {
      throw const FormatException('Interrupted snapshot preservation failed.');
    }
  }

  static Future<void> _writeValidated(
    File target,
    String contents,
    Directory root,
  ) async {
    final initialEmpty = target.path == '${root.path}/$_metadataTempFileName' &&
        contents == '[]' && await _canInitialize(root);
    if (!initialEmpty) await _preserveInterruptedTemp(target, root);
    await target.writeAsString(contents, flush: true);
    final readBack = await target.readAsString();
    if (readBack != contents) {
      throw const FormatException('Metadata verification failed.');
    }
    _decode(readBack, root);
  }

  static Future<void> _saveMetadata(
    Directory root,
    List<ScannedDocument> documents,
  ) async {
    final file = File('${root.path}/$_metadataFileName');
    final temp = File('${root.path}/$_metadataTempFileName');
    final backup = File('${root.path}/$_metadataBackupFileName');
    final backupTemp = File('${backup.path}.tmp');
    final contents = _encode(documents);
    _decode(contents, root);
    if (await file.exists()) {
      final previous = await file.readAsString();
      final previousDocuments = _decode(previous, root);
      // A structurally valid primary may still have lost pages. Publishing it
      // over a healthy backup would discard the last usable recovery generation
      // and let collection delete its intact pages. Keep the existing backup
      // unchanged throughout degraded saves, renames, repairs and deletions.
      if ((await _unhealthy(previousDocuments)).isEmpty) {
        await _writeValidated(backupTemp, previous, root);
        await _checkpoint('backupCommit');
        await backupTemp.rename(backup.path);
      }
    }
    await _writeValidated(temp, contents, root);
    // Commit point. No fallible cleanup is performed inside this method after it.
    await _checkpoint('metadataCommit');
    await temp.rename(file.path);
  }

  static int _findDocument(List<ScannedDocument> documents, String id) {
    final index = documents.indexWhere((item) => item.id == id);
    if (index == -1) throw StateError('Document not found.');
    return index;
  }

  static String _getFileExtension(String path) {
    final name = _fileName(path);
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? '.png' : name.substring(dot);
    return RegExp(r'^\.[A-Za-z0-9]{1,10}$').hasMatch(extension)
        ? extension
        : '.png';
  }

  static Future<List<String>> _copyPages(
    Directory root,
    Directory directory,
    List<String> sources,
    String prefix,
  ) async {
    if (sources.isEmpty) {
      throw ArgumentError('A document must contain at least one page.');
    }
    final paths = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final source = File(sources[i]);
      if (!await source.exists() || await source.length() == 0) {
        throw const FormatException('Source page is missing or empty.');
      }
      final destination = File(
        '${directory.path}/${prefix}_${i + 1}${_getFileExtension(source.path)}',
      );
      if (await destination.exists()) {
        throw StateError('Page filename already exists.');
      }
      // Persist ownership before creating the file, including partial copies.
      await _track(root, [destination.path]);
      await _checkpoint('pageCopy');
      // Flush the new page before publishing metadata that references it.
      final sink = await destination.open(mode: FileMode.write);
      try {
        await for (final chunk in source.openRead()) {
          await sink.writeFrom(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (await destination.length() != await source.length()) {
        throw const FormatException('Page copy verification failed.');
      }
      paths.add(destination.path);
    }
    return paths;
  }

  static Future<ScannedDocument> saveDocument({
    required String name,
    required List<String> sourceImagePaths,
  }) => _serialized(() async {
    if (sourceImagePaths.isEmpty) {
      throw ArgumentError('A document must contain at least one page.');
    }
    final root = await _getDocumentsFolder();
    final documents = await _loadUnlocked(root);
    final now = DateTime.now();
    var number = now.microsecondsSinceEpoch;
    var id = number.toString();
    var directory = Directory('${root.path}/$id');
    while (await directory.exists() || documents.any((d) => d.id == id)) {
      id = (++number).toString();
      directory = Directory('${root.path}/$id');
    }
    // Only initialize after proving the root contains no user data. The empty
    // primary is committed before creating directories or registering staging.
    if (!await File('${root.path}/$_metadataFileName').exists()) {
      if (!await _canInitialize(root)) throw StateError('Recovery required.');
      await _saveMetadata(root, []);
    }
    await directory.create();
    // On failure, retain staged files for inspection rather than risk deleting
    // pages that might be referenced by an interrupted commit.
    final paths = await _copyPages(root, directory, sourceImagePaths, 'page');
    final document = ScannedDocument(
      id: id,
      name: name.trim(),
      createdAt: now,
      pagePaths: paths,
    );
    await _verifyPages([document]);
    documents.insert(0, document);
    await _saveMetadata(root, documents);
    await _bestEffortCleanup(root);
    return document;
  });

  static Future<ScannedDocument> renameDocument({
    required ScannedDocument document,
    required String newName,
  }) => _serialized(() async {
    final root = await _getDocumentsFolder();
    final documents = await _loadUnlocked(root);
    final index = _findDocument(documents, document.id);
    final current = documents[index];
    final renamed = ScannedDocument(
      id: current.id,
      name: newName.trim(),
      createdAt: current.createdAt,
      pagePaths: current.pagePaths,
    );
    documents[index] = renamed;
    await _saveMetadata(root, documents);
    await _bestEffortCleanup(root);
    return renamed;
  });

  static Future<ScannedDocument> updateDocumentPages({
    required ScannedDocument document,
    required List<String> sourceImagePaths,
  }) => _serialized(() async {
    final root = await _getDocumentsFolder();
    final documents = await _loadUnlocked(root);
    final index = _findDocument(documents, document.id);
    final current = documents[index];
    final directory = Directory('${root.path}/${current.id}');
    await directory.create(recursive: true);
    await _track(root, current.pagePaths);
    // Never overwrite existing pages. Metadata switches to a new generation.
    final prefix = 'page_v${DateTime.now().microsecondsSinceEpoch}';
    final paths = await _copyPages(root, directory, sourceImagePaths, prefix);
    final updated = ScannedDocument(
      id: current.id,
      name: current.name,
      createdAt: current.createdAt,
      pagePaths: paths,
    );
    await _verifyPages([updated]);
    documents[index] = updated;
    await _saveMetadata(root, documents);
    await _bestEffortCleanup(root);
    return updated;
  });

  static Future<void> deleteDocument(
    ScannedDocument document,
  ) => _serialized(() async {
    final root = await _getDocumentsFolder();
    final documents = await _loadUnlocked(root);
    final index = _findDocument(documents, document.id);
    final current = documents.removeAt(index);
    // Tracking is durable before commit. A failed commit leaves pages protected
    // by the primary; a successful commit leaves a retryable cleanup request.
    await _track(root, current.pagePaths);
    await _saveMetadata(root, documents);
    await _bestEffortCleanup(root);
  });

  // Read-only recovery inspection. A valid backup may still be outdated.
  static Future<List<ScannedDocument>> inspectMetadataBackup() =>
      _serialized(() async {
        final root = await _getDocumentsFolder();
        final backup = File('${root.path}/$_metadataBackupFileName');
        final documents = _decode(await backup.readAsString(), root);
        return documents;
      });

  /// Missing, empty, unreadable or undecodable pages are health issues,
  /// not index corruption. Unknown image formats are conservatively unhealthy.
  static Future<List<String>> inspectPageHealth() => _serialized(() async {
    final root = await _getDocumentsFolder();
    return _unhealthy(await _loadUnlocked(root));
  });

  static Future<List<String>> _unhealthy(
    List<ScannedDocument> documents,
  ) async {
    final unhealthy = <String>[];
    for (final document in documents) {
      for (final path in document.pagePaths) {
        if (!await compute(_pageIsHealthy, path)) unhealthy.add(path);
      }
    }
    return unhealthy;
  }

  static Future<MetadataRecoveryPreview> previewMetadataRecovery() =>
      _serialized(() async {
        final root = await _getDocumentsFolder();
        final backup = await File('${root.path}/$_metadataBackupFileName')
            .readAsString();
        final documents = _decode(backup, root);
        final primary = File('${root.path}/$_metadataFileName');
        return MetadataRecoveryPreview._(
          List.unmodifiable(documents),
          List.unmodifiable(await _unhealthy(documents)),
          backup,
          await primary.exists()
              ? base64Encode(await primary.readAsBytes())
              : null,
        );
      });

  /// The UI must obtain explicit confirmation of this preview, including that
  /// older metadata can omit recent documents. Never called by normal loading.
  static Future<void> restoreMetadataBackup({
    required MetadataRecoveryPreview preview,
    required bool confirmed,
    bool allowUnhealthyPages = false,
  }) => _serialized(() async {
    if (!confirmed) {
      throw StateError('Explicit recovery confirmation required.');
    }
    final root = await _getDocumentsFolder();
    final primary = File('${root.path}/$_metadataFileName');
    final backup = await File('${root.path}/$_metadataBackupFileName')
        .readAsString();
    final current = await primary.exists()
        ? base64Encode(await primary.readAsBytes())
        : null;
    if (backup != preview._backup || current != preview._primary) {
      throw StateError('Metadata changed; inspect and confirm again.');
    }
    final documents = _decode(backup, root);
    if (!allowUnhealthyPages && (await _unhealthy(documents)).isNotEmpty) {
      throw const FormatException(
        'Backup contains unhealthy or unverified pages; explicit partial recovery acknowledgement required.',
      );
    }
    // A separate acknowledgement allows partial recovery without hiding page
    // health problems. Healthy documents can then be accessed and repaired.
    if (current != null) {
      var number = DateTime.now().microsecondsSinceEpoch;
      var archive = File('${root.path}/documents.recovery.$number.json');
      while (await archive.exists()) {
        archive = File('${root.path}/documents.recovery.${++number}.json');
      }
      // Preserve exact bytes, even when the primary contains invalid UTF-8.
      await archive.writeAsBytes(await primary.readAsBytes(), flush: true);
      if (base64Encode(await archive.readAsBytes()) != current) {
        throw StateError('Damaged metadata preservation failed.');
      }
    }
    final temp = File('${root.path}/$_metadataTempFileName');
    await _writeValidated(temp, backup, root);
    await _checkpoint('restoreCommit');
    await temp.rename(primary.path);
  });

  static const _cleanupName = 'cleanup.json';

  static Future<Set<String>> _pending(Directory root) async {
    final file = File('${root.path}/$_cleanupName');
    if (!await file.exists()) return <String>{};
    final value = jsonDecode(await file.readAsString());
    if (value is! List || value.any((p) => p is! String)) {
      throw const FormatException('Invalid cleanup journal.');
    }
    final paths = value.cast<String>().toSet();
    for (final path in paths) {
      final parts = path.split('/');
      if (parts.length != 2 || !parts.every(_safeComponent)) {
        throw const FormatException('Unsafe cleanup path.');
      }
    }
    return paths;
  }

  static Future<void> _writePending(Directory root, Set<String> paths) async {
    final file = File('${root.path}/$_cleanupName');
    final temp = File('${file.path}.tmp');
    final contents = jsonEncode(paths.toList()..sort());
    await _preserveInterruptedTemp(temp, root);
    await temp.writeAsString(contents, flush: true);
    if (await temp.readAsString() != contents) {
      throw StateError('Cleanup journal verification failed.');
    }
    await _checkpoint('cleanupJournalCommit');
    await temp.rename(file.path);
  }

  static Future<void> _track(Directory root, Iterable<String> paths) async {
    final pending = await _pending(root);
    for (final path in paths) {
      final relative = path.substring(root.path.length + 1);
      final parts = relative.split('/');
      if (!path.startsWith('${root.path}/') ||
          parts.length != 2 ||
          !parts.every(_safeComponent)) {
        throw StateError('Page outside storage root.');
      }
      pending.add(relative);
    }
    await _writePending(root, pending);
  }

  /// Deletes only journal-owned regular files. Unknown files and directories
  /// are preserved. Invalid reference metadata disables all collection.
  static Future<void> collectGarbage() => _serialized(() async {
    await _collectUnlocked(await _getDocumentsFolder());
  });

  static Future<void> _bestEffortCleanup(Directory root) async {
    try {
      await _collectUnlocked(root);
    } on FileSystemException {
      // A committed operation remains successful; the durable journal retries.
    } on FormatException {
      // Preserve everything when reference metadata or the journal is damaged.
    }
  }

  static Future<void> _collectUnlocked(Directory root) async {
    if (!await File('${root.path}/$_metadataFileName').exists()) {
      if (await _canInitialize(root)) return;
      throw const FormatException(
        'Missing primary metadata; collection deferred.',
      );
    }
    final protected = await _protectedPages(root);
    final pending = await _pending(root);
    for (final relative in pending.toList()) {
      final path = '${root.path}/$relative';
      if (protected.contains(path)) continue;
      // Never traverse a symlinked directory or delete a symlink/unknown entity.
      final parent = '${root.path}/${relative.split('/').first}';
      if (await FileSystemEntity.type(parent, followLinks: false) ==
          FileSystemEntityType.link) {
        continue;
      }
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        pending.remove(relative);
      } else if (type == FileSystemEntityType.file) {
        try {
          await _checkpoint('cleanupDelete');
          await File(path).delete();
          pending.remove(relative);
        } on FileSystemException {
          // Keep this entry for a later retry, including after process restart.
        }
      }
    }
    await _writePending(root, pending);
  }

  /// Read-only diagnostics for the next UI stage. An invalid snapshot cannot
  /// safely be ignored: it may be the only reference to recoverable page files.
  /// Return the blocking reason without modifying or quarantining any evidence.
  static Future<String?> inspectCleanupLimitation() => _serialized(() async {
    final root = await _getDocumentsFolder();
    if (!await File('${root.path}/$_metadataFileName').exists()) {
      if (await _canInitialize(root)) return null;
      return 'Cleanup deferred: primary metadata is missing.';
    }
    try {
      await _protectedPages(root);
      await _pending(root);
      return null;
    } on FormatException catch (error) {
      return error.toString();
    } on FileSystemException catch (error) {
      return error.toString();
    }
  });

  // Collect the entire reference set before deleting even one file. Schema
  // validation deliberately does not require the referenced pages to be healthy.
  static Future<Set<String>> _protectedPages(Directory root) async {
    final protected = <String>{};
    protected.addAll((await _loadUnlocked(root)).expand((d) => d.pagePaths));
    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      if (name == _metadataBackupFileName ||
          name == _metadataTempFileName ||
          name == '$_metadataBackupFileName.tmp' ||
          RegExp(r'^documents\.recovery\.[0-9]+\.json$').hasMatch(name)) {
        try {
          final docs = _decode(await File(entity.path).readAsString(), root);
          protected.addAll(docs.expand((d) => d.pagePaths));
        } on FormatException {
          throw FormatException(
            'Cleanup deferred: invalid recovery metadata in $name. Files preserved.',
          );
        } on FileSystemException {
          throw FileSystemException(
            'Cleanup deferred: unreadable recovery metadata. Files preserved.',
            entity.path,
          );
        }
      }
    }
    return protected;
  }
}
