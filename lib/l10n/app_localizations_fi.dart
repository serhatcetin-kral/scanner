// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Finnish (`fi`).
class AppLocalizationsFi extends AppLocalizations {
  AppLocalizationsFi([String locale = 'fi']) : super(locale);

  @override
  String get appName => 'Asiakirjaskanneri';

  @override
  String get selectLanguage => 'Valitse kieli';

  @override
  String get selectLanguageSubtitle => 'Valitse haluamasi kieli';

  @override
  String get english => 'English';

  @override
  String get turkish => 'Türkçe';

  @override
  String get continueButton => 'Jatka';

  @override
  String get scanDocuments => 'Skannaa asiakirjoja';

  @override
  String get scanDescription => 'Skannaa asiakirjoja ja muuta ne selkeiksi digitaalisiksi tiedostoiksi.';

  @override
  String get scanDocument => 'Skannaa asiakirja';

  @override
  String get importFromPhotos => 'Tuo kuvista';

  @override
  String get emptyDocuments => 'Skannatut asiakirjasi näkyvät täällä.';

  @override
  String get settings => 'Asetukset';

  @override
  String get language => 'Kieli';

  @override
  String get documents => 'Asiakirjat';

  @override
  String get recentScans => 'Viimeisimmät skannaukset';

  @override
  String get reviewScan => 'Tarkista skannaus';

  @override
  String get page => 'Sivu';

  @override
  String get deletePage => 'Poista sivu';

  @override
  String get saveDocument => 'Tallenna asiakirja';

  @override
  String get documentName => 'Asiakirjan nimi';

  @override
  String get documentNameHint => 'Kirjoita asiakirjan nimi';

  @override
  String get cancel => 'Peruuta';

  @override
  String get save => 'Tallenna';

  @override
  String get documentSaved => 'Asiakirja tallennettu';

  @override
  String get saveFailed => 'Asiakirjaa ei voitu tallentaa';

