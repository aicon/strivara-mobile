// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Modern Greek (`el`).
class AppLocalizationsEl extends AppLocalizations {
  AppLocalizationsEl([String locale = 'el']) : super(locale);

  @override
  String get error => 'Σφάλμα';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Άκυρο';

  @override
  String get save => 'Αποθήκευση';

  @override
  String get back => 'Πίσω';

  @override
  String get requiredField => 'Αυτό το πεδίο είναι υποχρεωτικό';

  @override
  String get invalidUrl => 'Εισαγάγετε έγκυρο URL';

  @override
  String get errorActivityUploadFailed =>
      'Δεν ήταν δυνατή η μεταφόρτωση της δραστηριότητας';

  @override
  String errorActivityUploadFailedWithDetails(String details) {
    return 'Δεν ήταν δυνατή η μεταφόρτωση της δραστηριότητας: $details';
  }

  @override
  String get errorActivityIngestionUnsupportedFormat =>
      'Η μορφή του αρχείου δεν υποστηρίζεται';

  @override
  String get errorActivityIngestionInvalidFile =>
      'Το αρχείο είναι κατεστραμμένο ή δεν ήταν δυνατή η ανάγνωσή του';

  @override
  String get errorActivityIngestionNoActivitiesFound =>
      'Δεν βρέθηκαν δραστηριότητες στο αρχείο';

  @override
  String get errorActivityIngestionProcessingFailed =>
      'Παρουσιάστηκε σφάλμα κατά την εισαγωγή της δραστηριότητας. Δοκιμάστε ξανά.';

  @override
  String get errorActivityIngestionProviderUnavailable =>
      'Ο πάροχος δραστηριοτήτων δεν είναι διαθέσιμος αυτή τη στιγμή. Δοκιμάστε ξανά αργότερα.';

  @override
  String get errorActivityUploadNotConfigured =>
      'Η μεταφόρτωση δραστηριοτήτων δεν έχει ρυθμιστεί ακόμη';

  @override
  String get errorActivityGpxCleanupFailed =>
      'Δεν ήταν δυνατή η διαγραφή του προσωρινού αρχείου δραστηριότητας';

  @override
  String get errorActivityGpxFileWriteFailed =>
      'Δεν ήταν δυνατή η προετοιμασία του αρχείου μεταφόρτωσης της δραστηριότητας';

  @override
  String get errorActivityLocalActivityNotFound =>
      'Δεν ήταν δυνατή η εύρεση αυτής της τοπικής δραστηριότητας';

  @override
  String get errorActivityLocalDeleteFailed =>
      'Δεν ήταν δυνατή η διαγραφή της τοπικής δραστηριότητας';

  @override
  String get errorActivityLocalGpxMissing =>
      'Το τοπικό αρχείο GPX δεν είναι διαθέσιμο';

  @override
  String get errorActivityLocalLoadFailed =>
      'Δεν ήταν δυνατή η φόρτωση των τοπικών δραστηριοτήτων';

  @override
  String get errorActivityLocalRecordInvalid =>
      'Δεν ήταν δυνατή η αποθήκευση αυτής της δραστηριότητας';

  @override
  String get errorActivityLocalSaveFailed =>
      'Δεν ήταν δυνατή η τοπική αποθήκευση της δραστηριότητας';

  @override
  String get errorActivitySummaryFailed =>
      'Αδυναμία φόρτωσης σύνοψης δραστηριότητας';

  @override
  String get errorFetchProvidersFailed =>
      'Δεν ήταν δυνατή η φόρτωση των παρόχων σύνδεσης';

  @override
  String errorFetchProvidersFailedWithDetails(String details) {
    return 'Δεν ήταν δυνατή η φόρτωση των παρόχων σύνδεσης: $details';
  }

  @override
  String get errorFetchServerSettingsFailed =>
      'Δεν ήταν δυνατή η φόρτωση των ρυθμίσεων διακομιστή';

  @override
  String errorFetchServerSettingsFailedWithDetails(String details) {
    return 'Δεν ήταν δυνατή η φόρτωση των ρυθμίσεων διακομιστή: $details';
  }

  @override
  String get errorHealthGpxBuildFailed =>
      'Δεν ήταν δυνατή η μετατροπή της προπόνησης σε GPX';

  @override
  String get errorHealthImportFailed =>
      'Δεν ήταν δυνατή η εισαγωγή της προπόνησης';

  @override
  String errorHealthImportFailedWithDetails(String details) {
    return 'Δεν ήταν δυνατή η εισαγωγή της προπόνησης: $details';
  }

  @override
  String get errorHealthPermissionDenied =>
      'Απορρίφθηκε η πρόσβαση στα δεδομένα υγείας';

  @override
  String get errorHealthReadFailed =>
      'Δεν ήταν δυνατή η ανάγνωση των δεδομένων υγείας';

  @override
  String get errorHealthWriteFailed =>
      'Could not write the activity to Health Connect';

  @override
  String get errorLoginError => 'Δεν ήταν δυνατή η σύνδεση';

  @override
  String errorLoginErrorWithDetails(String details) {
    return 'Δεν ήταν δυνατή η σύνδεση: $details';
  }

  @override
  String get errorLoginFailed => 'Η σύνδεση απέτυχε';

  @override
  String errorLoginFailedWithDetails(String details) {
    return 'Η σύνδεση απέτυχε: $details';
  }

  @override
  String get errorMfaVerificationError =>
      'Δεν ήταν δυνατή η επαλήθευση του κωδικού MFA';

  @override
  String errorMfaVerificationErrorWithDetails(String details) {
    return 'Δεν ήταν δυνατή η επαλήθευση του κωδικού MFA: $details';
  }

  @override
  String get errorMfaVerificationFailed => 'Η επαλήθευση MFA απέτυχε';

