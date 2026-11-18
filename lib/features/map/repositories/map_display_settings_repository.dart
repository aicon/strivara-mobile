import 'package:strivara/core/services/app_preferences_store.dart';

/// Display toggles for the map screen (non-secret preferences).
class MapDisplaySettingsRepository {
  const MapDisplaySettingsRepository({required AppPreferencesStore preferences})
    : _preferences = preferences;

  /// When `true`, show the floating heart-rate chip on the map while an
  /// activity is recording or paused. Default is off — the recording card
  /// already shows BPM.
  static const String showHeartRateDuringRecordingKey =
      'map_show_heart_rate_during_recording';

  final AppPreferencesStore _preferences;

  /// Defaults to `false` when unset.
  Future<bool> isShowHeartRateDuringRecordingEnabled() async {
    return await _preferences.read(key: showHeartRateDuringRecordingKey) ==
        'true';
  }

  Future<void> setShowHeartRateDuringRecordingEnabled(bool enabled) {
    return _preferences.write(
      key: showHeartRateDuringRecordingKey,
      value: enabled ? 'true' : 'false',
    );
  }
}
