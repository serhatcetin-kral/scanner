// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Escáner de documentos';

  @override
  String get selectLanguage => 'Seleccionar idioma';

  @override
  String get selectLanguageSubtitle => 'Elige tu idioma preferido';

  @override
  String get english => 'Inglés';

  @override
  String get turkish => 'Turco';

  @override
  String get continueButton => 'Continuar';

  @override
  String get scanDocuments => 'Escanear documentos';

  @override
  String get scanDescription => 'Escanea documentos y conviértelos en archivos digitales nítidos.';

  @override
  String get scanDocument => 'Escanear documento';

  @override
  String get importFromPhotos => 'Importar desde Fotos';

  @override
  String get emptyDocuments => 'Tus documentos escaneados aparecerán aquí.';

  @override
  String get settings => 'Configuración';

  @override
  String get language => 'Idioma';

  @override
  String get documents => 'Documentos';

  @override
  String get recentScans => 'Escaneos recientes';

  @override
  String get reviewScan => 'Revisar escaneo';

  @override
  String get page => 'Página';

  @override
  String get deletePage => 'Eliminar página';

  @override
  String get saveDocument => 'Guardar documento';

  @override
  String get documentName => 'Nombre del documento';

  @override
  String get documentNameHint => 'Introduce el nombre del documento';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get documentSaved => 'Documento guardado correctamente';

  @override
  String get saveFailed => 'No se pudo guardar el documento';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '1 página',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Todavía no hay documentos guardados';

  @override
  String get renameDocument => 'Cambiar nombre del documento';

  @override
  String get deleteDocument => 'Eliminar documento';

  @override
  String get newDocumentName => 'Nuevo nombre del documento';

  @override
  String get deleteDocumentTitle => '¿Eliminar documento?';

  @override
  String get deleteDocumentMessage => 'Este documento y todas sus páginas se eliminarán permanentemente.';

  @override
  String get delete => 'Eliminar';

  @override
  String get rename => 'Cambiar nombre';

  @override
  String get saveAsPdf => 'Guardar como PDF';

  @override
  String get creatingPdf => 'Creando PDF...';

  @override
  String get pdfCreated => 'PDF creado correctamente';

  @override
  String get pdfCreateFailed => 'No se pudo crear el PDF';

  @override
  String get exportDocument => 'Exportar documento';

  @override
  String get chooseExportFormat => 'Elegir formato de exportación';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Combina todas las páginas en un único archivo PDF';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Exporta las páginas como imágenes JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Exporta las páginas como imágenes PNG';

  @override
  String get myDocuments => 'Mis documentos';

  @override
  String get searchDocuments => 'Buscar documentos...';

  @override
  String get clearSearch => 'Borrar búsqueda';

  @override
  String get noMatchingDocuments => 'No se encontraron documentos que coincidan.';

  @override
  String get sortDocuments => 'Ordenar documentos';

  @override
  String get newestFirst => 'Más recientes primero';

  @override
  String get oldestFirst => 'Más antiguos primero';

  @override
  String get sortAZ => 'A–Z';

  @override
  String get scanFirstDocument => 'Escanea tu primer documento o importa fotos para comenzar.';

  @override
  String get shareApp => 'Compartir aplicación';

  @override
  String get rateApp => 'Valorar aplicación';

  @override
  String get checkForUpdates => 'Buscar actualizaciones';

  @override
  String get help => 'Ayuda';

  @override
  String get howToUse => 'Cómo usar la aplicación';

  @override
  String get howToUseSubtitle => 'Aprende a escanear, editar, guardar y compartir';

  @override
  String get howToUseIntro => 'Escanea, organiza, edita y comparte tus documentos en unos pocos pasos.';

  @override
  String get howToScanTitle => 'Escanear o importar';

  @override
  String get howToScanDescription => 'Escanea un documento con la cámara o importa una o varias fotos de tu galería.';

  @override
  String get howToEditTitle => 'Revisar y editar';

  @override
  String get howToEditDescription => 'Recorta, gira, añade, elimina o reordena las páginas antes de guardar.';

  @override
  String get howToSaveTitle => 'Guardar tu documento';

  @override
  String get howToSaveDescription => 'Asigna un nombre a tu documento y guárdalo de forma segura dentro de la aplicación.';

  @override
  String get howToManageTitle => 'Gestionar documentos';

  @override
  String get howToManageDescription => 'Abre, busca, cambia el nombre, edita o elimina tus documentos guardados.';

  @override
  String get howToExportTitle => 'Compartir y exportar';

  @override
  String get howToUseTip => 'Consejo: Tus documentos guardados permanecen en Document Scanner hasta que decidas exportarlos, compartirlos o eliminarlos.';

  @override
  String get howToExportDescription => 'Puedes compartir tus documentos en cualquier momento en formato PDF, JPEG o PNG mediante otras aplicaciones.';

  @override
  String get recognizeText => 'Reconocer texto';

  @override
  String get editPage => 'Editar página';

  @override
  String get editPages => 'Editar páginas';

  @override
  String get searchablePdf => 'PDF con texto buscable';

  @override
  String get searchablePdfDescription => 'Páginas escaneadas originales con texto que se puede buscar';

  @override
  String get searchablePdfFailed => 'No se pudo crear el PDF con texto buscable.';

  @override
  String get imageExportFailed => 'No se pudieron exportar las imágenes.';

  @override
  String get recognizeTextFailed => 'No se pudo reconocer el texto.';

  @override
  String get recognizedTextTitle => 'Texto reconocido';

  @override
  String get plainText => 'Texto sin formato';

  @override
  String get preserveFormat => 'Conservar formato';

  @override
  String get preserveFormatFailed => 'No se pudo conservar el formato del texto.';

  @override
  String get noTextFound => 'No se encontró texto en este documento.';

  @override
  String get textCopied => '¡Texto copiado!';

  @override
  String get copyText => 'Copiar texto';

  @override
  String get shareText => 'Compartir texto';

  @override
  String get cropDocument => 'Recortar documento';

  @override
  String get crop => 'Recortar';

  @override
  String get rotate => 'Girar';

  @override
  String get addPage => 'Añadir página';

  @override
  String get scanNewPage => 'Escanear nueva página';

  @override
  String get useDocumentScanner => 'Usar el escáner de documentos';

  @override
  String get chooseFromPhotos => 'Elegir de Fotos';

  @override
  String get selectOneOrMorePhotos => 'Selecciona una o varias fotos';

  @override
  String get reorder => 'Reordenar';

  @override
  String get reorderPages => 'Reordenar páginas';

  @override
  String get deleteCurrentPage => 'Eliminar página actual';

  @override
  String get deletePageTitle => '¿Eliminar página?';

  @override
  String get deletePageMessage => 'Esta página se eliminará del documento.';

  @override
  String get saveChanges => 'Guardar cambios';

  @override
  String get savingChanges => 'Guardando...';

  @override
  String get dragToReorder => 'Arrastra para reordenar';

  @override
  String get cropImageFailed => 'No se pudo recortar la imagen.';

  @override
  String get rotateImageFailed => 'No se pudo girar la imagen.';

  @override
  String get addScannedPageFailed => 'No se pudo añadir la página escaneada.';

  @override
  String get addPhotoFailed => 'No se pudo añadir la foto.';

  @override
  String get saveChangesFailed => 'No se pudieron guardar los cambios.';

  @override
  String get done => 'Listo';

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
