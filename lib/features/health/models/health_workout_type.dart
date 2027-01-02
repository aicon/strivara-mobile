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
  indoorRide,
  walk,
  indoorWalk,
  hike,
  lapSwimming,
  openWaterSwimming,
  yoga,
  rowing,
  kayaking,
  standUpPaddling,
  surf,
  windsurf,
  sailing,
  strengthTraining,
  cardioTraining,
  hiit,
  crossfit,
  jumpRope,
  tennis,
  tableTennis,
  badminton,
  squash,
  racquetball,
  pickleball,
  padel,
  soccer,
  alpineSki,
  nordicSki,
  snowboard,
  snowShoeing,
  iceSkate,
  inlineSkating,
  treadmill,
  other;

  /// Returns the corresponding [ActivityType] for this workout type.
  ActivityType toActivityType() {
    return switch (this) {
      HealthWorkoutType.run => ActivityType.run,
      HealthWorkoutType.trailRun => ActivityType.trailRun,
      HealthWorkoutType.ride => ActivityType.ride,
      HealthWorkoutType.indoorRide => ActivityType.indoorRide,
      HealthWorkoutType.walk => ActivityType.walk,
      HealthWorkoutType.indoorWalk => ActivityType.indoorWalk,
      HealthWorkoutType.hike => ActivityType.hike,
      HealthWorkoutType.lapSwimming => ActivityType.lapSwimming,
      HealthWorkoutType.openWaterSwimming => ActivityType.openWaterSwimming,
      HealthWorkoutType.yoga => ActivityType.yoga,
      HealthWorkoutType.rowing => ActivityType.rowing,
      HealthWorkoutType.kayaking => ActivityType.kayaking,
      HealthWorkoutType.standUpPaddling => ActivityType.standUpPaddling,
      HealthWorkoutType.surf => ActivityType.surf,
      HealthWorkoutType.windsurf => ActivityType.windsurf,
      HealthWorkoutType.sailing => ActivityType.sailing,
      HealthWorkoutType.strengthTraining => ActivityType.strengthTraining,
      HealthWorkoutType.cardioTraining => ActivityType.cardioTraining,
      HealthWorkoutType.hiit => ActivityType.hiit,
      HealthWorkoutType.crossfit => ActivityType.crossfit,
      HealthWorkoutType.jumpRope => ActivityType.jumpRope,
      HealthWorkoutType.tennis => ActivityType.tennis,
      HealthWorkoutType.tableTennis => ActivityType.tableTennis,
      HealthWorkoutType.badminton => ActivityType.badminton,
      HealthWorkoutType.squash => ActivityType.squash,
      HealthWorkoutType.racquetball => ActivityType.racquetball,
      HealthWorkoutType.pickleball => ActivityType.pickleball,
      HealthWorkoutType.padel => ActivityType.padel,
      HealthWorkoutType.soccer => ActivityType.soccer,
      HealthWorkoutType.alpineSki => ActivityType.alpineSki,
      HealthWorkoutType.nordicSki => ActivityType.nordicSki,
      HealthWorkoutType.snowboard => ActivityType.snowboard,
      HealthWorkoutType.snowShoeing => ActivityType.snowShoeing,
      HealthWorkoutType.iceSkate => ActivityType.iceSkate,
      HealthWorkoutType.inlineSkating => ActivityType.inlineSkating,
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
    final normalized = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\-_]+'), '');
    if (normalized.isEmpty) {
      return HealthWorkoutType.other;
    }

    if (normalized.contains('trail') && normalized.contains('run')) {
      return HealthWorkoutType.trailRun;
    }
    if (normalized.contains('walk') && normalized.contains('treadmill')) {
      return HealthWorkoutType.indoorWalk;
    }
    if (normalized.contains('treadmill')) {
      return HealthWorkoutType.treadmill;
    }
    if (normalized.contains('run') || normalized.contains('jogging')) {
      return HealthWorkoutType.run;
    }
    if ((normalized.contains('indoor') || normalized.contains('stationary')) &&
        (normalized.contains('cycl') ||
            normalized.contains('bik') ||
            normalized.contains('ride'))) {
      return HealthWorkoutType.indoorRide;
    }
    if (normalized.contains('cycl') ||
        normalized.contains('bik') ||
        normalized.contains('ride')) {
      return HealthWorkoutType.ride;
    }
    if (normalized.contains('open') && normalized.contains('swim')) {
      return HealthWorkoutType.openWaterSwimming;
    }
    if (normalized.contains('swim')) {
      return HealthWorkoutType.lapSwimming;
    }
    if (normalized.contains('hik')) {
      return HealthWorkoutType.hike;
    }
    if (normalized.contains('indoor') && normalized.contains('walk')) {
      return HealthWorkoutType.indoorWalk;
    }
    if (normalized.contains('walk')) {
      return HealthWorkoutType.walk;
    }
    if (normalized.contains('yoga')) {
      return HealthWorkoutType.yoga;
    }
    if (normalized.contains('kayak')) {
      return HealthWorkoutType.kayaking;
    }
    if (normalized.contains('standuppaddle') ||
        normalized.contains('paddlesport')) {
      return HealthWorkoutType.standUpPaddling;
    }
    if (normalized.contains('windsurf')) {
      return HealthWorkoutType.windsurf;
    }
    if (normalized.contains('surf')) {
      return HealthWorkoutType.surf;
    }
    if (normalized.contains('sail')) {
      return HealthWorkoutType.sailing;
    }
    if (normalized.contains('row')) {
      return HealthWorkoutType.rowing;
    }
    if (normalized.contains('hiit') || normalized.contains('highintensity')) {
      return HealthWorkoutType.hiit;
    }
    if (normalized.contains('crossfit')) {
      return HealthWorkoutType.crossfit;
    }
    if (normalized.contains('strength') ||
        normalized.contains('weight') ||
        normalized.contains('calisthenics')) {
      return HealthWorkoutType.strengthTraining;
    }
    if (normalized.contains('cardio')) {
      return HealthWorkoutType.cardioTraining;
    }
    if (normalized.contains('jumprope') || normalized.contains('jumpingrope')) {
      return HealthWorkoutType.jumpRope;
    }
    if (normalized.contains('tabletennis') || normalized.contains('pingpong')) {
      return HealthWorkoutType.tableTennis;
    }
    if (normalized.contains('tennis')) {
      return HealthWorkoutType.tennis;
    }
    if (normalized.contains('badminton')) {
      return HealthWorkoutType.badminton;
    }
    if (normalized.contains('squash')) {
      return HealthWorkoutType.squash;
    }
    if (normalized.contains('racquetball')) {
      return HealthWorkoutType.racquetball;
    }
    if (normalized.contains('pickleball')) {
      return HealthWorkoutType.pickleball;
    }
    if (normalized.contains('padel')) {
      return HealthWorkoutType.padel;
    }
    if (normalized.contains('soccer')) {
      return HealthWorkoutType.soccer;
    }
    if (normalized.contains('snowshoe')) {
      return HealthWorkoutType.snowShoeing;
    }
    if (normalized.contains('snowboard')) {
      return HealthWorkoutType.snowboard;
    }
    if (normalized.contains('nordic') ||
        normalized.contains('crosscountryski')) {
      return HealthWorkoutType.nordicSki;
    }
    if (normalized.contains('waterski')) {
      return HealthWorkoutType.other;
    }
    if (normalized.contains('downhill') ||
        normalized.contains('alpineski') ||
        normalized.contains('ski')) {
      return HealthWorkoutType.alpineSki;
    }
    if (normalized.contains('skateboard')) {
      return HealthWorkoutType.other;
    }
    if ((normalized.contains('inline') || normalized.contains('roller')) &&
        normalized.contains('skat')) {
      return HealthWorkoutType.inlineSkating;
    }
    if (normalized.contains('skat')) {
      return HealthWorkoutType.iceSkate;
    }
    return HealthWorkoutType.other;
  }
}
