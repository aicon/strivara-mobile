import 'package:strivara/features/activity/models/activity_type.dart';

/// Maps OS workout category identifiers to [ActivityType] values.
///
/// Used by the health import adapter to normalise platform-specific workout
/// types into the canonical Strivara catalog. Unknown types fall back to
/// [HealthWorkoutType.other].
enum HealthWorkoutType {
  run,
  trailRun,
  ride,
  walk,
  hike,
  lapSwimming,
  openWaterSwimming,
  yoga,
  rowing,
  kayaking,
  strengthTraining,
  hiit,
  crossfit,
  tennis,
  alpineSki,
  nordicSki,
  snowboard,
  treadmill,
  other;

  /// Returns the corresponding [ActivityType] for this workout type.
  ActivityType toActivityType() {
    return switch (this) {
      HealthWorkoutType.run => ActivityType.run,
      HealthWorkoutType.trailRun => ActivityType.trailRun,
      HealthWorkoutType.ride => ActivityType.ride,
      HealthWorkoutType.walk => ActivityType.walk,
      HealthWorkoutType.hike => ActivityType.hike,
      HealthWorkoutType.lapSwimming => ActivityType.lapSwimming,
      HealthWorkoutType.openWaterSwimming => ActivityType.openWaterSwimming,
      HealthWorkoutType.yoga => ActivityType.yoga,
      HealthWorkoutType.rowing => ActivityType.rowing,
      HealthWorkoutType.kayaking => ActivityType.kayaking,
      HealthWorkoutType.strengthTraining => ActivityType.strengthTraining,
      HealthWorkoutType.hiit => ActivityType.hiit,
      HealthWorkoutType.crossfit => ActivityType.crossfit,
      HealthWorkoutType.tennis => ActivityType.tennis,
      HealthWorkoutType.alpineSki => ActivityType.alpineSki,
      HealthWorkoutType.nordicSki => ActivityType.nordicSki,
      HealthWorkoutType.snowboard => ActivityType.snowboard,
      HealthWorkoutType.treadmill => ActivityType.treadmill,
      HealthWorkoutType.other => ActivityType.other,
    };
  }

  /// Maps a platform-level workout type string (e.g. from the `health`
  /// package's `HealthWorkoutActivityType.name`) to a [HealthWorkoutType].
  static HealthWorkoutType fromPlatformValue(String? value) {
    if (value == null) {
      return HealthWorkoutType.other;
    }
    final lower = value.toLowerCase();

    if (lower.contains('trail') && lower.contains('run')) {
      return HealthWorkoutType.trailRun;
    }
    if (lower.contains('treadmill')) {
      return HealthWorkoutType.treadmill;
    }
    if (lower.contains('run') || lower.contains('jogging')) {
      return HealthWorkoutType.run;
    }
    if (lower.contains('cycl') ||
        lower.contains('bik') ||
        lower.contains('ride')) {
      return HealthWorkoutType.ride;
    }
    if (lower.contains('open') && lower.contains('swim')) {
      return HealthWorkoutType.openWaterSwimming;
    }
    if (lower.contains('swim')) {
      return HealthWorkoutType.lapSwimming;
    }
    if (lower.contains('hik')) {
      return HealthWorkoutType.hike;
    }
    if (lower.contains('walk')) {
      return HealthWorkoutType.walk;
    }
    if (lower.contains('yoga')) {
      return HealthWorkoutType.yoga;
    }
    if (lower.contains('kayak')) {
      return HealthWorkoutType.kayaking;
    }
    if (lower.contains('row')) {
      return HealthWorkoutType.rowing;
    }
    if (lower.contains('strength') || lower.contains('weight')) {
      return HealthWorkoutType.strengthTraining;
    }
    if (lower.contains('hiit') || lower.contains('highintensity')) {
      return HealthWorkoutType.hiit;
    }
    if (lower.contains('crossfit')) {
      return HealthWorkoutType.crossfit;
    }
    if (lower.contains('tennis')) {
      return HealthWorkoutType.tennis;
    }
    if (lower.contains('snowboard')) {
      return HealthWorkoutType.snowboard;
    }
    if (lower.contains('downhill') || lower.contains('alpineski')) {
      return HealthWorkoutType.alpineSki;
    }
    if (lower.contains('nordic') || lower.contains('crosscountryski')) {
      return HealthWorkoutType.nordicSki;
    }
    return HealthWorkoutType.other;
  }
}
