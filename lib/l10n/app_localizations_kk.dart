// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class AppLocalizationsKk extends AppLocalizations {
  AppLocalizationsKk([String locale = 'kk']) : super(locale);

  @override
  String get appName => 'Құжат сканері';

  @override
  String get selectLanguage => 'Тілді таңдаңыз';

  @override
  String get selectLanguageSubtitle => 'Өзіңізге ыңғайлы тілді таңдаңыз';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Жалғастыру';

  @override
  String get scanDocuments => 'Құжаттарды сканерлеу';

  @override
  String get scanDescription => 'Құжаттарды сканерлеп, оларды сапалы цифрлық файлдарға айналдырыңыз.';

  @override
  String get scanDocument => 'Құжатты сканерлеу';

  @override
  String get importFromPhotos => 'Фотосуреттерден импорттау';

  @override
  String get emptyDocuments => 'Сканерленген құжаттарыңыз осында көрсетіледі.';

  @override
  String get settings => 'Параметрлер';

  @override
  String get language => 'Тіл';

  @override
  String get documents => 'Құжаттар';

  @override
  String get recentScans => 'Соңғы сканерлеулер';

  @override
  String get reviewScan => 'Сканерлеуді тексеру';

  @override
  String get page => 'Бет';

  @override
  String get deletePage => 'Бетті жою';

  @override
  String get saveDocument => 'Құжатты сақтау';

  @override
  String get documentName => 'Құжат атауы';

  @override
  String get documentNameHint => 'Құжат атауын енгізіңіз';

  @override
  String get cancel => 'Бас тарту';

  @override
  String get save => 'Сақтау';

  @override
  String get documentSaved => 'Құжат сәтті сақталды';

  @override
  String get saveFailed => 'Құжатты сақтау мүмкін болмады';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count бет',
      one: '1 бет',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Әзірге сақталған құжаттар жоқ';

  @override
  String get renameDocument => 'Құжат атауын өзгерту';

  @override
  String get deleteDocument => 'Құжатты жою';

  @override
  String get newDocumentName => 'Жаңа құжат атауы';

  @override
  String get deleteDocumentTitle => 'Құжат жойылсын ба?';

  @override
  String get deleteDocumentMessage => 'Бұл құжат және оның барлық беттері біржола жойылады.';

  @override
  String get delete => 'Жою';

  @override
  String get rename => 'Атын өзгерту';

  @override
  String get saveAsPdf => 'PDF ретінде сақтау';

  @override
  String get creatingPdf => 'PDF жасалуда...';

  @override
  String get pdfCreated => 'PDF сәтті жасалды';

  @override
  String get pdfCreateFailed => 'PDF жасау мүмкін болмады';

  @override
  String get exportDocument => 'Құжатты экспорттау';

  @override
  String get chooseExportFormat => 'Экспорт пішімін таңдаңыз';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Барлық беттерді бір PDF файлына біріктіру';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Беттерді JPEG кескіндері ретінде экспорттау';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Беттерді PNG кескіндері ретінде экспорттау';

  @override
  String get myDocuments => 'Менің құжаттарым';

  @override
  String get searchDocuments => 'Құжаттарды іздеу...';

  @override
  String get clearSearch => 'Іздеуді тазалау';

  @override
  String get noMatchingDocuments => 'Сәйкес құжаттар табылмады.';

  @override
  String get sortDocuments => 'Құжаттарды сұрыптау';

  @override
  String get newestFirst => 'Алдымен жаңалары';

  @override
  String get oldestFirst => 'Алдымен ескілері';

  @override
  String get sortAZ => 'А–Я';

  @override
  String get scanFirstDocument => 'Бастау үшін алғашқы құжатыңызды сканерлеңіз немесе фотосуреттерді импорттаңыз.';

  @override
  String get shareApp => 'Қолданбаны бөлісу';

  @override
  String get rateApp => 'Қолданбаны бағалау';

  @override
  String get checkForUpdates => 'Жаңартуларды тексеру';

  @override
  String get help => 'Көмек';

  @override
  String get howToUse => 'Қолдану нұсқаулығы';

  @override
  String get howToUseSubtitle => 'Сканерлеуді, өңдеуді, сақтауды және бөлісуді үйреніңіз';

  @override
  String get howToUseIntro => 'Құжаттарды бірнеше қадаммен сканерлеңіз, реттеңіз, өңдеңіз және бөлісіңіз.';

  @override
  String get howToScanTitle => 'Сканерлеу немесе импорттау';

  @override
  String get howToScanDescription => 'Құжатты камерамен сканерлеңіз немесе фотокітапханадан бір не бірнеше фотосуретті импорттаңыз.';

  @override
  String get howToEditTitle => 'Тексеру және өңдеу';

  @override
  String get howToEditDescription => 'Сақтау алдында беттерді қиыңыз, бұрыңыз, қосыңыз, жойыңыз немесе ретін өзгертіңіз.';

  @override
  String get howToSaveTitle => 'Құжатты сақтау';

  @override
  String get howToSaveDescription => 'Құжатқа атау беріп, оны қолданбаның ішінде қауіпсіз сақтаңыз.';

  @override
  String get howToManageTitle => 'Құжаттарды басқару';

  @override
  String get howToManageDescription => 'Сақталған құжаттарды ашыңыз, іздеңіз, атауын өзгертіңіз, өңдеңіз немесе жойыңыз.';

  @override
  String get howToExportTitle => 'Бөлісу және экспорттау';

  @override
  String get howToUseTip => 'Кеңес: сақталған құжаттарыңыз оларды экспорттағанша, бөліскенше немесе жойғанша Құжат сканері қолданбасында қалады.';

  @override
  String get howToExportDescription => 'Құжаттарды кез келген уақытта басқа қолданбалар арқылы PDF, JPEG немесе PNG пішімінде бөлісе аласыз.';

  @override
  String get recognizeText => 'Мәтінді тану';

  @override
  String get editPage => 'Бетті өңдеу';

  @override
  String get editPages => 'Беттерді өңдеу';

  @override
  String get searchablePdf => 'Іздеуге болатын PDF';

  @override
  String get searchablePdfDescription => 'Іздеуге болатын мәтіні бар бастапқы сканерленген беттер';

  @override
  String get searchablePdfFailed => 'Іздеуге болатын PDF жасау мүмкін болмады.';

  @override
  String get imageExportFailed => 'Кескіндерді экспорттау мүмкін болмады.';

  @override
  String get recognizeTextFailed => 'Мәтінді тану мүмкін болмады.';

  @override
  String get recognizedTextTitle => 'Танылған мәтін';

  @override
  String get plainText => 'Қарапайым мәтін';

  @override
  String get preserveFormat => 'Пішімдеуді сақтау';

  @override
  String get preserveFormatFailed => 'Мәтін пішімін сақтау мүмкін болмады.';

  @override
  String get noTextFound => 'Бұл құжаттан мәтін табылмады.';

  @override
  String get textCopied => 'Мәтін көшірілді!';

  @override
  String get copyText => 'Мәтінді көшіру';

  @override
  String get shareText => 'Мәтінмен бөлісу';

  @override
  String get cropDocument => 'Құжатты қию';

  @override
  String get crop => 'Қию';

  @override
  String get rotate => 'Бұру';

  @override
  String get addPage => 'Бет қосу';

  @override
  String get scanNewPage => 'Жаңа бетті сканерлеу';

  @override
  String get useDocumentScanner => 'Құжат сканерін пайдалану';

  @override
  String get chooseFromPhotos => 'Фотосуреттерден таңдау';

  @override
  String get selectOneOrMorePhotos => 'Бір немесе бірнеше фотосуретті таңдаңыз';

  @override
  String get reorder => 'Ретін өзгерту';

  @override
  String get reorderPages => 'Беттердің ретін өзгерту';

  @override
  String get deleteCurrentPage => 'Ағымдағы бетті жою';

  @override
  String get deletePageTitle => 'Бет жойылсын ба?';

  @override
  String get deletePageMessage => 'Бұл бет құжаттан жойылады.';

  @override
  String get saveChanges => 'Өзгерістерді сақтау';

  @override
  String get savingChanges => 'Сақталуда...';

  @override
  String get dragToReorder => 'Ретін өзгерту үшін сүйреңіз';

  @override
  String get cropImageFailed => 'Кескінді қию мүмкін болмады.';

  @override
  String get rotateImageFailed => 'Кескінді бұру мүмкін болмады.';

  @override
  String get addScannedPageFailed => 'Сканерленген бетті қосу мүмкін болмады.';

  @override
  String get addPhotoFailed => 'Фотосуретті қосу мүмкін болмады.';

  @override
  String get saveChangesFailed => 'Өзгерістерді сақтау мүмкін болмады.';

  @override
  String get done => 'Дайын';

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
