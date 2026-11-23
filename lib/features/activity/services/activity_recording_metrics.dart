import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';

class ActivityBodyMetrics {
  const ActivityBodyMetrics({
    this.weightKg,
    this.ageYears,
    this.heightCm,
    this.gender,
  });
  final double? weightKg;
  final int? ageYears;
  final double? heightCm;
  final String? gender;
}

/// Derives session totals for Health Connect write / GPX enrichment.
///
/// Preference order:
/// * active calories — phone active energy, else ACSM / bounded HR estimate
/// * steps — foot-cadence integral, else phone steps, else distance estimate
///
/// Estimates keep short walks/runs from uploading with blank Kalória / Lépések
/// when Health Connect has not flushed aggregates yet.
class ActivityRecordingMetrics {
  const ActivityRecordingMetrics({
    this.defaultWeightKg = 70,
    this.defaultAgeYears = 35,
    this.defaultHeightCm = 170,
  });

  /// Assumed body mass when the profile has no weight (kg).
  final double defaultWeightKg;

  /// Documented fallback age when profile data is unavailable (years).
  final int defaultAgeYears;
  final double defaultHeightCm;

  /// Merges phone aggregates with cadence / distance / HR fallbacks.
  HealthSessionMetrics resolve({
    required ActivityRecordingState state,
    HealthSessionMetrics phone = HealthSessionMetrics.empty,
    required double distanceMeters,
    required int durationSeconds,
    int? averageHeartRateBpm,
    double? elevationGainMeters,
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) {
    final cadenceSteps = stepsFromCadence(state);
    final phoneSteps = _positiveInt(phone.stepsCount);
    // Prioritize phone Health Connect aggregated steps when available and
    // more complete/larger than local cadence calculation (e.g. 4 266 phone steps vs 3 404 cadence).
    final int? steps;
    if (phoneSteps != null && (cadenceSteps == null || phoneSteps >= cadenceSteps)) {
      steps = phoneSteps;
    } else {
      steps = cadenceSteps ??
          phoneSteps ??
          estimateSteps(
            activityType: state.activityType,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
          );
    }

    final phoneEnergy = phone.energyKilocalories;
    final energy =
        (phoneEnergy != null && phoneEnergy > 0)
            ? (phone.energyIsTotal
                  ? phoneEnergy
                  : grossEnergyFromActive(
                      phoneEnergy,
                      durationSeconds,
                      weightKg: weightKg,
                      ageYears: ageYears,
                      heightCm: heightCm,
                      gender: gender,
                    ))
            : estimateCalories(
              activityType: state.activityType,
              distanceMeters: distanceMeters,
              durationSeconds: durationSeconds,
              averageHeartRateBpm: averageHeartRateBpm,
              weightKg: weightKg,
              ageYears: ageYears,
              heightCm: heightCm,
              gender: gender,
              elevationGainMeters: elevationGainMeters,
            );

    return HealthSessionMetrics(
      energyKilocalories: energy,
      stepsCount: steps,
    );
  }

  /// Converts an active workout energy to gross kcal over moving time.
  double grossEnergyFromActive(
    double activeKcal,
    int movingSeconds, {
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) {
    if (activeKcal <= 0 || movingSeconds <= 0) return activeKcal;
    final weight = _validWeight(weightKg);
    final age = (ageYears ?? defaultAgeYears).clamp(15, 85).toInt();
    final height = heightCm ?? defaultHeightCm;
    final female = gender?.toLowerCase() == 'female';
    final bmrPerDay = female
        ? 10 * weight + 6.25 * height - 5 * age - 161
        : 10 * weight + 6.25 * height - 5 * age + 5;
    final restingDuring = bmrPerDay / 1440 * movingSeconds / 60;
    return activeKcal + restingDuring;
  }

  double _netTotalEnergy(
    double totalKcal,
    int movingSeconds, {
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) {
    final weight = _validWeight(weightKg);
    final age = (ageYears ?? defaultAgeYears).clamp(15, 85).toInt();
    final height = heightCm ?? defaultHeightCm;
    final female = gender?.toLowerCase() == 'female';
    final bmrPerDay = female
        ? 10 * weight + 6.25 * height - 5 * age - 161
        : 10 * weight + 6.25 * height - 5 * age + 5;
    final restingDuring = bmrPerDay / 1440 * movingSeconds / 60;
    return (totalKcal - restingDuring).clamp(0.0, totalKcal).toDouble();
  }

  /// Converts a gross workout total to active kcal over moving time only.
  double activeCaloriesFromTotal(
    double totalKcal,
    int movingSeconds, {
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) => _netTotalEnergy(
    totalKcal,
    movingSeconds,
    weightKg: weightKg,
    ageYears: ageYears,
    heightCm: heightCm,
    gender: gender,
  );

  /// Integrates foot-cadence samples (steps/min) into a total step count.
  ///
  /// Returns `null` for non-foot sports, missing cadence, or a non-positive
  /// integral. Cycling cadence is revolutions/min and is intentionally ignored.
  int? stepsFromCadence(ActivityRecordingState state) {
    final type = state.activityType;
    if (type == null || !_isFootActivity(type)) return null;

    var steps = 0.0;
    var integratedIntervals = 0;
    // Each track segment starts after a pause/resume. Never bridge segments;
    // within a segment only bridge short sampling jitter (at most 8 seconds).
    for (final segment in state.segments) {
      final timed = <ActivityTrackPoint>[
        for (final point in segment.points)
          if (point.cadenceRpm != null && point.cadenceRpm! > 0) point,
      ];
      for (var i = 1; i < timed.length; i++) {
        final previous = timed[i - 1];
        final milliseconds = timed[i].timestamp
            .difference(previous.timestamp)
            .inMilliseconds;
        if (milliseconds <= 0 || milliseconds > 8000) continue;
        steps += previous.cadenceRpm! * milliseconds / 60000.0;
        integratedIntervals++;
      }
    }
    final rounded = steps.round();
    return integratedIntervals > 0 && rounded > 0 ? rounded : null;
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
  /// Walking/running uses net ACSM VO2 on moving time. Other cardio uses an
  /// HR estimate with resting expenditure subtracted.
  double? estimateCalories({
    required ActivityType? activityType,
    required double distanceMeters,
    required int durationSeconds,
    int? averageHeartRateBpm,
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
    double? elevationGainMeters,
  }) {
    if (durationSeconds <= 0 && distanceMeters <= 0) return null;
    final type = activityType;
    if (type == null || durationSeconds <= 0 || distanceMeters <= 0) return null;
    final weight = _validWeight(weightKg);
    final speedMPerMin = distanceMeters / durationSeconds * 60.0;
    final grade = ((elevationGainMeters ?? 0) / distanceMeters)
        .clamp(0.0, 0.30)
        .toDouble();
    if (_isFootActivity(type)) {
      // ACSM gross VO2 includes the 3.5 ml/kg/min resting term: result is gross kcal.
      final oxygenCost = _isRunning(type)
          ? 0.2 * speedMPerMin + 0.9 * speedMPerMin * grade + 3.5
          : 0.1 * speedMPerMin + 1.8 * speedMPerMin * grade + 3.5;
      return _atLeastOne(oxygenCost * weight / 200.0 * durationSeconds / 60.0);
    }

    // Other cardio: Keytel HR gross energy equation, clamped between 0 and 30 kcal/min.
    final hr = averageHeartRateBpm;
    if (hr == null || hr < 60) return null;
    final age = (ageYears ?? defaultAgeYears).clamp(15, 85).toInt();
    final female = gender?.toLowerCase() == 'female';
    final grossPerMinute = (female
        ? -20.4022 + 0.4472 * hr - 0.1263 * weight + 0.074 * age
        : -55.0969 + 0.6309 * hr + 0.1988 * weight + 0.2017 * age) / 4.184;
    return _atLeastOne(grossPerMinute.clamp(0.0, 30.0) * durationSeconds / 60.0);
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

  double _validWeight(double? value) =>
      value != null && value >= 25 && value <= 300 ? value : defaultWeightKg;

  double _atLeastOne(double value) {
    return value < 0 ? 0 : value;
  }

  int? _positiveInt(int? value) {
    if (value == null || value <= 0) return null;
    return value;
  }
}
