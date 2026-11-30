// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Thai (`th`).
class AppLocalizationsTh extends AppLocalizations {
  AppLocalizationsTh([String locale = 'th']) : super(locale);

  @override
  String get appName => 'เครื่องสแกนเอกสาร';

  @override
  String get selectLanguage => 'เลือกภาษา';

  @override
  String get selectLanguageSubtitle => 'เลือกภาษาที่คุณต้องการ';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'ดำเนินการต่อ';

  @override
  String get scanDocuments => 'สแกนเอกสาร';

  @override
  String get scanDescription => 'สแกนเอกสารและแปลงเป็นไฟล์ดิจิทัลที่คมชัด';

  @override
  String get scanDocument => 'สแกนเอกสาร';

  @override
  String get importFromPhotos => 'นำเข้าจากรูปภาพ';

  @override
  String get emptyDocuments => 'เอกสารที่สแกนจะแสดงที่นี่';

  @override
  String get settings => 'การตั้งค่า';

  @override
  String get language => 'ภาษา';

  @override
  String get documents => 'เอกสาร';

  @override
  String get recentScans => 'รายการสแกนล่าสุด';

  @override
  String get reviewScan => 'ตรวจสอบเอกสารที่สแกน';

  @override
  String get page => 'หน้า';

  @override
  String get deletePage => 'ลบหน้า';

  @override
  String get saveDocument => 'บันทึกเอกสาร';

  @override
  String get documentName => 'ชื่อเอกสาร';

  @override
  String get documentNameHint => 'ป้อนชื่อเอกสาร';

  @override
  String get cancel => 'ยกเลิก';

  @override
  String get save => 'บันทึก';

  @override
  String get documentSaved => 'บันทึกเอกสารเรียบร้อยแล้ว';

  @override
  String get saveFailed => 'ไม่สามารถบันทึกเอกสารได้';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count หน้า',
      one: '1 หน้า',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'ยังไม่มีเอกสารที่บันทึกไว้';

  @override
  String get renameDocument => 'เปลี่ยนชื่อเอกสาร';

  @override
  String get deleteDocument => 'ลบเอกสาร';

  @override
  String get newDocumentName => 'ชื่อเอกสารใหม่';

  @override
  String get deleteDocumentTitle => 'ลบเอกสารหรือไม่?';

  @override
  String get deleteDocumentMessage => 'เอกสารนี้และทุกหน้าจะถูกลบอย่างถาวร';

  @override
  String get delete => 'ลบ';

  @override
  String get rename => 'เปลี่ยนชื่อ';

  @override
  String get saveAsPdf => 'บันทึกเป็น PDF';

  @override
  String get creatingPdf => 'กำลังสร้าง PDF...';

  @override
  String get pdfCreated => 'สร้าง PDF เรียบร้อยแล้ว';

  @override
  String get pdfCreateFailed => 'ไม่สามารถสร้าง PDF ได้';

  @override
  String get exportDocument => 'ส่งออกเอกสาร';

  @override
  String get chooseExportFormat => 'เลือกรูปแบบการส่งออก';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'รวมทุกหน้าเป็นไฟล์ PDF เดียว';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'ส่งออกหน้าเป็นรูปภาพ JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'ส่งออกหน้าเป็นรูปภาพ PNG';

  @override
  String get myDocuments => 'เอกสารของฉัน';

  @override
  String get searchDocuments => 'ค้นหาเอกสาร...';

  @override
  String get clearSearch => 'ล้างการค้นหา';

  @override
  String get noMatchingDocuments => 'ไม่พบเอกสารที่ตรงกับการค้นหา';

  @override
  String get sortDocuments => 'จัดเรียงเอกสาร';

  @override
  String get newestFirst => 'ใหม่ที่สุดก่อน';

  @override
  String get oldestFirst => 'เก่าที่สุดก่อน';

  @override
  String get sortAZ => 'เรียงตาม A–Z';

  @override
  String get scanFirstDocument => 'สแกนเอกสารแรกของคุณหรือนำเข้ารูปภาพเพื่อเริ่มต้น';

  @override
  String get shareApp => 'แชร์แอป';

  @override
  String get rateApp => 'ให้คะแนนแอป';

  @override
  String get checkForUpdates => 'ตรวจสอบการอัปเดต';

  @override
  String get help => 'ช่วยเหลือ';

  @override
  String get howToUse => 'วิธีใช้งาน';

  @override
  String get howToUseSubtitle => 'เรียนรู้วิธีสแกน แก้ไข บันทึก และแชร์';

  @override
  String get howToUseIntro => 'สแกน จัดระเบียบ แก้ไข และแชร์เอกสารได้ในไม่กี่ขั้นตอน';

  @override
  String get howToScanTitle => 'สแกนหรือนำเข้า';

