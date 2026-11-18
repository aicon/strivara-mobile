import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';

/// Derives session totals for Health Connect write / GPX enrichment.
///
/// Preference order:
/// * calories — phone Health Connect energy, else a local estimate
/// * steps — foot-cadence integral, else phone steps, else distance estimate
///
/// Estimates keep short walks/runs from uploading with blank Kalória / Lépések
/// when Health Connect has not flushed aggregates yet.
class ActivityRecordingMetrics {
  const ActivityRecordingMetrics({
    this.defaultWeightKg = 70,
    this.defaultAgeYears = 35,
  });

  /// Assumed body mass when the profile has no weight (kg).
  final double defaultWeightKg;

  /// Assumed age for the Keytel HR calorie formula (years).
  final int defaultAgeYears;

  /// Merges phone aggregates with cadence / distance / HR fallbacks.
  HealthSessionMetrics resolve({
    required ActivityRecordingState state,
    HealthSessionMetrics phone = HealthSessionMetrics.empty,
    required double distanceMeters,
    required int durationSeconds,
    int? averageHeartRateBpm,
  }) {
    final cadenceSteps = stepsFromCadence(state);
    final steps =
        cadenceSteps ??
        _positiveInt(phone.stepsCount) ??
        estimateSteps(
          activityType: state.activityType,
          distanceMeters: distanceMeters,
          durationSeconds: durationSeconds,
        );

    final phoneEnergy = phone.energyKilocalories;
    final energy =
        (phoneEnergy != null && phoneEnergy > 0)
            ? phoneEnergy
            : estimateCalories(
              activityType: state.activityType,
              distanceMeters: distanceMeters,
              durationSeconds: durationSeconds,
              averageHeartRateBpm: averageHeartRateBpm,
            );

    return HealthSessionMetrics(
      energyKilocalories: energy,
      stepsCount: steps,
    );
  }

  /// Integrates foot-cadence samples (steps/min) into a total step count.
  ///
  /// Returns `null` for non-foot sports, missing cadence, or a non-positive
  /// integral. Cycling cadence is revolutions/min and is intentionally ignored.
  int? stepsFromCadence(ActivityRecordingState state) {
    final type = state.activityType;
    if (type == null || !_isFootActivity(type)) return null;

    final timed = <ActivityTrackPoint>[
      for (final point in state.points)
        if (point.cadenceRpm != null && point.cadenceRpm! > 0) point,
    ];
    if (timed.length < 2) return null;

    var steps = 0.0;
    for (var i = 1; i < timed.length; i++) {
      final previous = timed[i - 1];
      final current = timed[i];
      final minutes =
          current.timestamp.difference(previous.timestamp).inMilliseconds /
          60000.0;
      // Ignore pauses / gaps longer than ~15 minutes so a disconnected
      // sensor cannot invent thousands of steps across a long stop.
      if (minutes <= 0 || minutes > 15) continue;
      steps += previous.cadenceRpm! * minutes;
    }
    final rounded = steps.round();
    return rounded > 0 ? rounded : null;
  }

  /// Legacy alias used by older call sites / tests.
  int? stepsCount(ActivityRecordingState state) => stepsFromCadence(state);

  /// Distance-based (or cadence-free duration) step estimate for foot sports.
  int? estimateSteps({
    required ActivityType? activityType,
    required double distanceMeters,
    required int durationSeconds,
  }) {
    if (activityType == null || !_isFootActivity(activityType)) return null;

    if (distanceMeters > 0) {
      final length = _stepLengthMeters(activityType);
      final steps = (distanceMeters / length).round();
      return steps > 0 ? steps : null;
    }

    // Treadmill / indoor walk with no GPS: ~100 steps/min walking, ~160 run.
    if (durationSeconds <= 0) return null;
    final spm = _isRunning(activityType) ? 160.0 : 100.0;
    final steps = (spm * durationSeconds / 60.0).round();
    return steps > 0 ? steps : null;
  }

