import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:crypto/crypto.dart';

import '../models/scanned_document.dart';
import 'scanner_session_service.dart';

/// Outcomes are provisional. `decoded` means the current decoder returned an
/// image; it does not certify complete or strictly bounded validation.
enum ImageValidationStatus { decoded, invalid, unsupported, resourceLimited, unreadable, changed }

/// A rejected staged image retains its transaction and staged bytes.
class ImageValidationException extends FormatException {
  final ImageValidationStatus status;
  ImageValidationException(this.status) : super('Image validation rejected: ${status.name}.');
}

// Provisional ceilings accommodate 200 MP phone images. These are
// safety policy, not device-measured decoder allocation or CPU limits.
const _maxEncodedImageBytes = 128 * 1024 * 1024;
const _maxImageDimension = 32768;
const _maxImagePixels = 256 * 1000 * 1000;
const _maxImageHeaderBytes = 1024 * 1024;

bool _sameImageStat(FileStat a, FileStat b) =>
    a.type == FileSystemEntityType.file && b.type == FileSystemEntityType.file &&
    a.size == b.size && a.modified == b.modified && a.changed == b.changed;

int _bigEndian(List<int> data, int start, int count) {
  var value = 0;
  for (var i = 0; i < count; i++) { value = (value << 8) | data[start + i]; }
  return value;
}

ImageValidationStatus? _dimensionsStatus(int width, int height) {
  if (width == 0 || height == 0) return ImageValidationStatus.invalid;
  if (width > _maxImageDimension || height > _maxImageDimension ||
      width * height > _maxImagePixels) {
    return ImageValidationStatus.resourceLimited;
  }
  return null;
}

final _crcTable = List<int>.generate(256, (value) {
  var crc = value;
  for (var bit = 0; bit < 8; bit++) {
    crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0);
  }
  return crc;
}, growable: false);

