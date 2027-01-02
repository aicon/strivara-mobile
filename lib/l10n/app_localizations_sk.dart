// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Slovak (`sk`).
class AppLocalizationsSk extends AppLocalizations {
  AppLocalizationsSk([String locale = 'sk']) : super(locale);

  @override
  String get error => 'Chyba';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Zrušiť';

  @override
  String get save => 'Uložiť';

  @override
  String get back => 'Späť';

  @override
  String get requiredField => 'Toto pole je povinné';

  @override
  String get invalidUrl => 'Zadajte platnú adresu URL';

  @override
  String get errorActivityUploadFailed => 'Aktivitu sa nepodarilo nahrať';

  @override
  String errorActivityUploadFailedWithDetails(String details) {
    return 'Aktivitu sa nepodarilo nahrať: $details';
  }

  @override
  String get errorActivityIngestionUnsupportedFormat =>
      'Formát súboru nie je podporovaný';

  @override
  String get errorActivityIngestionInvalidFile =>
      'Súbor je poškodený alebo sa nedá prečítať';

  @override
  String get errorActivityIngestionNoActivitiesFound =>
      'V súbore sa nenašli žiadne aktivity';

  @override
  String get errorActivityIngestionProcessingFailed =>
      'Pri importe aktivity sa vyskytla chyba. Skúste to znova.';

  @override
  String get errorActivityIngestionProviderUnavailable =>
      'Poskytovateľ aktivít momentálne nie je dostupný. Skúste to neskôr.';

  @override
  String get errorActivityUploadNotConfigured =>
      'Nahrávanie aktivít ešte nie je nastavené';

  @override
  String get errorActivityGpxCleanupFailed =>
      'Dočasný súbor aktivity sa nepodarilo odstrániť';

  @override
  String get errorActivityGpxFileWriteFailed =>
      'Súbor na nahranie aktivity sa nepodarilo pripraviť';

  @override
  String get errorActivityLocalActivityNotFound =>
      'Túto miestnu aktivitu sa nepodarilo nájsť';

  @override
  String get errorActivityLocalDeleteFailed =>
      'Miestnu aktivitu sa nepodarilo odstrániť';

  @override
  String get errorActivityLocalGpxMissing =>
      'Miestny súbor GPX nie je k dispozícii';

  @override
  String get errorActivityLocalLoadFailed =>
      'Miestne aktivity sa nepodarilo načítať';

  @override
  String get errorActivityLocalRecordInvalid =>
      'Túto aktivitu sa nepodarilo uložiť';

  @override
  String get errorActivityLocalSaveFailed =>
      'Aktivitu sa nepodarilo uložiť miestne';

  @override
  String get errorActivitySummaryFailed =>
      'Nepodarilo sa načítať súhrn aktivít';

  @override
  String get errorFetchProvidersFailed =>
      'Poskytovateľov prihlásenia sa nepodarilo načítať';

  @override
  String errorFetchProvidersFailedWithDetails(String details) {
    return 'Poskytovateľov prihlásenia sa nepodarilo načítať: $details';
  }

  @override
  String get errorFetchServerSettingsFailed =>
      'Nastavenia servera sa nepodarilo načítať';

  @override
  String errorFetchServerSettingsFailedWithDetails(String details) {
    return 'Nastavenia servera sa nepodarilo načítať: $details';
  }

  @override
  String get errorHealthGpxBuildFailed =>
      'Cvičenie sa nepodarilo previesť na GPX';

  @override
  String get errorHealthImportFailed => 'Cvičenie sa nepodarilo importovať';

  @override
  String errorHealthImportFailedWithDetails(String details) {
    return 'Nepodarilo sa importovať cvičenie: $details';
  }

  @override
  String get errorHealthPermissionDenied =>
      'Prístup k zdravotným údajom bol odmietnutý';

  @override
  String get errorHealthReadFailed => 'Nepodarilo sa prečítať zdravotné údaje';

  @override
  String get errorHealthWriteFailed =>
      'Could not write the activity to Health Connect';

  @override
  String get errorLoginError => 'Nepodarilo sa prihlásiť';

  @override
  String errorLoginErrorWithDetails(String details) {
    return 'Nepodarilo sa prihlásiť: $details';
  }

  @override
  String get errorLoginFailed => 'Prihlásenie zlyhalo';

  @override
  String errorLoginFailedWithDetails(String details) {
    return 'Prihlásenie zlyhalo: $details';
  }

  @override
  String get errorMfaVerificationError => 'Kód MFA sa nepodarilo overiť';

  @override
  String errorMfaVerificationErrorWithDetails(String details) {
    return 'Kód MFA sa nepodarilo overiť: $details';
  }

  @override
  String get errorMfaVerificationFailed => 'Overenie MFA zlyhalo';

  @override
  String errorMfaVerificationFailedWithDetails(String details) {
    return 'Overenie MFA zlyhalo: $details';
  }

  @override
  String get errorNoSessionIdReceived =>
      'Zo servera nebolo prijaté žiadne ID relácie';

  @override
  String get errorNotAuthenticated => 'Nie ste prihlásení';

  @override
  String get errorPkceVerifierMissingRestartLogin =>
      'Overovateľ prihlásenia sa nenašiel. Začnite prihlásenie znova.';

  @override
  String get errorServerUrlNotConfigured =>
      'Adresa URL servera nie je nastavená';

  @override
  String get errorInsecureTransportNotAllowed =>
      'Tento server vyžaduje zabezpečené pripojenie (HTTPS)';

  @override
  String get errorSessionExpired =>
      'Platnosť vašej relácie vypršala. Prihláste sa znova.';