  @override
  String errorMfaVerificationFailedWithDetails(String details) {
    return 'Η επαλήθευση MFA απέτυχε: $details';
  }

  @override
  String get errorNoSessionIdReceived =>
      'Δεν ελήφθη αναγνωριστικό συνεδρίας από τον διακομιστή';

  @override
  String get errorNotAuthenticated => 'Δεν έχετε συνδεθεί';

  @override
  String get errorPkceVerifierMissingRestartLogin =>
      'Ο επαληθευτής σύνδεσης δεν βρέθηκε. Ξεκινήστε ξανά τη σύνδεση.';

  @override
  String get errorServerUrlNotConfigured =>
      'Το URL του διακομιστή δεν έχει ρυθμιστεί';

  @override
  String get errorInsecureTransportNotAllowed =>
      'Αυτός ο διακομιστής απαιτεί ασφαλή σύνδεση (HTTPS)';

  @override
  String get errorSessionExpired => 'Η συνεδρία σας έληξε. Συνδεθείτε ξανά.';

  @override
  String get errorSsoTokenExchangeError =>
      'Δεν ήταν δυνατή η ολοκλήρωση της σύνδεσης SSO';

  @override
  String errorSsoTokenExchangeErrorWithDetails(String details) {
    return 'Δεν ήταν δυνατή η ολοκλήρωση της σύνδεσης SSO: $details';
  }

  @override
  String get errorTokenExchangeFailed => 'Η ανταλλαγή διακριτικών απέτυχε';

  @override
  String errorTokenExchangeFailedWithDetails(String details) {
    return 'Η ανταλλαγή διακριτικών απέτυχε: $details';
  }

  @override
  String get errorRequestTimeout =>
      'Το αίτημα έληξε. Ελέγξτε τη σύνδεσή σας και δοκιμάστε ξανά.';

  @override
  String get errorSecureStorageDeleteFailed =>
      'Δεν είναι δυνατή η διαγραφή από τον ασφαλή χώρο αποθήκευσης. Ο χώρος αποθήκευσης της συσκευής ενδέχεται να μην είναι διαθέσιμος.';

  @override
  String get errorSecureStorageReadFailed =>
      'Δεν είναι δυνατή η ανάγνωση από τον ασφαλή χώρο αποθήκευσης. Ο χώρος αποθήκευσης της συσκευής ενδέχεται να μην είναι διαθέσιμος.';

  @override
  String get errorSecureStorageWriteFailed =>
      'Δεν είναι δυνατή η εγγραφή στον ασφαλή χώρο αποθήκευσης. Ο χώρος αποθήκευσης της συσκευής ενδέχεται να μην είναι διαθέσιμος.';

  @override
  String get errorUnexpectedResponseFormat =>
      'Ο διακομιστής επέστρεψε μια μη αναμενόμενη απόκριση';

  @override
  String get errorUnsupportedHttpMethod => 'Μη υποστηριζόμενη μέθοδος HTTP';

  @override
  String errorUnsupportedHttpMethodWithDetails(String details) {
    return 'Μη υποστηριζόμενη μέθοδος HTTP: $details';
  }

  @override
  String get loginTitle => 'Σύνδεση';

  @override
  String get login => 'Σύνδεση';

  @override
  String get logout => 'Αποσύνδεση';

  @override
  String get logoutConfirmTitle => 'Αποσύνδεση';

  @override
  String get logoutConfirmMessage =>
      'Είστε βέβαιοι ότι θέλετε να αποσυνδεθείτε;';

  @override
  String get logoutServerFailedWarning =>
      'Δεν ήταν δυνατή η αποσύνδεση από τον διακομιστή, αλλά έγινε αποσύνδεση τοπικά';

  @override
  String get ssoBrowserLaunchFailed =>
      'Δεν ήταν δυνατό το άνοιγμα της σύνδεσης SSO στο πρόγραμμα περιήγησης συστήματος';

  @override
  String ssoSignInWith(String provider) {
    return 'Σύνδεση με $provider';
  }

  @override
  String get ssoOrDivider => 'Ή';

  @override
  String get next => 'Επόμενο';

  @override
  String get username => 'Όνομα χρήστη';

  @override
  String get usernameHint => 'Εισαγάγετε το όνομα χρήστη σας';

  @override
  String get password => 'Κωδικός πρόσβασης';

  @override
  String get passwordHint => 'Εισαγάγετε τον κωδικό πρόσβασής σας';

  @override
  String get showPassword => 'Εμφάνιση κωδικού πρόσβασης';

  @override
  String get mfaTitle => 'Έλεγχος ταυτότητας δύο παραγόντων';

  @override
  String get mfaCode => 'Κωδικός MFA';

  @override
  String get mfaCodeHint => 'Εισαγάγετε τον 6ψήφιο κωδικό';

  @override
  String get mfaCodeRequired => 'Εισαγάγετε τον κωδικό MFA';

  @override
  String get verify => 'Επαλήθευση';

  @override
  String get activityDiscard => 'Απόρριψη';

  @override
  String get activityDiscardConfirmMessage =>
      'Αυτό θα διαγράψει τα καταγεγραμμένα σημεία αυτής της δραστηριότητας.';

  @override
  String get activityDiscardConfirmTitle => 'Απόρριψη δραστηριότητας;';

  @override
  String get activityLocationPermissionDenied =>
      'Απαιτείται άδεια τοποθεσίας για την καταγραφή μιας δραστηριότητας.';

  @override
  String get activityLocationPermissionDeniedForever =>
      'Η άδεια τοποθεσίας είναι αποκλεισμένη. Ανοίξτε τις ρυθμίσεις για να επιτρέψετε την πρόσβαση στην τοποθεσία.';

  @override
  String get activityLocationServiceDisabled =>
      'Οι υπηρεσίες τοποθεσίας είναι απενεργοποιημένες.';

  @override
  String get activityLocationStreamFailed =>
      'Οι ενημερώσεις τοποθεσίας σταμάτησαν απροσδόκητα.';

