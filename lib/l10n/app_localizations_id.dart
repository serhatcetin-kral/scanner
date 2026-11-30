// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appName => 'Pemindai Dokumen';

  @override
  String get selectLanguage => 'Pilih Bahasa';

  @override
  String get selectLanguageSubtitle => 'Pilih bahasa yang Anda inginkan';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Lanjutkan';

  @override
  String get scanDocuments => 'Pindai Dokumen';

  @override
  String get scanDescription => 'Pindai dokumen dan ubah menjadi berkas digital yang jelas.';

  @override
  String get scanDocument => 'Pindai Dokumen';

  @override
  String get importFromPhotos => 'Impor dari Foto';

  @override
  String get emptyDocuments => 'Dokumen yang Anda pindai akan muncul di sini.';

  @override
  String get settings => 'Pengaturan';

  @override
  String get language => 'Bahasa';

  @override
  String get documents => 'Dokumen';

  @override
  String get recentScans => 'Pemindaian Terbaru';

  @override
  String get reviewScan => 'Tinjau Hasil Pindaian';

  @override
  String get page => 'Halaman';

  @override
  String get deletePage => 'Hapus Halaman';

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
  String get documentSaved => 'Dokumen berhasil disimpan';

  @override
  String get saveFailed => 'Tidak dapat menyimpan dokumen';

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
  String get noDocuments => 'Belum ada dokumen tersimpan';

  @override
  String get renameDocument => 'Ubah Nama Dokumen';

  @override
  String get deleteDocument => 'Hapus Dokumen';

  @override
  String get newDocumentName => 'Nama dokumen baru';

  @override
  String get deleteDocumentTitle => 'Hapus Dokumen?';

  @override
  String get deleteDocumentMessage => 'Dokumen ini beserta seluruh halamannya akan dihapus secara permanen.';

  @override
  String get delete => 'Hapus';

  @override
  String get rename => 'Ubah Nama';

  @override
  String get saveAsPdf => 'Simpan sebagai PDF';

  @override
  String get creatingPdf => 'Membuat PDF...';

  @override
  String get pdfCreated => 'PDF berhasil dibuat';

  @override
  String get pdfCreateFailed => 'Tidak dapat membuat PDF';

  @override
  String get exportDocument => 'Ekspor Dokumen';

  @override
  String get chooseExportFormat => 'Pilih Format Ekspor';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Gabungkan semua halaman menjadi satu berkas PDF';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Ekspor halaman sebagai gambar JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Ekspor halaman sebagai gambar PNG';

  @override
  String get myDocuments => 'Dokumen Saya';

  @override
  String get searchDocuments => 'Cari dokumen...';

  @override
  String get clearSearch => 'Hapus pencarian';

  @override
  String get noMatchingDocuments => 'Tidak ada dokumen yang cocok.';

  @override
  String get sortDocuments => 'Urutkan dokumen';

  @override
  String get newestFirst => 'Terbaru terlebih dahulu';

  @override
  String get oldestFirst => 'Terlama terlebih dahulu';

  @override
  String get sortAZ => 'A–Z';

  @override
  String get scanFirstDocument => 'Pindai dokumen pertama Anda atau impor foto untuk memulai.';

  @override
  String get shareApp => 'Bagikan Aplikasi';

  @override
  String get rateApp => 'Beri Penilaian';

  @override
  String get checkForUpdates => 'Periksa Pembaruan';

  @override
  String get help => 'Bantuan';

  @override
  String get howToUse => 'Cara Menggunakan';

  @override
  String get howToUseSubtitle => 'Pelajari cara memindai, mengedit, menyimpan, dan membagikan';

  @override
  String get howToUseIntro => 'Pindai, atur, edit, dan bagikan dokumen Anda hanya dalam beberapa langkah.';

  @override
  String get howToScanTitle => 'Pindai atau Impor';

  @override
  String get howToScanDescription => 'Pindai dokumen dengan kamera atau impor satu atau beberapa foto dari galeri foto Anda.';

  @override
  String get howToEditTitle => 'Tinjau & Edit';

  @override
  String get howToEditDescription => 'Pangkas, putar, tambah, hapus, atau ubah urutan halaman sebelum menyimpan.';

  @override
  String get howToSaveTitle => 'Simpan Dokumen Anda';

  @override
  String get howToSaveDescription => 'Beri nama dokumen Anda dan simpan dengan aman di dalam aplikasi.';

  @override
  String get howToManageTitle => 'Kelola Dokumen';

  @override
  String get howToManageDescription => 'Buka, cari, ubah nama, edit, atau hapus dokumen yang tersimpan.';

  @override
  String get howToExportTitle => 'Bagikan & Ekspor';

  @override
  String get howToUseTip => 'Tips: Dokumen yang disimpan tetap berada di dalam aplikasi Pemindai Dokumen hingga Anda mengekspor, membagikan, atau menghapusnya.';

  @override
  String get howToExportDescription => 'Anda dapat membagikan dokumen kapan saja dalam format PDF, JPEG, atau PNG melalui aplikasi lain.';

  @override
  String get recognizeText => 'Kenali Teks';

  @override
  String get editPage => 'Edit Halaman';

  @override
  String get editPages => 'Edit Halaman';

  @override
  String get searchablePdf => 'PDF yang Dapat Dicari';

  @override
  String get searchablePdfDescription => 'Halaman hasil pindaian asli dengan teks yang dapat dicari';

  @override
  String get searchablePdfFailed => 'Tidak dapat membuat PDF yang dapat dicari.';

  @override
  String get imageExportFailed => 'Tidak dapat mengekspor gambar.';

  @override
  String get recognizeTextFailed => 'Tidak dapat mengenali teks.';

  @override
  String get recognizedTextTitle => 'Teks yang Dikenali';

  @override
  String get plainText => 'Teks Biasa';

  @override
  String get preserveFormat => 'Pertahankan Format';

  @override
  String get preserveFormatFailed => 'Tidak dapat mempertahankan format teks.';

  @override
  String get noTextFound => 'Tidak ada teks yang ditemukan dalam dokumen ini.';

  @override
  String get textCopied => 'Teks disalin!';

  @override
  String get copyText => 'Salin Teks';

  @override
  String get shareText => 'Bagikan Teks';

  @override
  String get cropDocument => 'Pangkas Dokumen';

  @override
  String get crop => 'Pangkas';

  @override
  String get rotate => 'Putar';

  @override
  String get addPage => 'Tambah Halaman';

  @override
  String get scanNewPage => 'Pindai Halaman Baru';

  @override
  String get useDocumentScanner => 'Gunakan pemindai dokumen';

  @override
  String get chooseFromPhotos => 'Pilih dari Foto';

  @override
  String get selectOneOrMorePhotos => 'Pilih satu atau beberapa foto';

  @override
  String get reorder => 'Ubah Urutan';

  @override
  String get reorderPages => 'Ubah Urutan Halaman';

  @override
  String get deleteCurrentPage => 'Hapus Halaman Saat Ini';

  @override
  String get deletePageTitle => 'Hapus Halaman?';

  @override
  String get deletePageMessage => 'Halaman ini akan dihapus dari dokumen.';

  @override
  String get saveChanges => 'Simpan Perubahan';

  @override
  String get savingChanges => 'Menyimpan...';

  @override
  String get dragToReorder => 'Seret untuk mengubah urutan';

  @override
  String get cropImageFailed => 'Tidak dapat memangkas gambar.';

  @override
  String get rotateImageFailed => 'Tidak dapat memutar gambar.';

  @override
  String get addScannedPageFailed => 'Tidak dapat menambahkan halaman hasil pindaian.';

  @override
  String get addPhotoFailed => 'Tidak dapat menambahkan foto.';

  @override
  String get saveChangesFailed => 'Tidak dapat menyimpan perubahan.';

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