  @override
  String get errorSsoTokenExchangeError =>
      'Prihlásenie cez SSO sa nepodarilo dokončiť';

  @override
  String errorSsoTokenExchangeErrorWithDetails(String details) {
    return 'Prihlásenie cez SSO sa nepodarilo dokončiť: $details';
  }

  @override
  String get errorTokenExchangeFailed => 'Výmena tokenov zlyhala';

  @override
  String errorTokenExchangeFailedWithDetails(String details) {
    return 'Výmena tokenov zlyhala: $details';
  }

  @override
  String get errorRequestTimeout =>
      'Vypršal časový limit požiadavky. Skontrolujte pripojenie a skúste to znova.';

  @override
  String get errorSecureStorageDeleteFailed =>
      'Zo zabezpečeného úložiska nie je možné odstrániť. Úložisko zariadenia nemusí byť dostupné.';

  @override
  String get errorSecureStorageReadFailed =>
      'Zo zabezpečeného úložiska nie je možné čítať. Úložisko zariadenia nemusí byť dostupné.';

  @override
  String get errorSecureStorageWriteFailed =>
      'Do zabezpečeného úložiska nie je možné zapisovať. Úložisko zariadenia nemusí byť dostupné.';

  @override
  String get errorUnexpectedResponseFormat =>
      'Server vrátil neočakávanú odpoveď';

  @override
  String get errorUnsupportedHttpMethod => 'Nepodporovaná metóda HTTP';

  @override
  String errorUnsupportedHttpMethodWithDetails(String details) {
    return 'Nepodporovaná metóda HTTP: $details';
  }

  @override
  String get loginTitle => 'Prihlásenie';

  @override
  String get login => 'Prihlásiť sa';

  @override
  String get logout => 'Odhlásiť sa';

  @override
  String get logoutConfirmTitle => 'Odhlásiť sa';

  @override
  String get logoutConfirmMessage => 'Naozaj sa chcete odhlásiť?';

  @override
  String get logoutServerFailedWarning =>
      'Odhlásenie zo servera zlyhalo, ale odhlásenie prebehlo miestne';

  @override
  String get ssoBrowserLaunchFailed =>
      'Prihlásenie cez SSO sa nepodarilo otvoriť v systémovom prehliadači';

  @override
  String ssoSignInWith(String provider) {
    return 'Prihlásiť sa cez $provider';
  }

  @override
  String get ssoOrDivider => 'ALEBO';

  @override
  String get next => 'Ďalej';

  @override
  String get username => 'Používateľské meno';

  @override
  String get usernameHint => 'Zadajte svoje používateľské meno';

  @override
  String get password => 'Heslo';

  @override
  String get passwordHint => 'Zadajte svoje heslo';

  @override
  String get showPassword => 'Zobraziť heslo';

  @override
  String get mfaTitle => 'Dvojfaktorové overenie';

  @override
  String get mfaCode => 'Kód MFA';

  @override
  String get mfaCodeHint => 'Zadajte 6-miestny kód';

  @override
  String get mfaCodeRequired => 'Zadajte kód MFA';

  @override
  String get verify => 'Overiť';

  @override
  String get activityDiscard => 'Zahodiť';

  @override
  String get activityDiscardConfirmMessage =>
      'Týmto sa odstránia zaznamenané body tejto aktivity.';

  @override
  String get activityDiscardConfirmTitle => 'Zahodiť aktivitu?';

  @override
  String get activityLocationPermissionDenied =>
      'Na zaznamenanie aktivity sa vyžaduje povolenie polohy.';

  @override
  String get activityLocationPermissionDeniedForever =>
      'Povolenie polohy je zablokované. Otvorte nastavenia a povoľte prístup k polohe.';

  @override
  String get activityLocationServiceDisabled =>
      'Služby určovania polohy sú vypnuté.';

  @override
  String get activityLocationStreamFailed =>
      'Aktualizácie polohy sa neočakávane zastavili.';

  @override
  String get activityGpxGenerationFailed =>
      'Súbor GPX aktivity sa nepodarilo vytvoriť.';

  @override
  String get activityLocalSaveFailed =>
      'Túto aktivitu sa nepodarilo uložiť do tohto zariadenia.';

  @override
  String get activityOpenSettings => 'Otvoriť nastavenia';

  @override
  String get activityPause => 'Pozastaviť';

  @override
  String get activityRecordingEmpty => 'Nezaznamenali sa žiadne body GPS.';

  @override
  String get activityRecordingFailed => 'Záznam zlyhal.';

  @override
  String get activityResume => 'Pokračovať';

  @override
  String get activityRetryUpload => 'Skúsiť nahrať znova';

  @override
  String get activityDone => 'Hotovo';

  @override
  String get activityViewHistory => 'Zobraziť históriu';

  @override
  String get activityDeleteLocal => 'Odstrániť miestnu kópiu';

  @override
  String get activityExportGpx => 'Zdieľať súbor GPX';

  @override
  String get activityExportGpxSubject => 'GPX aktivity Strivara';

  @override
  String get activityDeleteLocalConfirmTitle => 'Odstrániť miestnu aktivitu?';

  @override
  String get activityDeleteLocalConfirmMessage =>
      'Týmto sa z tohto zariadenia odstráni záznam miestnej aktivity a súbor GPX.';

  @override
  String get activityStart => 'Spustiť';

  @override
  String get activityBackgroundPermissionTitle =>
      'Povoliť sledovanie na pozadí?';