  @override
  String get activityGpxGenerationFailed =>
      'Δεν ήταν δυνατή η δημιουργία του αρχείου GPX της δραστηριότητας.';

  @override
  String get activityLocalSaveFailed =>
      'Δεν ήταν δυνατή η αποθήκευση αυτής της δραστηριότητας σε αυτήν τη συσκευή.';

  @override
  String get activityOpenSettings => 'Άνοιγμα ρυθμίσεων';

  @override
  String get activityPause => 'Παύση';

  @override
  String get activityRecordingEmpty => 'Δεν καταγράφηκαν σημεία GPS.';

  @override
  String get activityRecordingFailed => 'Η καταγραφή απέτυχε.';

  @override
  String get activityResume => 'Συνέχεια';

  @override
  String get activityRetryUpload => 'Επανάληψη μεταφόρτωσης';

  @override
  String get activityDone => 'Τέλος';

  @override
  String get activityViewHistory => 'Προβολή ιστορικού';

  @override
  String get activityDeleteLocal => 'Διαγραφή τοπικού αντιγράφου';

  @override
  String get activityExportGpx => 'Κοινή χρήση αρχείου GPX';

  @override
  String get activityExportGpxSubject => 'GPX δραστηριότητας Strivara';

  @override
  String get activityDeleteLocalConfirmTitle =>
      'Διαγραφή τοπικής δραστηριότητας;';

  @override
  String get activityDeleteLocalConfirmMessage =>
      'Αυτό αφαιρεί την εγγραφή τοπικής δραστηριότητας και το αρχείο GPX από αυτήν τη συσκευή.';

  @override
  String get activityStart => 'Έναρξη';

  @override
  String get activityBackgroundPermissionTitle =>
      'Να επιτρέπεται η παρακολούθηση στο παρασκήνιο;';

  @override
  String get activityBackgroundPermissionMessage =>
      'Το Strivara χρειάζεται την τοποθεσία στο παρασκήνιο ρυθμισμένη σε «Πάντα», ώστε η καταγραφή να συνεχίζεται όταν η εφαρμογή βρίσκεται στο παρασκήνιο, η οθόνη είναι κλειδωμένη ή αλλάζετε εφαρμογή.';

  @override
  String get activityBackgroundPermissionContinue => 'Συνέχεια';

  @override
  String get activityBackgroundPermissionRequired =>
      'Η παρακολούθηση στο παρασκήνιο σε iPhone και iPad απαιτεί την τοποθεσία ρυθμισμένη σε «Πάντα».';

  @override
  String get activityBackgroundPermissionSettingsTitle =>
      'Η παρακολούθηση στο παρασκήνιο είναι απενεργοποιημένη';

  @override
  String get activityBackgroundPermissionSettingsMessage =>
      'Για αξιόπιστη καταγραφή στο παρασκήνιο ή με κλειδωμένη οθόνη, ανοίξτε τις Ρυθμίσεις και ορίστε την Τοποθεσία σε «Πάντα» για το Strivara.';

  @override
  String get activityTrackingNotificationTitle => 'Καταγραφή δραστηριότητας';

  @override
  String get activityTrackingNotificationText =>
      'Το Strivara παρακολουθεί την τοποθεσία σας για να καταγράψει αυτήν τη δραστηριότητα.';

  @override
  String get activityStatDistance => 'Απόσταση';

  @override
  String get activityStatDuration => 'Χρόνος';

  @override
  String get activityStatSpeed => 'Ταχύτητα';

  @override
  String get activityStatPace => 'Ρυθμός';

  @override
  String get activityStatMaxSpeed => 'Μέγιστη ταχύτητα';

  @override
  String get activityStatElevationGain => 'Ανάβαση';

  @override
  String get activityStatHeartRate => 'Καρδιακός ρυθμός';

  @override
  String get activityStatAvgHeartRate => 'Μέσος καρδιακός ρυθμός';

  @override
  String get activityStatPower => 'Ισχύς';

  @override
  String get activityStatAvgPower => 'Μέση ισχύς';

  @override
  String get activityStatCadence => 'Καντένς';

  @override
  String get activityStatAvgCadence => 'Μέση καντένς';

  @override
  String get activityStop => 'Διακοπή';

  @override
  String get activityStopAndSave => 'Διακοπή και αποθήκευση';

  @override
  String get activityStopConfirmMessage =>
      'Επιλέξτε αν θέλετε να διατηρήσετε αυτήν την καταγραφή ή να την απορρίψετε.';

  @override
  String get activityStopConfirmTitle => 'Τερματισμός δραστηριότητας;';

  @override
  String get activityStopping => 'Διακοπή';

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
  String get activityTypeHike => 'Πεζοπορία';

  @override
  String get activityTypeLabel => 'Τύπος δραστηριότητας';

  @override
  String get activityTypeOther => 'Άλλο';

  @override
  String get activityTypeRide => 'Ποδηλασία';

  @override
  String get activityTypeRun => 'Τρέξιμο';

  @override
  String get activityTypeWalk => 'Περπάτημα';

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
  String get activityUploadFailed => 'Η μεταφόρτωση απέτυχε';

  @override
  String get activityUploadCleanupFailed =>
      'Μεταφορτώθηκε, αλλά ο καθαρισμός απέτυχε';

  @override
  String get activityUploadReady => 'Έτοιμο για μεταφόρτωση';

  @override
  String get activityUploaded => 'Μεταφορτώθηκε';

  @override
  String get activityUploading => 'Μεταφόρτωση';

  @override
  String get activityUploadStatusPending => 'Σε εκκρεμότητα';

  @override
  String get activityUploadStatusUploaded => 'Μεταφορτώθηκε';

  @override
  String get activityUploadStatusFailed => 'Απέτυχε';