  @override
  String get howToScanDescription => 'สแกนเอกสารด้วยกล้องหรือนำเข้ารูปภาพหนึ่งรูปหรือหลายรูปจากคลังรูปภาพ';

  @override
  String get howToEditTitle => 'ตรวจสอบและแก้ไข';

  @override
  String get howToEditDescription => 'ครอบตัด หมุน เพิ่ม ลบ หรือจัดลำดับหน้าใหม่ก่อนบันทึก';

  @override
  String get howToSaveTitle => 'บันทึกเอกสารของคุณ';

  @override
  String get howToSaveDescription => 'ตั้งชื่อเอกสารและบันทึกไว้อย่างปลอดภัยภายในแอป';

  @override
  String get howToManageTitle => 'จัดการเอกสาร';

  @override
  String get howToManageDescription => 'เปิด ค้นหา เปลี่ยนชื่อ แก้ไข หรือลบเอกสารที่บันทึกไว้';

  @override
  String get howToExportTitle => 'แชร์และส่งออก';

  @override
  String get howToUseTip => 'เคล็ดลับ: เอกสารที่บันทึกไว้จะอยู่ภายในแอปเครื่องสแกนเอกสารจนกว่าคุณจะส่งออก แชร์ หรือลบ';

  @override
  String get howToExportDescription => 'คุณสามารถแชร์เอกสารในรูปแบบ PDF, JPEG หรือ PNG ผ่านแอปอื่นได้ทุกเมื่อ';

  @override
  String get recognizeText => 'รู้จำข้อความ';

  @override
  String get editPage => 'แก้ไขหน้า';

  @override
  String get editPages => 'แก้ไขหน้า';

  @override
  String get searchablePdf => 'PDF ที่ค้นหาข้อความได้';

  @override
  String get searchablePdfDescription => 'หน้าที่สแกนต้นฉบับพร้อมข้อความที่ค้นหาได้';

  @override
  String get searchablePdfFailed => 'ไม่สามารถสร้าง PDF ที่ค้นหาข้อความได้';

  @override
  String get imageExportFailed => 'ไม่สามารถส่งออกรูปภาพได้';

  @override
  String get recognizeTextFailed => 'ไม่สามารถรู้จำข้อความได้';

  @override
  String get recognizedTextTitle => 'ข้อความที่รู้จำได้';

  @override
  String get plainText => 'ข้อความธรรมดา';

  @override
  String get preserveFormat => 'คงรูปแบบเดิม';

  @override
  String get preserveFormatFailed => 'ไม่สามารถคงรูปแบบข้อความเดิมได้';

  @override
  String get noTextFound => 'ไม่พบข้อความในเอกสารนี้';

  @override
  String get textCopied => 'คัดลอกข้อความแล้ว!';

  @override
  String get copyText => 'คัดลอกข้อความ';

  @override
  String get shareText => 'แชร์ข้อความ';

  @override
  String get cropDocument => 'ครอบตัดเอกสาร';

  @override
  String get crop => 'ครอบตัด';

  @override
  String get rotate => 'หมุน';

  @override
  String get addPage => 'เพิ่มหน้า';

  @override
  String get scanNewPage => 'สแกนหน้าใหม่';

  @override
  String get useDocumentScanner => 'ใช้เครื่องสแกนเอกสาร';

  @override
  String get chooseFromPhotos => 'เลือกจากรูปภาพ';

  @override
  String get selectOneOrMorePhotos => 'เลือกรูปภาพหนึ่งรูปหรือหลายรูป';

  @override
  String get reorder => 'จัดลำดับใหม่';

  @override
  String get reorderPages => 'จัดลำดับหน้าใหม่';

  @override
  String get deleteCurrentPage => 'ลบหน้าปัจจุบัน';

  @override
  String get deletePageTitle => 'ลบหน้าหรือไม่?';

  @override
  String get deletePageMessage => 'หน้านี้จะถูกนำออกจากเอกสาร';

  @override
  String get saveChanges => 'บันทึกการเปลี่ยนแปลง';

  @override
  String get savingChanges => 'กำลังบันทึก...';

  @override
  String get dragToReorder => 'ลากเพื่อจัดลำดับใหม่';

  @override
  String get cropImageFailed => 'ไม่สามารถครอบตัดรูปภาพได้';

  @override
  String get rotateImageFailed => 'ไม่สามารถหมุนรูปภาพได้';

  @override
  String get addScannedPageFailed => 'ไม่สามารถเพิ่มหน้าที่สแกนได้';

  @override
  String get addPhotoFailed => 'ไม่สามารถเพิ่มรูปภาพได้';

  @override
  String get saveChangesFailed => 'ไม่สามารถบันทึกการเปลี่ยนแปลงได้';

  @override
  String get done => 'เสร็จสิ้น';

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