  @override
  String get activityBackgroundPermissionMessage =>
      'Strivara vyžaduje polohu na pozadí nastavenú na Vždy, aby záznam pokračoval, keď je aplikácia na pozadí, obrazovka je uzamknutá alebo prepnete aplikáciu.';

  @override
  String get activityBackgroundPermissionContinue => 'Pokračovať';

  @override
  String get activityBackgroundPermissionRequired =>
      'Sledovanie na pozadí na iPhone a iPad vyžaduje polohu nastavenú na Vždy.';

  @override
  String get activityBackgroundPermissionSettingsTitle =>
      'Sledovanie na pozadí je vypnuté';

  @override
  String get activityBackgroundPermissionSettingsMessage =>
      'Ak chcete spoľahlivo zaznamenávať na pozadí alebo pri uzamknutej obrazovke, otvorte Nastavenia a nastavte Polohu na Vždy pre Strivara.';

  @override
  String get activityTrackingNotificationTitle => 'Zaznamenávanie aktivity';

  @override
  String get activityTrackingNotificationText =>
      'Strivara sleduje vašu polohu, aby zaznamenal túto aktivitu.';

  @override
  String get activityStatDistance => 'Vzdialenosť';

  @override
  String get activityStatDuration => 'Čas';

  @override
  String get activityStatSpeed => 'Rýchlosť';

  @override
  String get activityStatPace => 'Tempo';

  @override
  String get activityStatMaxSpeed => 'Najvyššia rýchlosť';

  @override
  String get activityStatElevationGain => 'Prevýšenie';

  @override
  String get activityStatHeartRate => 'Tep';

  @override
  String get activityStatAvgHeartRate => 'Priem. tep';

  @override
  String get activityStatPower => 'Výkon';

  @override
  String get activityStatAvgPower => 'Priem. výkon';

  @override
  String get activityStatCadence => 'Kadencia';

  @override
  String get activityStatAvgCadence => 'Priem. kadencia';

  @override
  String get activityStop => 'Zastaviť';

  @override
  String get activityStopAndSave => 'Zastaviť a uložiť';

  @override
  String get activityStopConfirmMessage =>
      'Vyberte, či chcete tento záznam ponechať, alebo zahodiť.';

  @override
  String get activityStopConfirmTitle => 'Ukončiť aktivitu?';

  @override
  String get activityStopping => 'Zastavovanie';

  @override
  String get activityTypeTrailRun => 'Trail run';

  @override
  String get activityTypeVirtualRun => 'Virtual run';

  @override
  String get activityTypeGravelRide => 'Gravel ride';

  @override
  String get activityTypeMtbRide => 'MTB ride';

  @override
  String get activityTypeVirtualRide => 'Virtual ride';

  @override
  String get activityTypeLapSwimming => 'Lap swimming';

  @override
  String get activityTypeOpenWaterSwimming => 'Open water swimming';

  @override
  String get activityTypeRowing => 'Rowing';

  @override
  String get activityTypeYoga => 'Yoga';

  @override
  String get activityTypeAlpineSki => 'Alpine ski';

  @override
  String get activityTypeNordicSki => 'Nordic ski';

  @override
  String get activityTypeSnowboard => 'Snowboard';

  @override
  String get activityTypeTransition => 'Transition';

  @override
  String get activityTypeStrengthTraining => 'Strength training';

  @override
  String get activityTypeCrossfit => 'Crossfit';

  @override
  String get activityTypeTennis => 'Tennis';

  @override
  String get activityTypeTableTennis => 'Table tennis';

  @override
  String get activityTypeBadminton => 'Badminton';

  @override
  String get activityTypeSquash => 'Squash';

  @override
  String get activityTypeRacquetball => 'Racquetball';

  @override
  String get activityTypePickleball => 'Pickleball';

  @override
  String get activityTypeCommutingRide => 'Commuting ride';

  @override
  String get activityTypeIndoorRide => 'Indoor ride';

  @override
  String get activityTypeMixedSurfaceRide => 'Mixed surface ride';

  @override
  String get activityTypeWindsurf => 'Windsurf';

  @override
  String get activityTypeIndoorWalk => 'Indoor walk';

  @override
  String get activityTypeStandUpPaddling => 'Stand up paddling';

  @override
  String get activityTypeSurf => 'Surf';

  @override
  String get activityTypeTrackRun => 'Track run';

  @override
  String get activityTypeEbikeRide => 'E-Bike ride';

  @override
  String get activityTypeEbikeMountainRide => 'E-Mountain Bike ride';

  @override
  String get activityTypeIceSkate => 'Ice skate';

  @override
  String get activityTypeSoccer => 'Soccer';

  @override
  String get activityTypePadel => 'Padel';

  @override
  String get activityTypeTreadmill => 'Treadmill';

  @override
  String get activityTypeCardioTraining => 'Cardio training';

  @override
  String get activityTypeKayaking => 'Kayaking';

  @override
  String get activityTypeSailing => 'Sailing';

  @override
  String get activityTypeSnowShoeing => 'Snow shoeing';

  @override
  String get activityTypeInlineSkating => 'Inline skating';

  @override
  String get activityTypeHiit => 'HIIT';

  @override
  String get activityTypeJumpRope => 'Jump rope';

  @override
  String get settingsActivityTypes => 'Activity types';

  @override
  String get settingsActivityTypesHelp =>
      'Choose which sports appear when starting a recording and their order.';

  @override
  String get activityTypeHike => 'Turistika';

  @override
  String get activityTypeLabel => 'Typ aktivity';

  @override
  String get activityTypeOther => 'Iné';

  @override
  String get activityTypeRide => 'Cyklistika';

  @override
  String get activityTypeRun => 'Beh';

