import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Maps Strivara [ActivityType] values to `health` package workout types.
///
/// Prefers types supported on both platforms; uses Android- or iOS-only values
/// only when [platform] is known and the type is available there.
HealthWorkoutActivityType healthWorkoutActivityTypeFor(
  ActivityType type, {
  TargetPlatform? platform,
}) {
  final android = platform == TargetPlatform.android;
  final ios = platform == TargetPlatform.iOS;

  return switch (type) {
    ActivityType.run ||
    ActivityType.trailRun ||
    ActivityType.virtualRun ||
    ActivityType.trackRun =>
      HealthWorkoutActivityType.RUNNING,
    ActivityType.treadmill => android
        ? HealthWorkoutActivityType.RUNNING_TREADMILL
        : HealthWorkoutActivityType.RUNNING,
    ActivityType.ride ||
    ActivityType.gravelRide ||
    ActivityType.mtbRide ||
    ActivityType.virtualRide ||
    ActivityType.commutingRide ||
    ActivityType.mixedSurfaceRide ||
    ActivityType.ebikeRide ||
    ActivityType.ebikeMountainRide =>
      HealthWorkoutActivityType.BIKING,
    ActivityType.indoorRide => android
        ? HealthWorkoutActivityType.BIKING_STATIONARY
        : HealthWorkoutActivityType.BIKING,
    ActivityType.walk || ActivityType.indoorWalk =>
      HealthWorkoutActivityType.WALKING,
    ActivityType.hike => HealthWorkoutActivityType.HIKING,
    ActivityType.snowShoeing => android
        ? HealthWorkoutActivityType.SNOWSHOEING
        : HealthWorkoutActivityType.HIKING,
    ActivityType.lapSwimming => android
        ? HealthWorkoutActivityType.SWIMMING_POOL
        : HealthWorkoutActivityType.SWIMMING,
    ActivityType.openWaterSwimming => android
        ? HealthWorkoutActivityType.SWIMMING_OPEN_WATER
        : HealthWorkoutActivityType.SWIMMING,
    ActivityType.yoga => HealthWorkoutActivityType.YOGA,
    ActivityType.rowing => HealthWorkoutActivityType.ROWING,
    ActivityType.kayaking ||
    ActivityType.standUpPaddling ||
    ActivityType.surf ||
    ActivityType.windsurf ||
    ActivityType.sailing =>
      ios
          ? HealthWorkoutActivityType.PADDLE_SPORTS
          : HealthWorkoutActivityType.OTHER,
    ActivityType.strengthTraining || ActivityType.crossfit => android
        ? HealthWorkoutActivityType.STRENGTH_TRAINING
        : HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING,
    ActivityType.hiit || ActivityType.cardioTraining =>
      HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING,
    ActivityType.tennis || ActivityType.padel =>
      HealthWorkoutActivityType.TENNIS,
    ActivityType.tableTennis => HealthWorkoutActivityType.TABLE_TENNIS,
    ActivityType.badminton => HealthWorkoutActivityType.BADMINTON,
    ActivityType.squash => HealthWorkoutActivityType.SQUASH,
    ActivityType.racquetball => HealthWorkoutActivityType.RACQUETBALL,
    ActivityType.pickleball => ios
        ? HealthWorkoutActivityType.PICKLEBALL
        : HealthWorkoutActivityType.TENNIS,
    ActivityType.alpineSki || ActivityType.nordicSki => android
        ? HealthWorkoutActivityType.SKIING
        : HealthWorkoutActivityType.DOWNHILL_SKIING,
    ActivityType.snowboard => HealthWorkoutActivityType.SNOWBOARDING,
    ActivityType.iceSkate || ActivityType.inlineSkating =>
      HealthWorkoutActivityType.SKATING,
    ActivityType.soccer => HealthWorkoutActivityType.SOCCER,
    ActivityType.jumpRope => HealthWorkoutActivityType.JUMP_ROPE,
    ActivityType.other || ActivityType.transition =>
      HealthWorkoutActivityType.OTHER,
  };
}
