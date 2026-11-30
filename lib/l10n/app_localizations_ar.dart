// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'ماسح المستندات';

  @override
  String get selectLanguage => 'اختر اللغة';

  @override
  String get selectLanguageSubtitle => 'اختر لغتك المفضلة';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'متابعة';

  @override
  String get scanDocuments => 'مسح المستندات ضوئيًا';

  @override
  String get scanDescription => 'امسح المستندات ضوئيًا وحوّلها إلى ملفات رقمية واضحة.';

  @override
  String get scanDocument => 'مسح مستند ضوئيًا';

  @override
  String get importFromPhotos => 'استيراد من الصور';

  @override
  String get emptyDocuments => 'ستظهر مستنداتك الممسوحة ضوئيًا هنا.';

  @override
  String get settings => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get documents => 'المستندات';

  @override
  String get recentScans => 'عمليات المسح الأخيرة';

  @override
  String get reviewScan => 'مراجعة المسح';

  @override
  String get page => 'صفحة';

  @override
  String get deletePage => 'حذف الصفحة';

  @override
  String get saveDocument => 'حفظ المستند';

  @override
  String get documentName => 'اسم المستند';

  @override
  String get documentNameHint => 'أدخل اسم المستند';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get documentSaved => 'تم حفظ المستند بنجاح';

  @override
  String get saveFailed => 'تعذر حفظ المستند';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحات',
      one: 'صفحة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'لا توجد مستندات محفوظة بعد';

  @override
  String get renameDocument => 'إعادة تسمية المستند';

  @override
  String get deleteDocument => 'حذف المستند';

  @override
  String get newDocumentName => 'اسم المستند الجديد';

  @override
  String get deleteDocumentTitle => 'هل تريد حذف المستند؟';

  @override
  String get deleteDocumentMessage => 'سيُحذف هذا المستند وجميع صفحاته نهائيًا.';

  @override
  String get delete => 'حذف';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get saveAsPdf => 'حفظ بصيغة PDF';

  @override
  String get creatingPdf => 'جارٍ إنشاء ملف PDF...';

  @override
  String get pdfCreated => 'تم إنشاء ملف PDF بنجاح';

  @override
  String get pdfCreateFailed => 'تعذر إنشاء ملف PDF';

  @override
  String get exportDocument => 'تصدير المستند';

  @override
  String get chooseExportFormat => 'اختر صيغة التصدير';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'دمج جميع الصفحات في ملف PDF واحد';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'تصدير الصفحات كصور JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'تصدير الصفحات كصور PNG';

  @override
  String get myDocuments => 'مستنداتي';

  @override
  String get searchDocuments => 'البحث في المستندات...';

  @override
  String get clearSearch => 'مسح البحث';

  @override
  String get noMatchingDocuments => 'لم يتم العثور على مستندات مطابقة.';

  @override
  String get sortDocuments => 'ترتيب المستندات';

  @override
  String get newestFirst => 'الأحدث أولًا';

  @override
  String get oldestFirst => 'الأقدم أولًا';

  @override
  String get sortAZ => 'أ–ي';

  @override
  String get scanFirstDocument => 'امسح مستندك الأول ضوئيًا أو استورد صورًا للبدء.';

  @override
  String get shareApp => 'مشاركة التطبيق';

  @override
  String get rateApp => 'تقييم التطبيق';

  @override
  String get checkForUpdates => 'التحقق من التحديثات';

  @override
  String get help => 'المساعدة';

  @override
  String get howToUse => 'كيفية الاستخدام';

  @override
  String get howToUseSubtitle => 'تعرّف على كيفية المسح والتحرير والحفظ والمشاركة';

  @override
  String get howToUseIntro => 'امسح مستنداتك ونظّمها وحرّرها وشاركها في خطوات بسيطة.';

  @override
  String get howToScanTitle => 'المسح أو الاستيراد';

  @override
  String get howToScanDescription => 'امسح مستندًا باستخدام الكاميرا أو استورد صورة واحدة أو أكثر من مكتبة الصور.';

  @override
  String get howToEditTitle => 'المراجعة والتحرير';

  @override
  String get howToEditDescription => 'اقتص الصفحات أو دوّرها أو أضفها أو احذفها أو أعد ترتيبها قبل الحفظ.';

  @override
  String get howToSaveTitle => 'حفظ المستند';

  @override
  String get howToSaveDescription => 'أعطِ مستندك اسمًا واحفظه بأمان داخل التطبيق.';

  @override
  String get howToManageTitle => 'إدارة المستندات';

  @override
  String get howToManageDescription => 'افتح مستنداتك المحفوظة أو ابحث عنها أو أعد تسميتها أو حرّرها أو احذفها.';

  @override
  String get howToExportTitle => 'المشاركة والتصدير';

  @override
  String get howToUseTip => 'نصيحة: تبقى مستنداتك المحفوظة داخل تطبيق ماسح المستندات حتى تختار تصديرها أو مشاركتها أو حذفها.';

  @override
  String get howToExportDescription => 'يمكنك مشاركة مستنداتك في أي وقت بصيغة PDF أو JPEG أو PNG عبر تطبيقات أخرى.';

  @override
  String get recognizeText => 'التعرّف على النص';

  @override
  String get editPage => 'تحرير الصفحة';

  @override
  String get editPages => 'تحرير الصفحات';

  @override
  String get searchablePdf => 'ملف PDF قابل للبحث';

  @override
  String get searchablePdfDescription => 'الصفحات الأصلية الممسوحة ضوئيًا مع نص قابل للبحث';

  @override
  String get searchablePdfFailed => 'تعذر إنشاء ملف PDF قابل للبحث.';

  @override
  String get imageExportFailed => 'تعذر تصدير الصور.';

  @override
  String get recognizeTextFailed => 'تعذر التعرّف على النص.';

  @override
  String get recognizedTextTitle => 'النص المتعرّف عليه';

  @override
  String get plainText => 'نص عادي';

  @override
  String get preserveFormat => 'الاحتفاظ بالتنسيق';

  @override
  String get preserveFormatFailed => 'تعذر الاحتفاظ بتنسيق النص.';

  @override
  String get noTextFound => 'لم يتم العثور على نص في هذا المستند.';

  @override
  String get textCopied => 'تم نسخ النص!';

  @override
  String get copyText => 'نسخ النص';

  @override
  String get shareText => 'مشاركة النص';

  @override
  String get cropDocument => 'اقتصاص المستند';

  @override
  String get crop => 'اقتصاص';

  @override
  String get rotate => 'تدوير';

  @override
  String get addPage => 'إضافة صفحة';

  @override
  String get scanNewPage => 'مسح صفحة جديدة ضوئيًا';

  @override
  String get useDocumentScanner => 'استخدام ماسح المستندات';

  @override
  String get chooseFromPhotos => 'اختيار من الصور';

  @override
  String get selectOneOrMorePhotos => 'اختر صورة واحدة أو أكثر';

  @override
  String get reorder => 'إعادة الترتيب';

  @override
  String get reorderPages => 'إعادة ترتيب الصفحات';

  @override
  String get deleteCurrentPage => 'حذف الصفحة الحالية';

  @override
  String get deletePageTitle => 'هل تريد حذف الصفحة؟';

  @override
  String get deletePageMessage => 'ستُزال هذه الصفحة من المستند.';

  @override
  String get saveChanges => 'حفظ التغييرات';

  @override
  String get savingChanges => 'جارٍ الحفظ...';

  @override
  String get dragToReorder => 'اسحب لإعادة الترتيب';

  @override
  String get cropImageFailed => 'تعذر اقتصاص الصورة.';

  @override
  String get rotateImageFailed => 'تعذر تدوير الصورة.';

  @override
  String get addScannedPageFailed => 'تعذر إضافة الصفحة الممسوحة ضوئيًا.';

  @override
  String get addPhotoFailed => 'تعذر إضافة الصورة.';

  @override
  String get saveChangesFailed => 'تعذر حفظ التغييرات.';

  @override
  String get done => 'تم';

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
