import 'package:strivara/core/models/measurement_system.dart';
import 'package:strivara/core/services/platform/package_info_service.dart';
import 'package:strivara/core/services/secure_storage_service.dart';
import 'package:strivara/features/activity/repositories/activity_retention_settings_repository.dart';
import 'package:strivara/features/map/controllers/map_display_settings_controller.dart';
import 'package:strivara/features/settings/controllers/measurement_system_controller.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

/// Injected at compile time via `--dart-define=GIT_COMMIT_HASH=...`
const String _buildGitCommitHash =
    String.fromEnvironment('GIT_COMMIT_HASH', defaultValue: '');

/// View-model for the settings screen.
///
/// Replaces the screen's previous `setState`-driven repository calls: the
/// screen now renders this controller's state and dispatches intents, per the
/// project's screen/controller layering rule. Loads are best-effort — settings
/// must stay reachable even when one backing store is temporarily unavailable
/// (e.g. a locked keychain), so a failure leaves that single field unset rather
/// than blocking the whole screen.
///
/// The unit preference is delegated to the app-lifetime
/// [MeasurementSystemController] rather than owned here, so changing it in
/// Settings immediately re-renders every other screen too.
class SettingsController extends SafeNotifier {
  SettingsController({
    required PackageInfoService packageInfoService,
    required ActivityRetentionSettingsRepository retentionSettingsRepository,
    required MapDisplaySettingsController mapDisplaySettingsController,
    required MeasurementSystemController measurementSystemController,
    required SecureStorageService secureStorage,
    String? gitCommitHash,
  }) : _packageInfoService = packageInfoService,
       _retentionSettings = retentionSettingsRepository,
       _mapDisplaySettings = mapDisplaySettingsController,
       _measurementSystem = measurementSystemController,
       _secureStorage = secureStorage,
       _gitCommitHash = gitCommitHash ?? _buildGitCommitHash {
    _mapDisplaySettings.addListener(_onMapDisplayChanged);
  }

  final PackageInfoService _packageInfoService;
  final ActivityRetentionSettingsRepository _retentionSettings;
  final MapDisplaySettingsController _mapDisplaySettings;
  final MeasurementSystemController _measurementSystem;
  final SecureStorageService _secureStorage;
  final String _gitCommitHash;

  String? _appVersion;
  String? _buildNumber;
  String? _serverUrl;
  bool _retainUploadedGpx = true;

  /// The app version string, or `null` before it has loaded.
  String? get appVersion => _appVersion;

  /// The build number string, or `null` before it has loaded.
  String? get buildNumber => _buildNumber;

  /// The short git commit hash or build identifier.
  String get gitCommitHash => _gitCommitHash;

  /// The connected server origin, or `null` when unknown/unavailable.
  String? get serverUrl => _serverUrl;

  /// Whether a GPX file is kept on device after a successful upload.
  bool get retainUploadedGpx => _retainUploadedGpx;

  /// Whether the floating heart-rate chip is shown on the map while recording.
  bool get showHeartRateDuringRecording =>
      _mapDisplaySettings.showHeartRateDuringRecording;

  /// The explicit unit preference, or `null` when following the device region.
  MeasurementSystem? get measurementSystem => _measurementSystem.preference;

  void _onMapDisplayChanged() => notify();

  /// Loads every settings value the screen renders.
  ///
  /// Each load is independent so one failing store cannot blank the others.
  Future<void> load() async {
    await Future.wait([
      _loadAppVersion(),
      _loadServerUrl(),
      _loadRetainUploadedGpx(),
      _mapDisplaySettings.load(),
    ]);
  }

  @override
  void dispose() {
    _mapDisplaySettings.removeListener(_onMapDisplayChanged);
    super.dispose();
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await _packageInfoService.fromPlatform();
      _appVersion = packageInfo.version;
      _buildNumber = packageInfo.buildNumber;
      notify();
    } catch (_) {
      // Version is cosmetic; leave it unset rather than failing the screen.
    }
  }

  Future<void> _loadServerUrl() async {
    try {
      _serverUrl = await _secureStorage.getServerUrl();
      notify();
    } catch (_) {
      // Settings stays usable when secure storage is temporarily unavailable;
      // the server details screen surfaces storage errors directly.
    }
  }

  Future<void> _loadRetainUploadedGpx() async {
    try {
      _retainUploadedGpx = await _retentionSettings
          .isRetainUploadedGpxEnabled();
      notify();
    } catch (_) {
      // Keep the safe default (retain) when the preference cannot be read.
    }
  }

  /// Persists the uploaded-GPX retention preference.
  ///
  /// Applied optimistically so the switch responds immediately, then reverted
  /// if the write fails.
  Future<void> setRetainUploadedGpx(bool value) async {
    final previous = _retainUploadedGpx;
    _retainUploadedGpx = value;
    notify();
    try {
      await _retentionSettings.setRetainUploadedGpxEnabled(value);
    } catch (_) {
      _retainUploadedGpx = previous;
      notify();
    }
  }

  /// Persists whether the map shows a floating HR chip during recording.
  Future<void> setShowHeartRateDuringRecording(bool value) {
    return _mapDisplaySettings.setShowHeartRateDuringRecording(value);
  }

  /// Persists the unit preference. `null` restores the device-region default.
  ///
  /// Delegated to the app-lifetime controller so every screen re-renders.
  Future<void> setMeasurementSystem(MeasurementSystem? system) async {
    await _measurementSystem.setPreference(system);
    notify();
  }
}
