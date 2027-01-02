// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get error => 'Errore';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Annulla';

  @override
  String get save => 'Salva';

  @override
  String get back => 'Indietro';

  @override
  String get requiredField => 'Questo campo è obbligatorio';

  @override
  String get invalidUrl => 'Inserisci un URL valido';

  @override
  String get errorActivityUploadFailed => 'Impossibile caricare l\'attività';

  @override
  String errorActivityUploadFailedWithDetails(String details) {
    return 'Impossibile caricare l\'attività: $details';
  }

  @override
  String get errorActivityIngestionUnsupportedFormat =>
      'Il formato del file non è supportato';

  @override
  String get errorActivityIngestionInvalidFile =>
      'Il file è danneggiato o non è stato possibile leggerlo';

  @override
  String get errorActivityIngestionNoActivitiesFound =>
      'Nessuna attività trovata nel file';

  @override
  String get errorActivityIngestionProcessingFailed =>
      'Si è verificato un errore durante l\'importazione dell\'attività. Riprova.';

  @override
  String get errorActivityIngestionProviderUnavailable =>
      'Il fornitore di attività non è al momento disponibile. Riprova più tardi.';

  @override
  String get errorActivityUploadNotConfigured =>
      'Il caricamento delle attività non è ancora configurato';

  @override
  String get errorActivityGpxCleanupFailed =>
      'Impossibile eliminare il file temporaneo dell\'attività';

  @override
  String get errorActivityGpxFileWriteFailed =>
      'Impossibile preparare il file di caricamento dell\'attività';

  @override
  String get errorActivityLocalActivityNotFound =>
      'Impossibile trovare questa attività locale';

  @override
  String get errorActivityLocalDeleteFailed =>
      'Impossibile eliminare l\'attività locale';

  @override
  String get errorActivityLocalGpxMissing =>
      'Il file GPX locale non è disponibile';

  @override
  String get errorActivityLocalLoadFailed =>
      'Impossibile caricare le attività locali';

  @override
  String get errorActivityLocalRecordInvalid =>
      'Impossibile salvare questa attività';

  @override
  String get errorActivityLocalSaveFailed =>
      'Impossibile salvare l\'attività localmente';

  @override
  String get errorActivitySummaryFailed =>
      'Impossibile caricare il riepilogo attività';

  @override
  String get errorFetchProvidersFailed =>
      'Impossibile caricare i provider di accesso';

  @override
  String errorFetchProvidersFailedWithDetails(String details) {
    return 'Impossibile caricare i provider di accesso: $details';
  }

  @override
  String get errorFetchServerSettingsFailed =>
      'Impossibile caricare le impostazioni del server';

  @override
  String errorFetchServerSettingsFailedWithDetails(String details) {
    return 'Impossibile caricare le impostazioni del server: $details';
  }

  @override
  String get errorHealthGpxBuildFailed =>
      'Impossibile convertire l\'allenamento in GPX';

  @override
  String get errorHealthImportFailed => 'Impossibile importare l\'allenamento';

  @override
  String errorHealthImportFailedWithDetails(String details) {
    return 'Impossibile importare l\'allenamento: $details';
  }

  @override
  String get errorHealthPermissionDenied =>
      'L\'accesso ai dati sanitari è stato negato';

  @override
  String get errorHealthReadFailed => 'Impossibile leggere i dati sanitari';

  @override
  String get errorHealthWriteFailed =>
      'Could not write the activity to Health Connect';

  @override
  String get errorLoginError => 'Impossibile accedere';

  @override
  String errorLoginErrorWithDetails(String details) {
    return 'Impossibile accedere: $details';
  }

  @override
  String get errorLoginFailed => 'Accesso non riuscito';

  @override
  String errorLoginFailedWithDetails(String details) {
    return 'Accesso non riuscito: $details';
  }

  @override
  String get errorMfaVerificationError =>
      'Impossibile verificare il codice MFA';

  @override
  String errorMfaVerificationErrorWithDetails(String details) {
    return 'Impossibile verificare il codice MFA: $details';
  }

  @override
  String get errorMfaVerificationFailed => 'Verifica MFA non riuscita';

  @override
  String errorMfaVerificationFailedWithDetails(String details) {
    return 'Verifica MFA non riuscita: $details';
  }

  @override
  String get errorNoSessionIdReceived =>
      'Nessun ID di sessione ricevuto dal server';

  @override
  String get errorNotAuthenticated => 'Non hai effettuato l\'accesso';

  @override
  String get errorPkceVerifierMissingRestartLogin =>
      'Verificatore di accesso non trovato. Riavvia l\'accesso.';

  @override
  String get errorServerUrlNotConfigured =>
      'L\'URL del server non è configurato';

  @override
  String get errorInsecureTransportNotAllowed =>
      'Questo server richiede una connessione sicura (HTTPS)';

  @override
  String get errorSessionExpired =>
      'La tua sessione è scaduta. Effettua di nuovo l\'accesso.';

  @override
  String get errorSsoTokenExchangeError =>
      'Impossibile completare l\'accesso SSO';

  @override
  String errorSsoTokenExchangeErrorWithDetails(String details) {
    return 'Impossibile completare l\'accesso SSO: $details';
  }

  @override
  String get errorTokenExchangeFailed => 'Scambio di token non riuscito';

  @override
  String errorTokenExchangeFailedWithDetails(String details) {
    return 'Scambio di token non riuscito: $details';
  }

  @override
  String get errorRequestTimeout =>
      'La richiesta è scaduta. Controlla la connessione e riprova.';

  @override
  String get errorSecureStorageDeleteFailed =>
      'Impossibile eliminare dall\'archivio sicuro. L\'archivio del dispositivo potrebbe non essere disponibile.';

  @override
  String get errorSecureStorageReadFailed =>
      'Impossibile leggere dall\'archivio sicuro. L\'archivio del dispositivo potrebbe non essere disponibile.';

  @override
  String get errorSecureStorageWriteFailed =>
      'Impossibile scrivere nell\'archivio sicuro. L\'archivio del dispositivo potrebbe non essere disponibile.';

  @override
  String get errorUnexpectedResponseFormat =>
      'Il server ha restituito una risposta imprevista';

  @override
  String get errorUnsupportedHttpMethod => 'Metodo HTTP non supportato';

  @override
  String errorUnsupportedHttpMethodWithDetails(String details) {
    return 'Metodo HTTP non supportato: $details';
  }

  @override
  String get loginTitle => 'Accesso';

  @override
  String get login => 'Accedi';

  @override
  String get logout => 'Esci';

  @override
  String get logoutConfirmTitle => 'Esci';

  @override
  String get logoutConfirmMessage => 'Vuoi davvero uscire?';

  @override
  String get logoutServerFailedWarning =>
      'Impossibile uscire dal server, ma disconnessione locale effettuata';

  @override
  String get ssoBrowserLaunchFailed =>
      'Impossibile aprire l\'accesso SSO nel browser di sistema';

  @override
  String ssoSignInWith(String provider) {
    return 'Accedi con $provider';
  }

  @override
  String get ssoOrDivider => 'OPPURE';

  @override
  String get next => 'Avanti';

  @override
  String get username => 'Nome utente';

  @override
  String get usernameHint => 'Inserisci il tuo nome utente';

  @override
  String get password => 'Password';

  @override
  String get passwordHint => 'Inserisci la tua password';

  @override
  String get showPassword => 'Mostra password';

  @override
  String get mfaTitle => 'Autenticazione a due fattori';

  @override
  String get mfaCode => 'Codice MFA';

  @override
  String get mfaCodeHint => 'Inserisci il codice a 6 cifre';

  @override
  String get mfaCodeRequired => 'Inserisci il codice MFA';

  @override
  String get verify => 'Verifica';

  @override
  String get activityDiscard => 'Elimina';

  @override
  String get activityDiscardConfirmMessage =>
      'Questo eliminerà i punti registrati di questa attività.';

  @override
  String get activityDiscardConfirmTitle => 'Eliminare l\'attività?';

  @override
  String get activityLocationPermissionDenied =>
      'L\'autorizzazione alla posizione è necessaria per registrare un\'attività.';

  @override
  String get activityLocationPermissionDeniedForever =>
      'L\'autorizzazione alla posizione è bloccata. Apri le impostazioni per consentire l\'accesso alla posizione.';

  @override
  String get activityLocationServiceDisabled =>
      'I servizi di localizzazione sono disattivati.';

  @override
  String get activityLocationStreamFailed =>
      'Gli aggiornamenti della posizione si sono interrotti in modo imprevisto.';

  @override
  String get activityGpxGenerationFailed =>
      'Impossibile creare il file GPX dell\'attività.';

  @override
  String get activityLocalSaveFailed =>
      'Impossibile salvare questa attività su questo dispositivo.';

  @override
  String get activityOpenSettings => 'Apri impostazioni';

  @override
  String get activityPause => 'Pausa';

  @override
  String get activityRecordingEmpty => 'Nessun punto GPS registrato.';

  @override
  String get activityRecordingFailed => 'Registrazione non riuscita.';

  @override
  String get activityResume => 'Riprendi';

  @override
  String get activityRetryUpload => 'Riprova caricamento';

  @override
  String get activityDone => 'Fatto';

  @override
  String get activityViewHistory => 'Visualizza cronologia';

  @override
  String get activityDeleteLocal => 'Elimina copia locale';

  @override
  String get activityExportGpx => 'Condividi file GPX';

  @override
  String get activityExportGpxSubject => 'GPX attività Strivara';

  @override
  String get activityDeleteLocalConfirmTitle => 'Eliminare l\'attività locale?';

  @override
  String get activityDeleteLocalConfirmMessage =>
      'Questo rimuove il record dell\'attività locale e il file GPX da questo dispositivo.';

  @override
  String get activityStart => 'Avvia';

  @override
  String get activityBackgroundPermissionTitle =>
      'Consentire il tracciamento in background?';

  @override
  String get activityBackgroundPermissionMessage =>
      'Strivara necessita della posizione in background impostata su Sempre affinché la registrazione continui quando l\'app è in background, lo schermo è bloccato o cambi app.';

  @override
  String get activityBackgroundPermissionContinue => 'Continua';

  @override
  String get activityBackgroundPermissionRequired =>
      'Il tracciamento in background su iPhone e iPad richiede la posizione impostata su Sempre.';

  @override
  String get activityBackgroundPermissionSettingsTitle =>
      'Il tracciamento in background è disattivato';

  @override
  String get activityBackgroundPermissionSettingsMessage =>
      'Per registrare in modo affidabile in background o con lo schermo bloccato, apri Impostazioni e imposta la Posizione su Sempre per Strivara.';

  @override
  String get activityTrackingNotificationTitle =>
      'Registrazione dell\'attività';

  @override
  String get activityTrackingNotificationText =>
      'Strivara sta tracciando la tua posizione per registrare questa attività.';

  @override
  String get activityStatDistance => 'Distanza';

  @override
  String get activityStatDuration => 'Tempo';

  @override
  String get activityStatSpeed => 'Velocità';

  @override
  String get activityStatPace => 'Ritmo';

  @override
  String get activityStatMaxSpeed => 'Velocità massima';

  @override
  String get activityStatElevationGain => 'Dislivello positivo';

  @override
  String get activityStatHeartRate => 'Frequenza cardiaca';

  @override
  String get activityStatAvgHeartRate => 'Freq. cardiaca media';

  @override
  String get activityStatPower => 'Potenza';

  @override
  String get activityStatAvgPower => 'Potenza media';

  @override
  String get activityStatCadence => 'Cadenza';

  @override
  String get activityStatAvgCadence => 'Cadenza media';

  @override
  String get activityStop => 'Ferma';

  @override
  String get activityStopAndSave => 'Ferma e salva';

  @override
  String get activityStopConfirmMessage =>
      'Scegli se conservare questa registrazione o eliminarla.';

  @override
  String get activityStopConfirmTitle => 'Terminare l\'attività?';

  @override
  String get activityStopping => 'Arresto in corso';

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
  String get activityTypeHike => 'Escursione';

  @override
  String get activityTypeLabel => 'Tipo di attività';

  @override
  String get activityTypeOther => 'Altro';

  @override
  String get activityTypeRide => 'Bici';

  @override
  String get activityTypeRun => 'Corsa';

  @override
  String get activityTypeWalk => 'Camminata';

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
  String get activityUploadFailed => 'Caricamento non riuscito';

  @override
  String get activityUploadCleanupFailed => 'Caricato, ma pulizia non riuscita';

  @override
  String get activityUploadReady => 'Pronto per il caricamento';

  @override
  String get activityUploaded => 'Caricato';

  @override
  String get activityUploading => 'Caricamento in corso';

  @override
  String get activityUploadStatusPending => 'In attesa';

  @override
  String get activityUploadStatusUploaded => 'Caricato';

  @override
  String get activityUploadStatusFailed => 'Non riuscito';

  @override
  String get activityHistoryTitle => 'Cronologia attività';

  @override
  String get activityHistorySettingsSubtitle =>
      'Attività completate salvate su questo dispositivo';

  @override
  String get activityRetainUploadedGpx => 'Conserva i file GPX caricati';

  @override
  String get activityRetainUploadedGpxSubtitle =>
      'Salva i file di percorso completati nell\'archivio privato dell\'app dopo il caricamento.';

  @override
  String get activityAutoPauseTitle => 'Pausa automatica';

  @override
  String get activityAutoPauseSubtitle =>
      'Mette in pausa automaticamente quando smetti di muoverti';

  @override
  String get activityAutoPauseToggleLabel => 'Pausa automatica';

  @override
  String get activityAutoPauseToggleDescription =>
      'Mette in pausa la registrazione quando smetti di muoverti e la riprende non appena ricominci a muoverti.';

  @override
  String get activityAutoPauseDelayHelperText =>
      'Scegli per quanto tempo senza movimento attendere prima di mettere in pausa.';

  @override
  String activityAutoPauseDelayOptionLabel(int seconds) {
    return '$seconds secondi';
  }

  @override
  String get activityAutoPausedIndicator => 'In pausa automatica';

  @override
  String get audioAnnouncementsAutoPaused => 'Registrazione in pausa';

  @override
  String get audioAnnouncementsAutoResumed => 'Registrazione ripresa';

  @override
  String get activityHistoryEmpty =>
      'Nessuna attività completata salvata su questo dispositivo.';

  @override
  String get activityHistoryLoadFailed =>
      'Impossibile caricare le attività locali.';

  @override
  String get activityHistoryRefresh => 'Aggiorna';

  @override
  String get activityHistoryLocalActivities => 'Attività locali';

  @override
  String activityHistoryEntryTitle(String activityType, String endedAt) {
    return '$activityType • $endedAt';
  }

  @override
  String activityHistoryDuration(String duration) {
    return 'Durata: $duration';
  }

  @override
  String activityHistoryDistance(String distance) {
    return 'Distanza: $distance';
  }

  @override
  String activityHistoryUploadStatus(String status) {
    return 'Caricamento: $status';
  }

  @override
  String get activityHistoryLoadMore => 'Carica altro';

  @override
  String get activityHistoryDetailsTitle => 'Dettagli attività';

  @override
  String get activityHistoryDetailsMissing =>
      'Questa attività locale non è più disponibile.';

  @override
  String get activityHistorySummary => 'Riepilogo';

  @override
  String get activityHistoryActions => 'Azioni';

  @override
  String get activityHistoryType => 'Tipo';

  @override
  String get activityHistoryStartedAt => 'Inizio';

  @override
  String get activityHistoryEndedAt => 'Fine';

  @override
  String get activityHistoryDurationLabel => 'Durata';

  @override
  String get activityHistoryDistanceLabel => 'Distanza';

  @override
  String get activityHistoryAverageSpeed => 'Velocità media';

  @override
  String get activityHistoryPointCount => 'Punti GPS';

  @override
  String get activityHistoryUploadStatusLabel => 'Caricamento';

  @override
  String get activityHistoryGpxStatus => 'File GPX';

  @override
  String get activityHistoryGpxAvailable => 'Salvato su questo dispositivo';

  @override
  String get activityHistoryGpxMissing =>
      'Non disponibile su questo dispositivo';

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
  String get mapTab => 'Mappa';

  @override
  String get myLocation => 'La mia posizione';

  @override
  String get widgetStartRecording => 'Avvia registrazione';

  @override
  String get widgetStop => 'Stop';

  @override
  String get widgetResume => 'Riprendi';

  @override
  String get widgetFinish => 'Termina';

  @override
  String get widgetWeeklyProgress => 'Progresso settimanale';

  @override
  String get widgetTime => 'Tempo';

  @override
  String get widgetPaused => 'In pausa';

  @override
  String get settingsTab => 'Impostazioni';

  @override
  String get settingsScreen => 'Impostazioni';

  @override
  String get deviceAccessTitle => 'Accesso al dispositivo';

  @override
  String get deviceAccessSubtitle =>
      'Gestisci la posizione e l\'accesso ai dati sanitari';

  @override
  String get deviceAccessLocationSection => 'Posizione';

  @override
  String get deviceAccessHealthSection => 'Dati sanitari';

  @override
  String get deviceAccessLocationTitle => 'Accesso alla posizione';

  @override
  String get deviceAccessHealthTitle => 'Accesso ai dati sanitari';

  @override
  String get deviceAccessChecking => 'Verifica dell\'accesso…';

  @override
  String get deviceAccessLocationServicesOff =>
      'I servizi di localizzazione sono disattivati';

  @override
  String get deviceAccessLocationAlways => 'Permesso tutto il tempo';

  @override
  String get deviceAccessLocationWhileUsing =>
      'Consentito durante l\'utilizzo dell\'app';

  @override
  String get deviceAccessLocationBlocked =>
      'Bloccato nelle impostazioni di sistema';

  @override
  String get deviceAccessLocationNotAllowed => 'Non consentito';

  @override
  String get deviceAccessHealthUnavailable =>
      'Non disponibile su questo dispositivo';

  @override
  String get deviceAccessHealthRequired => 'È richiesto Connessione Salute';

  @override
  String get deviceAccessHealthSetUp => 'Istituito l\'accesso sanitario';

  @override
  String get deviceAccessHealthNeedsAttention =>
      'L\'accesso richiede attenzione';

  @override
  String get deviceAccessHealthNotConnected => 'Non connesso';

  @override
  String get language => 'Lingua';

  @override
  String get languageSystemDefault => 'Predefinita del sistema';

  @override
  String get serverSettings => 'Server';

  @override
  String get signInConnectServer => 'Accedi';

  @override
  String get signInConnectServerSubtitle =>
      'Registra offline ora e sincronizza le tue attività più tardi';

  @override
  String get serverSettingsTitle => 'Impostazioni del server';

  @override
  String connectedToServer(String server) {
    return 'Connesso a $server';
  }

  @override
  String get loggedIn => 'Connesso';

  @override
  String get notConfigured => 'Non configurato';

  @override
  String get notLoggedIn => 'Non connesso';

  @override
  String get serverUrl => 'URL del server';

  @override
  String get serverProtocol => 'Protocollo';

  @override
  String get serverUrlHint => 'esempio.com';

  @override
  String get warnHttpServerUrlTitle => 'Connessione non sicura';

  @override
  String get warnHttpServerUrlMessage =>
      'Questo URL del server usa HTTP non cifrato. Le tue credenziali e i tuoi dati saranno trasmessi senza crittografia. Continua solo se comprendi e accetti il rischio.';

  @override
  String get warnHttpServerUrlConfirm => 'Continua comunque';

  @override
  String get tileServerUrl => 'URL del server dei tasselli della mappa';

  @override
  String get tileServerUrlHint => 'https://tile.openstreetmap.org/...';

  @override
  String get tileServerHostWarningTitle =>
      'Host del server dei tasselli diverso';

  @override
  String get tileServerHostWarningMessage =>
      'L\'host del server dei tasselli è diverso dall\'host del tuo server Strivara. I tasselli saranno caricati da un server di terze parti. Vuoi continuare?';

  @override
  String get savedSuccessfully => 'Impostazioni salvate correttamente';

  @override
  String get mapShowHeartRateDuringRecording =>
      'Mostra la frequenza cardiaca sulla mappa durante la registrazione';

  @override
  String get mapShowHeartRateDuringRecordingSubtitle =>
      'Indicatore mobile della frequenza cardiaca sopra la mappa durante un\'attività';

  @override
  String get diagnostics => 'Diagnostica';

  @override
  String get diagnosticsSubtitle =>
      'Rapporto di associazione Bluetooth dei sensori vicini';

  @override
  String get sourceCode => 'GitHub';

  @override
  String get sourceCodeSubtitle => 'github.com/aicon/strivara-mobile';

  @override
  String get openLinkFailed => 'Impossibile aprire il collegamento';

  @override
  String get diagnosticsTitle => 'Diagnostica';

  @override
  String get diagnosticsCollection => 'Raccolta';

  @override
  String get diagnosticsEnable => 'Raccogli diagnostica';

  @override
  String get diagnosticsEnableSubtitle =>
      'Memorizza gli eventi e gli errori recenti dell\'app su questo dispositivo';

  @override
  String get diagnosticsDisabled =>
      'La raccolta della diagnostica è disattivata. Attivala per iniziare a registrare eventi ed errori dell\'app su questo dispositivo.';

  @override
  String get diagnosticsEmpty => 'Nessun dato diagnostico ancora acquisito.';

  @override
  String get diagnosticsCopy => 'Copia';

  @override
  String get diagnosticsCopied => 'Diagnostica copiata';

  @override
  String get diagnosticsClear => 'Cancella';

  @override
  String get diagnosticsCleared => 'Diagnostica cancellata';

  @override
  String get diagnosticsSummary => 'Riepilogo';

  @override
  String get diagnosticsLastUpdated => 'Ultimo aggiornamento';

  @override
  String diagnosticsEventsCount(int count) {
    return 'Eventi: $count';
  }

  @override
  String diagnosticsErrorsCount(int count) {
    return 'Errori: $count';
  }

  @override
  String get diagnosticsEvents => 'Eventi';

  @override
  String get diagnosticsNoEvents => 'Nessun evento acquisito';

  @override
  String diagnosticsEventTitle(String event) {
    return 'Evento: $event';
  }

  @override
  String get diagnosticsErrors => 'Errori';

  @override
  String diagnosticsErrorTitle(String type) {
    return 'Errore: $type';
  }

  @override
  String get diagnosticsActions => 'Azioni';

  @override
  String get diagnosticsRawReport => 'Report non elaborato';

  @override
  String get healthSyncSettingsTitle => 'Sincronizzazione della salute';

  @override
  String get healthSyncSettingsSubtitle =>
      'Importa allenamenti dalla tua piattaforma sanitaria';

  @override
  String get healthSyncScreenTitle => 'Sincronizzazione della salute';

  @override
  String get healthAccessScreenTitle => 'Accesso alla sanità';

  @override
  String get healthAccessRequestedData => 'Dati richiesti';

  @override
  String get healthAccessWorkouts => 'Allenamenti';

  @override
  String get healthAccessWorkoutRoutes => 'Percorsi di allenamento';

  @override
  String get healthAccessHeartRate => 'Frequenza cardiaca';

  @override
  String get healthAccessDistance => 'Distance';

  @override
  String get healthAccessCalories => 'Calories';

  @override
  String get healthAccessSteps => 'Steps';

  @override
  String get healthAccessWorkoutSummary =>
      'Distanza, calorie e passi dell\'allenamento';

  @override
  String get healthAccessAllowed => 'Consentito';

  @override
  String get healthAccessNeedsAttention => 'Ha bisogno di attenzione';

  @override
  String get healthAccessManagedBySystem =>
      'Gestito nelle impostazioni di sistema';

  @override
  String get healthAccessSystemManagedNotice =>
      'HealthKit non rivela quali dati Strivara può leggere. Controlla l\'accesso nell\'app Salute.';

  @override
  String get healthAccessReview => 'Rivedere l\'accesso sanitario';

  @override
  String get healthAccessOpenHealthConnect => 'Open Health Connect';

  @override
  String get healthAccessOpenDescription =>
      'Connect Strivara to Health Connect to import workouts and write recorded activities. Permissions are managed for this app.';

  @override
  String get healthAccessDisconnectInProviderHint =>
      'To disconnect, revoke Strivara in Health Connect (or Apple Health). This screen does not disconnect.';

  @override
  String get healthAccessReviewIos => 'Come verificare l\'accesso';

  @override
  String get healthAccessDisconnect => 'Disconnetti i dati sanitari';

  @override
  String get healthAccessDisconnectTitle => 'Disconnettere i dati sanitari?';

  @override
  String get healthAccessDisconnectMessage =>
      'L\'importazione automatica e la cronologia locale delle importazioni per questo server verranno reimpostate. Le attività esistenti rimarranno nella cronologia.';

  @override
  String get healthAccessReviewIosInstructions =>
      'Apri l\'app Salute, tocca la tua immagine del profilo, quindi App e servizi. Seleziona Strivara e aggiorna le categorie di dati.';

  @override
  String get healthSyncAuthorize => 'Connettiti ai dati sanitari';

  @override
  String get healthSyncInstallProvider => 'Installa Connessione Salute';

  @override
  String get healthSyncInstallProviderDescription =>
      'Per sincronizzare gli allenamenti è necessario Health Connect. Installalo per continuare.';

  @override
  String get healthSyncUnsupported =>
      'La sincronizzazione della salute non è disponibile su questo dispositivo.';

  @override
  String get healthSyncSelectAll => 'Seleziona tutto';

  @override
  String get healthSyncClearSelection => 'Cancella';

  @override
  String healthSyncImportSelected(int count) {
    return 'Importa selezionata ($count)';
  }

  @override
  String healthSyncImportedCount(int count) {
    return '$count allenamento/i importati/i.';
  }

  @override
  String get healthSyncNoRouteLabel => 'Nessun percorso GPS';

  @override
  String get healthSyncEmptyState =>
      'Nessun allenamento trovato nell\'intervallo selezionato.';

  @override
  String get healthSyncRouteConsentGuidance =>
      'Alcuni allenamenti sono stati saltati perché non è stato concesso l\'accesso al percorso di allenamento. Apri Health Connect → Autorizzazioni e consenti percorsi di allenamento per Strivara.';

  @override
  String get healthSyncRouteConsentGuidanceIos =>
      'Alcuni allenamenti sono stati saltati perché Strivara non riusciva a leggere i percorsi GPS. Nell\'app Salute, apri il tuo profilo, quindi App e servizi, seleziona Strivara e consenti Percorsi di allenamento.';

  @override
  String get healthSyncReviewAccess => 'Controlla l\'accesso';

  @override
  String get healthSyncAutoSyncTitle =>
      'Sincronizzazione automatica al ripristino';

  @override
  String get healthSyncAutoSyncSubtitle =>
      'Importa automaticamente nuovi allenamenti all\'apertura dell\'app.';

  @override
  String get healthSyncNoRoutesExplanation =>
      'Questi allenamenti non includono un percorso GPS, quindi non possono essere importati. Alcune app (come Garmin Connect) registrano le attività su Apple Health senza condividere il percorso. Gli allenamenti registrati con Apple Watch includono percorsi e possono essere importati.';

  @override
  String get healthSyncBadgeNonImportable => 'Non importabile';

  @override
  String get healthSyncViewAvailable => 'Disponibili';

  @override
  String get healthSyncViewImported => 'Importati';

  @override
  String get healthSyncDateRange => 'Periodo allenamenti';

  @override
  String get healthSyncRange30Days => 'Ultimi 30 giorni';

  @override
  String get healthSyncRange3Months => 'Ultimi 3 mesi';

  @override
  String get healthSyncRange6Months => 'Ultimi 6 mesi';

  @override
  String get healthSyncRangeYear => 'Ultimo anno';

  @override
  String get healthSyncRangeAll => 'Tutta la cronologia';

  @override
  String get healthSyncRangeCustom => 'Periodo personalizzato';

  @override
  String get healthSyncImportedEmpty =>
      'Nessun allenamento importato per questa connessione.';

  @override
  String healthSyncImportedAt(String dateTime) {
    return 'Importato: $dateTime';
  }

  @override
  String get healthSyncRestore => 'Ripristina';

  @override
  String get sensorsTitle => 'Sensori';

  @override
  String get sensorsSettingsSubtitle =>
      'Cardiofrequenzimetri e altri sensori esterni';

  @override
  String get sensorsHeartRateSection => 'Frequenza cardiaca';

  @override
  String get sensorsHeartRateHelp =>
      'Abbina un cardiofrequenzimetro Bluetooth per vedere la frequenza cardiaca in tempo reale.';

  @override
  String get sensorsBluetoothOff =>
      'Il Bluetooth è disattivato. Attivalo per connettere un sensore.';

  @override
  String get sensorsBluetoothUnauthorized =>
      'Consenti l\'accesso al Bluetooth per connettere un sensore.';

  @override
  String get sensorsBluetoothUnsupported =>
      'Questo dispositivo non supporta il Bluetooth Low Energy.';

  @override
  String get sensorsScan => 'Cerca sensori';

  @override
  String get sensorsScanning => 'Ricerca…';

  @override
  String get sensorsStopScan => 'Ferma';

  @override
  String get sensorsNoDevices =>
      'Nessun sensore di frequenza cardiaca trovato.';

  @override
  String get sensorsAvailableSection => 'Sensori disponibili';

  @override
  String get sensorsSavedSection => 'Sensore salvato';

  @override
  String get sensorsConnect => 'Connetti';

  @override
  String get sensorsConnecting => 'Connessione…';

  @override
  String get sensorsConnected => 'Connesso';

  @override
  String get sensorsDisconnect => 'Disconnetti';

  @override
  String get sensorsForget => 'Dimentica';

  @override
  String get sensorsConnectionFailed => 'Connessione non riuscita. Riprova.';

  @override
  String get sensorsPermissionRequired =>
      'È necessaria l\'autorizzazione Bluetooth per trovare i sensori.';

  @override
  String get sensorsUnknownDevice => 'Sensore sconosciuto';

  @override
  String sensorsBpm(String bpm) {
    return '$bpm bpm';
  }

  @override
  String get sensorsPowerSection => 'Potenza';

  @override
  String get sensorsPowerHelp =>
      'Abbina un misuratore di potenza Bluetooth per vedere la potenza in tempo reale.';

  @override
  String get sensorsNoPowerDevices => 'Nessun misuratore di potenza trovato.';

  @override
  String sensorsWatts(String watts) {
    return '$watts W';
  }

  @override
  String get sensorsCadenceSection => 'Cadenza';

  @override
  String get sensorsCadenceHelp =>
      'Abbina un sensore di cadenza Bluetooth per vedere la cadenza in tempo reale.';

  @override
  String get sensorsNoCadenceDevices => 'Nessun sensore di cadenza trovato.';

  @override
  String sensorsRpm(String rpm) {
    return '$rpm rpm';
  }

  @override
  String get diagnosticsRemoteTitle => 'Segnalazione arresti anomali da remoto';

  @override
  String get diagnosticsRemoteEnable => 'Invia segnalazioni di arresto anomalo';

  @override
  String get diagnosticsRemoteEnableSubtitle =>
      'Invia segnalazioni di arresti anomali ed errori a un server di diagnostica. È indipendente dalla diagnostica locale; puoi attivare entrambe, una o nessuna.';

  @override
  String get diagnosticsRemoteActive =>
      'Gli rapporti sugli arresti anomali sono in invio.';

  @override
  String get diagnosticsRemoteNeedsServer =>
      'La segnalazione di arresti anomali da remoto non è disponibile in questa versione.';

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
  String get unitsTitle => 'Unità';

  @override
  String get unitsSubtitle => 'Unità di distanza, velocità e altitudine';

  @override
  String get unitsSystemDefault => 'Segui la regione del dispositivo';

  @override
  String get unitsMetric => 'Metrico (km)';

  @override
  String get unitsImperial => 'Imperiale (mi)';

  @override
  String get errorInsecureRedirectRejected =>
      'Il server ha tentato di reindirizzare a una connessione non sicura. La richiesta è stata bloccata per proteggere le tue credenziali.';

  @override
  String get errorTooManyRedirects =>
      'Il server ha reindirizzato troppe volte. Controlla l\'indirizzo del server.';

  @override
  String get audioAnnouncementsTitle => 'Annunci vocali';

  @override
  String get audioAnnouncementsSubtitle =>
      'Aggiornamenti vocali su distanza, tempo, ritmo o velocità';

  @override
  String get audioAnnouncementsMasterSwitch =>
      'Annuncia i progressi dell\'attività';

  @override
  String get audioAnnouncementsMasterSwitchSubtitle =>
      'Annuncia a voce la distanza, il tempo, il ritmo o la velocità durante una registrazione';

  @override
  String get audioAnnouncementsDuckSwitch =>
      'Abbassa altri audio durante l\'annuncio';

  @override
  String get audioAnnouncementsDuckSwitchSubtitle =>
      'Riduce temporaneamente il volume di altri audio durante ogni annuncio';

  @override
  String get audioAnnouncementsIntervalsHeader =>
      'Intervallo di annuncio per attività';

  @override
  String get audioAnnouncementsByDistance => 'Distanza';

  @override
  String get audioAnnouncementsByTime => 'Tempo';

  @override
  String audioAnnouncementsIntervalDistance(String value, String unit) {
    return 'Ogni $value $unit';
  }

  @override
  String audioAnnouncementsIntervalTime(String minutes) {
    return 'Ogni $minutes min';
  }

  @override
  String get audioAnnouncementsDecreaseInterval => 'Riduci intervallo';

  @override
  String get audioAnnouncementsIncreaseInterval => 'Aumenta intervallo';

  @override
  String get audioAnnouncementsPreview => 'Ascolta un esempio';

  @override
  String get audioAnnouncementsPreviewUnavailable =>
      'L\'anteprima dell\'annuncio non è disponibile su questo dispositivo';

  @override
  String get audioAnnouncementsAppliesNextRecording =>
      'Le modifiche si applicano alla prossima registrazione.';

  @override
  String audioAnnouncementsSpokenMessage(
    String distance,
    String duration,
    String lapMetric,
    String overallMetric,
  ) {
    return 'Distanza $distance. Tempo $duration. Giro: $lapMetric. Complessivo: $overallMetric.';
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
  String get healthSyncBadgeAlreadyRecorded => 'Già registrato';

  @override
  String get healthSyncWriteWorkoutsTitle =>
      'Scrivi allenamenti su Health Connect';

  @override
  String get healthSyncWriteWorkoutsSubtitle =>
      'Salva le registrazioni completate di Strivara su Health Connect.';

  @override
  String get healthSyncWriteWorkoutsTitleIos =>
      'Scrivi allenamenti su Salute di Apple';

  @override
  String get healthSyncWriteWorkoutsSubtitleIos =>
      'Salva le registrazioni completate di Strivara su Salute di Apple.';

  @override
  String get healthAccessReadPermissions => 'Permessi di lettura';

  @override
  String get healthAccessWritePermissions => 'Permessi di scrittura';

  @override
  String get healthAccessWriteWorkouts => 'Scrittura allenamenti';

  @override
  String get healthAccessWriteWorkoutRoutes =>
      'Scrittura percorsi di allenamento';
}
