import 'dart:convert';
import 'dart:io';
import 'dart:math';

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

/// Read-only inventory for a future legacy-journal migration.
class LegacyJournalInspection {
  final Set<String> protectedPaths;
  final Map<String, List<int>> evidenceBytes;
  final List<String> reasons;
  final bool deferCollection;

  LegacyJournalInspection._(Set<String> paths, Map<String, List<int>> bytes,
      List<String> reasons, this.deferCollection)
      : protectedPaths = Set.unmodifiable(paths),
        evidenceBytes = Map.unmodifiable(bytes.map(
          (name, value) => MapEntry(name, List<int>.unmodifiable(value)),
        )),
        reasons = List.unmodifiable(reasons);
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

  // The mobile storage owner is the single Flutter UI isolate. All service
  // metadata mutations, reconciliation and collection must use this queue.
  // It does not provide exclusion between isolates, engines or processes.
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

  // This namespace is deliberately separate from the legacy cleanup journal.
  // It is not yet used by production storage operations.
  static const _transactionPrefix = 'transaction.v1.';
  static const _maxManifestBytes = 16 * 1024 * 1024;

  static String _newTransactionId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static bool _validTransactionId(String id) =>
      RegExp(r'^[0-9a-f]{32}$').hasMatch(id);

  static void _validateManifest(Map<String, dynamic> value, Directory root) {
    final id = value['id'];
    final documentId = value['documentId'];
    if (value['version'] != 1 ||
        id is! String ||
        !_validTransactionId(id) ||
        documentId is! String ||
        !_safeComponent(documentId) ||
        !const ['save', 'replace', 'delete'].contains(value['operation']) ||
        !const [
          'prepared',
          'copying',
          'validated',
          'metadata-prepared',
          'committed',
        ].contains(value['phase']) ||
        value['revision'] is! int ||
        (value['revision'] as int) < 0 ||
        value['before'] is! String ||
        value['intended'] is! String) {
      throw const FormatException('Invalid transaction manifest.');
    }
    for (final key in ['plannedPages', 'retirementPages']) {
      final paths = value[key];
      if (paths is! List || paths.any((p) => p is! String)) {
        throw const FormatException('Invalid transaction paths.');
      }
      final seen = <String>{};
      for (final path in paths.cast<String>()) {
        final parts = path.split('/');
        if (parts.length != 2 ||
            parts.first != documentId ||
            !parts.every(_safeComponent) ||
            !seen.add(path)) {
          throw const FormatException('Unsafe transaction path.');
        }
      }
    }
    for (final key in ['before', 'intended']) {
      final snapshot = value[key] as String;
      if (utf8.encode(snapshot).length > _maxManifestBytes ~/ 2) {
        throw const FormatException('Transaction snapshot too large.');
      }
      _decode(snapshot, root);
    }
  }

