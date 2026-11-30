import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'document_storage_service.dart';

/// In-memory protection for scanner sessions in the storage-owning UI isolate.
/// Callers inside the storage queue may inspect [protectedIdentities] directly;
/// they must not acquire or release a lease from that callback.
class ScannerSessionLeaseRegistry {
  static final Map<String, int> _counts = {};

  static Set<String> get protectedIdentities => Set.unmodifiable(_counts.keys);

  static Future<ScannerSessionLease> acquire(ScannerSession session) =>
      DocumentStorageService.serializeScannerLease(() async {
        return _acquire(session);
      });

  static ScannerSessionLease _acquire(ScannerSession session) {
    final identity = session.identity;
    _counts[identity] = (_counts[identity] ?? 0) + 1;
    return ScannerSessionLease._(identity);
  }

  static Future<(ScannerSession, ScannerSessionLease)> revalidateAndAcquire(
          ScannerSession session) =>
      DocumentStorageService.serializeScannerLease(() async {
        final verified = await session.revalidate();
        return (verified, _acquire(verified));
      });

  static Future<(ScannerSession, ScannerSessionLease)?> readAndAcquire(
          List<String> paths) {
    if (!Platform.isIOS) return Future.value(null);
    return DocumentStorageService.serializeScannerLease(() async {
        final session = await ScannerSessionService.tryRead(paths);
        return session == null ? null : (session, _acquire(session));
      });
  }
}

class ScannerSessionLease {
  ScannerSessionLease._(this.identity);
  final String identity;
  Future<void>? _release;

  // Disposal may happen in a temporary fake-async zone. Register the queue
  // continuation on the real event loop so later storage calls cannot become
  // dependent on a zone that has stopped being pumped. The mutation itself
  // still runs in the same serialized storage queue.
  Future<void> release() => _release ??= Zone.root.run<Future<void>>(
        () => DocumentStorageService.serializeScannerLease(() async {
          final count = ScannerSessionLeaseRegistry._counts[identity]!;
          if (count == 1) {
            ScannerSessionLeaseRegistry._counts.remove(identity);
          } else {
            ScannerSessionLeaseRegistry._counts[identity] = count - 1;
          }
        }),
      );
}

/// Global protection for scanner output whose session identity is not yet known.
/// Cleanup must inspect [active] inside the storage queue and skip scanner
/// cleanup while it is true. Never wait for an operation inside that queue.
class ScannerOperationGuard {
  static int _count = 0;
  static bool get active => _count != 0;

  static Future<ScannerOperationGuard> acquire() =>
      DocumentStorageService.serializeScannerLease(() async {
        _count++;
        return ScannerOperationGuard._();
      });

  /// Runs future scanner cleanup only when no native handoff is active.
  /// The callback runs inside the non-reentrant storage queue and must also
  /// respect ScannerSessionLeaseRegistry.protectedIdentities.
  static Future<bool> runCleanup(Future<void> Function() cleanup) =>
      DocumentStorageService.serializeScannerLease(() async {
        if (active) return false;
        await cleanup();
        return true;
      });

  ScannerOperationGuard._();
  Future<void>? _release;
  Future<void> release() => _release ??= Zone.root.run<Future<void>>(() =>
      DocumentStorageService.serializeScannerLease(() async { _count--; }));
}

/// Retains leases until disposal and all work started by the owner completes.
class ScannerSessionLeaseOwner {
  final List<ScannerSessionLease> _leases = [];
  final List<ScannerOperationGuard> _guards = [];

  void addGuard(ScannerOperationGuard? guard) {
    if (guard == null) return;
    if (_disposed && _operations == 0) {
      guard.release();
    } else {
      _guards.add(guard);
    }
  }
  int _operations = 0;
  bool _disposed = false;

  void add(ScannerSessionLease? lease) {
    if (lease == null) return;
    if (_disposed && _operations == 0) {
      lease.release();
    } else {
      _leases.add(lease);
    }
  }

  Future<T> run<T>(Future<T> Function() operation) async {
    _operations++;
    try {
      return await operation();
    } finally {
      _operations--;
      _releaseIfDone();
    }
  }

  /// The route owns this object after a successful push. If push fails at any
  /// point, including after building a widget, the caller retains cleanup.
  Future<T> guardNavigation<T>(Future<T> Function() push) async {
    try {
      return await push();
    } catch (_) {
      dispose();
      rethrow;
    }
  }