  @override
  String get activityHistoryTitle => 'Ιστορικό δραστηριοτήτων';

  @override
  String get activityHistorySettingsSubtitle =>
      'Ολοκληρωμένες δραστηριότητες αποθηκευμένες σε αυτήν τη συσκευή';

  @override
  String get activityRetainUploadedGpx =>
      'Διατήρηση μεταφορτωμένων αρχείων GPX';

  @override
  String get activityRetainUploadedGpxSubtitle =>
      'Αποθηκεύει τα ολοκληρωμένα αρχεία διαδρομής στον ιδιωτικό χώρο αποθήκευσης της εφαρμογής μετά τη μεταφόρτωση.';

  @override
  String get activityAutoPauseTitle => 'Αυτόματη παύση';

  @override
  String get activityAutoPauseSubtitle =>
      'Παύση αυτόματα όταν σταματήσετε να κινείστε';

  @override
  String get activityAutoPauseToggleLabel => 'Αυτόματη παύση';

  @override
  String get activityAutoPauseToggleDescription =>
      'Η καταγραφή τίθεται σε παύση αυτόματα όταν σταματήσετε να κινείστε και συνεχίζεται μόλις ξανακινηθείτε.';

  @override
  String get activityAutoPauseDelayHelperText =>
      'Επιλέξτε πόσο χρόνο χωρίς κίνηση θα περιμένει πριν από την παύση.';

  @override
  String activityAutoPauseDelayOptionLabel(int seconds) {
    return '$seconds δευτερόλεπτα';
  }

  @override
  String get activityAutoPausedIndicator => 'Αυτόματη παύση';

  @override
  String get audioAnnouncementsAutoPaused => 'Η καταγραφή τέθηκε σε παύση';

  @override
  String get audioAnnouncementsAutoResumed => 'Η καταγραφή συνεχίστηκε';

  @override
  String get activityHistoryEmpty =>
      'Δεν υπάρχουν ολοκληρωμένες δραστηριότητες αποθηκευμένες σε αυτήν τη συσκευή.';

  @override
  String get activityHistoryLoadFailed =>
      'Δεν ήταν δυνατή η φόρτωση των τοπικών δραστηριοτήτων.';

  @override
  String get activityHistoryRefresh => 'Ανανέωση';

  @override
  String get activityHistoryLocalActivities => 'Τοπικές δραστηριότητες';

  @override
  String activityHistoryEntryTitle(String activityType, String endedAt) {
    return '$activityType • $endedAt';
  }

  @override
  String activityHistoryDuration(String duration) {
    return 'Διάρκεια: $duration';
  }

  @override
  String activityHistoryDistance(String distance) {
    return 'Απόσταση: $distance';
  }

  @override
  String activityHistoryUploadStatus(String status) {
    return 'Μεταφόρτωση: $status';
  }

  @override
  String get activityHistoryLoadMore => 'Φόρτωση περισσότερων';

  @override
  String get activityHistoryDetailsTitle => 'Λεπτομέρειες δραστηριότητας';

  @override
  String get activityHistoryDetailsMissing =>
      'Αυτή η τοπική δραστηριότητα δεν είναι πλέον διαθέσιμη.';

  @override
  String get activityHistorySummary => 'Σύνοψη';

  @override
  String get activityHistoryActions => 'Ενέργειες';

  @override
  String get activityHistoryType => 'Τύπος';

  @override
  String get activityHistoryStartedAt => 'Έναρξη';

  @override
  String get activityHistoryEndedAt => 'Λήξη';

  @override
  String get activityHistoryDurationLabel => 'Διάρκεια';

  @override
  String get activityHistoryDistanceLabel => 'Απόσταση';

  @override
  String get activityHistoryAverageSpeed => 'Μέση ταχύτητα';

  @override
  String get activityHistoryPointCount => 'Σημεία GPS';

  @override
  String get activityHistoryUploadStatusLabel => 'Μεταφόρτωση';

  @override
  String get activityHistoryGpxStatus => 'Αρχείο GPX';

  @override
  String get activityHistoryGpxAvailable => 'Αποθηκευμένο σε αυτήν τη συσκευή';

  @override
  String get activityHistoryGpxMissing => 'Μη διαθέσιμο σε αυτήν τη συσκευή';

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
  String get mapTab => 'Χάρτης';

  @override
  String get myLocation => 'Η τοποθεσία μου';

  @override
  String get widgetStartRecording => 'Έναρξη εγγραφής';

  @override
  String get widgetStop => 'Διακοπή';

  @override
  String get widgetResume => 'Συνέχεια';

  @override
  String get widgetFinish => 'Τέλος';

  @override
  String get widgetWeeklyProgress => 'Εβδομαδιαία πρόοδος';

  @override
  String get widgetTime => 'Χρόνος';

  @override
  String get widgetPaused => 'Σε παύση';

  @override
  String get settingsTab => 'Ρυθμίσεις';

  @override
  String get settingsScreen => 'Ρυθμίσεις';

  @override
  String get deviceAccessTitle => 'Πρόσβαση στη συσκευή';

  @override
  String get deviceAccessSubtitle =>
      'Διαχειριστείτε την πρόσβαση σε δεδομένα τοποθεσίας και υγείας';

  @override
  String get deviceAccessLocationSection => 'Τοποθεσία';

  @override
  String get deviceAccessHealthSection => 'Δεδομένα υγείας';

  @override
  String get deviceAccessLocationTitle => 'Πρόσβαση τοποθεσίας';

  @override
  String get deviceAccessHealthTitle => 'Πρόσβαση σε δεδομένα υγείας';

  @override
  String get deviceAccessChecking => 'Έλεγχος πρόσβασης…';

  @override
  String get deviceAccessLocationServicesOff =>
      'Οι υπηρεσίες τοποθεσίας είναι απενεργοποιημένες';

  @override
  String get deviceAccessLocationAlways => 'Επιτρέπεται όλη την ώρα';