  @override
  String get activityTypeWalk => 'Chôdza';

  @override
  String get activityTitlePeriodEarlyMorning => 'Early Morning';

  @override
  String get activityTitlePeriodMorning => 'Morning';

  @override
  String get activityTitlePeriodLateMorning => 'Late Morning';

  @override
  String get activityTitlePeriodAfternoon => 'Afternoon';

  @override
  String get activityTitlePeriodEvening => 'Evening';

  @override
  String get activityTitlePeriodNight => 'Night';

  @override
  String get activityUploadFailed => 'Nahrávanie zlyhalo';

  @override
  String get activityUploadCleanupFailed => 'Nahraté, ale čistenie zlyhalo';

  @override
  String get activityUploadReady => 'Pripravené na nahranie';

  @override
  String get activityUploaded => 'Nahraté';

  @override
  String get activityUploading => 'Nahrávanie';

  @override
  String get activityUploadStatusPending => 'Čaká';

  @override
  String get activityUploadStatusUploaded => 'Nahraté';

  @override
  String get activityUploadStatusFailed => 'Zlyhalo';

  @override
  String get activityHistoryTitle => 'História aktivít';

  @override
  String get activityHistorySettingsSubtitle =>
      'Dokončené aktivity uložené v tomto zariadení';

  @override
  String get activityRetainUploadedGpx => 'Ponechať nahraté súbory GPX';

  @override
  String get activityRetainUploadedGpxSubtitle =>
      'Po nahraní ukladá dokončené súbory trás do súkromného úložiska aplikácie.';

  @override
  String get activityAutoPauseTitle => 'Automatická pauza';

  @override
  String get activityAutoPauseSubtitle =>
      'Automaticky pozastaví, keď sa prestanete pohybovať';

  @override
  String get activityAutoPauseToggleLabel => 'Automaticky pozastaviť';

  @override
  String get activityAutoPauseToggleDescription =>
      'Nahrávanie sa automaticky pozastaví, keď sa prestanete pohybovať, a obnoví sa, keď sa znova začnete pohybovať.';

  @override
  String get activityAutoPauseDelayHelperText =>
      'Vyberte, ako dlho čakať bez pohybu pred pozastavením.';

  @override
  String activityAutoPauseDelayOptionLabel(int seconds) {
    return '$seconds sekúnd';
  }

  @override
  String get activityAutoPausedIndicator => 'Automaticky pozastavené';

  @override
  String get audioAnnouncementsAutoPaused => 'Nahrávanie pozastavené';

  @override
  String get audioAnnouncementsAutoResumed => 'Nahrávanie obnovené';

  @override
  String get activityHistoryEmpty =>
      'V tomto zariadení nie sú uložené žiadne dokončené aktivity.';

  @override
  String get activityHistoryLoadFailed =>
      'Miestne aktivity sa nepodarilo načítať.';

  @override
  String get activityHistoryRefresh => 'Obnoviť';

  @override
  String get activityHistoryLocalActivities => 'Miestne aktivity';

  @override
  String activityHistoryEntryTitle(String activityType, String endedAt) {
    return '$activityType • $endedAt';
  }

  @override
  String activityHistoryDuration(String duration) {
    return 'Trvanie: $duration';
  }

  @override
  String activityHistoryDistance(String distance) {
    return 'Vzdialenosť: $distance';
  }

  @override
  String activityHistoryUploadStatus(String status) {
    return 'Nahranie: $status';
  }

  @override
  String get activityHistoryLoadMore => 'Načítať viac';

  @override
  String get activityHistoryDetailsTitle => 'Podrobnosti aktivity';

  @override
  String get activityHistoryDetailsMissing =>
      'Táto miestna aktivita už nie je k dispozícii.';

  @override
  String get activityHistorySummary => 'Súhrn';

  @override
  String get activityHistoryActions => 'Akcie';

  @override
  String get activityHistoryType => 'Typ';

  @override
  String get activityHistoryStartedAt => 'Začaté';

  @override
  String get activityHistoryEndedAt => 'Ukončené';

  @override
  String get activityHistoryDurationLabel => 'Trvanie';

  @override
  String get activityHistoryDistanceLabel => 'Vzdialenosť';

  @override
  String get activityHistoryAverageSpeed => 'Priemerná rýchlosť';

  @override
  String get activityHistoryPointCount => 'Body GPS';

  @override
  String get activityHistoryUploadStatusLabel => 'Nahranie';

  @override
  String get activityHistoryGpxStatus => 'Súbor GPX';

  @override
  String get activityHistoryGpxAvailable => 'Uložené v tomto zariadení';

  @override
  String get activityHistoryGpxMissing =>
      'Nie je k dispozícii v tomto zariadení';

  @override
  String get strivaraTab => 'Strivara';

  @override
  String get webViewServerRequired => 'Connect a server to open Strivara.';

  @override
  String webViewDownloadSaved(String name) {
    return 'Downloaded: $name';
  }

  @override
  String get webViewDownloadFailed => 'Download failed';

  @override
  String get webViewOfflineMessage => 'No internet connection';

  @override
  String get webViewServerUnavailableMessage =>
      'The server is currently unreachable';

  @override
  String get webViewRetry => 'Try again';

  @override
  String get mapTab => 'Mapa';

  @override
  String get myLocation => 'Moja poloha';

  @override
  String get widgetStartRecording => 'Spustiť nahrávanie';

  @override
  String get widgetStop => 'Stop';

  @override
  String get widgetResume => 'Pokračovať';

  @override
  String get widgetFinish => 'Dokončiť';

  @override
  String get widgetWeeklyProgress => 'Týždenný pokrok';

