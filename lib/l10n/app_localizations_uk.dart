// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appName => 'Сканер документів';

  @override
  String get selectLanguage => 'Виберіть мову';

  @override
  String get selectLanguageSubtitle => 'Виберіть бажану мову';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Продовжити';

  @override
  String get scanDocuments => 'Сканувати документи';

  @override
  String get scanDescription => 'Скануйте документи та перетворюйте їх на чіткі цифрові файли.';

  @override
  String get scanDocument => 'Сканувати документ';

  @override
  String get importFromPhotos => 'Імпортувати з фото';

  @override
  String get emptyDocuments => 'Тут з’являться ваші відскановані документи.';

  @override
  String get settings => 'Налаштування';

  @override
  String get language => 'Мова';

  @override
  String get documents => 'Документи';

  @override
  String get recentScans => 'Останні сканування';

  @override
  String get reviewScan => 'Переглянути скан';

  @override
  String get page => 'Сторінка';

  @override
  String get deletePage => 'Видалити сторінку';

  @override
  String get saveDocument => 'Зберегти документ';

  @override
  String get documentName => 'Назва документа';

  @override
  String get documentNameHint => 'Введіть назву документа';

  @override
  String get cancel => 'Скасувати';

  @override
  String get save => 'Зберегти';

  @override
  String get documentSaved => 'Документ успішно збережено';

  @override
  String get saveFailed => 'Не вдалося зберегти документ';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сторінки',
      many: '$count сторінок',
      few: '$count сторінки',
      one: '1 сторінка',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Збережених документів ще немає';

  @override
  String get renameDocument => 'Перейменувати документ';

  @override
  String get deleteDocument => 'Видалити документ';

  @override
  String get newDocumentName => 'Нова назва документа';

  @override
  String get deleteDocumentTitle => 'Видалити документ?';

  @override
  String get deleteDocumentMessage => 'Цей документ і всі його сторінки буде видалено назавжди.';

  @override
  String get delete => 'Видалити';

  @override
  String get rename => 'Перейменувати';

  @override
  String get saveAsPdf => 'Зберегти як PDF';

  @override
  String get creatingPdf => 'Створення PDF...';

  @override
  String get pdfCreated => 'PDF успішно створено';

  @override
  String get pdfCreateFailed => 'Не вдалося створити PDF';

  @override
  String get exportDocument => 'Експортувати документ';

  @override
  String get chooseExportFormat => 'Виберіть формат експорту';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Об’єднати всі сторінки в один PDF-файл';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Експортувати сторінки як зображення JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Експортувати сторінки як зображення PNG';

  @override
  String get myDocuments => 'Мої документи';

  @override
  String get searchDocuments => 'Пошук документів...';

  @override
  String get clearSearch => 'Очистити пошук';

  @override
  String get noMatchingDocuments => 'Документів не знайдено.';

  @override
  String get sortDocuments => 'Сортувати документи';

  @override
  String get newestFirst => 'Спочатку новіші';

  @override
  String get oldestFirst => 'Спочатку старіші';

  @override
  String get sortAZ => 'За алфавітом (А–Я)';

  @override
  String get scanFirstDocument => 'Для початку відскануйте перший документ або імпортуйте фото.';

  @override
  String get shareApp => 'Поділитися застосунком';

  @override
  String get rateApp => 'Оцінити застосунок';

  @override
  String get checkForUpdates => 'Перевірити оновлення';

  @override
  String get help => 'Допомога';

  @override
  String get howToUse => 'Як користуватися';

  @override
  String get howToUseSubtitle => 'Дізнайтеся, як сканувати, редагувати, зберігати та ділитися';

  @override
  String get howToUseIntro => 'Скануйте, упорядковуйте, редагуйте та діліться документами за кілька кроків.';

  @override
  String get howToScanTitle => 'Сканування або імпорт';

  @override
  String get howToScanDescription => 'Відскануйте документ камерою або імпортуйте одне чи кілька фото з фотогалереї.';

  @override
  String get howToEditTitle => 'Перегляд і редагування';

  @override
  String get howToEditDescription => 'Обрізайте, повертайте, додавайте, видаляйте або змінюйте порядок сторінок перед збереженням.';

  @override
  String get howToSaveTitle => 'Збереження документа';

  @override
  String get howToSaveDescription => 'Назвіть документ і безпечно збережіть його в застосунку.';

  @override
  String get howToManageTitle => 'Керування документами';

  @override
  String get howToManageDescription => 'Відкривайте, шукайте, перейменовуйте, редагуйте або видаляйте збережені документи.';

  @override
  String get howToExportTitle => 'Поширення та експорт';

  @override
  String get howToUseTip => 'Порада: збережені документи залишаються в застосунку «Сканер документів», доки ви не експортуєте, не поширите або не видалите їх.';

  @override
  String get howToExportDescription => 'Ви можете будь-коли поділитися документами у форматі PDF, JPEG або PNG через інші застосунки.';

  @override
  String get recognizeText => 'Розпізнати текст';

  @override
  String get editPage => 'Редагувати сторінку';

  @override
  String get editPages => 'Редагувати сторінки';

  @override
  String get searchablePdf => 'PDF із можливістю пошуку';

  @override
  String get searchablePdfDescription => 'Оригінальні відскановані сторінки з текстом, доступним для пошуку';

  @override
  String get searchablePdfFailed => 'Не вдалося створити PDF із можливістю пошуку.';

  @override
  String get imageExportFailed => 'Не вдалося експортувати зображення.';

  @override
  String get recognizeTextFailed => 'Не вдалося розпізнати текст.';

  @override
  String get recognizedTextTitle => 'Розпізнаний текст';

  @override
  String get plainText => 'Звичайний текст';

  @override
  String get preserveFormat => 'Зберегти форматування';

  @override
  String get preserveFormatFailed => 'Не вдалося зберегти форматування тексту.';

  @override
  String get noTextFound => 'У цьому документі текст не знайдено.';

  @override
  String get textCopied => 'Текст скопійовано!';

  @override
  String get copyText => 'Копіювати текст';

  @override
  String get shareText => 'Поділитися текстом';

  @override
  String get cropDocument => 'Обрізати документ';

  @override
  String get crop => 'Обрізати';

  @override
  String get rotate => 'Повернути';

  @override
  String get addPage => 'Додати сторінку';

  @override
  String get scanNewPage => 'Сканувати нову сторінку';

  @override
  String get useDocumentScanner => 'Використати сканер документів';

  @override
  String get chooseFromPhotos => 'Вибрати з фото';

  @override
  String get selectOneOrMorePhotos => 'Виберіть одне або кілька фото';

  @override
  String get reorder => 'Змінити порядок';

  @override
  String get reorderPages => 'Змінити порядок сторінок';

  @override
  String get deleteCurrentPage => 'Видалити поточну сторінку';

  @override
  String get deletePageTitle => 'Видалити сторінку?';

  @override
  String get deletePageMessage => 'Цю сторінку буде видалено з документа.';

  @override
  String get saveChanges => 'Зберегти зміни';

  @override
  String get savingChanges => 'Збереження...';

  @override
  String get dragToReorder => 'Перетягніть, щоб змінити порядок';

  @override
  String get cropImageFailed => 'Не вдалося обрізати зображення.';

  @override
  String get rotateImageFailed => 'Не вдалося повернути зображення.';

  @override
  String get addScannedPageFailed => 'Не вдалося додати відскановану сторінку.';

  @override
  String get addPhotoFailed => 'Не вдалося додати фото.';

  @override
  String get saveChangesFailed => 'Не вдалося зберегти зміни.';

  @override
  String get done => 'Готово';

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