  @override
  String get deviceAccessLocationWhileUsing =>
      'Επιτρέπεται κατά τη χρήση της εφαρμογής';

  @override
  String get deviceAccessLocationBlocked =>
      'Αποκλείστηκε στις ρυθμίσεις συστήματος';

  @override
  String get deviceAccessLocationNotAllowed => 'Δεν επιτρέπεται';

  @override
  String get deviceAccessHealthUnavailable =>
      'Δεν είναι διαθέσιμο σε αυτήν τη συσκευή';

  @override
  String get deviceAccessHealthRequired => 'Απαιτείται Health Connect';

  @override
  String get deviceAccessHealthSetUp => 'Ρύθμιση πρόσβασης υγείας';

  @override
  String get deviceAccessHealthNeedsAttention =>
      'Η πρόσβαση χρειάζεται προσοχή';

  @override
  String get deviceAccessHealthNotConnected => 'Δεν είναι συνδεδεμένο';

  @override
  String get language => 'Γλώσσα';

  @override
  String get languageSystemDefault => 'Προεπιλογή συστήματος';

  @override
  String get serverSettings => 'Διακομιστής';

  @override
  String get signInConnectServer => 'Σύνδεση';

  @override
  String get signInConnectServerSubtitle =>
      'Καταγράψτε εκτός σύνδεσης τώρα και συγχρονίστε τις δραστηριότητές σας αργότερα';

  @override
  String get serverSettingsTitle => 'Ρυθμίσεις διακομιστή';

  @override
  String connectedToServer(String server) {
    return 'Συνδέθηκε με $server';
  }

  @override
  String get loggedIn => 'Συνδεδεμένος';

  @override
  String get notConfigured => 'Δεν έχει ρυθμιστεί';

  @override
  String get notLoggedIn => 'Μη συνδεδεμένος';

  @override
  String get serverUrl => 'URL διακομιστή';

  @override
  String get serverProtocol => 'Πρωτόκολλο';

  @override
  String get serverUrlHint => 'example.com';

  @override
  String get warnHttpServerUrlTitle => 'Μη ασφαλής σύνδεση';

  @override
  String get warnHttpServerUrlMessage =>
      'Αυτό το URL διακομιστή χρησιμοποιεί απλό HTTP. Τα διαπιστευτήρια και τα δεδομένα σας θα μεταδοθούν χωρίς κρυπτογράφηση. Συνεχίστε μόνο αν κατανοείτε και αποδέχεστε τον κίνδυνο.';

  @override
  String get warnHttpServerUrlConfirm => 'Συνέχεια ούτως ή άλλως';

  @override
  String get tileServerUrl => 'URL διακομιστή πλακιδίων χάρτη';

  @override
  String get tileServerUrlHint => 'https://tile.openstreetmap.org/...';

  @override
  String get tileServerHostWarningTitle =>
      'Διαφορετικός κεντρικός υπολογιστής διακομιστή πλακιδίων';

  @override
  String get tileServerHostWarningMessage =>
      'Ο κεντρικός υπολογιστής του διακομιστή πλακιδίων διαφέρει από τον κεντρικό υπολογιστή του διακομιστή Strivara σας. Τα πλακίδια θα φορτωθούν από διακομιστή τρίτου μέρους. Θέλετε να συνεχίσετε;';

  @override
  String get savedSuccessfully => 'Οι ρυθμίσεις αποθηκεύτηκαν με επιτυχία';

  @override
  String get mapShowHeartRateDuringRecording =>
      'Εμφάνιση καρδιακών παλμών στον χάρτη κατά την εγγραφή';

  @override
  String get mapShowHeartRateDuringRecordingSubtitle =>
      'Αιωρούμενη ένδειξη παλμών πάνω από τον χάρτη κατά τη δραστηριότητα';

  @override
  String get diagnostics => 'Διαγνωστικά';

  @override
  String get diagnosticsSubtitle =>
      'Αναφορά σύζευξης Bluetooth για κοντινούς αισθητήρες';

  @override
  String get sourceCode => 'GitHub';

  @override
  String get sourceCodeSubtitle => 'github.com/aicon/strivara-mobile';

  @override
  String get openLinkFailed => 'Δεν ήταν δυνατό το άνοιγμα του συνδέσμου';

  @override
  String get diagnosticsTitle => 'Διαγνωστικά';

  @override
  String get diagnosticsCollection => 'Συλλογή';

  @override
  String get diagnosticsEnable => 'Συλλογή διαγνωστικών';

  @override
  String get diagnosticsEnableSubtitle =>
      'Αποθήκευση πρόσφατων συμβάντων και σφαλμάτων της εφαρμογής σε αυτή τη συσκευή';

  @override
  String get diagnosticsDisabled =>
      'Η συλλογή διαγνωστικών είναι απενεργοποιημένη. Ενεργοποιήστε την για να ξεκινήσετε την καταγραφή συμβάντων και σφαλμάτων της εφαρμογής σε αυτή τη συσκευή.';

  @override
  String get diagnosticsEmpty => 'Δεν έχουν καταγραφεί ακόμη διαγνωστικά.';

  @override
  String get diagnosticsCopy => 'Αντιγραφή';

  @override
  String get diagnosticsCopied => 'Τα διαγνωστικά αντιγράφηκαν';

  @override
  String get diagnosticsClear => 'Εκκαθάριση';

  @override
  String get diagnosticsCleared => 'Τα διαγνωστικά εκκαθαρίστηκαν';

  @override
  String get diagnosticsSummary => 'Σύνοψη';

  @override
  String get diagnosticsLastUpdated => 'Τελευταία ενημέρωση';

  @override
  String diagnosticsEventsCount(int count) {
    return 'Συμβάντα: $count';
  }

  @override
  String diagnosticsErrorsCount(int count) {
    return 'Σφάλματα: $count';
  }

