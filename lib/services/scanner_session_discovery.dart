import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'scanner_session_service.dart';

enum ScannerPageStatus { saved, possiblyUnsaved, uncertain }

class ScannerDiscoveredPage {
  const ScannerDiscoveredPage(this.path, this.status, this.session);
  final String path;
  final ScannerPageStatus status;
  final ScannerSession? session;
}

/// Called inside the document storage queue; no file is changed.
class ScannerSessionDiscovery {
  static Future<Map<String, ScannerDiscoveredPage>> inspect({
    required Directory support,
    required Directory storageRoot,
    required Set<String> active,
    required bool ownershipComplete,
    bool testing = false,
  }) async {
    final result = <String, ScannerDiscoveredPage>{};
    final base = p.join(support.path, 'scanner_sessions', 'v1');
    final parentType = await FileSystemEntity.type(p.join(support.path, 'scanner_sessions'), followLinks: false);
    if (parentType == FileSystemEntityType.notFound) return result;
    if (parentType != FileSystemEntityType.directory) throw const FormatException('Invalid scanner session root.');
    if (await FileSystemEntity.type(base, followLinks: false) == FileSystemEntityType.notFound) return result;
    if (parentType != FileSystemEntityType.directory ||
        await FileSystemEntity.type(base, followLinks: false) != FileSystemEntityType.directory) {
      throw const FormatException('Invalid scanner session root.');
    }
    final valid = <String, ScannerSession>{};
    await for (final entity in Directory(base).list(followLinks: false)) {
      if (await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.directory) continue;
      final paths = <String>[];
      await for (final file in Directory(entity.path).list(followLinks: false)) {
        if (await FileSystemEntity.type(file.path, followLinks: false) == FileSystemEntityType.file &&
            RegExp(r'\.(png|jpg)$').hasMatch(file.path)) {
          paths.add(file.path);
          result[file.path] = ScannerDiscoveredPage(file.path, ScannerPageStatus.uncertain, null);
        }
      }
      try {
        final session = await ScannerSessionService.read(paths, supportDirectory: testing ? support : null);
        valid[session.id] = session;
        for (final path in paths) {
          result[path] = ScannerDiscoveredPage(path, ScannerPageStatus.possiblyUnsaved, session);
        }
      } catch (_) {
        try {
          final session = await ScannerSessionService.readPartial(paths, storageRoot: storageRoot,
              supportDirectory: testing ? support : null);
          for (final path in paths) {
            result[path] = ScannerDiscoveredPage(path, ScannerPageStatus.uncertain, session);
          }
        } catch (_) {
          // Unexplained or malformed partial sessions remain uncertain.
        }
      }
    }
    var receiptUncertain = !ownershipComplete;
    final confirmed = <String>{};
    final uncertainSources = <String>{};
    try {
      final primary = File(p.join(storageRoot.path, 'documents.json'));
      if (await FileSystemEntity.type(primary.path, followLinks: false) != FileSystemEntityType.file) throw const FormatException('Missing primary.');
      final primaryHash = (await sha256.bind(primary.openRead()).first).toString();
      await for (final entity in storageRoot.list(followLinks: false)) {
        final name = p.basename(entity.path);
        if (!name.startsWith('scanner-receipt.')) continue;
        final match = RegExp(r'^scanner-receipt\.v1\.([0-9a-f]{32})\.json$').firstMatch(name);
        if (match == null || await FileSystemEntity.type(entity.path, followLinks: false) != FileSystemEntityType.file || await File(entity.path).length() > 1024 * 1024) {
          receiptUncertain = true; continue;
        }
        try {
          final data = jsonDecode(await File(entity.path).readAsString());
          if (data is! Map || data.length != 4 || data['version'] != 1 || data['transactionId'] != match.group(1) ||
              data['primarySha256'] is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(data['primarySha256']) || data['entries'] is! List) {
            throw const FormatException('Invalid receipt.');
          }
          for (final item in data['entries'] as List) {
            if (item is! Map || item.length != 5 || item['sessionId'] is! String || item['source'] is! String ||
                item['destination'] is! String || item['bytes'] is! int || item['bytes'] < 0 ||
                item['sha256'] is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(item['sha256'])) {
              throw const FormatException('Invalid receipt entry.');
            }
            final parts = (item['destination'] as String).split('/');
            if (parts.length != 2 || parts.any((s) => s.isEmpty || s == '.' || s == '..' || s.contains('\\'))) {
              throw const FormatException('Invalid destination.');
            }
            final session = valid[item['sessionId']];
            if (session == null) continue;
            final source = p.join(p.dirname(session.originalPaths.first), item['source']);
            final destination = p.join(storageRoot.path, parts[0], parts[1]);
            if (!session.originalPaths.contains(source)) {
              throw const FormatException('Invalid source.');
            }
            if (data['primarySha256'] != primaryHash || !active.contains(destination)) {
              uncertainSources.add(source);
              continue;
            }
            if (await FileSystemEntity.type(source, followLinks: false) != FileSystemEntityType.file ||
                await FileSystemEntity.type(destination, followLinks: false) != FileSystemEntityType.file) {
              uncertainSources.add(source);
              continue;
            }
            final sourceStat = await File(source).stat(), destStat = await File(destination).stat();
            if (sourceStat.size != item['bytes'] || destStat.size != item['bytes']) {
              uncertainSources.add(source);
              continue;
            }
            final a = (await sha256.bind(File(source).openRead()).first).toString();
            final b = (await sha256.bind(File(destination).openRead()).first).toString();
            if (a == item['sha256'] && b == a && sourceStat.modified == (await File(source).stat()).modified &&
                destStat.modified == (await File(destination).stat()).modified) {
              confirmed.add(source);
            } else {
              uncertainSources.add(source);
            }
          }
        } catch (_) { receiptUncertain = true; }
      }
    } catch (_) { receiptUncertain = true; }
    for (final entry in result.entries.toList()) {
      final page = entry.value;
      if (page.session == null || page.session!.isPartialRecovery) continue;
      result[entry.key] = ScannerDiscoveredPage(entry.key,
        confirmed.contains(entry.key) ? ScannerPageStatus.saved :
          (receiptUncertain || uncertainSources.contains(entry.key)) ? ScannerPageStatus.uncertain : ScannerPageStatus.possiblyUnsaved, page.session);
    }
    return result;
  }
}
