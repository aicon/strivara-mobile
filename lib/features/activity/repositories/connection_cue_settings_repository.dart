import 'package:strivara/core/services/app_preferences_store.dart';
import 'package:strivara/features/activity/models/connection_cue_settings.dart';

/// Persists [ConnectionCueSettings] in shared preferences.
class ConnectionCueSettingsRepository {
  const ConnectionCueSettingsRepository({required AppPreferencesStore preferences})
    : _preferences = preferences;

  static const String _settingsKey = 'connection_cue_settings_v1';

  final AppPreferencesStore _preferences;

  Future<ConnectionCueSettings> getSettings() async {
    final stored = await _preferences.read(key: _settingsKey);
    return ConnectionCueSettings.fromJsonString(stored);
  }

  Future<void> setSettings(ConnectionCueSettings settings) {
    return _preferences.write(key: _settingsKey, value: settings.toJsonString());
  }
}
