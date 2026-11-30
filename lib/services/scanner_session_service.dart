import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Observed ownership evidence only. It never authorizes deletion.
class ScannerSession {
  ScannerSession._(this.id, List<String> paths, this._supportDirectory)
      : originalPaths = List.unmodifiable(paths);
  final String id;
  final List<String> originalPaths;
  final Directory? _supportDirectory;

  Future<ScannerSession> revalidate() => ScannerSessionService.read(
      originalPaths, supportDirectory: _supportDirectory);
}

/// Retains original session evidence independently of the editable page list.
class ScannerSessionTracker {
  final Map<String, ScannerSession> _sessions = {};
  List<ScannerSession> get sessions => List.unmodifiable(_sessions.values);
  void add(ScannerSession? session) {
    if (session != null) _sessions.putIfAbsent(session.id, () => session);
  }
}

class ScannerSessionService {
  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
  static final _image = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg)$');
  static const _maxManifestBytes = 1024 * 1024;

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
    return ScannerSession._(id, normalized, supportDirectory);
  }
}