  @override
  String get widgetTime => 'Čas';

  @override
  String get widgetPaused => 'Pozastavené';

  @override
  String get settingsTab => 'Nastavenia';

  @override
  String get settingsScreen => 'Nastavenia';

  @override
  String get deviceAccessTitle => 'Prístup k zariadeniu';

  @override
  String get deviceAccessSubtitle =>
      'Spravujte prístup k údajom o polohe a zdraví';

  @override
  String get deviceAccessLocationSection => 'Poloha';

  @override
  String get deviceAccessHealthSection => 'Zdravotné údaje';

  @override
  String get deviceAccessLocationTitle => 'Prístup k polohe';

  @override
  String get deviceAccessHealthTitle => 'Prístup k zdravotným údajom';

  @override
  String get deviceAccessChecking => 'Kontroluje sa prístup…';

  @override
  String get deviceAccessLocationServicesOff => 'Lokalizačné služby sú vypnuté';

  @override
  String get deviceAccessLocationAlways => 'Povolené po celú dobu';

  @override
  String get deviceAccessLocationWhileUsing =>
      'Povolené pri používaní aplikácie';

  @override
  String get deviceAccessLocationBlocked =>
      'Blokované v systémových nastaveniach';

  @override
  String get deviceAccessLocationNotAllowed => 'Nie je povolené';

  @override
  String get deviceAccessHealthUnavailable =>
      'Nie je k dispozícii na tomto zariadení';

  @override
  String get deviceAccessHealthRequired => 'Vyžaduje sa Health Connect';

  @override
  String get deviceAccessHealthSetUp => 'Zdravotný prístup nastavený';

  @override
  String get deviceAccessHealthNeedsAttention =>
      'Prístup si vyžaduje pozornosť';

  @override
  String get deviceAccessHealthNotConnected => 'Nepripojené';

  @override
  String get language => 'Jazyk';

  @override
  String get languageSystemDefault => 'Predvolené podľa systému';

  @override
  String get serverSettings => 'Server';

  @override
  String get signInConnectServer => 'Prihlásiť sa';

  @override
  String get signInConnectServerSubtitle =>
      'Zaznamenávajte offline teraz a aktivity synchronizujte neskôr';

  @override
  String get serverSettingsTitle => 'Nastavenia servera';

  @override
  String connectedToServer(String server) {
    return 'Pripojené k $server';
  }

  @override
  String get loggedIn => 'Prihlásené';

  @override
  String get notConfigured => 'Nenastavené';

  @override
  String get notLoggedIn => 'Neprihlásené';

  @override
  String get serverUrl => 'Adresa URL servera';

  @override
  String get serverProtocol => 'Protokol';

  @override
  String get serverUrlHint => 'priklad.com';

  @override
  String get warnHttpServerUrlTitle => 'Nezabezpečené pripojenie';

  @override
  String get warnHttpServerUrlMessage =>
      'Táto adresa URL servera používa nešifrované HTTP. Vaše prihlasovacie údaje a údaje budú prenášané bez šifrovania. Pokračujte iba vtedy, ak rozumiete riziku a prijímate ho.';

  @override
  String get warnHttpServerUrlConfirm => 'Napriek tomu pokračovať';

  @override
  String get tileServerUrl => 'Adresa URL servera mapových dlaždíc';

  @override
  String get tileServerUrlHint => 'https://tile.openstreetmap.org/...';

  @override
  String get tileServerHostWarningTitle => 'Iný hostiteľ servera dlaždíc';

  @override
  String get tileServerHostWarningMessage =>
      'Hostiteľ servera dlaždíc sa líši od hostiteľa vášho servera Strivara. Dlaždice sa načítajú zo servera tretej strany. Chcete pokračovať?';

  @override
  String get savedSuccessfully => 'Nastavenia boli úspešne uložené';

  @override
  String get mapShowHeartRateDuringRecording =>
      'Zobrazovať tep na mape počas záznamu';

  @override
  String get mapShowHeartRateDuringRecordingSubtitle =>
      'Plávajúci ukazovateľ tepu nad mapou počas aktivity';

  @override
  String get diagnostics => 'Diagnostika';

  @override
  String get diagnosticsSubtitle =>
      'Správa o párovaní Bluetooth blízkych senzorov';

  @override
  String get sourceCode => 'GitHub';

  @override
  String get sourceCodeSubtitle => 'github.com/aicon/strivara-mobile';

  @override
  String get openLinkFailed => 'Odkaz sa nepodarilo otvoriť';

  @override
  String get diagnosticsTitle => 'Diagnostika';

  @override
  String get diagnosticsCollection => 'Zhromažďovanie';

  @override
  String get diagnosticsEnable => 'Zhromažďovať diagnostiku';

  @override
  String get diagnosticsEnableSubtitle =>
      'Ukladať nedávne udalosti a chyby aplikácie v tomto zariadení';

  @override
  String get diagnosticsDisabled =>
      'Zhromažďovanie diagnostiky je vypnuté. Zapnite ho, ak chcete začať zaznamenávať udalosti a chyby aplikácie v tomto zariadení.';

  @override
  String get diagnosticsEmpty =>
      'Zatiaľ neboli zachytené žiadne diagnostické údaje.';

  @override
  String get diagnosticsCopy => 'Kopírovať';

  @override
  String get diagnosticsCopied => 'Diagnostika skopírovaná';

  @override
  String get diagnosticsClear => 'Vymazať';

  @override
  String get diagnosticsCleared => 'Diagnostika vymazaná';

  @override
  String get diagnosticsSummary => 'Súhrn';

