import 'package:strivara/features/map/repositories/map_display_settings_repository.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

/// App-lifetime toggle for map display preferences.
///
/// Settings writes here so the live map (kept under the bottom nav) updates
/// without waiting for a remount.
class MapDisplaySettingsController extends SafeNotifier {
  MapDisplaySettingsController({
    required MapDisplaySettingsRepository repository,
  }) : _repository = repository;

  final MapDisplaySettingsRepository _repository;

  bool _showHeartRateDuringRecording = false;
  bool _loaded = false;

  bool get showHeartRateDuringRecording => _showHeartRateDuringRecording;

  Future<void> load() async {
    if (_loaded) {
      return;
    }
    try {
      _showHeartRateDuringRecording = await _repository
          .isShowHeartRateDuringRecordingEnabled();
      _loaded = true;
      notify();
    } catch (_) {
      // Keep the default (hidden during recording).
    }
  }

  Future<void> setShowHeartRateDuringRecording(bool value) async {
    final previous = _showHeartRateDuringRecording;
    _showHeartRateDuringRecording = value;
    notify();
    try {
      await _repository.setShowHeartRateDuringRecordingEnabled(value);
      _loaded = true;
    } catch (_) {
      _showHeartRateDuringRecording = previous;
      notify();
    }
  }
}
