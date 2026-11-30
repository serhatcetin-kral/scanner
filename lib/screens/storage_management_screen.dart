import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../services/document_storage_service.dart';
import '../services/storage_inventory_service.dart';
import '../services/scanner_session_discovery.dart';
import '../services/scanner_session_service.dart';
import 'scan_review_screen.dart';
import 'scanner_session_route.dart';
import '../utils/storage_size_formatter.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key, this.loadInventory, this.reclaimStorage});

  /// Allows callers to supply an inventory source, including in widget tests.
  final Future<StorageInventory> Function()? loadInventory;
  final Future<StorageReclamationResult> Function()? reclaimStorage;

  @override
  State<StorageManagementScreen> createState() => _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  late Future<StorageInventory> _inventory;
  bool _reclaiming = false;
  bool _cleanupStarted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _inventory = Future.sync(widget.loadInventory ?? StorageInventoryService.inspect);
  }

  void _refresh() => setState(_load);

  Future<void> _freeStorage() async {
    if (_reclaiming) return;
    setState(() => _reclaiming = true);
    final l = AppLocalizations.of(context)!;
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: Text(l.storageFreeConfirmTitle),
        content: Text(l.storageFreeConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.storageFreeConfirm)),
        ],
      ));
      if (confirmed != true || !mounted) return;
      setState(() => _cleanupStarted = true);
      final result = await (widget.reclaimStorage ?? DocumentStorageService.reclaimStorage)();
      if (!mounted) return;
      final message = result.files == 0
          ? (result.incomplete ? l.storageFreeIncomplete : l.storageFreeNone)
          : '${l.storageFreeResult(result.files, formatStorageSize(result.bytes, Localizations.localeOf(context).toString()))}${result.incomplete ? '\n\n${l.storageFreeIncomplete}' : ''}';
      _refresh();
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: Text(l.storageFreeUp), content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.done))],
      ));
    } catch (_) {
      if (!mounted) return;
      _refresh();
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: Text(l.storageFreeUp), content: Text(l.storageFreeError),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.done))],
      ));
    } finally {
      if (mounted) {
        setState(() {
          _reclaiming = false;
          _cleanupStarted = false;
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.storageManagement),
        actions: [IconButton(onPressed: _refresh, tooltip: l10n.storageRefresh, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<StorageInventory>(
        future: _inventory,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(l10n.storageError, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _refresh, child: Text(l10n.storageRetry)),
                ]),
              ),
            );
          }
          final inventory = snapshot.data!;
          final categories = <(String, List<StorageInventoryCategory>)>[
            (l10n.storageSaved, [StorageInventoryCategory.activePage]),
            (l10n.storageRecovery, [StorageInventoryCategory.recoveryPage]),
            (l10n.storageExports, [StorageInventoryCategory.exportedPdf, StorageInventoryCategory.exportedImage]),
            (l10n.storageExtracted, [StorageInventoryCategory.extractedImage]),
            (l10n.storageTemporary, [StorageInventoryCategory.temporary]),
            (l10n.storageTransactions, [StorageInventoryCategory.transaction]),
            (l10n.storageOther, [StorageInventoryCategory.unknown]),
            if (Platform.isIOS || inventory.files.any((file) => file.category == StorageInventoryCategory.scannerSession))
              (l10n.scannerSessions, [StorageInventoryCategory.scannerSession]),
            (l10n.storagePossibleScanner, [StorageInventoryCategory.possibleScannerOutput]),
            (l10n.storageMetadata, [StorageInventoryCategory.metadata]),
            (l10n.storageRecoveryRecords, [StorageInventoryCategory.recoveryRecord]),
            (l10n.storageAppFiles, [StorageInventoryCategory.applicationFile]),
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!inventory.complete) ...[
                Card(
                  color: colors.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l10n.storageIncomplete, style: TextStyle(color: colors.onErrorContainer)),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(l10n.storageTotal, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(formatStorageSize(inventory.totalBytes, Localizations.localeOf(context).toString()), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(l10n.storageScope, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _reclaiming ? null : _freeStorage,
                icon: const Icon(Icons.cleaning_services_outlined),
                label: Text(_cleanupStarted ? l10n.storageFreeWorking : l10n.storageFreeUp),
              ),
              const SizedBox(height: 16),
              if (inventory.files.isEmpty) Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(l10n.storageEmpty),
              ),
              for (final (label, kinds) in categories) Builder(builder: (context) {
                final matching = inventory.files.where((file) => kinds.contains(file.category));
                final count = matching.length;
                final bytes = matching.fold<int>(0, (sum, file) => sum + file.bytes);
                final fraction = inventory.totalBytes == 0 ? 0.0 : bytes / inventory.totalBytes;
                return Card(
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => _StorageCategoryDetails(
                        title: label,
                        files: matching.toList(growable: false),
                        incomplete: !inventory.complete,
                      ),
                    )),
                    child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text('${formatStorageSize(bytes, Localizations.localeOf(context).toString())} · ${l10n.storageFileCount(count)}'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: fraction),
                    ]),
                  ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              Text(l10n.storageRecoveryExplanation, style: Theme.of(context).textTheme.bodyMedium),
            ],
          );
        },
      ),
    );
  }
}