  @override
  String get diagnosticsEvents => 'Συμβάντα';

  @override
  String get diagnosticsNoEvents => 'Δεν καταγράφηκαν συμβάντα';

  @override
  String diagnosticsEventTitle(String event) {
    return 'Συμβάν: $event';
  }

  @override
  String get diagnosticsErrors => 'Σφάλματα';

  @override
  String diagnosticsErrorTitle(String type) {
    return 'Σφάλμα: $type';
  }

  @override
  String get diagnosticsActions => 'Ενέργειες';

  @override
  String get diagnosticsRawReport => 'Ακατέργαστη αναφορά';

  @override
  String get healthSyncSettingsTitle => 'Συγχρονισμός υγείας';

  @override
  String get healthSyncSettingsSubtitle =>
      'Εισαγάγετε προπονήσεις από την πλατφόρμα υγείας σας';

  @override
  String get healthSyncScreenTitle => 'Συγχρονισμός υγείας';

  @override
  String get healthAccessScreenTitle => 'Πρόσβαση στην υγεία';

  @override
  String get healthAccessRequestedData => 'Ζητούμενα δεδομένα';

  @override
  String get healthAccessWorkouts => 'Προπονήσεις';

  @override
  String get healthAccessWorkoutRoutes => 'Διαδρομές προπόνησης';

  @override
  String get healthAccessHeartRate => 'Καρδιακός ρυθμός';

  @override
  String get healthAccessDistance => 'Distance';

  @override
  String get healthAccessCalories => 'Calories';

  @override
  String get healthAccessSteps => 'Steps';

  @override
  String get healthAccessWorkoutSummary =>
      'Απόσταση, θερμίδες και βήματα προπόνησης';

  @override
  String get healthAccessAllowed => 'Επιτρέπεται';

  @override
  String get healthAccessNeedsAttention => 'Χρειάζεται προσοχή';

  @override
  String get healthAccessManagedBySystem =>
      'Διαχειρίζεται στις ρυθμίσεις συστήματος';

  @override
  String get healthAccessSystemManagedNotice =>
      'Το HealthKit δεν αποκαλύπτει ποια δεδομένα μπορεί να διαβάσει το Strivara. Ελέγξτε την πρόσβαση στην εφαρμογή Υγεία.';

  @override
  String get healthAccessReview => 'Ελέγξτε την πρόσβαση στην υγεία';

  @override
  String get healthAccessOpenHealthConnect => 'Open Health Connect';

  @override
  String get healthAccessOpenDescription =>
      'Connect Strivara to Health Connect to import workouts and write recorded activities. Permissions are managed for this app.';

  @override
  String get healthAccessDisconnectInProviderHint =>
      'To disconnect, revoke Strivara in Health Connect (or Apple Health). This screen does not disconnect.';

  @override
  String get healthAccessReviewIos => 'Πώς να ελέγξετε την πρόσβαση';

  @override
  String get healthAccessDisconnect => 'Αποσύνδεση δεδομένων υγείας';

  @override
  String get healthAccessDisconnectTitle => 'Αποσύνδεση δεδομένων υγείας;';

  @override
  String get healthAccessDisconnectMessage =>
      'Η αυτόματη εισαγωγή και το τοπικό ιστορικό εισαγωγών για αυτόν τον διακομιστή θα επαναφερθούν. Οι υπάρχουσες δραστηριότητες παραμένουν στο ιστορικό.';

  @override
  String get healthAccessReviewIosInstructions =>
      'Ανοίξτε την εφαρμογή Υγεία, πατήστε τη φωτογραφία του προφίλ σας και, στη συνέχεια, Εφαρμογές και Υπηρεσίες. Επιλέξτε Strivara και ενημερώστε τις κατηγορίες δεδομένων.';

  @override
  String get healthSyncAuthorize => 'Σύνδεση σε δεδομένα υγείας';

  @override
  String get healthSyncInstallProvider => 'Εγκαταστήστε το Health Connect';

  @override
  String get healthSyncInstallProviderDescription =>
      'Απαιτείται Health Connect για τον συγχρονισμό των προπονήσεων. Εγκαταστήστε το για να συνεχίσετε.';

  @override
  String get healthSyncUnsupported =>
      'Ο συγχρονισμός υγείας δεν είναι διαθέσιμος σε αυτήν τη συσκευή.';

  @override
  String get healthSyncSelectAll => 'Επιλέξτε όλα';

  @override
  String get healthSyncClearSelection => 'Καθαρισμός';

  @override
  String healthSyncImportSelected(int count) {
    return 'Επιλέχτηκε εισαγωγή ($count)';
  }

  @override
  String healthSyncImportedCount(int count) {
    return 'Εισήχθησαν $count προπόνηση(ες).';
  }

  @override
  String get healthSyncNoRouteLabel => 'Δεν υπάρχει διαδρομή GPS';

  @override
  String get healthSyncEmptyState =>
      'Δεν βρέθηκαν προπονήσεις στο επιλεγμένο χρονικό διάστημα.';

  @override
  String get healthSyncRouteConsentGuidance =>
      'Ορισμένες προπονήσεις παραλείφθηκαν επειδή δεν παραχωρήθηκε πρόσβαση στη διαδρομή άσκησης. Ανοίξτε το Health Connect → Άδειες και επιτρέψτε διαδρομές άσκησης για το Strivara.';

  @override
  String get healthSyncRouteConsentGuidanceIos =>
      'Ορισμένες προπονήσεις παραλείφθηκαν επειδή ο Strivara δεν μπορούσε να διαβάσει τις διαδρομές του GPS. Στην εφαρμογή Υγεία, ανοίξτε το προφίλ σας, στη συνέχεια Εφαρμογές και υπηρεσίες, επιλέξτε Strivara και επιτρέψτε τις διαδρομές προπόνησης.';