  @override
  String get diagnosticsLastUpdated => 'Naposledy aktualizované';

  @override
  String diagnosticsEventsCount(int count) {
    return 'Udalosti: $count';
  }

  @override
  String diagnosticsErrorsCount(int count) {
    return 'Chyby: $count';
  }

  @override
  String get diagnosticsEvents => 'Udalosti';

  @override
  String get diagnosticsNoEvents => 'Nezachytené žiadne udalosti';

  @override
  String diagnosticsEventTitle(String event) {
    return 'Udalosť: $event';
  }

  @override
  String get diagnosticsErrors => 'Chyby';

  @override
  String diagnosticsErrorTitle(String type) {
    return 'Chyba: $type';
  }

  @override
  String get diagnosticsActions => 'Akcie';

  @override
  String get diagnosticsRawReport => 'Nespracovaná správa';

  @override
  String get healthSyncSettingsTitle => 'Synchronizácia zdravia';

  @override
  String get healthSyncSettingsSubtitle =>
      'Importujte tréningy z vašej zdravotnej platformy';

  @override
  String get healthSyncScreenTitle => 'Synchronizácia zdravia';

  @override
  String get healthAccessScreenTitle => 'Zdravotný prístup';

  @override
  String get healthAccessRequestedData => 'Požadované údaje';

  @override
  String get healthAccessWorkouts => 'Tréningy';

  @override
  String get healthAccessWorkoutRoutes => 'Tréningové trasy';

  @override
  String get healthAccessHeartRate => 'Srdcová frekvencia';

  @override
  String get healthAccessDistance => 'Distance';

  @override
  String get healthAccessCalories => 'Calories';

  @override
  String get healthAccessSteps => 'Steps';

  @override
  String get healthAccessWorkoutSummary =>
      'Vzdialenosť, kalórie a kroky tréningu';

  @override
  String get healthAccessAllowed => 'Povolené';

  @override
  String get healthAccessNeedsAttention => 'Vyžaduje pozornosť';

  @override
  String get healthAccessManagedBySystem =>
      'Spravované v systémových nastaveniach';

  @override
  String get healthAccessSystemManagedNotice =>
      'HealthKit nezverejňuje, ktoré údaje dokáže Strivara čítať. Skontrolujte prístup v aplikácii Zdravie.';

  @override
  String get healthAccessReview => 'Skontrolujte zdravotný prístup';

  @override
  String get healthAccessOpenHealthConnect => 'Open Health Connect';

  @override
  String get healthAccessOpenDescription =>
      'Connect Strivara to Health Connect to import workouts and write recorded activities. Permissions are managed for this app.';

  @override
  String get healthAccessDisconnectInProviderHint =>
      'To disconnect, revoke Strivara in Health Connect (or Apple Health). This screen does not disconnect.';

  @override
  String get healthAccessReviewIos => 'Ako skontrolovať prístup';

  @override
  String get healthAccessDisconnect => 'Odpojiť zdravotné údaje';

  @override
  String get healthAccessDisconnectTitle => 'Odpojiť zdravotné údaje?';

  @override
  String get healthAccessDisconnectMessage =>
      'Automatický import a miestna história importov pre tento server sa obnovia. Existujúce aktivity zostanú v histórii.';

  @override
  String get healthAccessReviewIosInstructions =>
      'Otvorte aplikáciu Zdravie, klepnite na svoj profilový obrázok a potom na položku Aplikácie a služby. Vyberte Strivara a aktualizujte kategórie údajov.';

  @override
  String get healthSyncAuthorize => 'Pripojte sa k zdravotným údajom';

  @override
  String get healthSyncInstallProvider => 'Nainštalujte Health Connect';

  @override
  String get healthSyncInstallProviderDescription =>
      'Na synchronizáciu tréningov sa vyžaduje Health Connect. Ak chcete pokračovať, nainštalujte ho.';

  @override
  String get healthSyncUnsupported =>
      'Synchronizácia stavu nie je na tomto zariadení k dispozícii.';

  @override
  String get healthSyncSelectAll => 'Vybrať všetko';

  @override
  String get healthSyncClearSelection => 'Vymazať';

  @override
  String healthSyncImportSelected(int count) {
    return 'Importovať vybraté ($count)';
  }

  @override
  String healthSyncImportedCount(int count) {
    return 'Počet importovaných cvičení: $count.';
  }

  @override
  String get healthSyncNoRouteLabel => 'Žiadna trasa GPS';

  @override
  String get healthSyncEmptyState =>
      'Vo vybranom období sa nenašli žiadne tréningy.';

  @override
  String get healthSyncRouteConsentGuidance =>
      'Niektoré tréningy boli vynechané, pretože nebol povolený prístup k cvičebnej trase. Otvorte Health Connect → Povolenia a povoľte trasy cvičenia pre Strivara.';

  @override
  String get healthSyncRouteConsentGuidanceIos =>
      'Niektoré tréningy boli vynechané, pretože Strivara nedokázal prečítať ich GPS trasy. V aplikácii Zdravie otvorte svoj profil, potom Aplikácie a služby, vyberte Strivara a povoľte trasy cvičenia.';

  @override
  String get healthSyncReviewAccess => 'Kontrola prístupu';

  @override
  String get healthSyncAutoSyncTitle =>
      'Automatická synchronizácia pri obnovení';

  @override
  String get healthSyncAutoSyncSubtitle =>
      'Importujte nové tréningy automaticky po otvorení aplikácie.';

