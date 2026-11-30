// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Dokumentenscanner';

  @override
  String get selectLanguage => 'Sprache auswählen';

  @override
  String get selectLanguageSubtitle => 'Wählen Sie Ihre bevorzugte Sprache';

  @override
  String get english => 'Englisch';

  @override
  String get turkish => 'Türkisch';

  @override
  String get continueButton => 'Weiter';

  @override
  String get scanDocuments => 'Dokumente scannen';

  @override
  String get scanDescription => 'Scannen Sie Dokumente und wandeln Sie sie in gut lesbare digitale Dateien um.';

  @override
  String get scanDocument => 'Dokument scannen';

  @override
  String get importFromPhotos => 'Aus Fotos importieren';

  @override
  String get emptyDocuments => 'Ihre gescannten Dokumente werden hier angezeigt.';

  @override
  String get settings => 'Einstellungen';

  @override
  String get language => 'Sprache';

  @override
  String get documents => 'Dokumente';

  @override
  String get recentScans => 'Letzte Scans';

  @override
  String get reviewScan => 'Scan überprüfen';

  @override
  String get page => 'Seite';

  @override
  String get deletePage => 'Seite löschen';

  @override
  String get saveDocument => 'Dokument speichern';

  @override
  String get documentName => 'Dokumentname';

  @override
  String get documentNameHint => 'Dokumentnamen eingeben';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get documentSaved => 'Dokument erfolgreich gespeichert';

  @override
  String get saveFailed => 'Dokument konnte nicht gespeichert werden';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Noch keine Dokumente gespeichert';

  @override
  String get renameDocument => 'Dokument umbenennen';

  @override
  String get deleteDocument => 'Dokument löschen';

  @override
  String get newDocumentName => 'Neuer Dokumentname';

  @override
  String get deleteDocumentTitle => 'Dokument löschen?';

  @override
  String get deleteDocumentMessage => 'Dieses Dokument und alle seine Seiten werden dauerhaft gelöscht.';

  @override
  String get delete => 'Löschen';

  @override
  String get rename => 'Umbenennen';

  @override
  String get saveAsPdf => 'Als PDF speichern';

  @override
  String get creatingPdf => 'PDF wird erstellt ...';

  @override
  String get pdfCreated => 'PDF erfolgreich erstellt';

  @override
  String get pdfCreateFailed => 'PDF konnte nicht erstellt werden';

  @override
  String get exportDocument => 'Dokument exportieren';

  @override
  String get chooseExportFormat => 'Exportformat auswählen';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Alle Seiten in einer PDF-Datei zusammenfassen';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Seiten als JPEG-Bilder exportieren';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Seiten als PNG-Bilder exportieren';

  @override
  String get myDocuments => 'Meine Dokumente';

  @override
  String get searchDocuments => 'Dokumente suchen ...';

  @override
  String get clearSearch => 'Suche löschen';

  @override
  String get noMatchingDocuments => 'Keine passenden Dokumente gefunden.';

  @override
  String get sortDocuments => 'Dokumente sortieren';

  @override
  String get newestFirst => 'Neueste zuerst';

  @override
  String get oldestFirst => 'Älteste zuerst';

  @override
  String get sortAZ => 'A–Z';

  @override
  String get scanFirstDocument => 'Scannen Sie Ihr erstes Dokument oder importieren Sie Fotos, um loszulegen.';

  @override
  String get shareApp => 'App teilen';

  @override
  String get rateApp => 'App bewerten';

  @override
  String get checkForUpdates => 'Nach Updates suchen';

  @override
  String get help => 'Hilfe';

  @override
  String get howToUse => 'Anleitung';

  @override
  String get howToUseSubtitle => 'Erfahren Sie, wie Sie scannen, bearbeiten, speichern und teilen';

  @override
  String get howToUseIntro => 'Scannen, organisieren, bearbeiten und teilen Sie Ihre Dokumente in wenigen Schritten.';

  @override
  String get howToScanTitle => 'Scannen oder importieren';

  @override
  String get howToScanDescription => 'Scannen Sie ein Dokument mit Ihrer Kamera oder importieren Sie ein oder mehrere Fotos aus Ihrer Fotomediathek.';

  @override
  String get howToEditTitle => 'Überprüfen und bearbeiten';

  @override
  String get howToEditDescription => 'Schneiden Sie Seiten zu, drehen, ergänzen, löschen oder sortieren Sie sie vor dem Speichern neu.';

  @override
  String get howToSaveTitle => 'Dokument speichern';

  @override
  String get howToSaveDescription => 'Geben Sie Ihrem Dokument einen Namen und speichern Sie es sicher in der App.';

  @override
  String get howToManageTitle => 'Dokumente verwalten';

  @override
  String get howToManageDescription => 'Öffnen, suchen, umbenennen, bearbeiten oder löschen Sie Ihre gespeicherten Dokumente.';

  @override
  String get howToExportTitle => 'Teilen und exportieren';

  @override
  String get howToUseTip => 'Tipp: Ihre gespeicherten Dokumente bleiben in Document Scanner, bis Sie sie exportieren, teilen oder löschen.';

  @override
  String get howToExportDescription => 'Sie können Ihre Dokumente jederzeit über andere Apps als PDF, JPEG oder PNG teilen.';

  @override
  String get recognizeText => 'Text erkennen';

  @override
  String get editPage => 'Seite bearbeiten';

  @override
  String get editPages => 'Seiten bearbeiten';

  @override
  String get searchablePdf => 'Durchsuchbare PDF';

  @override
  String get searchablePdfDescription => 'Originale Scanseiten mit durchsuchbarem Text';

  @override
  String get searchablePdfFailed => 'Durchsuchbare PDF konnte nicht erstellt werden.';

  @override
  String get imageExportFailed => 'Bilder konnten nicht exportiert werden.';

  @override
  String get recognizeTextFailed => 'Text konnte nicht erkannt werden.';

  @override
  String get recognizedTextTitle => 'Erkannter Text';

  @override
  String get plainText => 'Nur Text';

  @override
  String get preserveFormat => 'Formatierung beibehalten';

  @override
  String get preserveFormatFailed => 'Textformatierung konnte nicht beibehalten werden.';

  @override
  String get noTextFound => 'In diesem Dokument wurde kein Text gefunden.';

  @override
  String get textCopied => 'Text kopiert!';

  @override
  String get copyText => 'Text kopieren';

  @override
  String get shareText => 'Text teilen';

  @override
  String get cropDocument => 'Dokument zuschneiden';

  @override
  String get crop => 'Zuschneiden';

  @override
  String get rotate => 'Drehen';

  @override
  String get addPage => 'Seite hinzufügen';

  @override
  String get scanNewPage => 'Neue Seite scannen';

  @override
  String get useDocumentScanner => 'Dokumentenscanner verwenden';

  @override
  String get chooseFromPhotos => 'Aus Fotos auswählen';

  @override
  String get selectOneOrMorePhotos => 'Ein oder mehrere Fotos auswählen';

  @override
  String get reorder => 'Neu anordnen';

  @override
  String get reorderPages => 'Seiten neu anordnen';

  @override
  String get deleteCurrentPage => 'Aktuelle Seite löschen';

  @override
  String get deletePageTitle => 'Seite löschen?';

  @override
  String get deletePageMessage => 'Diese Seite wird aus dem Dokument entfernt.';

  @override
  String get saveChanges => 'Änderungen speichern';

  @override
  String get savingChanges => 'Wird gespeichert ...';

  @override
  String get dragToReorder => 'Zum Neuordnen ziehen';

  @override
  String get cropImageFailed => 'Bild konnte nicht zugeschnitten werden.';

  @override
  String get rotateImageFailed => 'Bild konnte nicht gedreht werden.';

  @override
  String get addScannedPageFailed => 'Gescannte Seite konnte nicht hinzugefügt werden.';

  @override
  String get addPhotoFailed => 'Foto konnte nicht hinzugefügt werden.';

  @override
  String get saveChangesFailed => 'Änderungen konnten nicht gespeichert werden.';

  @override
  String get done => 'Fertig';

  @override
  String get storageManagement => 'Storage Management';

  @override
  String get storageManagementSubtitle => 'View storage used by documents and files';

  @override
  String get storageTotal => 'Total inventoried storage';

  @override
  String get storageSaved => 'Saved document pages';

  @override
  String get storageRecovery => 'Recovery-protected files';

  @override
  String get storageExports => 'Exported files';

  @override
  String get storageExtracted => 'Saved extracted images';

  @override
  String get storageTemporary => 'Temporary files';

  @override
  String get storageTransactions => 'Transaction evidence';

  @override
  String get storageOther => 'Other files';

  @override
  String get storageIncomplete => 'Inventory is incomplete. Some files or sizes could not be checked, so these totals may be lower than actual usage.';

  @override
  String get storageRecoveryExplanation => 'Backups and recovery records can keep pages after a document is removed, so they remain available for recovery.';

  @override
  String get storageEmpty => 'No files were found in the inventoried locations.';

  @override
  String get storageError => 'Storage usage could not be loaded. Please try again.';

  @override
  String get storageRefresh => 'Refresh';

  @override
  String get storageRetry => 'Try again';

  @override
  String storageFileCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get storageScope => 'This inventory covers known app-owned locations. It does not include external copies or all system caches.';

  @override
  String get storageMetadata => 'Library metadata';

  @override
  String get storageRecoveryRecords => 'Recovery records';

  @override
  String get storageAppFiles => 'Application records';

  @override
  String get storageNoFiles => 'No files in this category.';

  @override
  String storageModified(Object date) {
    return 'Modified: $date';
  }

  @override
  String get storageDateUnknown => 'Modification date unavailable';

  @override
  String get storageReasonActive => 'Referenced by the current document library.';

  @override
  String get storageReasonRecovery => 'Referenced by recovery or pending storage records.';

  @override
  String get storageReasonExportPdf => 'PDF in the app’s export folder.';

  @override
  String get storageReasonExportImage => 'Image in the app’s temporary export folder.';

  @override
  String get storageReasonExtracted => 'Image in the saved extractions folder.';

  @override
  String get storageReasonTemporary => 'File in a known app temporary location.';

  @override
  String get storageReasonTransaction => 'File in the transaction evidence namespace; contents may be unverified.';

  @override
  String get storageReasonMetadata => 'Current library metadata file; contents may be unverified.';

  @override
  String get storageReasonRecoveryRecord => 'Recognized backup or recovery record name; contents may be unverified.';

  @override
  String get storageReasonAppFile => 'Recognized storage bookkeeping record name; contents may be unverified.';

  @override
  String get storageReasonUnknown => 'Not classified by the inventory. Its status and ownership are uncertain.';

  @override
  String get storageNameUnavailable => 'Unnamed file';

  @override
  String get storageSnapshotNotice => 'Details reflect the most recent inventory and may have changed.';

  @override
  String get storagePossibleScanner => 'Possible scanner leftovers';

  @override
  String get storageReasonPossibleScanner => 'This name and location match an iOS scanner output. It may contain an original or unsaved scan; its origin and safety are not confirmed.';

  @override
  String get storageFreeUp => 'Free Up Storage';

  @override
  String get storageFreeConfirmTitle => 'Free up storage?';

  @override
  String get storageFreeConfirmBody => 'Remove only files the app can safely reclaim using its existing recovery protections. Other files, including possible scanner leftovers and exports, will remain.';

  @override
  String get storageFreeConfirm => 'Free up';

  @override
  String get storageFreeWorking => 'Checking and reclaiming storage…';

  @override
  String get storageFreeNone => 'No files can currently be safely reclaimed.';

  @override
  String storageFreeResult(int count, String size) {
    return 'Reclaimed $count files ($size).';
  }

  @override
  String get storageFreeIncomplete => 'Cleanup could not finish checking or removing all eligible files. Some files remain protected or could not be checked.';

  @override
  String get storageFreeError => 'Storage cleanup could not be completed. Please try again.';

  @override
  String get scannerSessions => 'Scanner Sessions';

  @override
  String get scannerSessionFile => 'Scanner session record or file.';

  @override
  String get scannerSaved => 'Verified saved input';

  @override
  String get scannerUnsaved => 'Potentially unsaved original';

  @override
  String get scannerUncertain => 'Uncertain or incomplete session';

  @override
  String get scannerPreview => 'Preview original';

  @override
  String get scannerReopen => 'Open in scan review';

  @override
  String get scannerOriginalWarning => 'This is the original scan. Unfinished crops, rotations and filters are not restored.';

  @override
  String get scannerPreviewError => 'This original could not be opened.';

  @override
  String get scannerSessionChanged => 'The session could not be verified. Its files are preserved.';
}
