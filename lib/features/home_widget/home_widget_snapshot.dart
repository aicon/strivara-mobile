import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/home_widget/weekly_progress.dart';

/// UI mode rendered by the Android RemoteViews layouts.
enum HomeWidgetMode { idle, recording, paused }

/// Serializable payload written to Android for RemoteViews rendering.
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.mode,
    required this.activityTypeId,
    required this.activityTypeLabel,
    required this.weeklyDistanceLabel,
    required this.weeklyProgressLabel,
    required this.dayLabels,
    required this.dayHeights,
    required this.todayIndex,
    required this.startRecordingLabel,
    required this.stopLabel,
    required this.resumeLabel,
    required this.finishLabel,
    required this.elapsedLabel,
    required this.elapsedStatusLabel,
    required this.distanceLabel,
    required this.speedLabel,
    required this.bluetoothActive,
    required this.heartRateStale,
    required this.heartRateLabel,
    required this.gpsActive,
    this.bindsSessionType = false,
  });

  final HomeWidgetMode mode;
  final int activityTypeId;
  final String activityTypeLabel;
  final String weeklyDistanceLabel;
  final String weeklyProgressLabel;
  final List<String> dayLabels;
  final List<double> dayHeights;
  final int todayIndex;
  final String startRecordingLabel;
  final String stopLabel;
  final String resumeLabel;
  final String finishLabel;
  final String elapsedLabel;
  /// Strava-style caption under the timer (`TIME` / `PAUSED`).
  final String elapsedStatusLabel;
  final String distanceLabel;
  final String speedLabel;
  /// Selected heart-rate strap GATT link is up.
  ///
  /// Independent of [mode]: auto-pause uses [HomeWidgetMode.paused] and must
  /// not hide the icon while notifications are still arriving.
  final bool bluetoothActive;

  /// Link is up and the latest heart-rate sample is older than the freshness
  /// window, or none has arrived. This is not a disconnect.
  final bool heartRateStale;

  /// Live bpm while the GATT link is up, otherwise `--` during a session or
  /// empty while idle.
  final String heartRateLabel;
  final bool gpsActive;

  /// The label is the live session type, not this widget's start binding.
  ///
  /// Set while a recording is active or still on the completed card, so the
  /// idle layout does not fall back to the first configured type (ride).
  final bool bindsSessionType;

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'activityTypeId': activityTypeId,
    'activityTypeLabel': activityTypeLabel,
    'weeklyDistanceLabel': weeklyDistanceLabel,
    'weeklyProgressLabel': weeklyProgressLabel,
    'dayLabels': dayLabels,
    'dayHeights': dayHeights,
    'todayIndex': todayIndex,
    'startRecordingLabel': startRecordingLabel,
    'stopLabel': stopLabel,
    'resumeLabel': resumeLabel,
    'finishLabel': finishLabel,
    'elapsedLabel': elapsedLabel,
    'elapsedStatusLabel': elapsedStatusLabel,
    'distanceLabel': distanceLabel,
    'speedLabel': speedLabel,
    'bluetoothActive': bluetoothActive,
    'heartRateStale': heartRateStale,
    'heartRateLabel': heartRateLabel,
    'gpsActive': gpsActive,
    'bindsSessionType': bindsSessionType,
  };

  static HomeWidgetMode modeFor(ActivityRecordingState state) {
    return switch (state.status) {
      ActivityRecordingStatus.recording ||
      ActivityRecordingStatus.starting => HomeWidgetMode.recording,
      ActivityRecordingStatus.paused => HomeWidgetMode.paused,
      _ => HomeWidgetMode.idle,
    };
  }

  /// Relative bar heights 0..1 for the 7 week days.
  static List<double> heightsFor(WeeklyProgress progress) {
    final max = progress.days.fold<double>(
      0,
      (m, d) => d.distanceMeters > m ? d.distanceMeters : m,
    );
    if (max <= 0) {
      return List<double>.filled(7, 0);
    }
    return [
      for (final day in progress.days) day.distanceMeters / max,
    ];
  }

  static String formatElapsed(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) {
      return '$h:$mm:$ss';
    }
    return '0:$mm:$ss';
  }

  static String formatDistanceMeters(
    double meters, {
    required bool imperial,
  }) {
    if (imperial) {
      final miles = meters / 1609.344;
      return '${miles.toStringAsFixed(miles >= 10 ? 0 : 1)} mi';
    }
    final km = meters / 1000.0;
    return '${km.toStringAsFixed(km >= 10 ? 0 : 1)} km';
  }

  static String formatSpeedMps(
    double? metersPerSecond, {
    required bool imperial,
  }) {
    final mps = metersPerSecond ?? 0;
    if (imperial) {
      final mph = mps * 2.23693629;
      return '${mph.toStringAsFixed(1)} mph';
    }
    final kph = mps * 3.6;
    return '${kph.toStringAsFixed(1)} km/h';
  }

  static ActivityType? typeFromId(int? id) {
    if (id == null) return null;
    return ActivityType.fromId(id);
  }
}