  @override
  String get healthSyncNoRoutesExplanation =>
      'Tieto tréningy neobsahujú trasu GPS, takže ich nemožno importovať. Niektoré aplikácie (napríklad Garmin Connect) zaznamenávajú aktivity do Apple Health bez zdieľania trasy. Tréningy zaznamenané pomocou Apple Watch zahŕňajú trasy a možno ich importovať.';

  @override
  String get healthSyncBadgeNonImportable => 'Neimportovateľné';

  @override
  String get healthSyncViewAvailable => 'Dostupné';

  @override
  String get healthSyncViewImported => 'Importované';

  @override
  String get healthSyncDateRange => 'Obdobie tréningov';

  @override
  String get healthSyncRange30Days => 'Posledných 30 dní';

  @override
  String get healthSyncRange3Months => 'Posledné 3 mesiace';

  @override
  String get healthSyncRange6Months => 'Posledných 6 mesiacov';

  @override
  String get healthSyncRangeYear => 'Posledný rok';

  @override
  String get healthSyncRangeAll => 'Celá história';

  @override
  String get healthSyncRangeCustom => 'Vlastné obdobie';

  @override
  String get healthSyncImportedEmpty =>
      'Pre toto pripojenie nie sú importované tréningy.';

  @override
  String healthSyncImportedAt(String dateTime) {
    return 'Importované: $dateTime';
  }

  @override
  String get healthSyncRestore => 'Obnoviť';

  @override
  String get sensorsTitle => 'Senzory';

  @override
  String get sensorsSettingsSubtitle =>
      'Snímače tepovej frekvencie a ďalšie externé senzory';

  @override
  String get sensorsHeartRateSection => 'Tep';

  @override
  String get sensorsHeartRateHelp =>
      'Spárujte snímač tepovej frekvencie Bluetooth, aby ste videli svoj tep naživo.';

  @override
  String get sensorsBluetoothOff =>
      'Bluetooth je vypnuté. Zapnite ho na pripojenie senzora.';

  @override
  String get sensorsBluetoothUnauthorized =>
      'Povoľte prístup k Bluetooth na pripojenie senzora.';

  @override
  String get sensorsBluetoothUnsupported =>
      'Toto zariadenie nepodporuje Bluetooth Low Energy.';

  @override
  String get sensorsScan => 'Hľadať senzory';

  @override
  String get sensorsScanning => 'Hľadanie…';

  @override
  String get sensorsStopScan => 'Zastaviť';

  @override
  String get sensorsNoDevices => 'Zatiaľ neboli nájdené žiadne snímače tepu.';

  @override
  String get sensorsAvailableSection => 'Dostupné senzory';

  @override
  String get sensorsSavedSection => 'Uložený senzor';

  @override
  String get sensorsConnect => 'Pripojiť';

  @override
  String get sensorsConnecting => 'Pripája sa…';

  @override
  String get sensorsConnected => 'Pripojené';

  @override
  String get sensorsDisconnect => 'Odpojiť';

  @override
  String get sensorsForget => 'Zabudnúť';

  @override
  String get sensorsConnectionFailed => 'Pripojenie zlyhalo. Skúste to znova.';

  @override
  String get sensorsPermissionRequired =>
      'Na hľadanie senzorov sa vyžaduje povolenie Bluetooth.';

  @override
  String get sensorsUnknownDevice => 'Neznámy senzor';

  @override
  String sensorsBpm(String bpm) {
    return '$bpm bpm';
  }

  @override
  String get sensorsPowerSection => 'Výkon';

  @override
  String get sensorsPowerHelp =>
      'Spárujte merač výkonu Bluetooth, aby ste videli svoj výkon naživo.';

  @override
  String get sensorsNoPowerDevices =>
      'Zatiaľ neboli nájdené žiadne merače výkonu.';

  @override
  String sensorsWatts(String watts) {
    return '$watts W';
  }

  @override
  String get sensorsCadenceSection => 'Kadencia';

  @override
  String get sensorsCadenceHelp =>
      'Spárujte snímač kadencie Bluetooth, aby ste videli svoju kadenciu naživo.';

  @override
  String get sensorsNoCadenceDevices =>
      'Zatiaľ neboli nájdené žiadne snímače kadencie.';

  @override
  String sensorsRpm(String rpm) {
    return '$rpm rpm';
  }

  @override
  String get diagnosticsRemoteTitle => 'Vzdialené hlásenie pádov';

  @override
  String get diagnosticsRemoteEnable => 'Odosielať hlásenia o pádoch';

  @override
  String get diagnosticsRemoteEnableSubtitle =>
      'Odosielajte hlásenia o pádoch a chybách na diagnostický server. Je to nezávislé od miestnej diagnostiky; môžete zapnúť oboje, jedno alebo nič.';

  @override
  String get diagnosticsRemoteActive => 'Odosielajú sa hlásenia o pádoch.';

  @override
  String get diagnosticsRemoteNeedsServer =>
      'Vzdialené hlásenie pádov nie je v tejto verzii dostupné.';

  @override
  String unitMeter(String value) {
    return '$value m';
  }

  @override
  String unitKilometer(String value) {
    return '$value km';
  }

  @override
  String unitFoot(String value) {
    return '$value ft';
  }

  @override
  String unitMile(String value) {
    return '$value mi';
  }

  @override
  String unitKilometersPerHour(String value) {
    return '$value km/h';
  }

  @override
  String unitMilesPerHour(String value) {
    return '$value mph';
  }

  @override
  String unitMinutesPerKilometer(String value) {
    return '$value min/km';
  }

  @override
  String unitMinutesPerMile(String value) {
    return '$value min/mi';
  }

  @override
  String unitBpm(String value) {
    return '$value bpm';
  }