int _pngCrc(List<int> bytes, int start, int end) {
  var crc = 0xffffffff;
  for (var i = start; i < end; i++) {
    crc = (crc >> 8) ^ _crcTable[(crc ^ bytes[i]) & 0xff];
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

// Provisional work limits, not a total process or decoder memory guarantee.
// 192 MiB allows an approximately 48 MP RGBA scanner image.
const _maxDecodePixelBytes = 192 * 1024 * 1024;
const _maxPngInflatedBytes = 192 * 1024 * 1024;
const _maxPngChunks = 8192;

class _PngScanlineSink implements Sink<List<int>> {
  final int rowBytes;
  final int expected;
  int count = 0;
  int _adlerA = 1;
  int _adlerB = 0;
  int get adler => (_adlerB << 16) | _adlerA;
  _PngScanlineSink(this.rowBytes, this.expected);

  @override
  void add(List<int> bytes) {
    if (bytes.length > expected - count) {
      throw const FormatException('PNG inflation exceeds expected scanlines.');
    }
    for (var offset = 0; offset < bytes.length; offset += 5552) {
      final end = min(offset + 5552, bytes.length);
      for (var i = offset; i < end; i++) {
        _adlerA += bytes[i];
        _adlerB += _adlerA;
      }
      _adlerA %= 65521;
      _adlerB %= 65521;
    }
    var pos = 0;
    while (pos < bytes.length) {
      final rowOffset = count % rowBytes;
      if (rowOffset == 0 && bytes[pos] > 4) {
        throw const FormatException('Invalid PNG scanline filter.');
      }
      final n = min(rowBytes - rowOffset, bytes.length - pos);
      pos += n;
      count += n;
    }
  }

  @override
  void close() {
    if (count != expected) throw const FormatException('Incomplete PNG scanlines.');
  }
}

// This preflight constrains emitted IDAT bytes before calling the existing
// decoder. The Dart inflater itself has no documented total allocation limit.
ImageValidationStatus? _pngPayloadStatus(Uint8List bytes) {
  final width = _bigEndian(bytes, 16, 4), height = _bigEndian(bytes, 20, 4);
  final depth = bytes[24], color = bytes[25];
  if (bytes[28] != 0) return ImageValidationStatus.unsupported;
  final channels = <int, int>{0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[color]!;
  final rowBytes = (width * channels * depth + 7) ~/ 8 + 1;
  final expected = rowBytes * height;
  if (expected > _maxPngInflatedBytes) return ImageValidationStatus.resourceLimited;
  final ranges = <(int, int)>[];
  var offset = 8, count = 0;
  var seenHeader = false, seenData = false, endedData = false;
  while (offset < bytes.length) {
    if (++count > _maxPngChunks) return ImageValidationStatus.resourceLimited;
    if (bytes.length - offset < 12) return ImageValidationStatus.invalid;
    final length = _bigEndian(bytes, offset, 4);
    if (length > bytes.length - offset - 12) return ImageValidationStatus.invalid;
    final typeStart = offset + 4;
    final start = offset + 8, end = start + length;
    if (_pngCrc(bytes, typeStart, end) != _bigEndian(bytes, end, 4)) {
      return ImageValidationStatus.invalid;
    }
    final type = String.fromCharCodes(bytes.sublist(typeStart, start));
    if (!seenHeader) {
      if (type != 'IHDR' || length != 13) return ImageValidationStatus.invalid;
      seenHeader = true;
    } else if (type == 'IHDR') {
      return ImageValidationStatus.invalid;
    } else if (type == 'acTL' || type == 'fcTL' || type == 'fdAT') {
      return ImageValidationStatus.unsupported;
    } else if (type == 'IDAT') {
      if (endedData) return ImageValidationStatus.invalid;
      seenData = true;
      ranges.add((start, end));
    } else {
      if (seenData) endedData = true;
      if (type == 'IEND') {
        if (length != 0 || !seenData || end + 4 != bytes.length) return ImageValidationStatus.invalid;
        break;
      }
      if (bytes[typeStart] >= 65 && bytes[typeStart] <= 90 && type != 'PLTE') {
        return ImageValidationStatus.unsupported;
      }
    }
    offset = end + 4;
  }
  if (!seenData || offset >= bytes.length ||
      !listEquals(bytes.sublist(offset + 4, offset + 8), [73, 69, 78, 68])) {
    return ImageValidationStatus.invalid;
  }
  final first = <int>[], last = <int>[];
  for (final (start, end) in ranges) {
    for (var i = start; i < end && first.length < 2; i++) { first.add(bytes[i]); }
  }
  for (final (start, end) in ranges.reversed) {
    for (var i = end - 1; i >= start && last.length < 4; i--) { last.add(bytes[i]); }
  }
  if (first.length != 2 || last.length != 4 ||
      (first[0] & 15) != 8 || (first[0] >> 4) > 7 ||
      ((first[0] << 8) | first[1]) % 31 != 0 || (first[1] & 32) != 0) {
    return ImageValidationStatus.invalid;
  }
  final expectedAdler = (last[3] << 24) | (last[2] << 16) | (last[1] << 8) | last[0];
  final sink = _PngScanlineSink(rowBytes, expected);
  try {
    final decoder = ZLibDecoder().startChunkedConversion(sink);
    for (final (start, end) in ranges) {
      for (var pos = start; pos < end; pos += 1024) {
        decoder.add(Uint8List.sublistView(bytes, pos, min(pos + 1024, end)));
      }
    }
    decoder.close();
    if (sink.count != expected || sink.adler != expectedAdler) return ImageValidationStatus.invalid;
    return null;
  } catch (_) {
    return ImageValidationStatus.invalid;
  }
}

ImageValidationStatus? _decoderPreflight(Uint8List bytes) {
  final isPng = bytes.length >= 8 && bytes[0] == 137 && bytes[1] == 80;
  int width, height, bytesPerPixel;
  if (isPng) {
    width = _bigEndian(bytes, 16, 4);
    height = _bigEndian(bytes, 20, 4);
    bytesPerPixel = bytes[24] == 16 ? 8 : 4;
  } else {
    // JPEG headers already passed _inspectImageHeader. Find the first SOF
    // without decoding entropy data, then require a terminal EOI marker.
    var pos = 2;
    width = 0;
    height = 0;
    while (pos < bytes.length) {
      if (bytes[pos++] != 0xff) return ImageValidationStatus.invalid;
      while (pos < bytes.length && bytes[pos] == 0xff) { pos++; }
      if (pos >= bytes.length) return ImageValidationStatus.invalid;
      final marker = bytes[pos++];
      if (marker == 1) continue;
      if (pos + 2 > bytes.length) return ImageValidationStatus.invalid;
      final length = _bigEndian(bytes, pos, 2);
      if (length < 2 || pos + length > bytes.length) return ImageValidationStatus.invalid;
      if (marker == 0xc0 || marker == 0xc1 || marker == 0xc2) {
        height = _bigEndian(bytes, pos + 3, 2);
        width = _bigEndian(bytes, pos + 5, 2);
        break;
      }
      pos += length;
    }
    if (width == 0 || height == 0 || bytes.length < 4 ||
        bytes[bytes.length - 2] != 0xff || bytes.last != 0xd9) {
      return ImageValidationStatus.invalid;
    }
    bytesPerPixel = 4;
  }
  if (width * height * bytesPerPixel > _maxDecodePixelBytes) {
    return ImageValidationStatus.resourceLimited;
  }
  return isPng ? _pngPayloadStatus(bytes) : null;
}

// Only JPEG and PNG headers are classified for decoding. Other formats stay
// accessible but unverified; the filename is never used as a format signal.
ImageValidationStatus? _inspectImageHeader(List<int> data, int fileLength) {
  const png = [137, 80, 78, 71, 13, 10, 26, 10];
  if (data.length >= 4 && listEquals(data.sublist(0, 4), png.sublist(0, 4))) {
    if (data.length < 33 || !listEquals(data.sublist(0, 8), png) ||
        _bigEndian(data, 8, 4) != 13 ||
        !listEquals(data.sublist(12, 16), [73, 72, 68, 82]) ||
        _pngCrc(data, 12, 29) != _bigEndian(data, 29, 4)) {
      return ImageValidationStatus.invalid;
    }
    final dimensions = _dimensionsStatus(_bigEndian(data, 16, 4), _bigEndian(data, 20, 4));
    if (dimensions != null) return dimensions;
    final depth = data[24], color = data[25];
    final allowed = <int, List<int>>{0: [1, 2, 4, 8, 16], 2: [8, 16], 3: [1, 2, 4, 8], 4: [8, 16], 6: [8, 16]};
    if (!(allowed[color]?.contains(depth) ?? false) || data[26] != 0 || data[27] != 0 || data[28] > 1) {
      return ImageValidationStatus.invalid;
    }
    return null;
  }
  if (data.length < 2 || data[0] != 0xff || data[1] != 0xd8) {
    return ImageValidationStatus.unsupported;
  }
  var offset = 2;
  ImageValidationStatus insufficient() => fileLength > data.length
      ? ImageValidationStatus.resourceLimited : ImageValidationStatus.invalid;
  while (true) {
    if (offset >= data.length) return insufficient();
    if (data[offset++] != 0xff) return ImageValidationStatus.invalid;
    while (offset < data.length && data[offset] == 0xff) { offset++; }
    if (offset >= data.length) return insufficient();
    final marker = data[offset++];
    if (marker == 0 || marker == 0xd8 || marker == 0xd9 || marker == 0xda ||
        (marker >= 0xd0 && marker <= 0xd7)) {
      return ImageValidationStatus.invalid;
    }
    if (marker == 0x01) continue;
    if (offset + 2 > data.length) return insufficient();
    final length = _bigEndian(data, offset, 2);
    if (length < 2 || offset + length > fileLength) return ImageValidationStatus.invalid;
    if (offset + length > data.length) return insufficient();
    final isSof = marker >= 0xc0 && marker <= 0xcf &&
        marker != 0xc4 && marker != 0xc8 && marker != 0xcc;
    if (isSof) {
      if (length < 8) return ImageValidationStatus.invalid;
      final components = data[offset + 7];
      if (components == 0 || length != 8 + components * 3) return ImageValidationStatus.invalid;
      final dimensions = _dimensionsStatus(_bigEndian(data, offset + 5, 2), _bigEndian(data, offset + 3, 2));
      if (dimensions != null) return dimensions;
      if (!const [0xc0, 0xc1, 0xc2].contains(marker)) return ImageValidationStatus.unsupported;
      return null;
    }
    offset += length;
  }
}

// Null means the bounded header gate passed, not that the image is decoded or
// valid. The installed decoder still has unbounded internal allocations.
Future<ImageValidationStatus?> _imageHeaderStatus(File file, FileStat stat) async {
  if (stat.type != FileSystemEntityType.file) return ImageValidationStatus.unreadable;
  if (stat.size == 0) return ImageValidationStatus.invalid;
  if (stat.size > _maxEncodedImageBytes) return ImageValidationStatus.resourceLimited;
  final input = await file.open(mode: FileMode.read);
  try {
    final data = await input.read(min(stat.size, _maxImageHeaderBytes));
    if (data.length != min(stat.size, _maxImageHeaderBytes) || !_sameImageStat(stat, await file.stat())) {
      return ImageValidationStatus.changed;
    }
    return _inspectImageHeader(data, stat.size);
  } finally {
    await input.close();
  }
}

// Preflight the exact staged file without invoking an image decoder.
Future<ImageValidationStatus?> _stagedPayloadPreflight(String path) async {
  try {
    final file = File(path);
    final stat = await file.stat();
    final header = await _imageHeaderStatus(file, stat);
    if (header != null) return header;
    final input = await file.open(mode: FileMode.read);
    late Uint8List bytes;
    try {
      bytes = await input.read(stat.size + 1);
    } finally {
      await input.close();
    }
    if (bytes.length != stat.size || !_sameImageStat(stat, await file.stat())) {
      return ImageValidationStatus.changed;
    }
    final result = _decoderPreflight(bytes);
    if (!_sameImageStat(stat, await file.stat())) return ImageValidationStatus.changed;
    return result;
  } on FormatException {
    return ImageValidationStatus.invalid;
  } catch (_) {
    return ImageValidationStatus.unreadable;
  }
}

// One isolate at a time moves work off the UI thread but does not constrain the
// decoder's inflation, allocations, processing time or overall process memory.
Future<ImageValidationStatus> _pageValidation(String path) async {
  try {
    final file = File(path);
    final stat = await file.stat();
    final header = await _imageHeaderStatus(file, stat);
    if (header != null) return header;
    final input = await file.open(mode: FileMode.read);
    late Uint8List bytes;
    try {
      bytes = await input.read(stat.size + 1);
    } finally {
      await input.close();
    }
    if (bytes.length != stat.size || !_sameImageStat(stat, await file.stat())) {
      return ImageValidationStatus.changed;
    }
    final payload = _decoderPreflight(bytes);
    if (payload != null) return payload;
    try {
      final decoded = img.decodeImage(bytes);
      if (!_sameImageStat(stat, await file.stat())) return ImageValidationStatus.changed;
      return decoded == null ? ImageValidationStatus.invalid : ImageValidationStatus.decoded;
    } catch (_) {
      return ImageValidationStatus.invalid;
    }
  } on FormatException {
    return ImageValidationStatus.invalid;
  } catch (_) {
    return ImageValidationStatus.unreadable;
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

  LegacyJournalInspection._(
    Set<String> paths,
    Map<String, List<int>> bytes,
    List<String> reasons,
    this.deferCollection,
  ) : protectedPaths = Set.unmodifiable(paths),
      evidenceBytes = Map.unmodifiable(
        bytes.map(
          (name, value) => MapEntry(name, List<int>.unmodifiable(value)),
        ),
      ),
      reasons = List.unmodifiable(reasons);
}

class StorageReclamationResult {
  const StorageReclamationResult({required this.files, required this.bytes, required this.incomplete});
  final int files;
  final int bytes;
  final bool incomplete;
}

class _ReclamationCounts {
  int files = 0;
  int bytes = 0;
  bool incomplete = false;
}

/// A point-in-time diagnostic, never deletion authority.
class ScannerCleanupEligibility {
  const ScannerCleanupEligibility._(this.eligible, this.reason, this.destinations);
  final bool eligible;
  final String reason;
  final Map<String, String> destinations;
}

class DocumentStorageService {
  static bool _reclamationRunning = false;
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

  /// Coordinates session lease changes with storage operations. The callback
  /// must not invoke another serialized storage operation.
  static Future<T> serializeScannerLease<T>(Future<T> Function() action) =>
      _serialized(action);

  static Future<Directory> _getDocumentsFolder() async {
    if (_testRoot != null) return _testRoot!;
    final appDirectory = await getApplicationDocumentsDirectory();
    final directory = Directory('${appDirectory.path}/$_documentsFolderName');
    await directory.create(recursive: true);
    return directory;
  }

  /// Runs a read-only inventory while storage mutations are serialized.
  /// The callback must not invoke another serialized storage operation.
  static Future<T> inspectStorageOwnership<T>(
    Future<T> Function(Directory root, Set<String> active,
            Set<String> protected, List<String> issues) inspect,
  ) => _serialized(() async {
    final root = _testRoot ?? Directory(
      '${(await getApplicationDocumentsDirectory()).path}/$_documentsFolderName',
    );
    final active = <String>{};
    final protected = <String>{};
    final issues = <String>[];
    try {
      final type = await FileSystemEntity.type(root.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        return await inspect(root, active, protected, issues);
      }
      if (type != FileSystemEntityType.directory) {
        throw const FormatException('Storage root is not a directory.');
      }
      final primary = File('${root.path}/$_metadataFileName');
      if (await FileSystemEntity.type(primary.path, followLinks: false) ==
          FileSystemEntityType.file) {
        try {
          active.addAll(_decode(await primary.readAsString(), root)
              .expand((document) => document.pagePaths));
        } catch (error) {
          issues.add('Primary references could not be read: $error');
        }
      } else {
        issues.add('Primary metadata is missing or not a regular file.');
      }
      try {
        protected.addAll(await _protectedPages(root));
      } catch (error) {
        issues.add('Protected references could not be fully read: $error');
      }
      try {
        final legacy = await _inspectLegacyJournals(root);
        protected.addAll(legacy.protectedPaths.map((path) => '${root.path}/$path'));
        if (legacy.deferCollection) issues.addAll(legacy.reasons);
      } catch (error) {
        issues.add('Legacy references could not be fully read: $error');
      }
    } catch (error) {
      issues.add('Storage ownership could not be fully read: $error');
    }
    return inspect(root, active, protected, issues);
  });

  static bool _safeComponent(String value) =>
      value.trim().isNotEmpty &&
      value != '.' &&
      value != '..' &&
      !value.contains('/') &&
      !value.contains('\\') &&
      !value.contains(':') &&
      !value.contains('\u0000');

  // This namespace is deliberately separate from the legacy cleanup journal.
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
    'prepared',
    'copying',
    'validated',
    'metadata-prepared',
    'committed',
  ];

  static bool _compatibleRevisions(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final left = Map<String, dynamic>.from(a)
      ..remove('phase')
      ..remove('revision');
    final right = Map<String, dynamic>.from(b)
      ..remove('phase')
      ..remove('revision');
    if (left.length != right.length || !left.keys.every(right.containsKey)) {
      return false;
    }
    for (final key in left.keys) {
      if (jsonEncode(left[key]) != jsonEncode(right[key])) return false;
    }
    final ar = a['revision'] as int;
    final br = b['revision'] as int;
    final ap = _transactionPhases.indexOf(a['phase'] as String);
    final bp = _transactionPhases.indexOf(b['phase'] as String);
    return (ar == br && ap == bp) ||
        (ar < br && ap < bp) ||
        (br < ar && bp < ap);
  }

  // All revisions are retained; differing immutable intent or non-monotonic
  // phases and revisions are ambiguous and fail closed.
  static Future<Map<String, List<Map<String, dynamic>>>> _discoverTransactions(
    Directory root,
  ) async {
    final evidence = <String, List<Map<String, dynamic>>>{};
    final pattern = RegExp(r'^transaction\.v1\.([0-9a-f]{32})\.json(\.tmp)?$');
    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      if (!name.startsWith('transaction.')) continue;
      final match = pattern.firstMatch(name);
      if (match == null) {
        throw FormatException(
          'Cleanup deferred: unknown transaction evidence in $name.',
        );
      }
      final id = match.group(1)!;
      try {
        final manifest = await _readTransactionManifest(
          root,
          id,
          temporary: match.group(2) != null,
        );
        final revisions = evidence.putIfAbsent(id, () => []);
        if (revisions.any(
          (previous) => !_compatibleRevisions(previous, manifest),
        )) {
          throw FormatException(
            'Cleanup deferred: conflicting transaction evidence for $id.',
          );
        }
        revisions.add(manifest);
      } on FormatException catch (error) {
        throw FormatException(
          'Cleanup deferred: invalid transaction evidence in $name: $error',
        );
      } on FileSystemException catch (error) {
        throw FileSystemException(
          'Cleanup deferred: unreadable transaction evidence in $name.',
          error.path,
          error.osError,
        );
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
          protected.addAll(
            (manifest[key] as List).cast<String>().map(
              (path) => '${root.path}/$path',
            ),
          );
        }
        for (final key in ['before', 'intended']) {
          protected.addAll(
            _decode(manifest[key] as String, root).expand((d) => d.pagePaths),
          );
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
    final published = await _readTransactionManifest(root, transactionId);
    if (jsonEncode(published) != jsonEncode(value)) {
      throw const FormatException('Published manifest verification failed.');
    }
    return transactionId;
  }

  // Publish one monotonic revision without overwriting interrupted evidence.
  static Future<void> _advanceTransaction(Directory root, String id, String phase) async {
    final current = await _readTransactionManifest(root, id);
    final nextIndex = _transactionPhases.indexOf(phase);
    if (nextIndex != _transactionPhases.indexOf(current['phase'] as String) + 1) {
      throw StateError('Invalid transaction phase transition.');
    }
    final next = {...current, 'phase': phase, 'revision': (current['revision'] as int) + 1};
    _validateManifest(next, root);
    final bytes = utf8.encode(jsonEncode(next));
    final file = File('${root.path}/$_transactionPrefix$id.json');
    final temp = File('${file.path}.tmp');
    await temp.create(exclusive: true);
    await _checkpoint('revisionTempCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await output.flush();
    } finally {
      await output.close();
    }
    if (!listEquals(bytes, await temp.readAsBytes())) {
      throw const FormatException('Transaction revision readback failed.');
    }
    final readback = await _readTransactionManifest(root, id, temporary: true);
    if (!_compatibleRevisions(current, readback)) {
      throw const FormatException('Conflicting transaction revision.');
    }
    await _checkpoint('revisionRename');
    await temp.rename(file.path);
    if (!listEquals(bytes, await file.readAsBytes())) {
      throw const FormatException('Transaction revision publication failed.');
    }
  }

  // Finish only publications whose production intent and primary state are
  // still unambiguous. Invalid or conflicting evidence is left untouched.
  static Future<void> _recoverInterruptedPublications(Directory root) async {
    final primary = File('${root.path}/$_metadataFileName');
    if (await FileSystemEntity.type(primary.path, followLinks: false) !=
        FileSystemEntityType.file || await primary.length() > _maxManifestBytes ~/ 2) {
      return;
    }
    final primaryBytes = await primary.readAsBytes();
    _decode(utf8.decode(primaryBytes), root);
    var transactions = await _discoverTransactions(root);
    for (final entry in transactions.entries) {
      final temp = File('${root.path}/$_transactionPrefix${entry.key}.json.tmp');
      if (await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.file) continue;
      final next = await _readTransactionManifest(root, entry.key, temporary: true);
      if (next['writer'] != 'production.v1' || next['before'] == next['intended']) continue;
      final phase = _transactionPhases.indexOf(next['phase'] as String);
      final beforeMatches = listEquals(primaryBytes, utf8.encode(next['before'] as String));
      final intendedMatches = listEquals(primaryBytes, utf8.encode(next['intended'] as String));
      if ((!beforeMatches && !intendedMatches) ||
          (intendedMatches && phase < 3) || (beforeMatches && phase == 4)) {
        continue;
      }
      final target = File('${root.path}/$_transactionPrefix${entry.key}.json');
      final type = await FileSystemEntity.type(target.path, followLinks: false);
      if (type == FileSystemEntityType.file) {
        final previous = await _readTransactionManifest(root, entry.key);
        if (!_compatibleRevisions(previous, next) ||
            (next['revision'] as int) != (previous['revision'] as int) + 1 ||
            phase != _transactionPhases.indexOf(previous['phase'] as String) + 1) {
          continue;
        }
      } else if (type != FileSystemEntityType.notFound || phase != 0 || !beforeMatches) {
        continue;
      }
      final bytes = await temp.readAsBytes();
      final output = await temp.open(mode: FileMode.append);
      try { await output.flush(); } finally { await output.close(); }
      if (!listEquals(bytes, await temp.readAsBytes())) throw const FormatException('Transaction recovery readback failed.');
      await _checkpoint('transactionRecoveryRename');
      await temp.rename(target.path);
      if (!listEquals(bytes, await target.readAsBytes())) throw const FormatException('Transaction recovery publication failed.');
    }
    transactions = await _discoverTransactions(root);

    // A candidate temp can be completed only when it is an additive update and
    // every added path is supported by a currently confirmed production intent.
    final candidate = File('${root.path}/$_retirementName');
    final candidateTemp = File('${candidate.path}.tmp');
    if (await FileSystemEntity.type(candidateTemp.path, followLinks: false) == FileSystemEntityType.file &&
        await candidateTemp.length() <= _maxRetirementBytes) {
      final bytes = await candidateTemp.readAsBytes();
      final pending = _decodeRetirementCandidates(bytes);
      final type = await FileSystemEntity.type(candidate.path, followLinks: false);
      Set<String>? current;
      if (type == FileSystemEntityType.notFound) {
        current = <String>{};
      } else if (type == FileSystemEntityType.file && await candidate.length() <= _maxRetirementBytes) {
        current = _decodeRetirementCandidates(await candidate.readAsBytes());
      }
      final matching = transactions.entries.where((entry) => entry.value.any((record) =>
          listEquals(primaryBytes, utf8.encode(record['intended'] as String)))).toList();
      final supported = <String>{};
      if (matching.length == 1 && matching.single.value.length == 1) {
        final record = matching.single.value.single;
        final published = File('${root.path}/$_transactionPrefix${matching.single.key}.json');
        if (record['writer'] == 'production.v1' &&
            await FileSystemEntity.type(published.path, followLinks: false) == FileSystemEntityType.file &&
            await FileSystemEntity.type('${published.path}.tmp', followLinks: false) == FileSystemEntityType.notFound) {
          _validateRetirementAuthority({
            'version': 1, 'manifest': record, 'verifiedPrimary': utf8.decode(primaryBytes),
          }, root);
          supported.addAll((record['retirementPages'] as List).cast<String>());
        }
      }
      if (current != null && supported.isNotEmpty &&
          setEquals(pending, {...current, ...supported})) {
        final output = await candidateTemp.open(mode: FileMode.append);
        try { await output.flush(); } finally { await output.close(); }
        if (!listEquals(bytes, await candidateTemp.readAsBytes())) throw const FormatException('Candidate recovery readback failed.');
        await _checkpoint('candidateRecoveryRename');
        await candidateTemp.rename(candidate.path);
        if (!listEquals(bytes, await candidate.readAsBytes())) throw const FormatException('Candidate recovery publication failed.');
      }
    }

    // Authority publication can finish only against the exact published
    // production manifest, confirmed primary and registered candidate store.
    final pattern = RegExp(r'^retirement-authority\.v1\.([0-9a-f]{32})\.json\.tmp$');
    await for (final entity in root.list(followLinks: false)) {
      final match = pattern.firstMatch(_fileName(entity.path));
      if (match == null || await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file ||
          await File(entity.path).length() > _maxManifestBytes) {
        continue;
      }
      final bytes = await File(entity.path).readAsBytes();
      final value = jsonDecode(utf8.decode(bytes));
      if (value is! Map<String, dynamic>) continue;
      _validateRetirementAuthority(value, root);
      final record = value['manifest'] as Map<String, dynamic>;
      final id = match.group(1)!;
      if (record['id'] != id || !listEquals(primaryBytes, utf8.encode(value['verifiedPrimary'] as String))) continue;
      final manifestFile = File('${root.path}/$_transactionPrefix$id.json');
      if (await FileSystemEntity.type(manifestFile.path, followLinks: false) != FileSystemEntityType.file ||
          await FileSystemEntity.type('${manifestFile.path}.tmp', followLinks: false) != FileSystemEntityType.notFound) {
        continue;
      }
      final manifest = await _readTransactionManifest(root, id);
      if (jsonEncode(manifest) != jsonEncode(record)) continue;
      final candidates = await _readRetirementCandidates(root);
      if (!candidates.containsAll((record['retirementPages'] as List).cast<String>())) continue;
      final target = File('${root.path}/$_authorityPrefix$id.json');
      if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.notFound) continue;
      final temp = File(entity.path);
      final output = await temp.open(mode: FileMode.append);
      try { await output.flush(); } finally { await output.close(); }
      if (!listEquals(bytes, await temp.readAsBytes())) throw const FormatException('Authority recovery readback failed.');
      await _checkpoint('authorityRecoveryRename');
      await temp.rename(target.path);
      if (!listEquals(bytes, await target.readAsBytes())) throw const FormatException('Authority recovery publication failed.');
    }
  }

  static Future<void> _beforeMetadataMutation(Directory root) async {
    try {
      await _recoverInterruptedPublications(root);
    } on FormatException {
      // Existing diagnostics and reconciliation preserve ambiguous evidence.
    } on FileSystemException {
      // Leave interrupted evidence for the next retry.
    }
    await _reconcileTransactions(root);
    // Do not obscure proof of a commit that could not yet be reconciled.
    final transactions = await _discoverTransactions(root);
    final primary = File('${root.path}/$_metadataFileName');
    if (await FileSystemEntity.type(primary.path, followLinks: false) != FileSystemEntityType.file) return;
    final bytes = await primary.readAsBytes();
    for (final revisions in transactions.values) {
      for (final record in revisions) {
        if (_transactionPhases.indexOf(record['phase'] as String) >= 3 &&
            listEquals(bytes, utf8.encode(record['intended'] as String))) {
          throw StateError('Recovery required before changing committed metadata.');
        }
      }
    }
  }

  static Future<void> _commitTransactionMetadata(
    Directory root, String id, List<ScannedDocument> documents,
  ) async {
    final intended = _encode(documents);
    try {
      await _saveMetadata(root, documents);
    } catch (error, stack) {
      List<int> actual;
      try {
        actual = await File('${root.path}/$_metadataFileName').readAsBytes();
      } catch (_) {
        throw StateError('Metadata commit outcome is indeterminate; recovery required.');
      }
      if (!listEquals(actual, utf8.encode(intended))) {
        Error.throwWithStackTrace(error, stack);
      }
    }
    await _finishTransaction(root, id, intended);
  }

  static Future<void> _finishTransaction(Directory root, String id, String intended) async {
    final primary = File('${root.path}/$_metadataFileName');
    List<int> primaryBytes;
    try {
      primaryBytes = await primary.readAsBytes();
    } catch (_) {
      throw StateError('Metadata commit outcome is indeterminate; recovery required.');
    }
    if (!listEquals(primaryBytes, utf8.encode(intended))) {
      throw StateError('Metadata commit could not be verified; recovery required.');
    }
    // The primary is confirmed. Subsequent bookkeeping must not turn a saved
    // document into an apparent failed save; retained evidence allows retry.
    try {
      await _advanceTransaction(root, id, 'committed');
      await _reconcileTransactions(root);
    } catch (_) {
      // Retain evidence for reconciliation.

    }
  }

  /// Test access to manifest publication.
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
    if (value is! Map ||
        value.length != 2 ||
        value['version'] != 1 ||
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
    final bytes = utf8.encode(
      jsonEncode({'version': 1, 'paths': next.toList()..sort()}),
    );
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

  // Each record preserves the confirmed transaction and exact primary bytes.
  // Path-only v1 candidates are never used to construct these records.
  static const _authorityPrefix = 'retirement-authority.v1.';

  static void _validateRetirementAuthority(Map<String, dynamic> value, Directory root) {
    if (value.length != 3 || value['version'] != 1 ||
        value['manifest'] is! Map<String, dynamic> || value['verifiedPrimary'] is! String) {
      throw const FormatException('Invalid retirement authority.');
    }
    final manifest = value['manifest'] as Map<String, dynamic>;
    _validateManifest(manifest, root);
    if (manifest['writer'] != 'production.v1' ||
        !const ['replace', 'delete'].contains(manifest['operation']) ||
        _transactionPhases.indexOf(manifest['phase'] as String) < 3 ||
        manifest['before'] == manifest['intended'] ||
        value['verifiedPrimary'] != manifest['intended']) {
      throw const FormatException('Invalid retirement authority evidence.');
    }
    final before = _decode(manifest['before'] as String, root);
    final intended = _decode(manifest['intended'] as String, root);
    final id = manifest['documentId'] as String;
    final oldDocs = before.where((d) => d.id == id).toList();
    final newDocs = intended.where((d) => d.id == id).toList();
    if (oldDocs.length != 1 ||
        (manifest['operation'] == 'delete' ? newDocs.isNotEmpty : newDocs.length != 1)) {
      throw const FormatException('Invalid retirement authority document.');
    }
    final afterPaths = intended.expand((d) => d.pagePaths).toSet();
    final expected = oldDocs.single.pagePaths.where((p) => !afterPaths.contains(p))
        .map((p) => '$id/${_fileName(p)}').toSet();
    if (expected.isEmpty || !setEquals(expected, (manifest['retirementPages'] as List).cast<String>().toSet())) {
      throw const FormatException('Invalid retirement authority paths.');
    }
  }

  static Future<Map<String, Map<String, dynamic>>> _checkRetirementAuthorities(Directory root) async {
    final records = <String, Map<String, dynamic>>{};
    final pattern = RegExp(r'^retirement-authority\.v1\.([0-9a-f]{32})\.json$');
    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      if (!name.startsWith('retirement-authority.')) continue;
      final match = pattern.firstMatch(name);
      if (match == null || await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file ||
          await File(entity.path).length() > _maxManifestBytes) {
        throw const FormatException('Interrupted or invalid retirement authority.');
      }
      final value = jsonDecode(await File(entity.path).readAsString());
      if (value is! Map<String, dynamic>) throw const FormatException('Invalid retirement authority.');
      _validateRetirementAuthority(value, root);
      if ((value['manifest'] as Map)['id'] != match.group(1)) {
        throw const FormatException('Retirement authority identity mismatch.');
      }
      records[entity.path] = value;
    }
    return records;
  }

  static Future<void> _publishRetirementAuthority(
      Directory root, Map<String, dynamic> manifest, List<int> primaryBytes) async {
    final value = <String, dynamic>{
      'version': 1, 'manifest': manifest, 'verifiedPrimary': utf8.decode(primaryBytes),
    };
    _validateRetirementAuthority(value, root);
    final bytes = utf8.encode(jsonEncode(value));
    if (bytes.length > _maxManifestBytes) throw const FormatException('Retirement authority too large.');
    final target = File('${root.path}/$_authorityPrefix${manifest['id']}.json');
    final temp = File('${target.path}.tmp');
    if (await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.notFound) {
      throw const FormatException('Interrupted retirement authority publication.');
    }
    final type = await FileSystemEntity.type(target.path, followLinks: false);
    if (type != FileSystemEntityType.notFound) {
      if (type != FileSystemEntityType.file || !listEquals(await target.readAsBytes(), bytes)) {
        throw const FormatException('Conflicting retirement authority.');
      }
      return;
    }
    await temp.create(exclusive: true);
    await _checkpoint('authorityTempCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await _checkpoint('authorityWritten');
      await output.flush();
    } finally {
      await output.close();
    }
    if (!listEquals(bytes, await temp.readAsBytes())) {
      throw const FormatException('Retirement authority readback failed.');
    }
    await _checkpoint('authorityRename');
    await temp.rename(target.path);
    if (!listEquals(bytes, await target.readAsBytes())) {
      throw const FormatException('Retirement authority publication failed.');
    }
  }

  // Reconciliation transfers proven retirement intent into bookkeeping.
  // Only redundant completed evidence is retired; no pages are deleted.
  static Future<List<String>> _reconcileTransactions(Directory root) async {
    final diagnostics = <String>[];
    try {
      final transactions = await _discoverTransactions(root);
      await _checkRetirementAuthorities(root);
      if (transactions.isEmpty) return diagnostics;
      final legacy = await _inspectLegacyJournals(root);
      if (legacy.deferCollection) {
        return [
          'Recovery required: uncertain legacy journal evidence.',
          ...legacy.reasons,
        ];
      }
      await _protectedPages(root);
      final primary = File('${root.path}/$_metadataFileName');
      if (await FileSystemEntity.type(primary.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await primary.length() > _maxManifestBytes ~/ 2) {
        return [
          'Recovery required: primary metadata is missing or unreadable.',
        ];
      }
      final primaryBytes = await primary.readAsBytes();
      final additions = <String>{};
      final completed = <MapEntry<String, Map<String, dynamic>>>[];
      final matching = transactions.values
          .where(
            (revisions) => listEquals(
              primaryBytes,
              utf8.encode(revisions.first['intended'] as String),
            ),
          )
          .length;
      for (final entry in transactions.entries) {
        final revisions = entry.value.toList()
          ..sort(
            (a, b) => (a['revision'] as int).compareTo(b['revision'] as int),
          );
        final record = revisions.last;
        final published = File(
          '${root.path}/$_transactionPrefix${entry.key}.json',
        );
        if (await FileSystemEntity.type(published.path, followLinks: false) !=
            FileSystemEntityType.file) {
          diagnostics.add(
            '${entry.key}: pending unpublished transaction evidence.',
          );
          continue;
        }
        final before = record['before'] as String;
        final intended = record['intended'] as String;
        final phase = _transactionPhases.indexOf(record['phase'] as String);
        if (before == intended ||
            !listEquals(primaryBytes, utf8.encode(intended)) ||
            phase < 3) {
          diagnostics.add(
            '${entry.key}: pending or uncertain commit; evidence retained.',
          );
          continue;
        }
        if (matching != 1) {
          diagnostics.add(
            '${entry.key}: recovery required; multiple transactions match primary metadata.',
          );
          continue;
        }
        final beforePaths = _decode(
          before,
          root,
        ).expand((d) => d.pagePaths).toSet();
        final intendedPaths = _decode(
          intended,
          root,
        ).expand((d) => d.pagePaths).toSet();
        final retired = (record['retirementPages'] as List).cast<String>();
        final planned = (record['plannedPages'] as List).cast<String>();
        var complete = true;
        for (final path in planned) {
          final parent = '${root.path}/${path.split('/').first}';
          final file = File('${root.path}/$path');
          if (await FileSystemEntity.type(parent, followLinks: false) !=
                  FileSystemEntityType.directory ||
              await FileSystemEntity.type(file.path, followLinks: false) !=
                  FileSystemEntityType.file ||
              await file.length() == 0) {
            complete = false;
            break;
          }
        }
        if (!complete) {
          diagnostics.add(
            '${entry.key}: recovery required; staged page is missing or empty.',
          );
          continue;
        }
        if (retired.any(
              (p) =>
                  !beforePaths.contains('${root.path}/$p') ||
                  intendedPaths.contains('${root.path}/$p'),
            ) ||
            planned.any(
              (p) =>
                  !intendedPaths.contains('${root.path}/$p') ||
                  beforePaths.contains('${root.path}/$p'),
            )) {
          diagnostics.add(
            '${entry.key}: recovery required; transaction intent conflicts with metadata.',
          );
          continue;
        }
        additions.addAll(retired);
        if (record['writer'] == 'production.v1' && revisions.length == 1 &&
            await FileSystemEntity.type('${published.path}.tmp', followLinks: false) == FileSystemEntityType.notFound) {
          completed.add(MapEntry(entry.key, record));
        }
        diagnostics.add(
          '${entry.key}: commit confirmed; retirement intent retained.',
        );
      }
      if (additions.isNotEmpty) {
        await _changeRetirementCandidates(
          root,
          add: additions,
          remove: const [],
        );
      }
      if (completed.isNotEmpty) {
        final stored = await _readRetirementCandidates(root);
        if (!stored.containsAll(additions)) {
          throw const FormatException('Retirement transfer could not be verified.');
        }
        for (final entry in completed) {
          // The intended snapshot must still be the exact primary. The prior
          // snapshot is normally the backup; when a degraded primary caused
          // the healthy backup to be retained, preserve that distinct evidence.
          if (!listEquals(await primary.readAsBytes(),
              utf8.encode(entry.value['intended'] as String))) {
            diagnostics.add('${entry.key}: snapshot evidence retained.');
            continue;
          }
          final beforeBytes = utf8.encode(entry.value['before'] as String);
          final backup = File('${root.path}/$_metadataBackupFileName');
          final hasBackup = await FileSystemEntity.type(backup.path, followLinks: false) ==
                  FileSystemEntityType.file &&
              listEquals(await backup.readAsBytes(), beforeBytes);
          if (!hasBackup) {
            var number = DateTime.now().microsecondsSinceEpoch;
            var archive = File('${root.path}/documents.recovery.$number.json');
            while (await FileSystemEntity.type(archive.path, followLinks: false) !=
                FileSystemEntityType.notFound) {
              archive = File('${root.path}/documents.recovery.${++number}.json');
            }
            await archive.create(exclusive: true);
            final output = await archive.open(mode: FileMode.write);
            try {
              await output.writeFrom(beforeBytes);
              await output.flush();
            } finally {
              await output.close();
            }
            if (!listEquals(beforeBytes, await archive.readAsBytes())) {
              throw const FormatException('Transaction snapshot transfer failed.');
            }
          }
          if ((entry.value['retirementPages'] as List).isNotEmpty) {
            await _publishRetirementAuthority(root, entry.value, await primary.readAsBytes());
          }
          await _checkpoint('manifestRetire');
          await File('${root.path}/$_transactionPrefix${entry.key}.json').delete();
        }
      }
    } on FormatException catch (error) {
      diagnostics.add('Recovery required: $error');
    } on FileSystemException catch (error) {
      diagnostics.add('Recovery required: $error');
    }
    return diagnostics;
  }

  @visibleForTesting
  static Future<List<String>> reconcileTransactionsForTesting() =>
      _serialized(() async {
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
  static Future<void> _preserveInterruptedTemp(
    File temp,
    Directory root,
  ) async {
    if (await FileSystemEntity.type(temp.path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      return;
    }
    if (await FileSystemEntity.type(temp.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FileSystemException(
        'Temporary snapshot is not a regular file.',
        temp.path,
      );
    }
    var id = DateTime.now().microsecondsSinceEpoch;
    var archive = File('${root.path}/documents.recovery.$id.json');
    while (await FileSystemEntity.type(archive.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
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
    final initialEmpty =
        target.path == '${root.path}/$_metadataTempFileName' &&
        contents == '[]' &&
        await _canInitialize(root);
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

  // Compare independent reads in fixed-size blocks after the staged file has
  // been flushed and closed. The source stat is checked across both copying
  // and verification so an ordinary source change cannot be silently accepted.
  static bool _sameSourceStat(FileStat before, FileStat after) =>
      before.type == FileSystemEntityType.file &&
      after.type == FileSystemEntityType.file &&
      before.size == after.size &&
      before.modified == after.modified &&
      before.changed == after.changed;

  static Future<void> _verifyStagedCopy(
    File source,
    File destination,
    FileStat before,
  ) async {
    if (!_sameSourceStat(before, await source.stat())) {
      throw const FormatException('Source page changed during staging.');
    }
    await _checkpoint('pageVerification');
    final original = await source.open(mode: FileMode.read);
    RandomAccessFile? staged;
    try {
      staged = await destination.open(mode: FileMode.read);
      var total = 0;
      while (true) {
        await _checkpoint('pageVerificationChunk');
        final left = await original.read(64 * 1024);
        final right = await staged.read(64 * 1024);
        if (!listEquals(left, right)) {
          throw const FormatException('Page copy verification failed.');
        }
        total += left.length;
        if (left.isEmpty) break;
      }
      if (total != before.size || !_sameSourceStat(before, await source.stat())) {
        throw const FormatException('Source page changed during staging.');
      }
    } finally {
      try {
        await original.close();
      } finally {
        await staged?.close();
      }
    }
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
    final sourceStats = <FileStat>[];
    for (var i = 0; i < sources.length; i++) {
      final source = File(sources[i]);
      final sourceStat = await source.stat();
      if (sourceStat.type != FileSystemEntityType.file || sourceStat.size == 0) {
        throw const FormatException('Source page is missing or empty.');
      }
      if (sourceStat.size > _maxEncodedImageBytes) {
        throw ImageValidationException(ImageValidationStatus.resourceLimited);
      }
      final destination = File(
        '${directory.path}/${prefix}_${i + 1}${_getFileExtension(source.path)}',
      );
      if (await destination.exists()) {
        throw StateError('Page filename already exists.');
      }
      await _checkpoint('pageCopy');
      // Flush the new page before publishing metadata that references it.
      final sink = await destination.open(mode: FileMode.write);
      try {
        var copied = 0;
        await for (final chunk in source.openRead()) {
          copied += chunk.length;
          if (copied > _maxEncodedImageBytes) {
            throw ImageValidationException(ImageValidationStatus.resourceLimited);
          }
          await sink.writeFrom(chunk);
          await _checkpoint('pageCopyChunk');
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      await _checkpoint('pageCopyFlushed');
      sourceStats.add(sourceStat);
      paths.add(destination.path);
    }
    for (var i = 0; i < sources.length; i++) {
      await _verifyStagedCopy(File(sources[i]), File(paths[i]), sourceStats[i]);
      final status = await compute(_stagedPayloadPreflight, paths[i]);
      if (status != null && status != ImageValidationStatus.unsupported) {
        throw ImageValidationException(status);
      }
    }
    return paths;
  }

  /// Read-only, queue-coordinated point-in-time diagnostic. Never deletes files
  /// and never substitutes for validation at the time of any future deletion.
  static Future<ScannerCleanupEligibility> inspectScannerCleanupEligibility(ScannerSession session) =>
      _serialized(() async {
    try {
      if (!Platform.isIOS && _testRoot == null) throw const FormatException('iOS only.');
      if (session.isPartialRecovery || ScannerOperationGuard.active ||
          ScannerSessionLeaseRegistry.protectedIdentities.contains(session.identity)) {
        throw const FormatException('Scanner session is active or incomplete.');
      }
      final root = await _getDocumentsFolder();
      final canonicalRoot = await root.resolveSymbolicLinks();
      if (await FileSystemEntity.type(root.path, followLinks: false) != FileSystemEntityType.directory) {
        throw const FormatException('Invalid storage root.');
      }
      final verified = await session.revalidate();
      if (verified.identity != session.identity || !listEquals(verified.originalPaths, session.originalPaths)) {
        throw const FormatException('Session changed.');
      }
      final primary = File('${root.path}/$_metadataFileName');
      if (await FileSystemEntity.type(primary.path, followLinks: false) != FileSystemEntityType.file ||
          await primary.length() > _maxManifestBytes ~/ 2) { throw const FormatException('Invalid primary.'); }
      final primaryIdentity = await _scannerFileIdentity(primary.path);
      final primaryBytes = await primary.readAsBytes();
      final documents = _decode(utf8.decode(primaryBytes), root);
      if ((await _unhealthy(documents)).isNotEmpty) throw const FormatException('Unhealthy primary pages.');
      final active = documents.expand((d) => d.pagePaths).toSet();
      final protected = await _protectedPages(root);
      await _readRetirementCandidates(root);
      await _checkRetirementAuthorities(root);
      final legacy = await _inspectLegacyJournals(root);
      if (legacy.deferCollection || legacy.reasons.isNotEmpty) throw const FormatException('Unresolved legacy evidence.');
      // Interrupted transactions or metadata updates cannot establish a healthy
      // ownership snapshot, even when their syntax happens to be valid.
      await for (final entity in root.list(followLinks: false)) {
        final name = _fileName(entity.path);
        if (name.startsWith('transaction.') || name == 'documents.json.tmp' || name == 'documents.json.bak.tmp') {
          throw const FormatException('Interrupted storage evidence.');
        }
        if (name == _metadataBackupFileName || RegExp(r'^documents\.recovery\.[0-9]+\.json$').hasMatch(name)) {
          final recovery = _decode(await File(entity.path).readAsString(), root);
          if ((await _unhealthy(recovery)).isNotEmpty) throw const FormatException('Unhealthy recovery pages.');
        }
      }
      final primaryHash = sha256.convert(primaryBytes).toString();
      final candidates = <Map<String, String>>[];
      final receiptSnapshots = <String, String>{};
      await for (final entity in root.list(followLinks: false)) {
        final name = _fileName(entity.path);
        if (!name.startsWith('scanner-receipt.')) continue;
        final match = RegExp(r'^scanner-receipt\.v1\.([0-9a-f]{32})\.json$').firstMatch(name);
        if (match == null || await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file ||
            await File(entity.path).length() > _maxManifestBytes) { throw const FormatException('Invalid receipt evidence.'); }
        final receiptIdentity = await _scannerFileIdentity(entity.path);
        final receiptContents = await File(entity.path).readAsString();
        receiptSnapshots[entity.path] = receiptContents;
        if (receiptIdentity != await _scannerFileIdentity(entity.path)) throw const FormatException('Receipt changed.');
        final data = jsonDecode(receiptContents);
        if (jsonEncode(data) != receiptContents) throw const FormatException('Noncanonical receipt.');
        if (data is! Map || data.length != 4 || data['version'] is! int || data['version'] != 1 ||
            data['transactionId'] != match.group(1) || data['primarySha256'] is! String ||
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(data['primarySha256']) || data['entries'] is! List) {
          throw const FormatException('Malformed receipt.');
        }
        final entries = data['entries'] as List;
        if (entries.isEmpty || entries.any((entry) => entry is! Map || entry.length != 5 ||
            entry['sessionId'] is! String || entry['source'] is! String || entry['destination'] is! String ||
            entry['bytes'] is! int || entry['bytes'] < 0 || entry['sha256'] is! String ||
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(entry['sha256']))) {
          throw const FormatException('Malformed receipt entries.');
        }
        final relevant = entries.where((e) => e is Map && e['sessionId'] == session.id).toList();
        if (relevant.isEmpty) continue;
        if (data['primarySha256'] != primaryHash || relevant.length != entries.length ||
            relevant.length != session.originalPaths.length) { throw const FormatException('Stale or incomplete receipt.'); }
        final mapping = <String, String>{};
        final destinations = <String>{};
        for (final entry in relevant) {
          if (entry is! Map || entry.length != 5 || entry['source'] is! String || entry['destination'] is! String ||
              entry['bytes'] is! int || entry['bytes'] < 0 || entry['sha256'] is! String ||
              !RegExp(r'^[0-9a-f]{64}$').hasMatch(entry['sha256'])) { throw const FormatException('Malformed receipt entry.'); }
          final source = '${session.identity}/${entry['source']}';
          // Compare names against the verified originals; do not trust receipt paths.
          final matches = session.originalPaths.where((x) => _fileName(x) == entry['source']).toList();
          final parts = (entry['destination'] as String).split('/');
          if (matches.length != 1 || parts.length != 2 || !parts.every(_safeComponent)) throw const FormatException('Unsafe receipt path.');
          final destination = '${root.path}/${parts[0]}/${parts[1]}';
          if (!destinations.add(destination) || mapping.containsKey(matches.single) ||
              !active.contains(destination) || !protected.contains(destination) ||
              await FileSystemEntity.type('${root.path}/${parts[0]}', followLinks: false) != FileSystemEntityType.directory ||
              await Directory('${root.path}/${parts[0]}').resolveSymbolicLinks() != '$canonicalRoot/${parts[0]}') {
            throw const FormatException('Unsafe or unprotected destination.');
          }
          final original = File(source), target = File(destination);
          final sourceIdentity = await _scannerFileIdentity(original.path);
          final targetIdentity = await _scannerFileIdentity(target.path);
          if (sourceIdentity == targetIdentity || await original.length() != entry['bytes'] || await target.length() != entry['bytes'] ||
              await _scannerEvidenceHash(original) != entry['sha256'] || await _scannerEvidenceHash(target) != entry['sha256'] ||
              sourceIdentity != await _scannerFileIdentity(original.path) || targetIdentity != await _scannerFileIdentity(target.path)) {
            throw const FormatException('Scanner bytes or file identity changed.');
          }
          mapping[matches.single] = destination;
        }
        if (mapping.length != session.originalPaths.length) throw const FormatException('Incomplete receipt.');
        candidates.add(mapping);
      }
      if (candidates.length != 1 || !listEquals(primaryBytes, await primary.readAsBytes())) {
        throw const FormatException('Missing, conflicting or changed receipt.');
      }
      final intent = _scannerCleanupIntentFile(root, session);
      if (await FileSystemEntity.type('${intent.path}.tmp', followLinks: false) != FileSystemEntityType.notFound) {
        throw const FormatException('Interrupted cleanup intent.');
      }
      final intentType = await FileSystemEntity.type(intent.path, followLinks: false);
      if (intentType != FileSystemEntityType.notFound) {
        if (intentType != FileSystemEntityType.file || await intent.length() > _maxManifestBytes) {
          throw const FormatException('Invalid cleanup intent.');
        }
        final evidence = await _scannerCleanupEvidence(root, session, candidates.single);
        if (!listEquals(await intent.readAsBytes(), utf8.encode(jsonEncode(evidence)))) {
          throw const FormatException('Conflicting cleanup intent.');
        }
      }
      for (final receipt in receiptSnapshots.entries) {
        if (await File(receipt.key).readAsString() != receipt.value) throw const FormatException('Receipt changed.');
      }
      if (primaryIdentity != await _scannerFileIdentity(primary.path) ||
          !listEquals(primaryBytes, await primary.readAsBytes())) { throw const FormatException('Primary changed.'); }
      await session.revalidate();
      return ScannerCleanupEligibility._(true, 'Eligible at inspection time.', Map.unmodifiable(candidates.single));
    } catch (error) {
      return ScannerCleanupEligibility._(false, error.toString(), const {});
    }
  });

  static const _scannerIdentityChannel = MethodChannel('document_scanner/file_identity');
  static Future<String> _scannerFileIdentity(String path) async {
    final value = await _scannerIdentityChannel.invokeMapMethod<String, dynamic>('identity', path);
    if (value == null || value['device'] is! int || value['inode'] is! String ||
        !RegExp(r'^[0-9]+$').hasMatch(value['inode']) || value['links'] != 1) {
      throw const FormatException('File identity or hard-link count unavailable.');
    }
    return '${value['device']}:${value['inode']}';
  }

  /// Publishes evidence only. This does not authorize or perform deletion.
  /// All original pages must have a distinct, committed destination.
  static Future<void> publishScannerCleanupIntent({
    required ScannerSession session,
    required Map<String, String> destinations,
  }) => _serialized(() async {
    if (!Platform.isIOS && _testRoot == null) {
      throw UnsupportedError('Scanner cleanup intents require iOS.');
    }
    if (ScannerOperationGuard.active ||
        ScannerSessionLeaseRegistry.protectedIdentities.contains(session.identity)) {
      throw StateError('Scanner session is in use.');
    }
    final root = await _getDocumentsFolder();
    final intent = await _scannerCleanupEvidence(root, session, destinations);
    final target = _scannerCleanupIntentFile(root, session);
    final temp = File('${target.path}.tmp');
    if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.notFound ||
        await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.notFound) {
      throw const FormatException('Conflicting scanner cleanup intent.');
    }
    final bytes = utf8.encode(jsonEncode(intent));
    await temp.create(exclusive: true);
    await _checkpoint('scannerIntentCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await output.flush();
    } finally {
      await output.close();
    }
    await _checkpoint('scannerIntentFlushed');
    if (!listEquals(bytes, await temp.readAsBytes())) {
      throw const FormatException('Scanner intent temporary readback failed.');
    }
    final rechecked = await _scannerCleanupEvidence(root, session, destinations);
    if (!listEquals(bytes, utf8.encode(jsonEncode(rechecked)))) {
      throw const FormatException('Scanner evidence changed.');
    }
    await _checkpoint('scannerIntentPublish');
    if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.notFound) {
      throw const FormatException('Conflicting scanner cleanup intent.');
    }
    await temp.rename(target.path);
    if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.file ||
        !listEquals(bytes, await target.readAsBytes())) {
      throw const FormatException('Scanner intent publication readback failed.');
    }
  });

  /// Verifies the complete on-disk record against current evidence. A changed
  /// primary, manifest, source or destination invalidates it conservatively.
  static Future<void> verifyScannerCleanupIntent({
    required ScannerSession session,
    required Map<String, String> destinations,
  }) => _serialized(() async {
    if (!Platform.isIOS && _testRoot == null) {
      throw UnsupportedError('Scanner cleanup intents require iOS.');
    }
    if (ScannerOperationGuard.active ||
        ScannerSessionLeaseRegistry.protectedIdentities.contains(session.identity)) {
      throw StateError('Scanner session is in use.');
    }
    final root = await _getDocumentsFolder();
    final target = _scannerCleanupIntentFile(root, session);
    final temp = File('${target.path}.tmp');
    if (await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.notFound ||
        await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.file ||
        await target.length() > 1024 * 1024) {
      throw const FormatException('Missing or conflicting scanner intent.');
    }
    final bytes = await target.readAsBytes();
    final expected = await _scannerCleanupEvidence(root, session, destinations);
    // Canonical bytes enforce the exact version, fields, entries and ordering,
    // including rejection of duplicate JSON keys and substituted records.
    if (!listEquals(bytes, utf8.encode(jsonEncode(expected)))) {
      throw const FormatException('Invalid or substituted scanner intent.');
    }
  });

  static File _scannerCleanupIntentFile(Directory root, ScannerSession session) {
    final identityHash = sha256.convert(utf8.encode(session.identity));
    return File('${root.path}/scanner-cleanup-intent.v1.$identityHash.json');
  }

  static Future<Map<String, Object>> _scannerCleanupEvidence(
      Directory root, ScannerSession session, Map<String, String> destinations) async {
    if (session.isPartialRecovery) throw const FormatException('Partial recovery is not cleanup evidence.');
    final verified = await session.revalidate();
    if (verified.identity != session.identity || verified.id != session.id ||
        !listEquals(verified.originalPaths, session.originalPaths) ||
        destinations.length != session.originalPaths.length ||
        !destinations.keys.toSet().containsAll(session.originalPaths) ||
        destinations.values.toSet().length != destinations.length) {
      throw const FormatException('Incomplete scanner cleanup evidence.');
    }
    final primary = File('${root.path}/$_metadataFileName');
    if (await FileSystemEntity.type(primary.path, followLinks: false) != FileSystemEntityType.file ||
        await primary.length() > _maxManifestBytes ~/ 2) {
      throw const FormatException('Invalid primary metadata.');
    }
    final primaryBytes = await primary.readAsBytes();
    final active = _decode(utf8.decode(primaryBytes), root).expand((d) => d.pagePaths).toSet();
    final manifest = File('${verified.identity}/manifest.json');
    final manifestHash = await _scannerEvidenceHash(manifest);
    final entries = <Map<String, Object>>[];
    for (final sourcePath in verified.originalPaths) {
      final destination = destinations[sourcePath]!;
      if (!active.contains(destination)) throw const FormatException('Destination is not committed.');
      final relative = destination.substring(root.path.length + 1);
      final parts = relative.split('/');
      if (parts.length != 2 || parts.any((part) => !_safeComponent(part)) ||
          destination != '${root.path}/$relative' ||
          await FileSystemEntity.type('${root.path}/${parts.first}', followLinks: false) != FileSystemEntityType.directory) {
        throw const FormatException('Invalid destination path.');
      }
      final source = File(sourcePath), target = File(destination);
      final sourceStat = await source.stat(), targetStat = await target.stat();
      final sourceHash = await _scannerEvidenceHash(source);
      final targetHash = await _scannerEvidenceHash(target);
      if (sourceStat.size != targetStat.size || sourceHash != targetHash ||
          !_sameSourceStat(sourceStat, await source.stat()) ||
          !_sameSourceStat(targetStat, await target.stat())) {
        throw const FormatException('Scanner destination differs.');
      }
      entries.add({'original': _fileName(sourcePath), 'destination': relative,
        'bytes': sourceStat.size, 'sha256': sourceHash});
    }
    await session.revalidate();
    if (!listEquals(primaryBytes, await primary.readAsBytes()) ||
        manifestHash != await _scannerEvidenceHash(manifest)) {
      throw const FormatException('Scanner evidence changed.');
    }
    return {'version': 1, 'sessionId': verified.id, 'sessionIdentity': verified.identity,
      'manifestSha256': manifestHash, 'primarySha256': sha256.convert(primaryBytes).toString(),
      'entries': entries};
  }

  static Future<String> _scannerEvidenceHash(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) != FileSystemEntityType.file) {
      throw const FormatException('Evidence is not a regular file.');
    }
    final before = await file.stat();
    final hash = (await sha256.bind(file.openRead()).first).toString();
    if (await FileSystemEntity.type(file.path, followLinks: false) != FileSystemEntityType.file ||
        !_sameSourceStat(before, await file.stat())) {
      throw const FormatException('Evidence changed.');
    }
    return hash;
  }

  // Receipts are evidence only; they do not authorize collection. Rechecking
  // after commit binds each entry to the bytes of the committed generation.
  static Future<void> _publishScannerReceipt(
    Directory root, String transaction, List<ScannedDocument> documents,
    List<String> sources, List<String> destinations, List<ScannerSession> sessions,
  ) async {
    if (sessions.isEmpty) return;
    final expectedPrimary = _encode(documents);
    final primary = File('${root.path}/$_metadataFileName');
    if (await primary.readAsString() != expectedPrimary) return;
    final entries = <Map<String, Object>>[];
    for (final session in sessions) {
      if (session.isPartialRecovery) continue;
      final indexes = <int>[
        for (var i = 0; i < sources.length; i++)
          if (session.originalPaths.contains(sources[i])) i,
      ];
      if (indexes.isEmpty) continue;
      final verified = await session.revalidate();
      if (verified.id != session.id || !listEquals(verified.originalPaths, session.originalPaths)) {
        throw const FormatException('Scanner session changed.');
      }
      for (final i in indexes) {
        final source = File(sources[i]);
        final target = File(destinations[i]);
        if (await FileSystemEntity.type(source.path, followLinks: false) != FileSystemEntityType.file ||
            await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.file) {
          throw const FormatException('Scanner receipt source changed.');
        }
        final sourceStat = await source.stat();
        final targetStat = await target.stat();
        await _verifyStagedCopy(source, target, sourceStat);
        final sourceHash = await sha256.bind(source.openRead()).first;
        final targetHash = await sha256.bind(target.openRead()).first;
        if (sourceHash != targetHash || !_sameSourceStat(sourceStat, await source.stat()) ||
            !_sameSourceStat(targetStat, await target.stat())) {
          throw const FormatException('Scanner receipt bytes changed.');
        }
        entries.add({
          'sessionId': session.id,
          'source': _fileName(source.path),
          'destination': '${_fileName(target.parent.path)}/${_fileName(target.path)}',
          'bytes': sourceStat.size,
          'sha256': sourceHash.toString(),
        });
      }
    }
    if (entries.isEmpty) return;
    if (await primary.readAsString() != expectedPrimary) throw StateError('Metadata changed.');
    final bytes = utf8.encode(jsonEncode({
      'version': 1,
      'transactionId': transaction,
      'primarySha256': sha256.convert(utf8.encode(expectedPrimary)).toString(),
      'entries': entries,
    }));
    final target = File('${root.path}/scanner-receipt.v1.$transaction.json');
    final temp = File('${target.path}.tmp');
    if (await FileSystemEntity.type(target.path, followLinks: false) != FileSystemEntityType.notFound ||
        await FileSystemEntity.type(temp.path, followLinks: false) != FileSystemEntityType.notFound) {
      throw const FormatException('Scanner receipt already exists.');
    }
    await temp.create(exclusive: true);
    await _checkpoint('scannerReceiptCreated');
    final output = await temp.open(mode: FileMode.write);
    try {
      await output.writeFrom(bytes);
      await output.flush();
    } finally {
      await output.close();
    }
    if (!listEquals(bytes, await temp.readAsBytes())) throw const FormatException('Receipt readback failed.');
    await _checkpoint('scannerReceiptPublish');
    await temp.rename(target.path);
    if (!listEquals(bytes, await target.readAsBytes())) throw const FormatException('Receipt publication failed.');
  }

  static Future<void> _bestEffortScannerReceipt(
    Directory root, String transaction, List<ScannedDocument> documents,
    List<String> sources, List<String> destinations, List<ScannerSession> sessions,
  ) async {
    try {
      await _publishScannerReceipt(root, transaction, documents, sources, destinations, sessions);
    } catch (_) {
      // A confirmed document save stays successful; original session files and
      // any partial receipt are retained without granting deletion authority.
    }
  }

  static Future<ScannedDocument> saveDocument({
    required String name,
    required List<String> sourceImagePaths,
    List<ScannerSession> scannerSessions = const [],
  }) => _serialized(() async {
    if (sourceImagePaths.isEmpty) {
      throw ArgumentError('A document must contain at least one page.');
    }
    final root = await _getDocumentsFolder();
    await _beforeMetadataMutation(root);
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
    final paths = [
      for (var i = 0; i < sourceImagePaths.length; i++)
        '${directory.path}/page_${i + 1}${_getFileExtension(sourceImagePaths[i])}',
    ];
    final document = ScannedDocument(
      id: id,
      name: name.trim(),
      createdAt: now,
      pagePaths: paths,
    );
    final intended = [document, ...documents];
    final transaction = await _createTransactionManifest(root, {
      'writer': 'production.v1',
      'documentId': id,
      'operation': 'save',
      'phase': 'prepared',
      'revision': 0,
      'before': await File('${root.path}/$_metadataFileName').readAsString(),
      'intended': _encode(intended),
      'plannedPages': paths.map((p) => '$id/${_fileName(p)}').toList(),
      'retirementPages': <String>[],
    });
    await _advanceTransaction(root, transaction, 'copying');
    await directory.create();
    await _copyPages(root, directory, sourceImagePaths, 'page');
    await _verifyPages([document]);
    await _advanceTransaction(root, transaction, 'validated');
    documents.insert(0, document);
    await _advanceTransaction(root, transaction, 'metadata-prepared');
    await _commitTransactionMetadata(root, transaction, documents);
    await _bestEffortScannerReceipt(root, transaction, documents, sourceImagePaths, paths, scannerSessions);
    await _bestEffortCleanup(root);
    return document;
  });

  static Future<ScannedDocument> renameDocument({
    required ScannedDocument document,
    required String newName,
  }) => _serialized(() async {
    final root = await _getDocumentsFolder();
    await _beforeMetadataMutation(root);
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
    List<ScannerSession> scannerSessions = const [],
  }) => _serialized(() async {
    final root = await _getDocumentsFolder();
    await _beforeMetadataMutation(root);
    final documents = await _loadUnlocked(root);
    final index = _findDocument(documents, document.id);
    final current = documents[index];
    final directory = Directory('${root.path}/${current.id}');
    if (sourceImagePaths.isEmpty) {
      throw ArgumentError('A document must contain at least one page.');
    }
    final prefix = 'page_v${DateTime.now().microsecondsSinceEpoch}';
    final paths = [
      for (var i = 0; i < sourceImagePaths.length; i++)
        '${directory.path}/${prefix}_${i + 1}${_getFileExtension(sourceImagePaths[i])}',
    ];
    final updated = ScannedDocument(
      id: current.id,
      name: current.name,
      createdAt: current.createdAt,
      pagePaths: paths,
    );
    final intended = List<ScannedDocument>.of(documents)..[index] = updated;
    final transaction = await _createTransactionManifest(root, {
      'writer': 'production.v1',
      'documentId': current.id,
      'operation': 'replace',
      'phase': 'prepared',
      'revision': 0,
      'before': await File('${root.path}/$_metadataFileName').readAsString(),
      'intended': _encode(intended),
      'plannedPages': paths
          .map((p) => '${current.id}/${_fileName(p)}')
          .toList(),
      'retirementPages': current.pagePaths
          .map((p) => '${current.id}/${_fileName(p)}')
          .toList(),
    });
    await _advanceTransaction(root, transaction, 'copying');
    await directory.create(recursive: true);
    await _copyPages(root, directory, sourceImagePaths, prefix);
    await _verifyPages([updated]);
    await _advanceTransaction(root, transaction, 'validated');
    documents[index] = updated;
    await _advanceTransaction(root, transaction, 'metadata-prepared');
    await _commitTransactionMetadata(root, transaction, documents);
    await _bestEffortScannerReceipt(root, transaction, documents, sourceImagePaths, paths, scannerSessions);
    await _bestEffortCleanup(root);
    return updated;
  });

  static Future<void> deleteDocument(
    ScannedDocument document,
  ) => _serialized(() async {
    final root = await _getDocumentsFolder();
    await _beforeMetadataMutation(root);
    final documents = await _loadUnlocked(root);
    final index = _findDocument(documents, document.id);
    final current = documents[index];
    final before = await File('${root.path}/$_metadataFileName').readAsString();
    documents.removeAt(index);
    final transaction = await _createTransactionManifest(root, {
      'writer': 'production.v1',
      'documentId': current.id,
      'operation': 'delete',
      'phase': 'prepared',
      'revision': 0,
      'before': before,
      'intended': _encode(documents),
      'plannedPages': <String>[],
      'retirementPages': current.pagePaths.map((p) => '${current.id}/${_fileName(p)}').toList(),
    });
    await _advanceTransaction(root, transaction, 'copying');
    await _advanceTransaction(root, transaction, 'validated');
    await _advanceTransaction(root, transaction, 'metadata-prepared');
    await _commitTransactionMetadata(root, transaction, documents);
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

  /// Reports decoder and preflight outcomes without altering stored bytes.
  static Future<Map<String, ImageValidationStatus>> inspectPageValidation() =>
      _serialized(() async {
        final root = await _getDocumentsFolder();
        final result = <String, ImageValidationStatus>{};
        for (final document in await _loadUnlocked(root)) {
          for (final path in document.pagePaths) {
            result[path] = await compute(_pageValidation, path);
          }
        }
        return result;
      });

  static Future<List<String>> _unhealthy(
    List<ScannedDocument> documents,
  ) async {
    final unhealthy = <String>[];
    for (final document in documents) {
      for (final path in document.pagePaths) {
        if (await compute(_pageValidation, path) != ImageValidationStatus.decoded) unhealthy.add(path);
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
    await _beforeMetadataMutation(root);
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
        if (record is! Map ||
            record.length != 3 ||
            record['version'] != 1 ||
            !const [
              'cleanup.json',
              'cleanup.json.tmp',
            ].contains(record['source']) ||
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

  /// Deletes only journal-owned regular files. Unknown files and directories
  /// are preserved. Invalid reference metadata disables all collection.
  static Future<void> collectGarbage() => _serialized(() async {
    await _collectUnlocked(await _getDocumentsFolder());
  });

  /// Uses the same collector and counts only files confirmed absent after it
  /// removed them. An incomplete result can include earlier successful removals.
  static Future<StorageReclamationResult> reclaimStorage() async {
    if (_reclamationRunning) throw StateError('Storage cleanup already running.');
    _reclamationRunning = true;
    final counts = _ReclamationCounts();
    try {
      await _serialized(() async {
        try {
          await _collectUnlocked(await _getDocumentsFolder(), counts: counts);
        } on FormatException {
          counts.incomplete = true;
        } on FileSystemException {
          counts.incomplete = true;
        } catch (_) {
          counts.incomplete = true;
        }
      });
      return StorageReclamationResult(files: counts.files, bytes: counts.bytes, incomplete: counts.incomplete);
    } finally {
      _reclamationRunning = false;
    }
  }

  static Future<void> _bestEffortCleanup(Directory root) async {
    try {
      await _collectUnlocked(root);
    } on FileSystemException {
      // A committed operation remains successful; the durable journal retries.
    } on FormatException {
      // Preserve everything when reference metadata or the journal is damaged.
    }
  }

  static Future<void> _collectUnlocked(Directory root, {_ReclamationCounts? counts}) async {
    if (!await File('${root.path}/$_metadataFileName').exists()) {
      if (await _canInitialize(root)) return;
      throw const FormatException(
        'Missing primary metadata; collection deferred.',
      );
    }
    final protected = await _protectedPages(root);
    // A torn candidate update can contain unresolved ownership evidence.
    // Never collect while either candidate generation is unreadable.
    await _readRetirementCandidates(root);
    final legacy = await _inspectLegacyJournals(root);
    if (legacy.deferCollection) {
      throw const FormatException('Cleanup deferred: uncertain legacy journal evidence.');
    }
    protected.addAll(legacy.protectedPaths.map((p) => '${root.path}/$p'));
    // Read and validate every authority before deleting any page. The v1
    // candidate store is never deletion authority.
    final authorities = await _checkRetirementAuthorities(root);
    final canonicalRoot = await root.resolveSymbolicLinks();
    for (final entry in authorities.entries) {
      final manifest = entry.value['manifest'] as Map<String, dynamic>;
      var complete = true;
      for (final relative in (manifest['retirementPages'] as List).cast<String>()) {
        final parts = relative.split('/');
        final parent = Directory('${root.path}/${parts.first}');
        final path = '${root.path}/$relative';
        if (protected.contains(path)) {
          complete = false;
          continue;
        }
        final parentType = await FileSystemEntity.type(parent.path, followLinks: false);
        if (parentType == FileSystemEntityType.notFound) continue;
        if (parentType != FileSystemEntityType.directory ||
            await parent.resolveSymbolicLinks() != '$canonicalRoot/${parts.first}') {
          complete = false;
          if (counts != null) counts.incomplete = true;
          continue;
        }
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.notFound) continue;
        if (type != FileSystemEntityType.file) {
          complete = false;
          if (counts != null) counts.incomplete = true;
          continue;
        }
        try {
          final size = counts == null ? 0 : await File(path).length();
          await _checkpoint('cleanupDelete');
          await File(path).delete();
          if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.notFound) {
            complete = false;
            if (counts != null) counts.incomplete = true;
          } else if (counts != null) {
            counts.files++;
            counts.bytes += size;
          }
        } on FileSystemException {
          complete = false;
          if (counts != null) counts.incomplete = true;
        }
      }
      if (complete) {
        // If publication or manifest retirement was interrupted, retain the
        // authority so reconciliation cannot mistake absence for completion.
        final id = manifest['id'] as String;
        final tx = '${root.path}/$_transactionPrefix$id.json';
        if (await FileSystemEntity.type(tx, followLinks: false) == FileSystemEntityType.notFound &&
            await FileSystemEntity.type('$tx.tmp', followLinks: false) == FileSystemEntityType.notFound) {
          try {
            final size = counts == null ? 0 : await File(entry.key).length();
            await File(entry.key).delete();
            if (counts != null) {
              if (await FileSystemEntity.type(entry.key, followLinks: false) == FileSystemEntityType.notFound) {
                counts.files++;
                counts.bytes += size;
              } else {
                counts.incomplete = true;
              }
            }
          } on FileSystemException {
            if (counts != null) counts.incomplete = true;
            // Retrying a completed authority is safe.
          }
        }
      }
    }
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
      final legacy = await _inspectLegacyJournals(root);
      if (legacy.deferCollection) return legacy.reasons.join(' ');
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
    if (await FileSystemEntity.type('${root.path}/$_metadataFileName', followLinks: false) != FileSystemEntityType.file) {
      throw const FormatException('Cleanup deferred: primary is not a regular file.');
    }
    protected.addAll((await _loadUnlocked(root)).expand((d) => d.pagePaths));
    protected.addAll(await _transactionProtectedPages(root));
    await for (final entity in root.list(followLinks: false)) {
      final name = _fileName(entity.path);
      if (name.startsWith('documents.recovery.') && !RegExp(r'^documents\.recovery\.[0-9]+\.json$').hasMatch(name)) {
        throw FormatException('Cleanup deferred: unknown recovery evidence in $name.');
      }
      if (name == _metadataBackupFileName ||
          name == _metadataTempFileName ||
          name == '$_metadataBackupFileName.tmp' ||
          RegExp(r'^documents\.recovery\.[0-9]+\.json$').hasMatch(name)) {
        try {
          if (await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file) {
            throw const FormatException('Recovery evidence is not a regular file.');
          }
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
