import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../services/storage_inventory_service.dart';
import '../utils/storage_size_formatter.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key, this.loadInventory});

  /// Allows callers to supply an inventory source, including in widget tests.
  final Future<StorageInventory> Function()? loadInventory;

  @override
  State<StorageManagementScreen> createState() => _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  late Future<StorageInventory> _inventory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _inventory = Future.sync(widget.loadInventory ?? StorageInventoryService.inspect);
  }

  void _refresh() => setState(_load);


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
  };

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
            ]),
          )),
        ],
      ),
    );
  }
}