  @override
  String unitWatt(String value) {
    return '$value W';
  }

  @override
  String unitRpm(String value) {
    return '$value rpm';
  }

  @override
  String get unitsTitle => 'Jednotky';

  @override
  String get unitsSubtitle => 'Jednotky vzdialenosti, rýchlosti a prevýšenia';

  @override
  String get unitsSystemDefault => 'Podľa regiónu zariadenia';

  @override
  String get unitsMetric => 'Metrické (km)';

  @override
  String get unitsImperial => 'Imperiálne (mi)';

  @override
  String get errorInsecureRedirectRejected =>
      'Server sa pokúsil presmerovať na nezabezpečené pripojenie. Požiadavku sme zablokovali, aby ostali prihlasovacie údaje v bezpečí.';

  @override
  String get errorTooManyRedirects =>
      'Server presmeroval príliš veľakrát. Skontroluj adresu servera.';

  @override
  String get audioAnnouncementsTitle => 'Hlasové oznámenia';

  @override
  String get audioAnnouncementsSubtitle =>
      'Hlasové aktualizácie vzdialenosti, času, tempa alebo rýchlosti';

  @override
  String get audioAnnouncementsMasterSwitch => 'Oznamovať priebeh aktivity';

  @override
  String get audioAnnouncementsMasterSwitchSubtitle =>
      'Počas nahrávania nahlas oznamuje vzdialenosť, čas, tempo alebo rýchlosť';

  @override
  String get audioAnnouncementsDuckSwitch =>
      'Stlmiť iný zvuk počas rozprávania';

  @override
  String get audioAnnouncementsDuckSwitchSubtitle =>
      'Dočasne zníži hlasitosť iného zvuku počas každého oznámenia';

  @override
  String get audioAnnouncementsIntervalsHeader =>
      'Interval oznámení podľa aktivity';

  @override
  String get audioAnnouncementsByDistance => 'Vzdialenosť';

  @override
  String get audioAnnouncementsByTime => 'Čas';

  @override
  String audioAnnouncementsIntervalDistance(String value, String unit) {
    return 'Každých $value $unit';
  }

  @override
  String audioAnnouncementsIntervalTime(String minutes) {
    return 'Každých $minutes min';
  }

  @override
  String get audioAnnouncementsDecreaseInterval => 'Zmenšiť interval';

  @override
  String get audioAnnouncementsIncreaseInterval => 'Zväčšiť interval';

  @override
  String get audioAnnouncementsPreview => 'Prehrať ukážku';

  @override
  String get audioAnnouncementsPreviewUnavailable =>
      'Ukážka hlásenia nie je na tomto zariadení dostupná';

  @override
  String get audioAnnouncementsAppliesNextRecording =>
      'Zmeny sa prejavia pri ďalšom zázname.';

  @override
  String audioAnnouncementsSpokenMessage(
    String distance,
    String duration,
    String lapMetric,
    String overallMetric,
  ) {
    return 'Vzdialenosť $distance. Čas $duration. Okruh: $lapMetric. Celkovo: $overallMetric.';
  }

  @override
  String get connectionCuesTitle => 'Connection alerts';

  @override
  String get connectionCuesSubtitle =>
      'Spoken GPS and heart-rate connection changes';

  @override
  String get connectionCuesOnlyWhileRecording =>
      'Spoken only during an active recording';

  @override
  String get connectionCuesGpsLost => 'GPS connection lost';

  @override
  String get connectionCuesGpsFound => 'GPS connection restored';

  @override
  String get connectionCuesBleLost => 'Heart rate monitor disconnected';

  @override
  String get connectionCuesBleFound => 'Heart rate monitor connected';

  @override
  String get heartRateAlertTitle => 'Heart rate alert';

  @override
  String get heartRateAlertSubtitle =>
      'Speaks once when heart rate stays above the limit, and once when it stays back at or below it';

  @override
  String get heartRateAlertLimit => 'Upper limit';

  @override
  String get heartRateAlertHold => 'Time above the limit';

  @override
  String heartRateAlertBpmValue(int bpm) {
    return '$bpm bpm';
  }

  @override
  String heartRateAlertHoldValue(int seconds) {
    return '$seconds s';
  }

  @override
  String heartRateAlertSpoken(int bpm, int limit, int seconds) {
    return 'Your heart rate is $bpm, it has been above $limit for $seconds seconds.';
  }

  @override
  String heartRateAlertRecovered(int bpm, int limit) {
    return 'Your heart rate is $bpm, it has dropped below $limit.';
  }

  @override
  String get connectionCuesBleNoPulse =>
      'The heart rate monitor is not detecting a pulse';

  @override
  String get healthSyncBadgeAlreadyRecorded => 'Už zaznamenané';

  @override
  String get healthSyncWriteWorkoutsTitle =>
      'Zapisovať tréningy do Health Connect';

  @override
  String get healthSyncWriteWorkoutsSubtitle =>
      'Ukladať dokončené záznamy Strivara do Health Connect.';

  @override
  String get healthSyncWriteWorkoutsTitleIos =>
      'Zapisovať tréningy do Apple Zdravie';

  @override
  String get healthSyncWriteWorkoutsSubtitleIos =>
      'Ukladať dokončené záznamy Strivara do Apple Zdravie.';

  @override
  String get healthAccessReadPermissions => 'Povolenia na čítanie';

  @override
  String get healthAccessWritePermissions => 'Povolenia na zápis';

  @override
  String get healthAccessWriteWorkouts => 'Zápis tréningov';

  @override
  String get healthAccessWriteWorkoutRoutes => 'Zápis trás tréningov';
}
