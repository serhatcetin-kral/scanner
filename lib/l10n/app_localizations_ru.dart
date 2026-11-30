// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'Сканер документов';

  @override
  String get selectLanguage => 'Выберите язык';

  @override
  String get selectLanguageSubtitle => 'Выберите предпочитаемый язык';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Продолжить';

  @override
  String get scanDocuments => 'Сканировать документы';

  @override
  String get scanDescription => 'Сканируйте документы и превращайте их в качественные цифровые файлы.';

  @override
  String get scanDocument => 'Сканировать документ';

  @override
  String get importFromPhotos => 'Импортировать из фото';

  @override
  String get emptyDocuments => 'Здесь появятся ваши отсканированные документы.';

  @override
  String get settings => 'Настройки';

  @override
  String get language => 'Язык';

  @override
  String get documents => 'Документы';

  @override
  String get recentScans => 'Недавние сканы';

  @override
  String get reviewScan => 'Просмотр скана';

  @override
  String get page => 'Страница';

  @override
  String get deletePage => 'Удалить страницу';

  @override
  String get saveDocument => 'Сохранить документ';

  @override
  String get documentName => 'Название документа';

  @override
  String get documentNameHint => 'Введите название документа';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get documentSaved => 'Документ успешно сохранён';

  @override
  String get saveFailed => 'Не удалось сохранить документ';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count страницы',
      many: '$count страниц',
      few: '$count страницы',
      one: '1 страница',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Сохранённых документов пока нет';

  @override
  String get renameDocument => 'Переименовать документ';

  @override
  String get deleteDocument => 'Удалить документ';

  @override
  String get newDocumentName => 'Новое название документа';

  @override
  String get deleteDocumentTitle => 'Удалить документ?';

  @override
  String get deleteDocumentMessage => 'Этот документ и все его страницы будут удалены без возможности восстановления.';

  @override
  String get delete => 'Удалить';

  @override
  String get rename => 'Переименовать';

  @override
  String get saveAsPdf => 'Сохранить как PDF';

  @override
  String get creatingPdf => 'Создание PDF...';

  @override
  String get pdfCreated => 'PDF успешно создан';

  @override
  String get pdfCreateFailed => 'Не удалось создать PDF';

  @override
  String get exportDocument => 'Экспортировать документ';

  @override
  String get chooseExportFormat => 'Выберите формат экспорта';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Объединить все страницы в один PDF-файл';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Экспортировать страницы как изображения JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Экспортировать страницы как изображения PNG';

  @override
  String get myDocuments => 'Мои документы';

  @override
  String get searchDocuments => 'Поиск документов...';

  @override
  String get clearSearch => 'Очистить поиск';

  @override
  String get noMatchingDocuments => 'Документы не найдены.';

  @override
  String get sortDocuments => 'Сортировка документов';

  @override
  String get newestFirst => 'Сначала новые';

  @override
  String get oldestFirst => 'Сначала старые';

  @override
  String get sortAZ => 'А–Я';

  @override
  String get scanFirstDocument => 'Чтобы начать, отсканируйте первый документ или импортируйте фотографии.';

  @override
  String get shareApp => 'Поделиться приложением';

  @override
  String get rateApp => 'Оценить приложение';

  @override
  String get checkForUpdates => 'Проверить обновления';

  @override
  String get help => 'Помощь';

  @override
  String get howToUse => 'Как пользоваться';

  @override
  String get howToUseSubtitle => 'Узнайте, как сканировать, редактировать, сохранять и отправлять документы';

  @override
  String get howToUseIntro => 'Сканируйте, упорядочивайте, редактируйте и отправляйте документы за несколько простых шагов.';

  @override
  String get howToScanTitle => 'Сканирование или импорт';

  @override
  String get howToScanDescription => 'Отсканируйте документ камерой или импортируйте одну или несколько фотографий из галереи.';

  @override
  String get howToEditTitle => 'Просмотр и редактирование';

  @override
  String get howToEditDescription => 'Обрезайте, поворачивайте, добавляйте, удаляйте или меняйте порядок страниц перед сохранением.';

  @override
  String get howToSaveTitle => 'Сохранение документа';

  @override
  String get howToSaveDescription => 'Назовите документ и безопасно сохраните его внутри приложения.';

  @override
  String get howToManageTitle => 'Управление документами';

  @override
  String get howToManageDescription => 'Открывайте, ищите, переименовывайте, редактируйте и удаляйте сохранённые документы.';

  @override
  String get howToExportTitle => 'Отправка и экспорт';

  @override
  String get howToUseTip => 'Совет: сохранённые документы остаются в приложении «Сканер документов», пока вы не решите экспортировать, отправить или удалить их.';

  @override
  String get howToExportDescription => 'Вы можете в любой момент отправить документы через другие приложения в формате PDF, JPEG или PNG.';

  @override
  String get recognizeText => 'Распознать текст';

  @override
  String get editPage => 'Редактировать страницу';

  @override
  String get editPages => 'Редактировать страницы';

  @override
  String get searchablePdf => 'PDF с поиском по тексту';

  @override
  String get searchablePdfDescription => 'Исходные отсканированные страницы с возможностью поиска по тексту';

  @override
  String get searchablePdfFailed => 'Не удалось создать PDF с поиском по тексту.';

  @override
  String get imageExportFailed => 'Не удалось экспортировать изображения.';

  @override
  String get recognizeTextFailed => 'Не удалось распознать текст.';

  @override
  String get recognizedTextTitle => 'Распознанный текст';

  @override
  String get plainText => 'Обычный текст';

  @override
  String get preserveFormat => 'Сохранить форматирование';

  @override
  String get preserveFormatFailed => 'Не удалось сохранить форматирование текста.';

  @override
  String get noTextFound => 'В этом документе текст не найден.';

  @override
  String get textCopied => 'Текст скопирован!';

  @override
  String get copyText => 'Копировать текст';

  @override
  String get shareText => 'Поделиться текстом';

  @override
  String get cropDocument => 'Обрезать документ';

  @override
  String get crop => 'Обрезать';

  @override
  String get rotate => 'Повернуть';

  @override
  String get addPage => 'Добавить страницу';

  @override
  String get scanNewPage => 'Сканировать новую страницу';

  @override
  String get useDocumentScanner => 'Использовать сканер документов';

  @override
  String get chooseFromPhotos => 'Выбрать из фото';

  @override
  String get selectOneOrMorePhotos => 'Выберите одну или несколько фотографий';

  @override
  String get reorder => 'Изменить порядок';

  @override
  String get reorderPages => 'Изменить порядок страниц';

  @override
  String get deleteCurrentPage => 'Удалить текущую страницу';

  @override
  String get deletePageTitle => 'Удалить страницу?';

  @override
  String get deletePageMessage => 'Эта страница будет удалена из документа.';

  @override
  String get saveChanges => 'Сохранить изменения';

  @override
  String get savingChanges => 'Сохранение...';

  @override
  String get dragToReorder => 'Перетащите, чтобы изменить порядок';

  @override
  String get cropImageFailed => 'Не удалось обрезать изображение.';

  @override
  String get rotateImageFailed => 'Не удалось повернуть изображение.';

  @override
  String get addScannedPageFailed => 'Не удалось добавить отсканированную страницу.';

  @override
  String get addPhotoFailed => 'Не удалось добавить фотографию.';

  @override
  String get saveChangesFailed => 'Не удалось сохранить изменения.';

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
