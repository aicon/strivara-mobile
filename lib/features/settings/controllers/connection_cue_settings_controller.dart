import 'package:strivara/features/activity/models/connection_cue_settings.dart';
import 'package:strivara/features/activity/repositories/connection_cue_settings_repository.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

/// App-lifetime controller for spoken GPS and heart-rate connection cues.
class ConnectionCueSettingsController extends SafeNotifier {
  ConnectionCueSettingsController({
    required ConnectionCueSettingsRepository repository,
  }) : _repository = repository;

  final ConnectionCueSettingsRepository _repository;

  ConnectionCueSettings _settings = const ConnectionCueSettings();
  bool _isLoaded = false;

  ConnectionCueSettings get settings => _settings;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    try {
      _settings = await _repository.getSettings();
    } catch (_) {
      _settings = const ConnectionCueSettings();
    }
    _isLoaded = true;
    notify();
  }

  Future<void> setGpsLost(bool enabled) =>
      _update(_settings.copyWith(gpsLost: enabled), enabled == _settings.gpsLost);

  Future<void> setGpsFound(bool enabled) => _update(
    _settings.copyWith(gpsFound: enabled),
    enabled == _settings.gpsFound,
  );

  Future<void> setHeartRateLost(bool enabled) => _update(
    _settings.copyWith(heartRateLost: enabled),
    enabled == _settings.heartRateLost,
  );

  Future<void> setHeartRateFound(bool enabled) => _update(
    _settings.copyWith(heartRateFound: enabled),
    enabled == _settings.heartRateFound,
  );

  Future<void> _update(ConnectionCueSettings next, bool unchanged) async {
    if (unchanged) {
      return;
    }
    _settings = next;
    notify();
    await _repository.setSettings(_settings);
  }
}