class _StorageCategoryDetails extends StatelessWidget {
  const _StorageCategoryDetails({required this.title, required this.files, required this.incomplete});
  final String title;
  final List<StorageInventoryFile> files;
  final bool incomplete;

  String _reason(AppLocalizations l, StorageInventoryCategory category) => switch (category) {
    StorageInventoryCategory.activePage => l.storageReasonActive,
    StorageInventoryCategory.recoveryPage => l.storageReasonRecovery,
    StorageInventoryCategory.exportedPdf => l.storageReasonExportPdf,
    StorageInventoryCategory.exportedImage => l.storageReasonExportImage,
    StorageInventoryCategory.extractedImage => l.storageReasonExtracted,
    StorageInventoryCategory.temporary => l.storageReasonTemporary,
    StorageInventoryCategory.transaction => l.storageReasonTransaction,
    StorageInventoryCategory.metadata => l.storageReasonMetadata,
    StorageInventoryCategory.recoveryRecord => l.storageReasonRecoveryRecord,
    StorageInventoryCategory.applicationFile => l.storageReasonAppFile,
    StorageInventoryCategory.unknown => l.storageReasonUnknown,
    StorageInventoryCategory.possibleScannerOutput => l.storageReasonPossibleScanner,
    StorageInventoryCategory.scannerSession => l.scannerSessionFile,
  };

  Future<void> _openOriginal(BuildContext context, ScannerDiscoveredPage page, {required bool review}) async {
    final l = AppLocalizations.of(context)!;
    try {
      final acquired = await ScannerSessionLeaseRegistry.revalidateAndAcquire(page.session!);
      final session = acquired.$1;
      final owner = ScannerSessionLeaseOwner()..add(acquired.$2);
      var routeStarted = false;
      try {
        if (!session.originalPaths.contains(page.path)) throw const FormatException();
        if (!context.mounted) return;
        final WidgetBuilder builder;
        if (review) {
          builder = (_) => ScanReviewScreen(
            imagePaths: [page.path], scannerSession: session.isPartialRecovery ? null : session, leaseOwner: owner,
          );
        } else {
          builder = (context) => Scaffold(
            appBar: AppBar(title: Text(l.scannerPreview)),
            body: Column(children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(l.scannerOriginalWarning)),
              Expanded(child: InteractiveViewer(child: Center(child: Image.file(File(page.path),
                errorBuilder: (_, _, _) => Text(l.scannerPreviewError))))),
            ]),
          );
        }
        routeStarted = true;
        await owner.guardNavigation(() => Navigator.push<void>(context,
          ScannerSessionRoute<void>(builder: builder, leaseOwner: owner)));
      } finally {
        if (!routeStarted) owner.dispose();
      }
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.scannerSessionChanged)));
    }
  }

  String _name(String path, AppLocalizations l) {
    final name = path.split(RegExp(r'[/\\]')).last
        .replaceAll(RegExp(r'[\x00-\x1f\x7f-\x9f\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '')
        .trim();
    return name.isEmpty || name == '.' || name == '..' ? l.storageNameUnavailable : name;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (incomplete) ...[
            Card(color: colors.errorContainer, child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.storageIncomplete, style: TextStyle(color: colors.onErrorContainer)),
            )),
            const SizedBox(height: 12),
          ],
          Text(l.storageSnapshotNotice),
          const SizedBox(height: 12),
          if (files.isEmpty) Text(l.storageNoFiles),
          for (final file in files) Card(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name(file.path, l), style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(formatStorageSize(file.bytes, locale)),
              Text(file.modified == null ? l.storageDateUnknown : l.storageModified(
                DateFormat.yMMMd(locale).add_jm().format(file.modified!.toLocal()),
              )),
              const SizedBox(height: 4),
              Text(_reason(l, file.category)),
              if (file.scannerPage case final page?) ...[
                const SizedBox(height: 4),
                Text(switch (page.status) {
                  ScannerPageStatus.saved => l.scannerSaved,
                  ScannerPageStatus.possiblyUnsaved => l.scannerUnsaved,
                  ScannerPageStatus.uncertain => l.scannerUncertain,
                }),
                if (page.session != null) ...[
                  Text(l.scannerOriginalWarning),
                  Wrap(spacing: 8, children: [
                    TextButton(onPressed: () => _openOriginal(context, page, review: false), child: Text(l.scannerPreview)),
                    TextButton(onPressed: () => _openOriginal(context, page, review: true), child: Text(l.scannerReopen)),
                  ]),
                ],
              ],
            ]),
          )),
        ],
      ),
    );
  }
}