  void dispose() {
    _disposed = true;
    _releaseIfDone();
  }

  void _releaseIfDone() {
    if (!_disposed || _operations != 0) return;
    for (final lease in _leases) {
      lease.release();
    }
    _leases.clear();
    for (final guard in _guards) {
      guard.release();
    }
    _guards.clear();
  }
}

/// Observed ownership evidence only. It never authorizes deletion.
class ScannerSession {
  ScannerSession._(this.id, List<String> paths, this._supportDirectory, this.identity, [this._partialStorageRoot])
      : originalPaths = List.unmodifiable(paths);
  final String id;
  final List<String> originalPaths;
  final Directory? _supportDirectory;
  final String identity;
  final Directory? _partialStorageRoot;
  bool get isPartialRecovery => _partialStorageRoot != null;

  Future<ScannerSession> revalidate() => isPartialRecovery
      ? ScannerSessionService.readPartial(originalPaths, storageRoot: _partialStorageRoot!, supportDirectory: _supportDirectory)
      : ScannerSessionService.read(originalPaths, supportDirectory: _supportDirectory);
}

/// Retains original session evidence independently of the editable page list.
class ScannerSessionTracker {
  final Map<String, ScannerSession> _sessions = {};
  List<ScannerSession> get sessions => List.unmodifiable(_sessions.values);
  void add(ScannerSession? session) {
    if (session != null && !session.isPartialRecovery) _sessions.putIfAbsent(session.id, () => session);
  }
}