  /// Local calorie estimate when Health Connect has no energy sample yet.
  ///
  /// Prefers Keytel (HR + duration) when average HR is available, otherwise
  /// distance × sport factor, otherwise MET × weight × hours.
  double? estimateCalories({
    required ActivityType? activityType,
    required double distanceMeters,
    required int durationSeconds,
    int? averageHeartRateBpm,
  }) {
    if (durationSeconds <= 0 && distanceMeters <= 0) return null;

    final hours = durationSeconds > 0 ? durationSeconds / 3600.0 : 0.0;
    final hr = averageHeartRateBpm;
    if (hr != null && hr >= 60 && hours > 0) {
      final keytel = _keytelKilocalories(
        averageHeartRateBpm: hr,
        hours: hours,
        weightKg: defaultWeightKg,
        ageYears: defaultAgeYears,
      );
      if (keytel != null && keytel > 0) {
        return _atLeastOne(keytel);
      }
    }

    if (distanceMeters > 0) {
      final km = distanceMeters / 1000.0;
      final perKm = _kcalPerKm(activityType);
      return _atLeastOne(km * perKm);
    }

    if (hours <= 0) return null;
    final met = _met(activityType);
    return _atLeastOne(met * defaultWeightKg * hours);
  }

  bool _isFootActivity(ActivityType type) {
    return switch (type) {
      ActivityType.run ||
      ActivityType.trailRun ||
      ActivityType.virtualRun ||
      ActivityType.trackRun ||
      ActivityType.treadmill ||
      ActivityType.walk ||
      ActivityType.indoorWalk ||
      ActivityType.hike ||
      ActivityType.snowShoeing =>
        true,
      _ => false,
    };
  }

  bool _isRunning(ActivityType type) {
    return switch (type) {
      ActivityType.run ||
      ActivityType.trailRun ||
      ActivityType.virtualRun ||
      ActivityType.trackRun ||
      ActivityType.treadmill =>
        true,
      _ => false,
    };
  }

  double _stepLengthMeters(ActivityType type) {
    if (_isRunning(type)) return 1.0;
    return switch (type) {
      ActivityType.hike || ActivityType.snowShoeing => 0.75,
      _ => 0.78,
    };
  }

  double _kcalPerKm(ActivityType? type) {
    if (type == null) return 55;
    if (_isRunning(type)) return 70;
    return switch (type) {
      ActivityType.ride ||
      ActivityType.gravelRide ||
      ActivityType.mtbRide ||
      ActivityType.virtualRide ||
      ActivityType.commutingRide ||
      ActivityType.indoorRide ||
      ActivityType.mixedSurfaceRide ||
      ActivityType.ebikeRide ||
      ActivityType.ebikeMountainRide =>
        25,
      ActivityType.hike || ActivityType.snowShoeing => 65,
      ActivityType.walk || ActivityType.indoorWalk => 55,
      _ => 50,
    };
  }

  double _met(ActivityType? type) {
    if (type == null) return 4;
    if (_isRunning(type)) return 9;
    return switch (type) {
      ActivityType.ride ||
      ActivityType.gravelRide ||
      ActivityType.mtbRide ||
      ActivityType.virtualRide ||
      ActivityType.commutingRide ||
      ActivityType.indoorRide ||
      ActivityType.mixedSurfaceRide ||
      ActivityType.ebikeRide ||
      ActivityType.ebikeMountainRide =>
        6,
      ActivityType.hike || ActivityType.snowShoeing => 6,
      ActivityType.walk || ActivityType.indoorWalk => 3.5,
      ActivityType.strengthTraining ||
      ActivityType.crossfit ||
      ActivityType.hiit ||
      ActivityType.other ||
      ActivityType.cardioTraining =>
        5,
      _ => 4,
    };
  }

  /// Keytel et al. (2005) male resting-inclusive estimate, kcal for [hours].
  double? _keytelKilocalories({
    required int averageHeartRateBpm,
    required double hours,
    required double weightKg,
    required int ageYears,
  }) {
    // ((-55.0969 + 0.6309*HR + 0.1988*W + 0.2017*A) / 4.184) * 60 * hours
    final perMinute =
        (-55.0969 +
            (0.6309 * averageHeartRateBpm) +
            (0.1988 * weightKg) +
            (0.2017 * ageYears)) /
        4.184;
    if (perMinute <= 0) return null;
    return perMinute * 60.0 * hours;
  }

  double _atLeastOne(double value) {
    if (value <= 0) return 1;
    // Sub-kcal efforts still surface as 1 so the UI tile is never blank.
    return value < 1 ? 1 : value;
  }

  int? _positiveInt(int? value) {
    if (value == null || value <= 0) return null;
    return value;
  }
}
