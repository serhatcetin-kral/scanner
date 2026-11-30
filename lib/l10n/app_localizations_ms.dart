// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get appName => 'Pengimbas Dokumen';

  @override
  String get selectLanguage => 'Pilih Bahasa';

  @override
  String get selectLanguageSubtitle => 'Pilih bahasa pilihan anda';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Teruskan';

  @override
  String get scanDocuments => 'Imbas Dokumen';

  @override
  String get scanDescription => 'Imbas dokumen dan tukarkannya menjadi fail digital yang jelas.';

  @override
  String get scanDocument => 'Imbas Dokumen';

  @override
  String get importFromPhotos => 'Import daripada Foto';

  @override
  String get emptyDocuments => 'Dokumen yang anda imbas akan dipaparkan di sini.';

  @override
  String get settings => 'Tetapan';

  @override
  String get language => 'Bahasa';

  @override
  String get documents => 'Dokumen';

  @override
  String get recentScans => 'Imbasan Terkini';

  @override
  String get reviewScan => 'Semak Imbasan';

  @override
  String get page => 'Halaman';

  @override
  String get deletePage => 'Padam Halaman';

  @override
  String get saveDocument => 'Simpan Dokumen';

  @override
  String get documentName => 'Nama Dokumen';

  @override
  String get documentNameHint => 'Masukkan nama dokumen';

  @override
  String get cancel => 'Batal';

  @override
  String get save => 'Simpan';

  @override
  String get documentSaved => 'Dokumen berjaya disimpan';

  @override
  String get saveFailed => 'Dokumen tidak dapat disimpan';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count halaman',
      one: '1 halaman',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Belum ada dokumen yang disimpan';

  @override
  String get renameDocument => 'Namakan Semula Dokumen';

  @override
  String get deleteDocument => 'Padam Dokumen';

  @override
  String get newDocumentName => 'Nama dokumen baharu';

  @override
  String get deleteDocumentTitle => 'Padam Dokumen?';

  @override
  String get deleteDocumentMessage => 'Dokumen ini dan semua halamannya akan dipadamkan secara kekal.';

  @override
  String get delete => 'Padam';

  @override
  String get rename => 'Namakan Semula';

  @override
  String get saveAsPdf => 'Simpan sebagai PDF';

  @override
  String get creatingPdf => 'Sedang mencipta PDF...';

  @override
  String get pdfCreated => 'PDF berjaya dicipta';

  @override
  String get pdfCreateFailed => 'PDF tidak dapat dicipta';

  @override
  String get exportDocument => 'Eksport Dokumen';

  @override
  String get chooseExportFormat => 'Pilih Format Eksport';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Gabungkan semua halaman dalam satu fail PDF';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Eksport halaman sebagai imej JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Eksport halaman sebagai imej PNG';

  @override
  String get myDocuments => 'Dokumen Saya';

  @override
  String get searchDocuments => 'Cari dokumen...';

  @override
  String get clearSearch => 'Kosongkan carian';

  @override
  String get noMatchingDocuments => 'Tiada dokumen yang sepadan.';

  @override
  String get sortDocuments => 'Isih dokumen';

  @override
  String get newestFirst => 'Terbaharu dahulu';

  @override
  String get oldestFirst => 'Terlama dahulu';

  @override
  String get sortAZ => 'A–Z';

  @override
  String get scanFirstDocument => 'Imbas dokumen pertama anda atau import foto untuk bermula.';

  @override
  String get shareApp => 'Kongsi Aplikasi';

  @override
  String get rateApp => 'Nilaikan Aplikasi';

  @override
  String get checkForUpdates => 'Semak Kemas Kini';

  @override
  String get help => 'Bantuan';

  @override
  String get howToUse => 'Cara Menggunakan';

  @override
  String get howToUseSubtitle => 'Ketahui cara mengimbas, mengedit, menyimpan dan berkongsi';

  @override
  String get howToUseIntro => 'Imbas, susun, edit dan kongsi dokumen anda dalam beberapa langkah sahaja.';

  @override
  String get howToScanTitle => 'Imbas atau Import';

  @override
  String get howToScanDescription => 'Imbas dokumen menggunakan kamera atau import satu atau lebih foto daripada pustaka foto anda.';

  @override
  String get howToEditTitle => 'Semak & Edit';

  @override
  String get howToEditDescription => 'Pangkas, putar, tambah, padam atau susun semula halaman sebelum menyimpan.';

  @override
  String get howToSaveTitle => 'Simpan Dokumen Anda';

  @override
  String get howToSaveDescription => 'Berikan nama kepada dokumen dan simpan dengan selamat dalam aplikasi.';

  @override
  String get howToManageTitle => 'Urus Dokumen';

  @override
  String get howToManageDescription => 'Buka, cari, namakan semula, edit atau padam dokumen yang disimpan.';

  @override
  String get howToExportTitle => 'Kongsi & Eksport';

  @override
  String get howToUseTip => 'Petua: Dokumen yang disimpan kekal dalam Pengimbas Dokumen sehingga anda memilih untuk mengeksport, berkongsi atau memadamkannya.';

  @override
  String get howToExportDescription => 'Anda boleh berkongsi dokumen pada bila-bila masa dalam format PDF, JPEG atau PNG melalui aplikasi lain.';

  @override
  String get recognizeText => 'Kenal Pasti Teks';

  @override
  String get editPage => 'Edit Halaman';

  @override
  String get editPages => 'Edit Halaman';

  @override
  String get searchablePdf => 'PDF Boleh Cari';

  @override
  String get searchablePdfDescription => 'Halaman imbasan asal dengan teks yang boleh dicari';

  @override
  String get searchablePdfFailed => 'PDF boleh cari tidak dapat dicipta.';

  @override
  String get imageExportFailed => 'Imej tidak dapat dieksport.';

  @override
  String get recognizeTextFailed => 'Teks tidak dapat dikenal pasti.';

  @override
  String get recognizedTextTitle => 'Teks yang Dikenal Pasti';

  @override
  String get plainText => 'Teks Biasa';

  @override
  String get preserveFormat => 'Kekalkan Format';

  @override
  String get preserveFormatFailed => 'Pemformatan teks tidak dapat dikekalkan.';

  @override
  String get noTextFound => 'Tiada teks ditemui dalam dokumen ini.';

  @override
  String get textCopied => 'Teks disalin!';

  @override
  String get copyText => 'Salin Teks';

  @override
  String get shareText => 'Kongsi Teks';

  @override
  String get cropDocument => 'Pangkas Dokumen';

  @override
  String get crop => 'Pangkas';

  @override
  String get rotate => 'Putar';

  @override
  String get addPage => 'Tambah Halaman';

  @override
  String get scanNewPage => 'Imbas Halaman Baharu';

  @override
  String get useDocumentScanner => 'Gunakan pengimbas dokumen';

  @override
  String get chooseFromPhotos => 'Pilih daripada Foto';

  @override
  String get selectOneOrMorePhotos => 'Pilih satu atau lebih foto';

  @override
  String get reorder => 'Susun Semula';

  @override
  String get reorderPages => 'Susun Semula Halaman';

  @override
  String get deleteCurrentPage => 'Padam Halaman Semasa';

  @override
  String get deletePageTitle => 'Padam Halaman?';

  @override
  String get deletePageMessage => 'Halaman ini akan dialih keluar daripada dokumen.';

  @override
  String get saveChanges => 'Simpan Perubahan';

  @override
  String get savingChanges => 'Sedang menyimpan...';

  @override
  String get dragToReorder => 'Seret untuk menyusun semula';

  @override
  String get cropImageFailed => 'Imej tidak dapat dipangkas.';

  @override
  String get rotateImageFailed => 'Imej tidak dapat diputar.';

  @override
  String get addScannedPageFailed => 'Halaman yang diimbas tidak dapat ditambah.';

  @override
  String get addPhotoFailed => 'Foto tidak dapat ditambah.';

  @override
  String get saveChangesFailed => 'Perubahan tidak dapat disimpan.';

  @override
  String get done => 'Selesai';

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
