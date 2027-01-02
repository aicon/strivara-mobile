import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bg.dart';
import 'app_localizations_ca.dart';
import 'app_localizations_cs.dart';
import 'app_localizations_da.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_et.dart';
import 'app_localizations_fi.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_gl.dart';
import 'app_localizations_hr.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_it.dart';
import 'app_localizations_lt.dart';
import 'app_localizations_lv.dart';
import 'app_localizations_nb.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ro.dart';
import 'app_localizations_sk.dart';
import 'app_localizations_sl.dart';
import 'app_localizations_sr.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_uk.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
    Locale('bg'),
    Locale('ca'),
    Locale('cs'),
    Locale('da'),
    Locale('de'),
    Locale('el'),
    Locale('es'),
    Locale('et'),
    Locale('fi'),
    Locale('fr'),
    Locale('gl'),
    Locale('hr'),
    Locale('hu'),
    Locale('it'),
    Locale('lt'),
    Locale('lv'),
    Locale('nb'),
    Locale('nl'),
    Locale('pl'),
    Locale('ro'),
    Locale('sk'),
    Locale('sl'),
    Locale('sr'),
    Locale('sv'),
    Locale('tr'),
    Locale('uk'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// Generic error title - Used in: dialog_utils.dart
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// OK button label - Used in: dialog_utils.dart
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Cancel button label - Used in: dialog_utils.dart, server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Save button label - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Back button label - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// Validation message for required fields - Used in: validators.dart
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get requiredField;

  /// Validation message for invalid URL - Used in: validators.dart
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL'**
  String get invalidUrl;

  /// Generic activity upload error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not upload activity'**
  String get errorActivityUploadFailed;

  /// Activity upload error with safe status details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not upload activity: {details}'**
  String errorActivityUploadFailedWithDetails(String details);

  /// Upload failed because the file format is unsupported - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The file format isn\'t supported'**
  String get errorActivityIngestionUnsupportedFormat;

  /// Upload failed because the file is corrupt or unreadable - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The file is corrupt or couldn\'t be read'**
  String get errorActivityIngestionInvalidFile;

  /// Upload failed because the file contains no activities - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'No activities were found in the file'**
  String get errorActivityIngestionNoActivitiesFound;

  /// Upload failed because the server could not import the activity - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while importing the activity. Try again.'**
  String get errorActivityIngestionProcessingFailed;

  /// Upload failed because the activity provider is unavailable - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The activity provider is unavailable right now. Try again later.'**
  String get errorActivityIngestionProviderUnavailable;

  /// Activity upload blocked because endpoint and multipart field are not configured - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Activity upload is not configured yet'**
  String get errorActivityUploadNotConfigured;

  /// Activity GPX temporary file cleanup error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not delete the temporary activity file'**
  String get errorActivityGpxCleanupFailed;

  /// Activity GPX temporary file write error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the activity upload file'**
  String get errorActivityGpxFileWriteFailed;

  /// Local activity record not found error without exposing storage details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not find this local activity'**
  String get errorActivityLocalActivityNotFound;

  /// Local activity delete error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not delete the local activity'**
  String get errorActivityLocalDeleteFailed;

  /// Local activity GPX missing error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The local GPX file is not available'**
  String get errorActivityLocalGpxMissing;

  /// Local activity load error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load local activities'**
  String get errorActivityLocalLoadFailed;

  /// Local activity metadata validation error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not save this activity'**
  String get errorActivityLocalRecordInvalid;

  /// Local activity save error without exposing file paths - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not save the activity locally'**
  String get errorActivityLocalSaveFailed;

  /// Error when GET /activities/summaries fails - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load activity summary'**
  String get errorActivitySummaryFailed;

  /// Generic sign-in provider loading error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load sign-in providers'**
  String get errorFetchProvidersFailed;

  /// Sign-in provider loading error with server details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load sign-in providers: {details}'**
  String errorFetchProvidersFailedWithDetails(String details);

  /// Generic server settings loading error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load server settings'**
  String get errorFetchServerSettingsFailed;

  /// Server settings loading error with server details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load server settings: {details}'**
  String errorFetchServerSettingsFailedWithDetails(String details);

  /// Health workout GPX conversion error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not convert workout to GPX'**
  String get errorHealthGpxBuildFailed;

  /// Generic health workout import error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not import workout'**
  String get errorHealthImportFailed;

  /// Health workout import error with details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not import workout: {details}'**
  String errorHealthImportFailedWithDetails(String details);

  /// Health authorization denied error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Health data access was denied'**
  String get errorHealthPermissionDenied;

  /// Health data read error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not read health data'**
  String get errorHealthReadFailed;

  /// Health data write error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not write the activity to Health Connect'**
  String get errorHealthWriteFailed;

  /// Generic login error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not sign in'**
  String get errorLoginError;

  /// Login error with technical details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not sign in: {details}'**
  String errorLoginErrorWithDetails(String details);

  /// Generic login failure - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed'**
  String get errorLoginFailed;

  /// Login failure with server details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed: {details}'**
  String errorLoginFailedWithDetails(String details);

  /// Generic MFA verification error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not verify MFA code'**
  String get errorMfaVerificationError;

  /// MFA verification error with technical details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not verify MFA code: {details}'**
  String errorMfaVerificationErrorWithDetails(String details);

  /// Generic MFA verification failure - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'MFA verification failed'**
  String get errorMfaVerificationFailed;

  /// MFA verification failure with server details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'MFA verification failed: {details}'**
  String errorMfaVerificationFailedWithDetails(String details);

  /// Error when auth succeeds without session ID - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'No session ID was received from the server'**
  String get errorNoSessionIdReceived;

  /// Error when an authenticated request has no token - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'You are not signed in'**
  String get errorNotAuthenticated;

  /// Recoverable PKCE error asking user to restart login - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The sign-in verifier was not found. Please start sign-in again.'**
  String get errorPkceVerifierMissingRestartLogin;

  /// Error when no server URL is configured - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Server URL is not configured'**
  String get errorServerUrlNotConfigured;

  /// Error when an http:// URL is used for an origin that requires HTTPS (the Strivara Cloud origin) - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'This server requires a secure (HTTPS) connection'**
  String get errorInsecureTransportNotAllowed;

  /// Error when token refresh fails - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please sign in again.'**
  String get errorSessionExpired;

  /// Generic SSO token exchange error - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not complete SSO sign-in'**
  String get errorSsoTokenExchangeError;

  /// SSO token exchange error with technical details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Could not complete SSO sign-in: {details}'**
  String errorSsoTokenExchangeErrorWithDetails(String details);

  /// Generic token exchange failure - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Token exchange failed'**
  String get errorTokenExchangeFailed;

  /// Token exchange failure with server details - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Token exchange failed: {details}'**
  String errorTokenExchangeFailedWithDetails(String details);

  /// Error shown when an API request or upload exceeds the time limit - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The request timed out. Check your connection and try again.'**
  String get errorRequestTimeout;

  /// Error shown when the platform keychain or secure storage fails to delete - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Unable to delete from secure storage. Your device storage may be unavailable.'**
  String get errorSecureStorageDeleteFailed;

  /// Error shown when the platform keychain or secure storage fails to read (distinct from a missing key) - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Unable to read from secure storage. Your device storage may be unavailable.'**
  String get errorSecureStorageReadFailed;

  /// Error shown when the platform keychain or secure storage fails to write - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Unable to write to secure storage. Your device storage may be unavailable.'**
  String get errorSecureStorageWriteFailed;

  /// Error for unsupported API response shape - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The server returned an unexpected response'**
  String get errorUnexpectedResponseFormat;

  /// Error for unsupported HTTP method - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Unsupported HTTP method'**
  String get errorUnsupportedHttpMethod;

  /// Unsupported HTTP method error with method name - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'Unsupported HTTP method: {details}'**
  String errorUnsupportedHttpMethodWithDetails(String details);

  /// Title for login screen
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginTitle;

  /// Login button label
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// Logout button label - Used in: settings_screen.dart, server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// Logout confirmation dialog title - Used in: dialog_utils.dart (via server_settings_screen)
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logoutConfirmTitle;

  /// Logout confirmation dialog message - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirmMessage;

  /// Warning shown when server logout fails but local logout succeeds - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Could not logout from server, but logged out locally'**
  String get logoutServerFailedWarning;

  /// Error shown when SSO system browser launch fails - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Could not open SSO sign-in in the system browser'**
  String get ssoBrowserLaunchFailed;

  /// SSO provider button label - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Sign in with {provider}'**
  String ssoSignInWith(String provider);

  /// Divider text between SSO and traditional login - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get ssoOrDivider;

  /// Next button label for multi-step flows - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// Username field label - Used in: login_screen.dart, server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// Username field hint text
  ///
  /// In en, this message translates to:
  /// **'Enter your username'**
  String get usernameHint;

  /// Password field label - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Password field hint text
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passwordHint;

  /// Show/hide password toggle label
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// MFA screen title
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Authentication'**
  String get mfaTitle;

  /// MFA code field label
  ///
  /// In en, this message translates to:
  /// **'MFA code'**
  String get mfaCode;

  /// MFA code field hint text
  ///
  /// In en, this message translates to:
  /// **'Enter 6-digit code'**
  String get mfaCodeHint;

  /// MFA code validation error message
  ///
  /// In en, this message translates to:
  /// **'Please enter MFA code'**
  String get mfaCodeRequired;

  /// MFA verification button label
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// Discard activity button label - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get activityDiscard;

  /// Discard activity confirmation message - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'This will delete the recorded points for this activity.'**
  String get activityDiscardConfirmMessage;

  /// Discard activity confirmation dialog title - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'Discard activity?'**
  String get activityDiscardConfirmTitle;

  /// Recording error shown when location permission is denied - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Location permission is required to record an activity.'**
  String get activityLocationPermissionDenied;

  /// Recording error shown when location permission is permanently denied - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Location permission is blocked. Open settings to allow location access.'**
  String get activityLocationPermissionDeniedForever;

  /// Recording error shown when device location services are disabled - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Location services are disabled.'**
  String get activityLocationServiceDisabled;

  /// Recording error shown when GPS stream fails - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Location updates stopped unexpectedly.'**
  String get activityLocationStreamFailed;

  /// Recording error shown when GPX generation fails after stopping - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Could not create the activity GPX file.'**
  String get activityGpxGenerationFailed;

  /// Recording error shown when retained local activity storage fails - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Could not save this activity on this device.'**
  String get activityLocalSaveFailed;

  /// Button label to open app settings for location permission - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get activityOpenSettings;

  /// Pause recording button label and tooltip - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get activityPause;

  /// Recording error shown when stopping without GPS points - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'No GPS points were recorded.'**
  String get activityRecordingEmpty;

  /// Fallback recording error message - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Recording failed.'**
  String get activityRecordingFailed;

  /// Resume recording button label and tooltip - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get activityResume;

  /// Retry activity upload button label - Used in: activity_upload_status_panel.dart, activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Retry upload'**
  String get activityRetryUpload;

  /// Non-destructive completion action after an activity is retained locally - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get activityDone;

  /// Action to open local activity history - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'View history'**
  String get activityViewHistory;

  /// Destructive action for deleting a retained local activity and GPX - Used in: activity_upload_status_panel.dart, map_screen.dart, activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Delete local copy'**
  String get activityDeleteLocal;

  /// Action that opens the OS share sheet with the activity GPX file. Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Share GPX file'**
  String get activityExportGpx;

  /// Subject line used when sharing a GPX file. Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Strivara activity GPX'**
  String get activityExportGpxSubject;

  /// Confirmation dialog title for deleting a retained local activity - Used in: map_screen.dart, activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Delete local activity?'**
  String get activityDeleteLocalConfirmTitle;

  /// Confirmation dialog message for deleting a retained local activity - Used in: map_screen.dart, activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'This removes the local activity record and GPX file from this device.'**
  String get activityDeleteLocalConfirmMessage;

  /// Start recording button label and tooltip - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get activityStart;

  /// Dialog title explaining why background location is required before recording - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Allow background tracking?'**
  String get activityBackgroundPermissionTitle;

  /// Dialog message explaining why background location is required before recording - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Strivara needs background location set to Always so recording continues when the app is in the background, the screen is locked, or you switch apps.'**
  String get activityBackgroundPermissionMessage;

  /// Dialog action to continue with the background location permission request - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get activityBackgroundPermissionContinue;

  /// Recording error shown when Apple background permission is not strong enough for uninterrupted tracking - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Background tracking on iPhone and iPad needs Location set to Always.'**
  String get activityBackgroundPermissionRequired;

  /// Dialog title shown when the user needs to open settings to enable Always location - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Background tracking is off'**
  String get activityBackgroundPermissionSettingsTitle;

  /// Dialog message shown when the user needs to open settings to enable Always location - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'To record reliably in the background or with the screen locked, open Settings and set Location to Always for Strivara.'**
  String get activityBackgroundPermissionSettingsMessage;

  /// Title of the persistent notification shown while tracking continues in the background - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Recording activity'**
  String get activityTrackingNotificationTitle;

  /// Body of the persistent notification shown while tracking continues in the background - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Strivara is tracking your location to record this activity.'**
  String get activityTrackingNotificationText;

  /// Recording stats distance label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get activityStatDistance;

  /// Recording stats duration label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get activityStatDuration;

  /// Recording stats speed label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get activityStatSpeed;

  /// Recording stats pace label for runs - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Pace'**
  String get activityStatPace;

  /// Post-recording summary maximum speed label - Used in: activity_completion_summary.dart
  ///
  /// In en, this message translates to:
  /// **'Max speed'**
  String get activityStatMaxSpeed;

  /// Post-recording summary total ascent label - Used in: activity_completion_summary.dart
  ///
  /// In en, this message translates to:
  /// **'Elevation gain'**
  String get activityStatElevationGain;

  /// Recording stats current heart rate label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get activityStatHeartRate;

  /// Post-recording summary average heart rate label - Used in: activity_completion_summary.dart
  ///
  /// In en, this message translates to:
  /// **'Avg heart rate'**
  String get activityStatAvgHeartRate;

  /// Recording stats current power label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get activityStatPower;

  /// Post-recording summary average power label - Used in: activity_completion_summary.dart
  ///
  /// In en, this message translates to:
  /// **'Avg power'**
  String get activityStatAvgPower;

  /// Recording stats current cadence label - Used in: activity_stats_display.dart
  ///
  /// In en, this message translates to:
  /// **'Cadence'**
  String get activityStatCadence;

  /// Post-recording summary average cadence label - Used in: activity_completion_summary.dart
  ///
  /// In en, this message translates to:
  /// **'Avg cadence'**
  String get activityStatAvgCadence;

  /// Stop recording button label and tooltip - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get activityStop;

  /// Stop and keep activity button label - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'Stop and save'**
  String get activityStopAndSave;

  /// Stop activity confirmation message - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'Choose whether to keep this recording or discard it.'**
  String get activityStopConfirmMessage;

  /// Stop activity confirmation dialog title - Used in: activity_stop_confirmation_dialog.dart
  ///
  /// In en, this message translates to:
  /// **'End activity?'**
  String get activityStopConfirmTitle;

  /// Disabled stop button label while a recording is stopping - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Stopping'**
  String get activityStopping;

  /// Activity type label for trail running - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Trail run'**
  String get activityTypeTrailRun;

  /// Activity type label for virtual run - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Virtual run'**
  String get activityTypeVirtualRun;

  /// Activity type label for gravel ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Gravel ride'**
  String get activityTypeGravelRide;

  /// Activity type label for MTB ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'MTB ride'**
  String get activityTypeMtbRide;

  /// Activity type label for virtual ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Virtual ride'**
  String get activityTypeVirtualRide;

  /// Activity type label for lap swimming - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Lap swimming'**
  String get activityTypeLapSwimming;

  /// Activity type label for open water swimming - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Open water swimming'**
  String get activityTypeOpenWaterSwimming;

  /// Activity type label for rowing - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Rowing'**
  String get activityTypeRowing;

  /// Activity type label for yoga - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Yoga'**
  String get activityTypeYoga;

  /// Activity type label for alpine ski - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Alpine ski'**
  String get activityTypeAlpineSki;

  /// Activity type label for nordic ski - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Nordic ski'**
  String get activityTypeNordicSki;

  /// Activity type label for snowboard - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Snowboard'**
  String get activityTypeSnowboard;

  /// Activity type label for transition - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Transition'**
  String get activityTypeTransition;

  /// Activity type label for strength training - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Strength training'**
  String get activityTypeStrengthTraining;

  /// Activity type label for crossfit - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Crossfit'**
  String get activityTypeCrossfit;

  /// Activity type label for tennis - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Tennis'**
  String get activityTypeTennis;

  /// Activity type label for table tennis - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Table tennis'**
  String get activityTypeTableTennis;

  /// Activity type label for badminton - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Badminton'**
  String get activityTypeBadminton;

  /// Activity type label for squash - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Squash'**
  String get activityTypeSquash;

  /// Activity type label for racquetball - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Racquetball'**
  String get activityTypeRacquetball;

  /// Activity type label for pickleball - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Pickleball'**
  String get activityTypePickleball;

  /// Activity type label for commuting ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Commuting ride'**
  String get activityTypeCommutingRide;

  /// Activity type label for indoor ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Indoor ride'**
  String get activityTypeIndoorRide;

  /// Activity type label for mixed surface ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Mixed surface ride'**
  String get activityTypeMixedSurfaceRide;

  /// Activity type label for windsurf - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Windsurf'**
  String get activityTypeWindsurf;

  /// Activity type label for indoor walk - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Indoor walk'**
  String get activityTypeIndoorWalk;

  /// Activity type label for stand up paddling - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Stand up paddling'**
  String get activityTypeStandUpPaddling;

  /// Activity type label for surf - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Surf'**
  String get activityTypeSurf;

  /// Activity type label for track run - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Track run'**
  String get activityTypeTrackRun;

  /// Activity type label for e-bike ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'E-Bike ride'**
  String get activityTypeEbikeRide;

  /// Activity type label for e-MTB ride - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'E-Mountain Bike ride'**
  String get activityTypeEbikeMountainRide;

  /// Activity type label for ice skate - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Ice skate'**
  String get activityTypeIceSkate;

  /// Activity type label for soccer - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Soccer'**
  String get activityTypeSoccer;

  /// Activity type label for padel - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Padel'**
  String get activityTypePadel;

  /// Activity type label for treadmill - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Treadmill'**
  String get activityTypeTreadmill;

  /// Activity type label for cardio training - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Cardio training'**
  String get activityTypeCardioTraining;

  /// Activity type label for kayaking - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Kayaking'**
  String get activityTypeKayaking;

  /// Activity type label for sailing - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Sailing'**
  String get activityTypeSailing;

  /// Activity type label for snow shoeing - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Snow shoeing'**
  String get activityTypeSnowShoeing;

  /// Activity type label for inline skating - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Inline skating'**
  String get activityTypeInlineSkating;

  /// Activity type label for HIIT - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'HIIT'**
  String get activityTypeHiit;

  /// Activity type label for jump rope - Used in: activity_type_label.dart
  ///
  /// In en, this message translates to:
  /// **'Jump rope'**
  String get activityTypeJumpRope;

  /// Settings row that opens the activity type enable/order screen
  ///
  /// In en, this message translates to:
  /// **'Activity types'**
  String get settingsActivityTypes;

  /// Help text under the activity types settings row
  ///
  /// In en, this message translates to:
  /// **'Choose which sports appear when starting a recording and their order.'**
  String get settingsActivityTypesHelp;

  /// Activity type label for hiking - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Hike'**
  String get activityTypeHike;

  /// Dropdown label for selecting the activity type before recording - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Activity type'**
  String get activityTypeLabel;

  /// Activity type label for uncategorized activities - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get activityTypeOther;

  /// Activity type label for cycling - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Ride'**
  String get activityTypeRide;

  /// Activity type label for running - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get activityTypeRun;

  /// Activity type label for walking - Used in: activity_type_picker.dart
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get activityTypeWalk;

  /// Time-of-day prefix for activity titles (04:00–07:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Early Morning'**
  String get activityTitlePeriodEarlyMorning;

  /// Time-of-day prefix for activity titles (07:00–09:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get activityTitlePeriodMorning;

  /// Time-of-day prefix for activity titles (09:00–12:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Late Morning'**
  String get activityTitlePeriodLateMorning;

  /// Time-of-day prefix for activity titles (12:00–18:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get activityTitlePeriodAfternoon;

  /// Time-of-day prefix for activity titles (18:00–22:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get activityTitlePeriodEvening;

  /// Time-of-day prefix for activity titles (22:00–04:00) - Used in: activity_title_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get activityTitlePeriodNight;

  /// Activity upload failed status label - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get activityUploadFailed;

  /// Activity upload status shown when the server upload succeeded but temporary GPX cleanup failed - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Uploaded, but cleanup failed'**
  String get activityUploadCleanupFailed;

  /// Activity upload pending status label - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Ready to upload'**
  String get activityUploadReady;

  /// Activity uploaded status label - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get activityUploaded;

  /// Activity uploading status label - Used in: activity_upload_status_panel.dart
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get activityUploading;

  /// Local activity upload status label - Used in: activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get activityUploadStatusPending;

  /// Local activity uploaded status label - Used in: activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get activityUploadStatusUploaded;

  /// Local activity failed upload status label - Used in: activity_history_screen.dart, activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get activityUploadStatusFailed;

  /// Local activity history screen title and settings navigation label - Used in: activity_history_screen.dart, settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Activity history'**
  String get activityHistoryTitle;

  /// Settings subtitle for local activity history - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Completed activities saved on this device'**
  String get activityHistorySettingsSubtitle;

  /// Settings switch label for local uploaded GPX retention - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Keep uploaded GPX files'**
  String get activityRetainUploadedGpx;

  /// Settings switch subtitle explaining private local GPX retention - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Stores completed route files in private app storage after upload.'**
  String get activityRetainUploadedGpxSubtitle;

  /// Auto-pause settings screen title and settings navigation label - Used in: auto_pause_settings_screen.dart, settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Auto-pause'**
  String get activityAutoPauseTitle;

  /// Settings subtitle for auto-pause navigation - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pause automatically when you stop moving'**
  String get activityAutoPauseSubtitle;

  /// Auto-pause switch label - Used in: auto_pause_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Automatically pause'**
  String get activityAutoPauseToggleLabel;

  /// Auto-pause switch subtitle explaining the behavior - Used in: auto_pause_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pauses recording when you stop moving, and resumes once you start moving again.'**
  String get activityAutoPauseToggleDescription;

  /// Helper text above the auto-pause delay options - Used in: auto_pause_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Choose how long to wait without movement before pausing.'**
  String get activityAutoPauseDelayHelperText;

  /// Auto-pause delay option label - Used in: auto_pause_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds'**
  String activityAutoPauseDelayOptionLabel(int seconds);

  /// Indicator shown on the recording screen while auto-paused - Used in: activity_recording_controls.dart
  ///
  /// In en, this message translates to:
  /// **'Auto-paused'**
  String get activityAutoPausedIndicator;

  /// Spoken cue when automatic pause begins - Used in: audio_announcement_config.dart
  ///
  /// In en, this message translates to:
  /// **'Recording paused'**
  String get audioAnnouncementsAutoPaused;

  /// Spoken cue when recording automatically resumes - Used in: audio_announcement_config.dart
  ///
  /// In en, this message translates to:
  /// **'Recording resumed'**
  String get audioAnnouncementsAutoResumed;

  /// Empty state for local activity history - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No completed activities saved on this device.'**
  String get activityHistoryEmpty;

  /// Load failure state for local activity history - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Could not load local activities.'**
  String get activityHistoryLoadFailed;

  /// Refresh action for local activity history - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get activityHistoryRefresh;

  /// List section header for retained local activities - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Local activities'**
  String get activityHistoryLocalActivities;

  /// Local activity list item title - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{activityType} • {endedAt}'**
  String activityHistoryEntryTitle(String activityType, String endedAt);

  /// Local activity list duration line - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Duration: {duration}'**
  String activityHistoryDuration(String duration);

  /// Local activity list distance line - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Distance: {distance}'**
  String activityHistoryDistance(String distance);

  /// Local activity list upload status line - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Upload: {status}'**
  String activityHistoryUploadStatus(String status);

  /// Button to load the next page of activities in the history list - Used in: activity_history_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get activityHistoryLoadMore;

  /// Local activity details screen title - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Activity details'**
  String get activityHistoryDetailsTitle;

  /// Missing local activity details state - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'This local activity is no longer available.'**
  String get activityHistoryDetailsMissing;

  /// Local activity details summary section header - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get activityHistorySummary;

  /// Local activity details actions section header - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get activityHistoryActions;

  /// Local activity details type label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get activityHistoryType;

  /// Local activity details started time label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get activityHistoryStartedAt;

  /// Local activity details ended time label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get activityHistoryEndedAt;

  /// Local activity details duration label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get activityHistoryDurationLabel;

  /// Local activity details distance label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get activityHistoryDistanceLabel;

  /// Local activity details average speed label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Average speed'**
  String get activityHistoryAverageSpeed;

  /// Local activity details point count label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'GPS points'**
  String get activityHistoryPointCount;

  /// Local activity details upload status label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get activityHistoryUploadStatusLabel;

  /// Local activity details GPX availability label - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'GPX file'**
  String get activityHistoryGpxStatus;

  /// Local activity details GPX available status - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get activityHistoryGpxAvailable;

  /// Local activity details GPX missing status - Used in: activity_details_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not available on this device'**
  String get activityHistoryGpxMissing;

  /// Strivara WebView home tab label - Used in: app_bottom_nav.dart
  ///
  /// In en, this message translates to:
  /// **'Strivara'**
  String get strivaraTab;

  /// Empty state when no server URL is configured for the WebView tab - Used in: strivara_home_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connect a server to open Strivara.'**
  String get webViewServerRequired;

  /// Toast/snackbar after a successful WebView file download - Used in: webview download flow
  ///
  /// In en, this message translates to:
  /// **'Downloaded: {name}'**
  String webViewDownloadSaved(String name);

  /// Toast/snackbar when a WebView file download fails - Used in: webview download flow
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get webViewDownloadFailed;

  /// Native overlay when the WebView main frame fails offline - Used in: webview_load_error_overlay.dart
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get webViewOfflineMessage;

  /// Native overlay when the WebView main frame gets a server/proxy failure - Used in: webview_load_error_overlay.dart
  ///
  /// In en, this message translates to:
  /// **'The server is currently unreachable'**
  String get webViewServerUnavailableMessage;

  /// Retry button on the WebView load-error overlay - Used in: webview_load_error_overlay.dart
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get webViewRetry;

  /// Map tab label - Used in: app_bottom_nav.dart
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapTab;

  /// Tooltip for the map button that centers on the user's location - Used in: map_screen.dart
  ///
  /// In en, this message translates to:
  /// **'My Location'**
  String get myLocation;

  /// Idle home-widget primary CTA - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Start Recording'**
  String get widgetStartRecording;

  /// Recording home-widget pause button (Strava-style Stop) - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get widgetStop;

  /// Paused home-widget resume button - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get widgetResume;

  /// Active home-widget finish/save button - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get widgetFinish;

  /// Idle home-widget caption under weekly distance - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Weekly progress'**
  String get widgetWeeklyProgress;

  /// Active home-widget caption under elapsed timer while recording - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get widgetTime;

  /// Active home-widget caption under elapsed timer while paused - Used in: home widget RemoteViews
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get widgetPaused;

  /// Settings tab label - Used in: app_bottom_nav.dart
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTab;

  /// Settings screen title - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsScreen;

  /// Settings entry and screen title for mobile permissions - Used in: settings_screen.dart, device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Device access'**
  String get deviceAccessTitle;

  /// Subtitle for the device access settings entry - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Manage location and health data access'**
  String get deviceAccessSubtitle;

  /// Device access screen section heading - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get deviceAccessLocationSection;

  /// Device access screen section heading - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health data'**
  String get deviceAccessHealthSection;

  /// Location permission row title - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Location access'**
  String get deviceAccessLocationTitle;

  /// Health permission row title - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health data access'**
  String get deviceAccessHealthTitle;

  /// Temporary status while device permissions are checked - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Checking access…'**
  String get deviceAccessChecking;

  /// Location status when device location services are disabled - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Location services are turned off'**
  String get deviceAccessLocationServicesOff;

  /// Location permission status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Allowed all the time'**
  String get deviceAccessLocationAlways;

  /// Location permission status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Allowed while using the app'**
  String get deviceAccessLocationWhileUsing;

  /// Location permission status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Blocked in system settings'**
  String get deviceAccessLocationBlocked;

  /// Location permission status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get deviceAccessLocationNotAllowed;

  /// Health platform status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not available on this device'**
  String get deviceAccessHealthUnavailable;

  /// Health platform status when provider is absent - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health Connect is required'**
  String get deviceAccessHealthRequired;

  /// Health platform status without claiming individual read grants - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health access set up'**
  String get deviceAccessHealthSetUp;

  /// Health platform status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Access needs attention'**
  String get deviceAccessHealthNeedsAttention;

  /// Health platform status - Used in: device_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get deviceAccessHealthNotConnected;

  /// Language settings entry and screen title - Used in: settings_screen.dart, language_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Language option that follows the device locale - Used in: settings_screen.dart, language_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// Server settings navigation label - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get serverSettings;

  /// Settings entry shown in offline guest mode to sign in / connect a server - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInConnectServer;

  /// Subtitle for the offline guest sign-in entry - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Record offline now and sync your activities later'**
  String get signInConnectServerSubtitle;

  /// Server settings screen title - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Server settings'**
  String get serverSettingsTitle;

  /// Server settings subtitle showing the connected server - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connected to {server}'**
  String connectedToServer(String server);

  /// Logged in section header - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Logged in'**
  String get loggedIn;

  /// Fallback shown when server settings have no configured value - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get notConfigured;

  /// Fallback shown when no username is stored - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Not logged in'**
  String get notLoggedIn;

  /// Server URL field label - Used in: login_screen.dart, server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get serverUrl;

  /// Server protocol selector label - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get serverProtocol;

  /// Server address field hint text without a protocol - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'example.com'**
  String get serverUrlHint;

  /// Warning dialog title shown when user enters an http:// server URL - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Insecure connection'**
  String get warnHttpServerUrlTitle;

  /// Warning dialog body when user enters an http:// server URL - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'This server URL uses plain HTTP. Your login credentials and data will be transmitted without encryption. Continue only if you understand and accept the risk.'**
  String get warnHttpServerUrlMessage;

  /// Confirm button for the HTTP server URL warning dialog - Used in: login_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Continue anyway'**
  String get warnHttpServerUrlConfirm;

  /// Tile server URL field label - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Map tile server URL'**
  String get tileServerUrl;

  /// Tile server URL field hint text
  ///
  /// In en, this message translates to:
  /// **'https://tile.openstreetmap.org/...'**
  String get tileServerUrlHint;

  /// Title for tile server host mismatch warning dialog - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Different tile server host'**
  String get tileServerHostWarningTitle;

  /// Body of tile server host mismatch warning dialog - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'The tile server host is different from your Strivara server host. Tiles will be loaded from a third-party server. Do you want to continue?'**
  String get tileServerHostWarningMessage;

  /// Settings save success message - Used in: server_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Settings saved successfully'**
  String get savedSuccessfully;

  /// Settings toggle to show the floating heart-rate chip on the map during an activity - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Show heart rate on map while recording'**
  String get mapShowHeartRateDuringRecording;

  /// Subtitle for the map heart-rate chip toggle - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Floating heart-rate chip above the map during an activity'**
  String get mapShowHeartRateDuringRecordingSubtitle;

  /// Diagnostics settings navigation label - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// Diagnostics settings navigation subtitle - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Bluetooth pairing report for nearby sensors'**
  String get diagnosticsSubtitle;

  /// Settings entry that opens this fork's public GitHub repository - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get sourceCode;

  /// Subtitle showing the destination of the source code entry; the GitHub path is not translated - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'github.com/aicon/strivara-mobile'**
  String get sourceCodeSubtitle;

  /// Error shown when an external link cannot be opened in the browser - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get openLinkFailed;

  /// Diagnostics screen title - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnosticsTitle;

  /// Diagnostics collection section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get diagnosticsCollection;

  /// Toggle label to enable local diagnostics collection - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Collect diagnostics'**
  String get diagnosticsEnable;

  /// Subtitle explaining what enabling diagnostics collection does - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Store recent app events and errors on this device'**
  String get diagnosticsEnableSubtitle;

  /// Message shown when diagnostics collection is disabled - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Diagnostics collection is off. Turn it on to start capturing app events and errors on this device.'**
  String get diagnosticsDisabled;

  /// Empty state for diagnostics report - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No diagnostics have been captured yet.'**
  String get diagnosticsEmpty;

  /// Copy diagnostics report button label - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get diagnosticsCopy;

  /// Message shown after copying diagnostics report - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Diagnostics copied'**
  String get diagnosticsCopied;

  /// Clear diagnostics report button label - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get diagnosticsClear;

  /// Message shown after clearing diagnostics report - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Diagnostics cleared'**
  String get diagnosticsCleared;

  /// Diagnostics summary section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get diagnosticsSummary;

  /// Diagnostics last updated label - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get diagnosticsLastUpdated;

  /// Diagnostics event count label - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Events: {count}'**
  String diagnosticsEventsCount(int count);

  /// Diagnostics error count label - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Errors: {count}'**
  String diagnosticsErrorsCount(int count);

  /// Diagnostics events section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get diagnosticsEvents;

  /// Diagnostics empty events row - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No events captured'**
  String get diagnosticsNoEvents;

  /// Diagnostics event row title - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Event: {event}'**
  String diagnosticsEventTitle(String event);

  /// Diagnostics errors section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get diagnosticsErrors;

  /// Diagnostics error row title - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Error: {type}'**
  String diagnosticsErrorTitle(String type);

  /// Diagnostics actions section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get diagnosticsActions;

  /// Diagnostics raw report section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Raw report'**
  String get diagnosticsRawReport;

  /// Settings tile label and screen title - Used in: settings_screen.dart, health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health sync'**
  String get healthSyncSettingsTitle;

  /// Settings tile subtitle - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Import workouts from your health platform'**
  String get healthSyncSettingsSubtitle;

  /// Health sync screen title - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health sync'**
  String get healthSyncScreenTitle;

  /// Title for health permission details - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health access'**
  String get healthAccessScreenTitle;

  /// Section heading for health data categories - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Requested data'**
  String get healthAccessRequestedData;

  /// Health data category - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get healthAccessWorkouts;

  /// Health data category - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Workout routes'**
  String get healthAccessWorkoutRoutes;

  /// Health data category - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get healthAccessHeartRate;

  /// Health data category for workout distance - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get healthAccessDistance;

  /// Health data category for active/total calories - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get healthAccessCalories;

  /// Health data category for phone step count - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get healthAccessSteps;

  /// Android Health Connect workout enrichment categories required by the health package - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Workout distance, calories, and steps'**
  String get healthAccessWorkoutSummary;

  /// Android health data permission status - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get healthAccessAllowed;

  /// Android health data permission status - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get healthAccessNeedsAttention;

  /// HealthKit data permission status - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Managed in system settings'**
  String get healthAccessManagedBySystem;

  /// Apple HealthKit read-permission limitation - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'HealthKit does not disclose which data Strivara can read. Review access in the Health app.'**
  String get healthAccessSystemManagedNotice;

  /// Action to request or re-request health data access - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Review health access'**
  String get healthAccessReview;

  /// Single Android action that opens Health Connect focused on Strivara - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Open Health Connect'**
  String get healthAccessOpenHealthConnect;

  /// Short explanation above the Health Connect open button - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connect Strivara to Health Connect to import workouts and write recorded activities. Permissions are managed for this app.'**
  String get healthAccessOpenDescription;

  /// Hint that revoke/disconnect only happens in the system health app - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'To disconnect, revoke Strivara in Health Connect (or Apple Health). This screen does not disconnect.'**
  String get healthAccessDisconnectInProviderHint;

  /// Action that explains how to change HealthKit read access - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'How to review access'**
  String get healthAccessReviewIos;

  /// Legacy disconnect label kept for older strings - unused in simplified Health Access UI
  ///
  /// In en, this message translates to:
  /// **'Disconnect health data'**
  String get healthAccessDisconnect;

  /// Legacy disconnect title - unused in simplified Health Access UI
  ///
  /// In en, this message translates to:
  /// **'Disconnect health data?'**
  String get healthAccessDisconnectTitle;

  /// Legacy disconnect message - unused in simplified Health Access UI
  ///
  /// In en, this message translates to:
  /// **'Automatic import and local import history for this server will be reset. Existing activities stay in your history.'**
  String get healthAccessDisconnectMessage;

  /// Instructions for changing HealthKit read access - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Open the Health app, tap your profile picture, then Apps and Services. Select Strivara and update the data categories.'**
  String get healthAccessReviewIosInstructions;

  /// Button to request health authorization - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connect to health data'**
  String get healthSyncAuthorize;

  /// Button shown when Health Connect is not installed - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Install Health Connect'**
  String get healthSyncInstallProvider;

  /// Explanation shown above the install button when Health Connect is not installed - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health Connect is required to sync workouts. Install it to continue.'**
  String get healthSyncInstallProviderDescription;

  /// Message shown when the health SDK is unsupported - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Health sync is not available on this device.'**
  String get healthSyncUnsupported;

  /// Select all importable workouts - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get healthSyncSelectAll;

  /// Clear/deselect the workout selection (not theme light) - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get healthSyncClearSelection;

  /// Import the selected workouts - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Import selected ({count})'**
  String healthSyncImportSelected(int count);

  /// Result message after a successful import - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Imported {count} workout(s).'**
  String healthSyncImportedCount(int count);

  /// Label shown on workouts without a GPS route (non-importable) - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No GPS route'**
  String get healthSyncNoRouteLabel;

  /// Empty state message when no importable workouts are found - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No workouts found in the selected date range.'**
  String get healthSyncEmptyState;

  /// Shown only when route ConsentRequired leaves a workout non-importable - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Some workouts have no GPS route Strivara can read yet. Health Connect may require an extra on-device consent for routes written by other apps (for example Fitbit). Workouts with distance or calories can still be imported without a route.'**
  String get healthSyncRouteConsentGuidance;

  /// iOS guidance when missing routes leave a workout non-importable - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Some workouts have no GPS route Strivara can read. In the Health app, open your profile, then Apps and Services, select Strivara, and allow Workout Routes. Workouts with distance or calories can still be imported without a route.'**
  String get healthSyncRouteConsentGuidanceIos;

  /// Button to request HealthKit permissions again - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Review access'**
  String get healthSyncReviewAccess;

  /// Title of the auto-sync toggle - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Auto-sync on resume'**
  String get healthSyncAutoSyncTitle;

  /// Subtitle of the auto-sync toggle - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Import new workouts automatically when the app opens.'**
  String get healthSyncAutoSyncSubtitle;

  /// Banner shown when workouts exist but none have GPS routes - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'None of these workouts can be imported yet. Workouts without a GPS route need calories, distance, or steps from Health Connect. Some apps share neither a route nor those metrics.'**
  String get healthSyncNoRoutesExplanation;

  /// Badge on a workout row that has no GPS route and cannot be imported - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Non-importable'**
  String get healthSyncBadgeNonImportable;

  /// Segment label for workouts available to import - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get healthSyncViewAvailable;

  /// Segment label for imported workout history - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get healthSyncViewImported;

  /// Health workout discovery range label - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Workout date range'**
  String get healthSyncDateRange;

  /// Health import range preset - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get healthSyncRange30Days;

  /// Health import range preset - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Last 3 months'**
  String get healthSyncRange3Months;

  /// Health import range preset - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Last 6 months'**
  String get healthSyncRange6Months;

  /// Health import range preset - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get healthSyncRangeYear;

  /// Health import range preset - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'All history'**
  String get healthSyncRangeAll;

  /// Health import custom range option - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Custom range'**
  String get healthSyncRangeCustom;

  /// Empty imported health history state - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No imported workouts for this connection.'**
  String get healthSyncImportedEmpty;

  /// Imported health workout timestamp - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Imported: {dateTime}'**
  String healthSyncImportedAt(String dateTime);

  /// Makes a deleted imported workout available to import again - Used in: health_sync_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get healthSyncRestore;

  /// Sensors screen title and settings tile - Used in: sensor_settings_screen.dart, settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Sensors'**
  String get sensorsTitle;

  /// Settings tile subtitle - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate monitors and other external sensors'**
  String get sensorsSettingsSubtitle;

  /// Section header for heart-rate sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get sensorsHeartRateSection;

  /// Intro text explaining external heart-rate sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth heart rate monitor to see your live heart rate.'**
  String get sensorsHeartRateHelp;

  /// Shown when the Bluetooth adapter is off - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on to connect a sensor.'**
  String get sensorsBluetoothOff;

  /// Shown when Bluetooth permission is not granted - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Allow Bluetooth access to connect a sensor.'**
  String get sensorsBluetoothUnauthorized;

  /// Shown when the device has no BLE support - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'This device doesn\'t support Bluetooth Low Energy.'**
  String get sensorsBluetoothUnsupported;

  /// Button to start scanning for sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Scan for sensors'**
  String get sensorsScan;

  /// Status shown while scanning - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get sensorsScanning;

  /// Button to stop scanning - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get sensorsStopScan;

  /// Empty state when no sensors are discovered - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No heart rate sensors found yet.'**
  String get sensorsNoDevices;

  /// Section header for discovered sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Available sensors'**
  String get sensorsAvailableSection;

  /// Section header for the remembered sensor - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Saved sensor'**
  String get sensorsSavedSection;

  /// Action to connect to a sensor - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get sensorsConnect;

  /// Status shown while connecting - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get sensorsConnecting;

  /// Status shown when a sensor is connected - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get sensorsConnected;

  /// Action to disconnect the sensor - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get sensorsDisconnect;

  /// Action to forget the remembered sensor - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get sensorsForget;

  /// Shown when a connection attempt fails - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Try again.'**
  String get sensorsConnectionFailed;

  /// Shown when scan permission is denied - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission is required to find sensors.'**
  String get sensorsPermissionRequired;

  /// Fallback name for an unnamed sensor - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Unknown sensor'**
  String get sensorsUnknownDevice;

  /// Heart rate value with unit - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{bpm} bpm'**
  String sensorsBpm(String bpm);

  /// Section header for power sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get sensorsPowerSection;

  /// Intro text explaining external power meters - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth power meter to see your live power.'**
  String get sensorsPowerHelp;

  /// Empty state when no power meters are discovered - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No power meters found yet.'**
  String get sensorsNoPowerDevices;

  /// Power value with unit - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{watts} W'**
  String sensorsWatts(String watts);

  /// Section header for cadence sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Cadence'**
  String get sensorsCadenceSection;

  /// Intro text explaining external cadence sensors - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth cadence sensor to see your live cadence.'**
  String get sensorsCadenceHelp;

  /// Empty state when no cadence sensors are discovered - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'No cadence sensors found yet.'**
  String get sensorsNoCadenceDevices;

  /// Cadence value with unit (revolutions or steps per minute) - Used in: sensor_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{rpm} rpm'**
  String sensorsRpm(String rpm);

  /// Remote crash reporting section header - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Remote crash reporting'**
  String get diagnosticsRemoteTitle;

  /// Toggle label to enable remote crash reporting - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Send crash reports'**
  String get diagnosticsRemoteEnable;

  /// Subtitle explaining remote crash reporting - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Send crash and error reports to a diagnostics server. This is separate from local diagnostics; you can enable either, both, or neither.'**
  String get diagnosticsRemoteEnableSubtitle;

  /// Status shown when remote crash reporting is active - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Crash reports are being sent.'**
  String get diagnosticsRemoteActive;

  /// Status shown when remote crash reporting is on but this build has no managed diagnostics endpoint - Used in: diagnostics_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Remote crash reporting isn\'t available in this build.'**
  String get diagnosticsRemoteNeedsServer;

  /// Distance in metres - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} m'**
  String unitMeter(String value);

  /// Distance in kilometres - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} km'**
  String unitKilometer(String value);

  /// Elevation in feet - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} ft'**
  String unitFoot(String value);

  /// Distance in miles - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} mi'**
  String unitMile(String value);

  /// Speed in kilometres per hour - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} km/h'**
  String unitKilometersPerHour(String value);

  /// Speed in miles per hour - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} mph'**
  String unitMilesPerHour(String value);

  /// Pace in minutes per kilometre - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} min/km'**
  String unitMinutesPerKilometer(String value);

  /// Pace in minutes per mile - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} min/mi'**
  String unitMinutesPerMile(String value);

  /// Heart rate in beats per minute - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} bpm'**
  String unitBpm(String value);

  /// Power in watts - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} W'**
  String unitWatt(String value);

  /// Cadence in revolutions per minute - Used in: activity_stats_formatter.dart
  ///
  /// In en, this message translates to:
  /// **'{value} rpm'**
  String unitRpm(String value);

  /// Units settings entry title - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get unitsTitle;

  /// Units settings entry subtitle - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Distance, speed, and elevation units'**
  String get unitsSubtitle;

  /// Follow-device-region units option - Used in: units_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Follow device region'**
  String get unitsSystemDefault;

  /// Metric units option - Used in: units_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Metric (km)'**
  String get unitsMetric;

  /// Imperial units option - Used in: units_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Imperial (mi)'**
  String get unitsImperial;

  /// Shown when a server redirect would downgrade HTTPS to HTTP - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The server tried to redirect to an insecure connection. The request was blocked to protect your credentials.'**
  String get errorInsecureRedirectRejected;

  /// Shown when a request exceeds the redirect limit - Used in: error_localizations.dart
  ///
  /// In en, this message translates to:
  /// **'The server redirected too many times. Check the server address.'**
  String get errorTooManyRedirects;

  /// Settings entry title and screen title for spoken progress announcements - Used in: settings_screen.dart, audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Audio Announcements'**
  String get audioAnnouncementsTitle;

  /// Settings entry subtitle for spoken progress announcements - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Voice updates on distance, time, and pace or speed'**
  String get audioAnnouncementsSubtitle;

  /// Master on/off switch label for spoken progress announcements - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Announce activity progress'**
  String get audioAnnouncementsMasterSwitch;

  /// Master on/off switch subtitle for spoken progress announcements - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Speaks your distance, time, and pace or speed during a recording'**
  String get audioAnnouncementsMasterSwitchSubtitle;

  /// Switch label to duck other audio (music, podcasts) during an announcement - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Lower other audio while speaking'**
  String get audioAnnouncementsDuckSwitch;

  /// Switch subtitle explaining audio ducking - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Temporarily reduces other audio volume during each announcement'**
  String get audioAnnouncementsDuckSwitchSubtitle;

  /// Section header above the per-activity-type interval list - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Announcement interval by activity'**
  String get audioAnnouncementsIntervalsHeader;

  /// Segmented control option to announce by distance interval - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get audioAnnouncementsByDistance;

  /// Segmented control option to announce by time interval - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get audioAnnouncementsByTime;

  /// Subtitle showing the configured distance interval, e.g. "Every 1.0 km" - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Every {value} {unit}'**
  String audioAnnouncementsIntervalDistance(String value, String unit);

  /// Subtitle showing the configured time interval in minutes, e.g. "Every 5 min" - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Every {minutes} min'**
  String audioAnnouncementsIntervalTime(String minutes);

  /// Accessibility label for the button that lowers the announcement interval - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Decrease interval'**
  String get audioAnnouncementsDecreaseInterval;

  /// Accessibility label for the button that raises the announcement interval - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Increase interval'**
  String get audioAnnouncementsIncreaseInterval;

  /// Button that speaks one sample announcement so the user can confirm the device speech engine works - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Play sample'**
  String get audioAnnouncementsPreview;

  /// Shown when the platform rejected the sample announcement request - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Announcement preview is not available on this device'**
  String get audioAnnouncementsPreviewUnavailable;

  /// Footer clarifying that announcement settings take effect at the next recording start, not during an active recording - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Changes apply to your next recording.'**
  String get audioAnnouncementsAppliesNextRecording;

  /// Spoken sentence template read aloud by the native recorder at each announcement threshold; {distance}/{duration}/{lapMetric}/{overallMetric} are replaced with already-formatted, localized fragments before speech - Used in: audio_announcement_config.dart
  ///
  /// In en, this message translates to:
  /// **'Distance {distance}. Time {duration}. Lap: {lapMetric}. Overall: {overallMetric}.'**
  String audioAnnouncementsSpokenMessage(
    String distance,
    String duration,
    String lapMetric,
    String overallMetric,
  );

  /// Settings entry and screen title for spoken GPS and heart-rate connection changes - Used in: settings_screen.dart, connection_cue_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Connection alerts'**
  String get connectionCuesTitle;

  /// Settings entry subtitle for connection alerts - Used in: settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Spoken GPS and heart-rate connection changes'**
  String get connectionCuesSubtitle;

  /// Footer on the connection-alert settings screen - Used in: connection_cue_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Spoken only during an active recording'**
  String get connectionCuesOnlyWhileRecording;

  /// Switch label and spoken phrase when GPS fixes stop during a recording - Used in: connection_cue_settings_screen.dart, recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'GPS connection lost'**
  String get connectionCuesGpsLost;

  /// Switch label and spoken phrase when valid GPS fixes return during a recording - Used in: connection_cue_settings_screen.dart, recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'GPS connection restored'**
  String get connectionCuesGpsFound;

  /// Switch label and spoken phrase when the heart-rate strap GATT link drops - Used in: connection_cue_settings_screen.dart, recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate monitor disconnected'**
  String get connectionCuesBleLost;

  /// Switch label and spoken phrase when the heart-rate strap GATT link returns - Used in: connection_cue_settings_screen.dart, recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate monitor connected'**
  String get connectionCuesBleFound;

  /// Section title and switch label for the heart-rate threshold announcement - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Heart rate alert'**
  String get heartRateAlertTitle;

  /// Switch subtitle for the heart-rate threshold announcement - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Speaks once when heart rate stays above the limit, and once when it stays back at or below it'**
  String get heartRateAlertSubtitle;

  /// Label for the heart-rate alert threshold - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Upper limit'**
  String get heartRateAlertLimit;

  /// Label for how long the heart rate must stay above the limit - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Time above the limit'**
  String get heartRateAlertHold;

  /// Current heart-rate alert limit - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{bpm} bpm'**
  String heartRateAlertBpmValue(int bpm);

  /// Current heart-rate alert hold - Used in: audio_announcement_settings_screen.dart
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String heartRateAlertHoldValue(int seconds);

  /// Spoken heart-rate threshold alert - Used in: recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'Your heart rate is {bpm}, it has been above {limit} for {seconds} seconds.'**
  String heartRateAlertSpoken(int bpm, int limit, int seconds);

  /// Spoken when heart rate stays back at or below the alert limit - Used in: recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'Your heart rate is {bpm}, it has dropped below {limit}.'**
  String heartRateAlertRecovered(int bpm, int limit);

  /// Spoken when the strap stays connected but the heart-rate reading is zero, missing, or stale - Used in: recording_cue_monitor.dart
  ///
  /// In en, this message translates to:
  /// **'The heart rate monitor is not detecting a pulse'**
  String get connectionCuesBleNoPulse;

  /// Badge on a workout row that overlaps an already recorded local activity or a fuller duplicate in the same batch - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Already recorded'**
  String get healthSyncBadgeAlreadyRecorded;

  /// Toggle title for writing completed Strivara recordings to Health Connect - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Write workouts to Health Connect'**
  String get healthSyncWriteWorkoutsTitle;

  /// Toggle subtitle for writing completed Strivara recordings to Health Connect - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Save completed Strivara recordings to Health Connect.'**
  String get healthSyncWriteWorkoutsSubtitle;

  /// Toggle title on iOS for writing completed Strivara recordings to Apple Health - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Write workouts to Apple Health'**
  String get healthSyncWriteWorkoutsTitleIos;

  /// Toggle subtitle on iOS for writing completed Strivara recordings to Apple Health - Used in: health_sync_available_view.dart
  ///
  /// In en, this message translates to:
  /// **'Save completed Strivara recordings to Apple Health.'**
  String get healthSyncWriteWorkoutsSubtitleIos;

  /// Section header for read health permissions on the Health Access screen - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Read permissions'**
  String get healthAccessReadPermissions;

  /// Section header for write health permissions on the Health Access screen - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Write permissions'**
  String get healthAccessWritePermissions;

  /// Row label for workout write permission status - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Write workouts'**
  String get healthAccessWriteWorkouts;

  /// Row label for workout GPS route write permission status - Used in: health_access_screen.dart
  ///
  /// In en, this message translates to:
  /// **'Write workout routes'**
  String get healthAccessWriteWorkoutRoutes;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'bg',
    'ca',
    'cs',
    'da',
    'de',
    'el',
    'en',
    'es',
    'et',
    'fi',
    'fr',
    'gl',
    'hr',
    'hu',
    'it',
    'lt',
    'lv',
    'nb',
    'nl',
    'pl',
    'pt',
    'ro',
    'sk',
    'sl',
    'sr',
    'sv',
    'tr',
    'uk',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bg':
      return AppLocalizationsBg();
    case 'ca':
      return AppLocalizationsCa();
    case 'cs':
      return AppLocalizationsCs();
    case 'da':
      return AppLocalizationsDa();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'et':
      return AppLocalizationsEt();
    case 'fi':
      return AppLocalizationsFi();
    case 'fr':
      return AppLocalizationsFr();
    case 'gl':
      return AppLocalizationsGl();
    case 'hr':
      return AppLocalizationsHr();
    case 'hu':
      return AppLocalizationsHu();
    case 'it':
      return AppLocalizationsIt();
    case 'lt':
      return AppLocalizationsLt();
    case 'lv':
      return AppLocalizationsLv();
    case 'nb':
      return AppLocalizationsNb();
    case 'nl':
      return AppLocalizationsNl();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ro':
      return AppLocalizationsRo();
    case 'sk':
      return AppLocalizationsSk();
    case 'sl':
      return AppLocalizationsSl();
    case 'sr':
      return AppLocalizationsSr();
    case 'sv':
      return AppLocalizationsSv();
    case 'tr':
      return AppLocalizationsTr();
    case 'uk':
      return AppLocalizationsUk();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