  static Future<Map<String, dynamic>> _readTransactionManifest(
    Directory root,
    String id, {
    bool temporary = false,
  }) async {
    if (!_validTransactionId(id)) {
      throw const FormatException('Invalid transaction ID.');
    }
    final file = File(
      '${root.path}/$_transactionPrefix$id.json${temporary ? '.tmp' : ''}',
    );
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > _maxManifestBytes) {
      throw const FormatException('Invalid transaction manifest file.');
    }
    final value = jsonDecode(utf8.decode(await file.readAsBytes()));
    if (value is! Map<String, dynamic> || value['id'] != id) {
      throw const FormatException('Invalid transaction manifest identity.');
    }
    _validateManifest(value, root);
    return value;
  }

  static const _transactionPhases = [
    'prepared', 'copying', 'validated', 'metadata-prepared', 'committed',
  ];

  static bool _compatibleRevisions(Map<String, dynamic> a, Map<String, dynamic> b) {
    final left = Map<String, dynamic>.from(a)..remove('phase')..remove('revision');
    final right = Map<String, dynamic>.from(b)..remove('phase')..remove('revision');
    if (left.length != right.length || !left.keys.every(right.containsKey)) return false;
    for (final key in left.keys) {
      if (jsonEncode(left[key]) != jsonEncode(right[key])) return false;
    }
    final ar = a['revision'] as int;
    final br = b['revision'] as int;
    final ap = _transactionPhases.indexOf(a['phase'] as String);
    final bp = _transactionPhases.indexOf(b['phase'] as String);
    return (ar == br && ap == bp) || (ar < br && ap < bp) || (br < ar && bp < ap);
  }

  // All revisions are retained; differing immutable intent or non-monotonic
  // phases and revisions are ambiguous and fail closed.
  static Future<Map<String, List<Map<String, dynamic>>>> _discoverTransactions(Directory root) async {
    final evidence = <String, List<Map<String, dynamic>>>{};
    final pattern = RegExp(r'^transaction\.v1\.([0-9a-f]{32})\.json(\.tmp)?$');
    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      if (!name.startsWith('transaction.')) continue;
      final match = pattern.firstMatch(name);
      if (match == null) {
        throw FormatException('Cleanup deferred: unknown transaction evidence in $name.');
      }
      final id = match.group(1)!;
      try {
        final manifest = await _readTransactionManifest(
          root, id, temporary: match.group(2) != null,
        );
        final revisions = evidence.putIfAbsent(id, () => []);
        if (revisions.any((previous) => !_compatibleRevisions(previous, manifest))) {
          throw FormatException('Cleanup deferred: conflicting transaction evidence for $id.');
        }
        revisions.add(manifest);
      } on FormatException catch (error) {
        throw FormatException('Cleanup deferred: invalid transaction evidence in $name: $error');
      } on FileSystemException catch (error) {
        throw FileSystemException('Cleanup deferred: unreadable transaction evidence in $name.', error.path, error.osError);
      }
    }
    return evidence;
  }

  static Future<Set<String>> _transactionProtectedPages(Directory root) async {
    final protected = <String>{};
    final evidence = await _discoverTransactions(root);
    for (final revisions in evidence.values) {
      for (final manifest in revisions) {
        for (final key in ['plannedPages', 'retirementPages']) {
          protected.addAll((manifest[key] as List).cast<String>().map((path) => '${root.path}/$path'));
        }
        for (final key in ['before', 'intended']) {
          protected.addAll(_decode(manifest[key] as String, root).expand((d) => d.pagePaths));
        }
      }
    }
    return protected;
  }

  static Future<String> _createTransactionManifest(
    Directory root,
    Map<String, dynamic> fields, {
    String? id,
  }) async {
    final transactionId = id ?? _newTransactionId();
    final value = <String, dynamic>{
      ...fields,
      'version': 1,
      'id': transactionId,
    };
    _validateManifest(value, root);
    final bytes = utf8.encode(jsonEncode(value));
    if (bytes.length > _maxManifestBytes) {
      throw const FormatException('Transaction manifest too large.');
    }
    final target = File('${root.path}/$_transactionPrefix$transactionId.json');
    final temp = File('${target.path}.tmp');
    if (await FileSystemEntity.type(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Transaction manifest already exists.');
    }
    // Exclusive creation preserves any interrupted temporary evidence.
    await temp.create(exclusive: true);
    await _checkpoint('manifestTempCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await _checkpoint('manifestWritten');
      await output.flush();
      await _checkpoint('manifestFlushed');
    } finally {
      await output.close();
    }
    if (!listEquals(bytes, await temp.readAsBytes())) {
      throw const FormatException('Manifest readback failed.');
    }
    await _readTransactionManifest(root, transactionId, temporary: true);
    await _checkpoint('manifestReadback');
    if (await FileSystemEntity.type(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Transaction manifest already exists.');
    }
    await _checkpoint('manifestRename');
    await temp.rename(target.path);
    return transactionId;
  }

  /// Test access only; production operations do not yet use manifests.
  @visibleForTesting
  static Future<String> createTransactionManifestForTesting(
    Map<String, dynamic> fields, {
    String? id,
  }) => _serialized(() async {
    if (_testRoot == null) throw StateError('Test root required.');
    return _createTransactionManifest(_testRoot!, fields, id: id);
  });

  @visibleForTesting
  static Future<Map<String, dynamic>> readTransactionManifestForTesting(
    String id, {
    bool temporary = false,
  }) => _serialized(() async {
    if (_testRoot == null) throw StateError('Test root required.');
    return _readTransactionManifest(_testRoot!, id, temporary: temporary);
  });

  // Candidates are bookkeeping only. No production operation consumes them.
  static const _retirementName = 'retirement-candidates.v1.json';
  static const _maxRetirementBytes = 16 * 1024 * 1024;

  static void _validateRetirementPath(String path) {
    final parts = path.split('/');
    if (parts.length != 2 || !parts.every(_safeComponent)) {
      throw const FormatException('Unsafe retirement candidate path.');
    }
  }

  static Set<String> _decodeRetirementCandidates(List<int> bytes) {
    if (bytes.length > _maxRetirementBytes) {
      throw const FormatException('Retirement candidate store too large.');
    }
    final value = jsonDecode(utf8.decode(bytes));
    if (value is! Map || value.length != 2 || value['version'] != 1 ||
        value['paths'] is! List) {
      throw const FormatException('Invalid retirement candidate store.');
    }
    final paths = <String>{};
    for (final entry in value['paths'] as List) {
      if (entry is! String) {
        throw const FormatException('Invalid retirement candidate path.');
      }
      _validateRetirementPath(entry);
      if (!paths.add(entry)) {
        throw const FormatException('Duplicate retirement candidate path.');
      }
    }
    return paths;
  }

  static Future<Set<String>> _readRetirementCandidates(Directory root) async {
    final file = File('${root.path}/$_retirementName');
    final temp = File('${file.path}.tmp');
    // A temporary file can contain an interrupted update. Keep it intact and
    // do not guess which generation is authoritative, even for a no-op.
    if (await FileSystemEntity.type(temp.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FormatException('Interrupted retirement candidate update.');
    }
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return <String>{};
    if (type != FileSystemEntityType.file ||
        await file.length() > _maxRetirementBytes) {
      throw const FormatException('Invalid retirement candidate store file.');
    }
    return _decodeRetirementCandidates(await file.readAsBytes());
  }

  static Future<void> _changeRetirementCandidates(
    Directory root, {
    required Iterable<String> add,
    required Iterable<String> remove,
  }) async {
    final additions = add.toSet();
    final removals = remove.toSet();
    for (final path in {...additions, ...removals}) {
      _validateRetirementPath(path);
    }
    if (additions.intersection(removals).isNotEmpty) {
      throw ArgumentError('Cannot add and remove the same candidate.');
    }
    final current = await _readRetirementCandidates(root);
    final next = {...current, ...additions}..removeAll(removals);
    if (setEquals(current, next)) return;
    final bytes = utf8.encode(jsonEncode({
      'version': 1,
      'paths': next.toList()..sort(),
    }));
    if (bytes.length > _maxRetirementBytes) {
      throw const FormatException('Retirement candidate store too large.');
    }
    final file = File('${root.path}/$_retirementName');
    final temp = File('${file.path}.tmp');
    await temp.create(exclusive: true);
    await _checkpoint('retirementTempCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await _checkpoint('retirementWritten');
      await output.flush();
      await _checkpoint('retirementFlushed');
    } finally {
      await output.close();
    }
    final readBack = await temp.readAsBytes();
    if (!listEquals(bytes, readBack) ||
        !setEquals(_decodeRetirementCandidates(readBack), next)) {
      throw const FormatException('Retirement candidate readback failed.');
    }
    await _checkpoint('retirementReadback');
    await _checkpoint('retirementRename');
    await temp.rename(file.path);
  }

  @visibleForTesting
  static Future<Set<String>> readRetirementCandidatesForTesting() =>
      _serialized(() async {
        if (_testRoot == null) throw StateError('Test root required.');
        return _readRetirementCandidates(_testRoot!);
      });

  @visibleForTesting
  static Future<void> changeRetirementCandidatesForTesting({
    Iterable<String> add = const [],
    Iterable<String> remove = const [],
  }) => _serialized(() async {
    if (_testRoot == null) throw StateError('Test root required.');
    await _changeRetirementCandidates(_testRoot!, add: add, remove: remove);
  });

  // Reconciliation only transfers proven retirement intent into bookkeeping.
  // Evidence is deliberately retained, and no page deletion is performed.
  static Future<List<String>> _reconcileTransactions(Directory root) async {
    final diagnostics = <String>[];
    try {
      final transactions = await _discoverTransactions(root);
      if (transactions.isEmpty) return diagnostics;
      final legacy = await _inspectLegacyJournals(root);
      if (legacy.deferCollection) {
        return ['Recovery required: uncertain legacy journal evidence.', ...legacy.reasons];
      }
      await _protectedPages(root);
      final primary = File('${root.path}/$_metadataFileName');
      if (await FileSystemEntity.type(primary.path, followLinks: false) != FileSystemEntityType.file ||
          await primary.length() > _maxManifestBytes ~/ 2) {
        return ['Recovery required: primary metadata is missing or unreadable.'];
      }
      final primaryBytes = await primary.readAsBytes();
      final additions = <String>{};
      final matching = transactions.values.where((revisions) =>
          listEquals(primaryBytes, utf8.encode(revisions.first['intended'] as String))).length;
      for (final entry in transactions.entries) {
        final revisions = entry.value.toList()
          ..sort((a, b) => (a['revision'] as int).compareTo(b['revision'] as int));
        final record = revisions.last;
        final published = File('${root.path}/$_transactionPrefix${entry.key}.json');
        if (await FileSystemEntity.type(published.path, followLinks: false) != FileSystemEntityType.file) {
          diagnostics.add('${entry.key}: pending unpublished transaction evidence.');
          continue;
        }
        final before = record['before'] as String;
        final intended = record['intended'] as String;
        final phase = _transactionPhases.indexOf(record['phase'] as String);
        if (before == intended || !listEquals(primaryBytes, utf8.encode(intended)) || phase < 3) {
          diagnostics.add('${entry.key}: pending or uncertain commit; evidence retained.');
          continue;
        }
        if (matching != 1) {
          diagnostics.add('${entry.key}: recovery required; multiple transactions match primary metadata.');
          continue;
        }
        final beforePaths = _decode(before, root).expand((d) => d.pagePaths).toSet();
        final intendedPaths = _decode(intended, root).expand((d) => d.pagePaths).toSet();
        final retired = (record['retirementPages'] as List).cast<String>();
        final planned = (record['plannedPages'] as List).cast<String>();
        var complete = true;
        for (final path in planned) {
          final parent = '${root.path}/${path.split('/').first}';
          final file = File('${root.path}/$path');
          if (await FileSystemEntity.type(parent, followLinks: false) != FileSystemEntityType.directory ||
              await FileSystemEntity.type(file.path, followLinks: false) != FileSystemEntityType.file ||
              await file.length() == 0) {
            complete = false;
            break;
          }
        }
        if (!complete) {
          diagnostics.add('${entry.key}: recovery required; staged page is missing or empty.');
          continue;
        }
        if (retired.any((p) => !beforePaths.contains('${root.path}/$p') || intendedPaths.contains('${root.path}/$p')) ||
            planned.any((p) => !intendedPaths.contains('${root.path}/$p') || beforePaths.contains('${root.path}/$p'))) {
          diagnostics.add('${entry.key}: recovery required; transaction intent conflicts with metadata.');
          continue;
        }
        additions.addAll(retired);
        diagnostics.add('${entry.key}: commit confirmed; retirement intent retained.');
      }
      if (additions.isNotEmpty) {
        await _changeRetirementCandidates(root, add: additions, remove: const []);
      }
    } on FormatException catch (error) {
      diagnostics.add('Recovery required: $error');
    } on FileSystemException catch (error) {
      diagnostics.add('Recovery required: $error');
    }
    return diagnostics;
  }

  @visibleForTesting
  static Future<List<String>> reconcileTransactionsForTesting() => _serialized(() async {
    if (_testRoot == null) throw StateError('Test root required.');
    return _reconcileTransactions(_testRoot!);
  });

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

  // Reserved for typed, byte-preserving legacy journal evidence. This reader
  // remains inactive until the legacy writer and collector are migrated.
  static const _legacyEvidencePrefix = 'legacy-journal-evidence.v1.';
  static const _maxLegacyEvidenceBytes = 16 * 1024 * 1024;

  static Future<LegacyJournalInspection> _inspectLegacyJournals(
    Directory root,
  ) async {
    final paths = <String>{};
    final evidence = <String, List<int>>{};
    final reasons = <String>[];
    var defer = false;

    void inspectJournal(String name, List<int> bytes) {
      try {
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! List) throw const FormatException('Expected a list.');
        var invalid = false;
        for (final entry in decoded) {
          if (entry is! String) {
            invalid = true;
            continue;
          }
          final parts = entry.split('/');
          if (parts.length != 2 || !parts.every(_safeComponent)) {
            invalid = true;
            continue;
          }
          paths.add(entry);
        }
        if (invalid) throw const FormatException('Invalid journal entry.');
        reasons.add('$name contains unresolved legacy ownership.');
      } on FormatException catch (error) {
        defer = true;
        reasons.add('$name is malformed; collection must be deferred: $error');
      }
    }

    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      final journal = name == _cleanupName || name == '$_cleanupName.tmp';
      final typed = name.startsWith('legacy-journal-evidence.');
      if (!journal && !typed) continue;
      try {
        if (await FileSystemEntity.type(entity.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await File(entity.path).length() > _maxLegacyEvidenceBytes) {
          throw const FormatException('Not a bounded regular file.');
        }
        final bytes = await File(entity.path).readAsBytes();
        evidence[name] = bytes;
        if (journal) {
          inspectJournal(name, bytes);
          continue;
        }
        if (!name.startsWith(_legacyEvidencePrefix) ||
            !RegExp(r'^legacy-journal-evidence\.v1\.[0-9a-f]{32}\.json$')
            .hasMatch(name)) {
          throw const FormatException('Unknown legacy evidence name.');
        }
        final record = jsonDecode(utf8.decode(bytes));
        if (record is! Map || record.length != 3 || record['version'] != 1 ||
            !const ['cleanup.json', 'cleanup.json.tmp'].contains(record['source']) ||
            record['bytes'] is! String) {
          throw const FormatException('Invalid legacy evidence record.');
        }
        inspectJournal(name, base64Decode(record['bytes'] as String));
      } on FormatException catch (error) {
        defer = true;
        reasons.add('$name is invalid; collection must be deferred: $error');
      } on FileSystemException catch (error) {
        defer = true;
        reasons.add('$name is unreadable; collection must be deferred: $error');
      }
    }
    return LegacyJournalInspection._(paths, evidence, reasons, defer);
  }

  /// Diagnostic only. It does not alter production journal or cleanup behavior.
  @visibleForTesting
  static Future<LegacyJournalInspection> inspectLegacyJournalsForTesting() =>
      _serialized(() async {
        if (_testRoot == null) throw StateError('Test root required.');
        return _inspectLegacyJournals(_testRoot!);
      });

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
    protected.addAll(await _transactionProtectedPages(root));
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