class ScannerSessionService {
  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
  static final _image = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg)$');
  static const _maxManifestBytes = 1024 * 1024;

  /// Read-only recovery from a published intent. Missing originals are only
  /// known to have been covered by the intent; their disappearance is not proof
  /// that cleanup performed it. Current metadata and destinations are irrelevant.
  static Future<ScannerSession> readPartial(List<String> survivingPaths, {
    required Directory storageRoot, Directory? supportDirectory,
  }) async {
    if (survivingPaths.isEmpty || survivingPaths.any((x) => !p.isAbsolute(x) || p.normalize(x) != x)) {
      throw const FormatException('Invalid surviving paths.');
    }
    if (supportDirectory != null) {
      final temp = await Directory.systemTemp.resolveSymbolicLinks();
      if (!p.isWithin(temp, await supportDirectory.resolveSymbolicLinks())) {
        throw ArgumentError('Temporary test directory required.');
      }
    }
    final support = supportDirectory ?? await getApplicationSupportDirectory();
    final resolvedSupport = await support.resolveSymbolicLinks();
    final rawSession = p.dirname(survivingPaths.first);
    final id = p.basename(rawSession);
    if (!_uuid.hasMatch(id) || p.dirname(rawSession) != p.join(p.normalize(support.absolute.path), 'scanner_sessions', 'v1') ||
        survivingPaths.any((x) => p.dirname(x) != rawSession) || survivingPaths.toSet().length != survivingPaths.length) {
      throw const FormatException('Invalid session path.');
    }
    final identity = p.join(resolvedSupport, 'scanner_sessions', 'v1', id);
    for (final dir in [p.join(resolvedSupport, 'scanner_sessions'), p.join(resolvedSupport, 'scanner_sessions', 'v1'), identity]) {
      if (await FileSystemEntity.type(dir, followLinks: false) != FileSystemEntityType.directory ||
          await Directory(dir).resolveSymbolicLinks() != dir) { throw const FormatException('Invalid session directory.'); }
    }
    Future<List<int>> readFile(String path) async {
      if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) throw const FormatException('Invalid evidence file.');
      final file = File(path), before = await File(path).stat();
      if (before.size > _maxManifestBytes) throw const FormatException('Evidence too large.');
      final bytes = await file.readAsBytes();
      final after = await file.stat();
      if (bytes.length != before.size || before.size != after.size || before.modified != after.modified || before.changed != after.changed ||
          await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) { throw const FormatException('Evidence changed.'); }
      return bytes;
    }
    final manifestBytes = await readFile(p.join(identity, 'manifest.json'));
    final manifest = jsonDecode(utf8.decode(manifestBytes));
    if (manifest is! Map || manifest.length != 4 || manifest['version'] is! int || manifest['version'] != 1 ||
        manifest['producer'] != 'flutter_doc_scanner.ios' || manifest['sessionId'] != id || manifest['files'] is! List) {
      throw const FormatException('Invalid manifest.');
    }
    final names = (manifest['files'] as List);
    if (names.isEmpty || names.any((x) => x is! String || !_image.hasMatch(x)) || names.toSet().length != names.length) {
      throw const FormatException('Invalid manifest names.');
    }
    final intentPath = p.join(storageRoot.path, 'scanner-cleanup-intent.v1.${sha256.convert(utf8.encode(identity))}.json');
    if (await FileSystemEntity.type('$intentPath.tmp', followLinks: false) != FileSystemEntityType.notFound) throw const FormatException('Interrupted intent.');
    final bytes = await readFile(intentPath);
    final data = jsonDecode(utf8.decode(bytes));
    final hashPattern = RegExp(r'^[0-9a-f]{64}$');
    bool hash(Object? x) => x is String && hashPattern.hasMatch(x);
    if (data is! Map || data.length != 6 || data['version'] is! int || data['version'] != 1 ||
        data['sessionId'] != id || data['sessionIdentity'] != identity ||
        data['manifestSha256'] != sha256.convert(manifestBytes).toString() || !hash(data['primarySha256']) || data['entries'] is! List) {
      throw const FormatException('Invalid cleanup intent.');
    }
    final entries = data['entries'] as List;
    final originals = <String>{}, destinations = <String>{};
    final expectedEntries = <Map<String, Object>>[];
    for (final entry in entries) {
      if (entry is! Map || entry.length != 4 || entry['original'] is! String || !names.contains(entry['original']) ||
          !originals.add(entry['original']) || entry['destination'] is! String || entry['bytes'] is! int || entry['bytes'] < 0 || !hash(entry['sha256'])) {
        throw const FormatException('Invalid intent entry.');
      }
      final dest = entry['destination'] as String;
      final parts = dest.split('/');
      if (parts.length != 2 || parts.any((x) => x.trim().isEmpty || x == '.' || x == '..' || x.contains('\\') || x.contains(':') || x.contains('\u0000')) || !destinations.add(dest)) {
        throw const FormatException('Invalid intent destination.');
      }
      expectedEntries.add({'original': entry['original'], 'destination': dest, 'bytes': entry['bytes'], 'sha256': entry['sha256']});
      final path = p.join(identity, entry['original']);
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.file) {
        final f = File(path), before = await File(path).stat();
        final digest = (await sha256.bind(f.openRead()).first).toString();
        final after = await f.stat();
        if (before.size != entry['bytes'] || digest != entry['sha256'] || before.size != after.size || before.modified != after.modified || before.changed != after.changed ||
            await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) { throw const FormatException('Original changed.'); }
      } else if (type != FileSystemEntityType.notFound) {
        throw const FormatException('Invalid original.');
      }
    }
    if (originals.length != names.length || !originals.containsAll(names) || survivingPaths.length >= names.length ||
        survivingPaths.any((path) => !originals.contains(p.basename(path)))) { throw const FormatException('Not a partial session.'); }
    final actual = <String>{};
    await for (final entity in Directory(identity).list(followLinks: false)) {
      if (await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file) throw const FormatException('Unexpected entry.');
      actual.add(p.basename(entity.path));
    }
    if (actual.length != survivingPaths.length + 1 || !actual.contains('manifest.json') ||
        !actual.containsAll(survivingPaths.map(p.basename))) { throw const FormatException('Session changed.'); }
    final canonical = {'version': 1, 'sessionId': id, 'sessionIdentity': identity,
      'manifestSha256': data['manifestSha256'], 'primarySha256': data['primarySha256'], 'entries': expectedEntries};
    if (utf8.decode(bytes) != jsonEncode(canonical) || utf8.decode(await readFile(intentPath)) != jsonEncode(canonical) ||
        sha256.convert(await readFile(p.join(identity, 'manifest.json'))).toString() != data['manifestSha256']) {
      throw const FormatException('Intent changed or noncanonical.');
    }
    return ScannerSession._(id, survivingPaths, supportDirectory, identity, storageRoot);
  }

  /// Returns null for any uncertain evidence; scanner paths remain usable.
  static Future<ScannerSession?> tryRead(List<String> returnedPaths) async {
    if (!Platform.isIOS) return null;
    try {
      return await read(returnedPaths);
    } catch (_) {
      return null;
    }
  }

  static Future<ScannerSession> read(List<String> returnedPaths, {Directory? supportDirectory}) async {
    if (supportDirectory != null) {
      final temp = await Directory.systemTemp.resolveSymbolicLinks();
      final testPath = await supportDirectory.resolveSymbolicLinks();
      if (!p.isWithin(temp, testPath)) throw ArgumentError('Temporary test directory required.');
    }
    if (returnedPaths.isEmpty || returnedPaths.any((path) => !p.isAbsolute(path) || p.normalize(path) != path)) {
      throw const FormatException('Missing or invalid scanner paths.');
    }
    final support = supportDirectory ?? await getApplicationSupportDirectory();
    final supportRoot = await support.resolveSymbolicLinks();
    final sessionRoot = p.join(supportRoot, 'scanner_sessions', 'v1');
    Future<void> requireDirectory(String path) async {
      if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.directory ||
          await Directory(path).resolveSymbolicLinks() != path) {
        throw const FormatException('Invalid scanner session directory.');
      }
    }
    await requireDirectory(p.join(supportRoot, 'scanner_sessions'));
    await requireDirectory(sessionRoot);
    // The plugin may return an OS alias for the Application Support directory.
    final rawRoot = p.normalize(p.join(support.absolute.path, 'scanner_sessions', 'v1'));
    final normalized = returnedPaths.map(p.normalize).toList();
    final rawSession = p.dirname(normalized.first);
    if (p.dirname(rawSession) != rawRoot || normalized.any((path) => p.dirname(path) != rawSession)) {
      throw const FormatException('Scanner paths are outside one session.');
    }
    final id = p.basename(rawSession);
    if (!_uuid.hasMatch(id)) throw const FormatException('Invalid session identity.');
    final directory = p.join(sessionRoot, id);
    await requireDirectory(directory);
    final manifestPath = p.join(directory, 'manifest.json');
    if (await FileSystemEntity.type(manifestPath, followLinks: false) != FileSystemEntityType.file) {
      throw const FormatException('Invalid scanner manifest.');
    }
    final manifest = File(manifestPath);
    final before = await manifest.stat();
    if (before.size > _maxManifestBytes) throw const FormatException('Scanner manifest too large.');
    final input = await manifest.open();
    late final List<int> contents;
    try {
      contents = await input.read(_maxManifestBytes + 1);
    } finally {
      await input.close();
    }
    final after = await manifest.stat();
    if (before.size != after.size || before.modified != after.modified || before.changed != after.changed ||
        contents.length != before.size ||
        await FileSystemEntity.type(manifestPath, followLinks: false) != FileSystemEntityType.file) {
      throw const FormatException('Scanner manifest changed.');
    }
    final value = jsonDecode(utf8.decode(contents));
    if (value is! Map || value.length != 4 || value['version'] is! int || value['version'] != 1 ||
        value['producer'] != 'flutter_doc_scanner.ios' || value['sessionId'] != id || value['files'] is! List) {
      throw const FormatException('Invalid scanner manifest fields.');
    }
    final entries = value['files'] as List;
    if (entries.isEmpty || entries.any((name) => name is! String || !_image.hasMatch(name))) {
      throw const FormatException('Invalid scanner manifest filenames.');
    }
    final names = entries.cast<String>().toSet();
    if (names.length != entries.length || normalized.length != names.length ||
        normalized.toSet().length != normalized.length ||
        !names.containsAll(normalized.map(p.basename))) {
      throw const FormatException('Scanner paths do not match manifest.');
    }
    final actual = <String>{};
    await for (final entity in Directory(directory).list(followLinks: false)) {
      if (await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file) {
        throw const FormatException('Unexpected scanner session entry.');
      }
      actual.add(p.basename(entity.path));
    }
    if (actual.length != names.length + 1 || !actual.contains('manifest.json') || !actual.containsAll(names)) {
      throw const FormatException('Unexpected or missing scanner session files.');
    }
    return ScannerSession._(id, normalized, supportDirectory, directory);
  }
}