  @override
  String pageCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sivua',
      one: '1 sivu',
    );
    return '$_temp0';
  }

  @override
  String get noDocuments => 'Ei vielä tallennettuja asiakirjoja';

  @override
  String get renameDocument => 'Nimeä asiakirja uudelleen';

  @override
  String get deleteDocument => 'Poista asiakirja';

  @override
  String get newDocumentName => 'Asiakirjan uusi nimi';

  @override
  String get deleteDocumentTitle => 'Poistetaanko asiakirja?';

  @override
  String get deleteDocumentMessage => 'Tämä asiakirja ja kaikki sen sivut poistetaan pysyvästi.';

  @override
  String get delete => 'Poista';

  @override
  String get rename => 'Nimeä uudelleen';

  @override
  String get saveAsPdf => 'Tallenna PDF-muodossa';

  @override
  String get creatingPdf => 'Luodaan PDF-tiedostoa...';

  @override
  String get pdfCreated => 'PDF-tiedosto luotu';

  @override
  String get pdfCreateFailed => 'PDF-tiedostoa ei voitu luoda';

  @override
  String get exportDocument => 'Vie asiakirja';

  @override
  String get chooseExportFormat => 'Valitse vientimuoto';

  @override
  String get pdfFormat => 'PDF';

  @override
  String get pdfFormatDescription => 'Yhdistä kaikki sivut yhdeksi PDF-tiedostoksi';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get jpegFormatDescription => 'Vie sivut JPEG-kuvina';

  @override
  String get pngFormat => 'PNG';

  @override
  String get pngFormatDescription => 'Vie sivut PNG-kuvina';

  @override
  String get myDocuments => 'Omat asiakirjat';

  @override
  String get searchDocuments => 'Hae asiakirjoja...';

  @override
  String get clearSearch => 'Tyhjennä haku';

  @override
  String get noMatchingDocuments => 'Hakua vastaavia asiakirjoja ei löytynyt.';

  @override
  String get sortDocuments => 'Lajittele asiakirjat';

  @override
  String get newestFirst => 'Uusimmat ensin';

  @override
  String get oldestFirst => 'Vanhimmat ensin';

  @override
  String get sortAZ => 'A–Ö';

  @override
  String get scanFirstDocument => 'Skannaa ensimmäinen asiakirjasi tai tuo kuvia aloittaaksesi.';

  @override
  String get shareApp => 'Jaa sovellus';

  @override
  String get rateApp => 'Arvostele sovellus';

  @override
  String get checkForUpdates => 'Tarkista päivitykset';

  @override
  String get help => 'Ohje';

  @override
  String get howToUse => 'Käyttöohje';

  @override
  String get howToUseSubtitle => 'Opi skannaamaan, muokkaamaan, tallentamaan ja jakamaan';

  @override
  String get howToUseIntro => 'Skannaa, järjestä, muokkaa ja jaa asiakirjoja muutamassa vaiheessa.';

  @override
  String get howToScanTitle => 'Skannaa tai tuo';

  @override
  String get howToScanDescription => 'Skannaa asiakirja kameralla tai tuo yksi tai useampi kuva kuvakirjastostasi.';

  @override
  String get howToEditTitle => 'Tarkista ja muokkaa';

  @override
  String get howToEditDescription => 'Rajaa, kierrä, lisää, poista tai järjestä sivuja uudelleen ennen tallentamista.';

  @override
  String get howToSaveTitle => 'Tallenna asiakirjasi';

  @override
  String get howToSaveDescription => 'Anna asiakirjalle nimi ja tallenna se turvallisesti sovellukseen.';

  @override
  String get howToManageTitle => 'Hallitse asiakirjoja';

  @override
  String get howToManageDescription => 'Avaa, hae, nimeä uudelleen, muokkaa tai poista tallennettuja asiakirjoja.';

  @override
  String get howToExportTitle => 'Jaa ja vie';

  @override
  String get howToUseTip => 'Vinkki: Tallennetut asiakirjasi pysyvät Asiakirjaskannerissa, kunnes viet, jaat tai poistat ne.';

  @override
  String get howToExportDescription => 'Voit jakaa asiakirjasi milloin tahansa PDF-, JPEG- tai PNG-muodossa muiden sovellusten kautta.';

  @override
  String get recognizeText => 'Tunnista teksti';

  @override
  String get editPage => 'Muokkaa sivua';

  @override
  String get editPages => 'Muokkaa sivuja';

  @override
  String get searchablePdf => 'Haettava PDF';

  @override
  String get searchablePdfDescription => 'Alkuperäiset skannatut sivut, joiden tekstistä voi hakea';

  @override
  String get searchablePdfFailed => 'Haettavaa PDF-tiedostoa ei voitu luoda.';

  @override
  String get imageExportFailed => 'Kuvia ei voitu viedä.';

  @override
  String get recognizeTextFailed => 'Tekstiä ei voitu tunnistaa.';

  @override
  String get recognizedTextTitle => 'Tunnistettu teksti';

  @override
  String get plainText => 'Pelkkä teksti';

  @override
  String get preserveFormat => 'Säilytä muotoilu';

  @override
  String get preserveFormatFailed => 'Tekstin muotoilua ei voitu säilyttää.';

  @override
  String get noTextFound => 'Tästä asiakirjasta ei löytynyt tekstiä.';

  @override
  String get textCopied => 'Teksti kopioitu!';

  @override
  String get copyText => 'Kopioi teksti';

  @override
  String get shareText => 'Jaa teksti';

  @override
  String get cropDocument => 'Rajaa asiakirja';

  @override
  String get crop => 'Rajaa';

  @override
  String get rotate => 'Kierrä';

  @override
  String get addPage => 'Lisää sivu';

  @override
  String get scanNewPage => 'Skannaa uusi sivu';

  @override
  String get useDocumentScanner => 'Käytä asiakirjaskanneria';

  @override
  String get chooseFromPhotos => 'Valitse kuvista';

  @override
  String get selectOneOrMorePhotos => 'Valitse yksi tai useampi kuva';

  @override
  String get reorder => 'Muuta järjestystä';

  @override
  String get reorderPages => 'Järjestä sivut uudelleen';

  @override
  String get deleteCurrentPage => 'Poista nykyinen sivu';

  @override
  String get deletePageTitle => 'Poistetaanko sivu?';

  @override
  String get deletePageMessage => 'Tämä sivu poistetaan asiakirjasta.';

  @override
  String get saveChanges => 'Tallenna muutokset';

  @override
  String get savingChanges => 'Tallennetaan...';

  @override
  String get dragToReorder => 'Muuta järjestystä vetämällä';

  @override
  String get cropImageFailed => 'Kuvaa ei voitu rajata.';

  @override
  String get rotateImageFailed => 'Kuvaa ei voitu kiertää.';

  @override
  String get addScannedPageFailed => 'Skannattua sivua ei voitu lisätä.';

  @override
  String get addPhotoFailed => 'Kuvaa ei voitu lisätä.';

  @override
  String get saveChangesFailed => 'Muutoksia ei voitu tallentaa.';

  @override
  String get done => 'Valmis';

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