  @override
  String get healthSyncReviewAccess => 'Έλεγχος πρόσβασης';

  @override
  String get healthSyncAutoSyncTitle => 'Αυτόματος συγχρονισμός στη συνέχιση';

  @override
  String get healthSyncAutoSyncSubtitle =>
      'Εισαγάγετε αυτόματα νέες προπονήσεις όταν ανοίξει η εφαρμογή.';

  @override
  String get healthSyncNoRoutesExplanation =>
      'Αυτές οι προπονήσεις δεν περιλαμβάνουν διαδρομή GPS, επομένως δεν είναι δυνατή η εισαγωγή τους. Ορισμένες εφαρμογές (όπως το Garmin Connect) καταγράφουν δραστηριότητες στο Apple Health χωρίς να μοιράζονται τη διαδρομή. Οι προπονήσεις που καταγράφονται με το Apple Watch περιλαμβάνουν διαδρομές και μπορούν να εισαχθούν.';

  @override
  String get healthSyncBadgeNonImportable => 'Μη εισαγόμενο';

  @override
  String get healthSyncViewAvailable => 'Διαθέσιμα';

  @override
  String get healthSyncViewImported => 'Εισαγμένα';

  @override
  String get healthSyncDateRange => 'Περίοδος προπονήσεων';

  @override
  String get healthSyncRange30Days => 'Τελευταίες 30 ημέρες';

  @override
  String get healthSyncRange3Months => 'Τελευταίοι 3 μήνες';

  @override
  String get healthSyncRange6Months => 'Τελευταίοι 6 μήνες';

  @override
  String get healthSyncRangeYear => 'Τελευταίο έτος';

  @override
  String get healthSyncRangeAll => 'Όλο το ιστορικό';

  @override
  String get healthSyncRangeCustom => 'Προσαρμοσμένη περίοδος';

  @override
  String get healthSyncImportedEmpty =>
      'Δεν υπάρχουν εισαγμένες προπονήσεις για αυτή τη σύνδεση.';

  @override
  String healthSyncImportedAt(String dateTime) {
    return 'Εισαγωγή: $dateTime';
  }

  @override
  String get healthSyncRestore => 'Επαναφορά';

  @override
  String get sensorsTitle => 'Αισθητήρες';

  @override
  String get sensorsSettingsSubtitle =>
      'Μετρητές καρδιακών παλμών και άλλοι εξωτερικοί αισθητήρες';

  @override
  String get sensorsHeartRateSection => 'Καρδιακός ρυθμός';

  @override
  String get sensorsHeartRateHelp =>
      'Συζεύξτε έναν μετρητή καρδιακών παλμών Bluetooth για να βλέπετε τον καρδιακό σας ρυθμό σε πραγματικό χρόνο.';

  @override
  String get sensorsBluetoothOff =>
      'Το Bluetooth είναι απενεργοποιημένο. Ενεργοποιήστε το για να συνδέσετε έναν αισθητήρα.';

  @override
  String get sensorsBluetoothUnauthorized =>
      'Επιτρέψτε την πρόσβαση στο Bluetooth για να συνδέσετε έναν αισθητήρα.';

  @override
  String get sensorsBluetoothUnsupported =>
      'Αυτή η συσκευή δεν υποστηρίζει Bluetooth Low Energy.';

  @override
  String get sensorsScan => 'Αναζήτηση αισθητήρων';

  @override
  String get sensorsScanning => 'Αναζήτηση…';

  @override
  String get sensorsStopScan => 'Διακοπή';

  @override
  String get sensorsNoDevices =>
      'Δεν βρέθηκαν ακόμη αισθητήρες καρδιακών παλμών.';

  @override
  String get sensorsAvailableSection => 'Διαθέσιμοι αισθητήρες';

  @override
  String get sensorsSavedSection => 'Αποθηκευμένος αισθητήρας';

  @override
  String get sensorsConnect => 'Σύνδεση';

  @override
  String get sensorsConnecting => 'Σύνδεση…';

  @override
  String get sensorsConnected => 'Συνδέθηκε';

  @override
  String get sensorsDisconnect => 'Αποσύνδεση';

  @override
  String get sensorsForget => 'Κατάργηση';

  @override
  String get sensorsConnectionFailed => 'Η σύνδεση απέτυχε. Δοκιμάστε ξανά.';

  @override
  String get sensorsPermissionRequired =>
      'Απαιτείται άδεια Bluetooth για την εύρεση αισθητήρων.';

  @override
  String get sensorsUnknownDevice => 'Άγνωστος αισθητήρας';

  @override
  String sensorsBpm(String bpm) {
    return '$bpm bpm';
  }

  @override
  String get sensorsPowerSection => 'Ισχύς';

  @override
  String get sensorsPowerHelp =>
      'Συζεύξτε έναν μετρητή ισχύος Bluetooth για να βλέπετε την ισχύ σας σε πραγματικό χρόνο.';

  @override
  String get sensorsNoPowerDevices => 'Δεν βρέθηκαν ακόμη μετρητές ισχύος.';

  @override
  String sensorsWatts(String watts) {
    return '$watts W';
  }

  @override
  String get sensorsCadenceSection => 'Καντένς';

  @override
  String get sensorsCadenceHelp =>
      'Συζεύξτε έναν αισθητήρα καντένς Bluetooth για να βλέπετε την καντένς σας σε πραγματικό χρόνο.';

  @override
  String get sensorsNoCadenceDevices =>
      'Δεν βρέθηκαν ακόμη αισθητήρες καντένς.';

  @override
  String sensorsRpm(String rpm) {
    return '$rpm rpm';
  }

  @override
  String get diagnosticsRemoteTitle => 'Απομακρυσμένη αναφορά καταρρεύσεων';

  @override
  String get diagnosticsRemoteEnable => 'Αποστολή αναφορών κατάρρευσης';

