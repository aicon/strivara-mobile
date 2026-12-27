import 'dart:async';

import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/services/audio_announcement_preview_adapter.dart';
import 'package:strivara/features/activity/services/recording_cue_engine.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/features/settings/controllers/audio_announcement_settings_controller.dart';
import 'package:strivara/features/settings/controllers/connection_cue_settings_controller.dart';
import 'package:strivara/l10n/app_localizations.dart';

/// Speaks GPS and heart-rate cues during a live recording.
///
/// Uses the existing announcement speech engine. Progress-announcement master
/// switch does not gate these cues; ducking does. Evaluation is driven by
/// recording, GATT, and sample events plus a one-second tick so a hold can
/// elapse without a new sample.
class RecordingCueMonitor {
  RecordingCueMonitor({
    required ActivityRecordingController recording,
    required SensorService heartRate,
    required ConnectionCueSettingsController connectionCues,
    required AudioAnnouncementSettingsController announcements,
    required AudioAnnouncementPreviewAdapter speaker,
    required AppLocalizations Function() l10n,
    required String Function() languageTag,
    DateTime Function()? now,
    Duration Function()? monotonicNow,
    RecordingCueEngine? engine,
  }) : _recording = recording,
       _heartRate = heartRate,
       _connectionCues = connectionCues,
       _announcements = announcements,
       _speaker = speaker,
       _l10n = l10n,
       _languageTag = languageTag,
       _now = now ?? DateTime.now,
       _monotonicNow = monotonicNow,
       _engine = engine ?? RecordingCueEngine();

  final ActivityRecordingController _recording;
  final SensorService _heartRate;
  final ConnectionCueSettingsController _connectionCues;
  final AudioAnnouncementSettingsController _announcements;
  final AudioAnnouncementPreviewAdapter _speaker;
  final AppLocalizations Function() _l10n;
  final String Function() _languageTag;
  final DateTime Function() _now;
  final Duration Function()? _monotonicNow;
  final RecordingCueEngine _engine;
  final Stopwatch _clock = Stopwatch();

  StreamSubscription<SensorConnectionStatus>? _statusSub;
  StreamSubscription<SensorMeasurement>? _sampleSub;
  Timer? _tick;
  var _started = false;

  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _clock.start();
    _recording.addListener(_evaluate);
    _connectionCues.addListener(_evaluate);
    _announcements.addListener(_evaluate);
    _statusSub = _heartRate.connectionStatus.listen((_) => _evaluate());
    _sampleSub = _heartRate.measurements.listen((_) => _evaluate());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _evaluate());
    _evaluate();
  }

  void dispose() {
    _recording.removeListener(_evaluate);
    _connectionCues.removeListener(_evaluate);
    _announcements.removeListener(_evaluate);
    _statusSub?.cancel();
    _sampleSub?.cancel();
    _tick?.cancel();
    _started = false;
  }

  void _evaluate() {
    final state = _recording.state;
    final wall = _now();
    final positivePulse = _bleLinkUp(wall) &&
        _heartRateFresh(wall) &&
        (_heartRate.latestMeasurement?.value ?? 0) > 0;
    if (positivePulse) {
      unawaited(_speaker.dropQueuedCue(_l10n().connectionCuesBleNoPulse));
    }
    final cues = _engine.observe(
      sessionLive: _sessionLive(state),
      gpsFresh: _gpsFresh(state, wall),
      bleLinkUp: _bleLinkUp(wall),
      heartRateFresh: _heartRateFresh(wall),
      heartRateBpm: _heartRate.latestMeasurement?.value,
      cues: _connectionCues.settings,
      heartRateAlertEnabled: _announcements.settings.heartRateAlertEnabled,
      heartRateLimitBpm: _announcements.settings.heartRateAlertLimitBpm,
      heartRateHoldSeconds: _announcements.settings.heartRateAlertHoldSeconds,
      monotonicNow: _monotonicNow?.call() ?? _clock.elapsed,
    );
    if (cues.isEmpty) {
      return;
    }
    final l10n = _l10n();
    final duck = _announcements.settings.duckOtherAudio;
    final languageTag = _languageTag();
    for (final cue in cues) {
      final text = _phrase(l10n, cue);
      if (text.isEmpty) {
        continue;
      }
      unawaited(
        _speaker.speakCue(text: text, duck: duck, languageTag: languageTag),
      );
    }
  }

  bool _sessionLive(ActivityRecordingState state) {
    return state.status == ActivityRecordingStatus.recording ||
        (state.status == ActivityRecordingStatus.paused && state.isAutoPaused);
  }

  bool _gpsFresh(ActivityRecordingState state, DateTime wall) {
    final at = state.lastLocationFixAt ??
        (state.points.isEmpty ? null : state.points.last.timestamp);
    if (at == null) {
      return false;
    }
    final age = wall.difference(at);
    return age >= const Duration(seconds: -5) &&
        age <= RecordingCueEngine.freshness;
  }

  bool _bleLinkUp(DateTime wall) {
    if (_heartRate.isConnected) {
      return true;
    }
    return _heartRateFresh(wall);
  }

  bool _heartRateFresh(DateTime wall) {
    final sample = _heartRate.latestMeasurement;
    if (sample == null) {
      return false;
    }
    final age = wall.difference(sample.timestamp);
    return age >= Duration.zero && age <= RecordingCueEngine.freshness;
  }

  String _phrase(AppLocalizations l10n, RecordingCue cue) {
    return switch (cue) {
      GpsLostCue() => l10n.connectionCuesGpsLost,
      GpsFoundCue() => l10n.connectionCuesGpsFound,
      HeartRateLostCue() => l10n.connectionCuesBleLost,
      HeartRateFoundCue() => l10n.connectionCuesBleFound,
      HeartRateThresholdCue(
        :final bpm,
        :final limitBpm,
        :final holdSeconds,
      ) =>
        l10n.heartRateAlertSpoken(bpm, limitBpm, holdSeconds),
      HeartRateRecoveredCue(:final bpm, :final limitBpm) =>
        l10n.heartRateAlertRecovered(bpm, limitBpm),
      HeartRateNoPulseCue() => l10n.connectionCuesBleNoPulse,
    };
  }
}