  @override
  String get diagnosticsRemoteEnableSubtitle =>
      'Στείλτε αναφορές κατάρρευσης και σφαλμάτων σε έναν διακομιστή διαγνωστικών. Είναι ανεξάρτητο από τα τοπικά διαγνωστικά; μπορείτε να ενεργοποιήσετε και τα δύο, ένα ή κανένα.';

  @override
  String get diagnosticsRemoteActive => 'Αποστέλλονται αναφορές κατάρρευσης.';

  @override
  String get diagnosticsRemoteNeedsServer =>
      'Η απομακρυσμένη αναφορά καταρρεύσεων δεν είναι διαθέσιμη σε αυτήν την έκδοση.';

  @override
  String unitMeter(String value) {
    return '$value μ';
  }

  @override
  String unitKilometer(String value) {
    return '$value χλμ';
  }

  @override
  String unitFoot(String value) {
    return '$value πόδ';
  }

  @override
  String unitMile(String value) {
    return '$value μί';
  }

  @override
  String unitKilometersPerHour(String value) {
    return '$value χλμ/ώ';
  }

  @override
  String unitMilesPerHour(String value) {
    return '$value μί/ώ';
  }

  @override
  String unitMinutesPerKilometer(String value) {
    return '$value λεπ/χλμ';
  }

  @override
  String unitMinutesPerMile(String value) {
    return '$value λεπ/μί';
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
  String get unitsTitle => 'Μονάδες';

  @override
  String get unitsSubtitle => 'Μονάδες απόστασης, ταχύτητας και υψομέτρου';

  @override
  String get unitsSystemDefault => 'Σύμφωνα με την περιοχή συσκευής';

  @override
  String get unitsMetric => 'Μετρικές (χλμ)';

  @override
  String get unitsImperial => 'Αυτοκρατορικές (μί)';

  @override
  String get errorInsecureRedirectRejected =>
      'Ο διακομιστής προσπάθησε να ανακατευθύνει σε μη ασφαλή σύνδεση. Το αίτημα αποκλείστηκε για να προστατευτούν τα στοιχεία σύνδεσής σου.';

  @override
  String get errorTooManyRedirects =>
      'Ο διακομιστής ανακατεύθυνε πάρα πολλές φορές. Έλεγξε τη διεύθυνση του διακομιστή.';

  @override
  String get audioAnnouncementsTitle => 'Φωνητικές ανακοινώσεις';

  @override
  String get audioAnnouncementsSubtitle =>
      'Φωνητικές ενημερώσεις για απόσταση, χρόνο, ρυθμό ή ταχύτητα';

  @override
  String get audioAnnouncementsMasterSwitch =>
      'Ανακοίνωση προόδου δραστηριότητας';

  @override
  String get audioAnnouncementsMasterSwitchSubtitle =>
      'Εκφωνεί την απόσταση, τον χρόνο, τον ρυθμό ή την ταχύτητά σας κατά την εγγραφή';

  @override
  String get audioAnnouncementsDuckSwitch =>
      'Χαμήλωμα άλλου ήχου κατά την ομιλία';

  @override
  String get audioAnnouncementsDuckSwitchSubtitle =>
      'Μειώνει προσωρινά την ένταση άλλου ήχου κατά τη διάρκεια κάθε ανακοίνωσης';

  @override
  String get audioAnnouncementsIntervalsHeader =>
      'Διάστημα ανακοίνωσης ανά δραστηριότητα';

  @override
  String get audioAnnouncementsByDistance => 'Απόσταση';

  @override
  String get audioAnnouncementsByTime => 'Χρόνος';

  @override
  String audioAnnouncementsIntervalDistance(String value, String unit) {
    return 'Κάθε $value $unit';
  }

  @override
  String audioAnnouncementsIntervalTime(String minutes) {
    return 'Κάθε $minutes λεπτά';
  }

  @override
  String get audioAnnouncementsDecreaseInterval => 'Μείωση διαστήματος';

  @override
  String get audioAnnouncementsIncreaseInterval => 'Αύξηση διαστήματος';

  @override
  String get audioAnnouncementsPreview => 'Ακρόαση δείγματος';

  @override
  String get audioAnnouncementsPreviewUnavailable =>
      'Το δείγμα ανακοίνωσης δεν είναι διαθέσιμο σε αυτή τη συσκευή';

  @override
  String get audioAnnouncementsAppliesNextRecording =>
      'Οι αλλαγές ισχύουν από την επόμενη καταγραφή σας.';

  @override
  String audioAnnouncementsSpokenMessage(
    String distance,
    String duration,
    String lapMetric,
    String overallMetric,
  ) {
    return 'Απόσταση $distance. Χρόνος $duration. Γύρος: $lapMetric. Συνολικά: $overallMetric.';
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
  String get healthSyncBadgeAlreadyRecorded => 'Ήδη καταγεγραμμένο';

  @override
  String get healthSyncWriteWorkoutsTitle =>
      'Εγγραφή προπονήσεων στο Health Connect';

  @override
  String get healthSyncWriteWorkoutsSubtitle =>
      'Αποθήκευση ολοκληρωμένων καταγραφών Strivara στο Health Connect.';

  @override
  String get healthSyncWriteWorkoutsTitleIos =>
      'Εγγραφή προπονήσεων στο Apple Health';

  @override
  String get healthSyncWriteWorkoutsSubtitleIos =>
      'Αποθήκευση ολοκληρωμένων καταγραφών Strivara στο Apple Health.';

  @override
  String get healthAccessReadPermissions => 'Δικαιώματα ανάγνωσης';

  @override
  String get healthAccessWritePermissions => 'Δικαιώματα εγγραφής';

  @override
  String get healthAccessWriteWorkouts => 'Εγγραφή προπονήσεων';

  @override
  String get healthAccessWriteWorkoutRoutes => 'Εγγραφή διαδρομών προπόνησης';
}
