import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';

void main() {
  group('HealthWorkoutType.toActivityType', () {
    test('run maps to ActivityType.run', () {
      expect(HealthWorkoutType.run.toActivityType(), ActivityType.run);
    });

    test('ride maps to ActivityType.ride', () {
      expect(HealthWorkoutType.ride.toActivityType(), ActivityType.ride);
    });

    test('walk maps to ActivityType.walk', () {
      expect(HealthWorkoutType.walk.toActivityType(), ActivityType.walk);
    });

    test('hike maps to ActivityType.hike', () {
      expect(HealthWorkoutType.hike.toActivityType(), ActivityType.hike);
    });

    test('other maps to ActivityType.other', () {
      expect(HealthWorkoutType.other.toActivityType(), ActivityType.other);
    });
  });

  group('HealthWorkoutType.fromPlatformValue', () {
    test('null returns other', () {
      expect(
        HealthWorkoutType.fromPlatformValue(null),
        HealthWorkoutType.other,
      );
    });

    test('running variants map to run', () {
      expect(
        HealthWorkoutType.fromPlatformValue('RUNNING'),
        HealthWorkoutType.run,
      );
      expect(
        HealthWorkoutType.fromPlatformValue('jogging'),
        HealthWorkoutType.run,
      );
    });

    test('cycling variants map to ride', () {
      expect(
        HealthWorkoutType.fromPlatformValue('CYCLING'),
        HealthWorkoutType.ride,
      );
      expect(
        HealthWorkoutType.fromPlatformValue('biking'),
        HealthWorkoutType.ride,
      );
    });

    test('walking maps to walk', () {
      expect(
        HealthWorkoutType.fromPlatformValue('WALKING'),
        HealthWorkoutType.walk,
      );
    });

    test('hiking maps to hike', () {
      expect(
        HealthWorkoutType.fromPlatformValue('HIKING'),
        HealthWorkoutType.hike,
      );
    });

    test('swimming maps to lap swimming', () {
      expect(
        HealthWorkoutType.fromPlatformValue('SWIMMING'),
        HealthWorkoutType.lapSwimming,
      );
    });

    test('yoga maps to yoga', () {
      expect(
        HealthWorkoutType.fromPlatformValue('YOGA'),
        HealthWorkoutType.yoga,
      );
    });

    test('normalizes underscores, hyphens, and spaces across Android/iOS names', () {
      const cases = <String, (HealthWorkoutType, ActivityType)>{
        'HIGH_INTENSITY_INTERVAL_TRAINING': (
          HealthWorkoutType.hiit,
          ActivityType.hiit,
        ),
        'high-intensity interval training': (
          HealthWorkoutType.hiit,
          ActivityType.hiit,
        ),
        'SKIING': (HealthWorkoutType.alpineSki, ActivityType.alpineSki),
        'DOWNHILL_SKIING': (
          HealthWorkoutType.alpineSki,
          ActivityType.alpineSki,
        ),
        'ALPINE_SKI': (HealthWorkoutType.alpineSki, ActivityType.alpineSki),
        'CROSS_COUNTRY_SKIING': (
          HealthWorkoutType.nordicSki,
          ActivityType.nordicSki,
        ),
        'SNOWBOARDING': (HealthWorkoutType.snowboard, ActivityType.snowboard),
        'SNOWSHOEING': (
          HealthWorkoutType.snowShoeing,
          ActivityType.snowShoeing,
        ),
        'SNOW_SHOEING': (
          HealthWorkoutType.snowShoeing,
          ActivityType.snowShoeing,
        ),
        'SKATING': (HealthWorkoutType.iceSkate, ActivityType.iceSkate),
        'ICE_SKATING': (HealthWorkoutType.iceSkate, ActivityType.iceSkate),
        'INLINE_SKATING': (
          HealthWorkoutType.inlineSkating,
          ActivityType.inlineSkating,
        ),
        'SOCCER': (HealthWorkoutType.soccer, ActivityType.soccer),
        'BADMINTON': (HealthWorkoutType.badminton, ActivityType.badminton),
        'SQUASH': (HealthWorkoutType.squash, ActivityType.squash),
        'TABLE_TENNIS': (
          HealthWorkoutType.tableTennis,
          ActivityType.tableTennis,
        ),
        'table-tennis': (
          HealthWorkoutType.tableTennis,
          ActivityType.tableTennis,
        ),
        'TENNIS': (HealthWorkoutType.tennis, ActivityType.tennis),
        'RACQUETBALL': (
          HealthWorkoutType.racquetball,
          ActivityType.racquetball,
        ),
        'PICKLEBALL': (HealthWorkoutType.pickleball, ActivityType.pickleball),
        'PADEL': (HealthWorkoutType.padel, ActivityType.padel),
        'JUMP_ROPE': (HealthWorkoutType.jumpRope, ActivityType.jumpRope),
        'BIKING_STATIONARY': (
          HealthWorkoutType.indoorRide,
          ActivityType.indoorRide,
        ),
        'INDOOR_WALKING': (
          HealthWorkoutType.indoorWalk,
          ActivityType.indoorWalk,
        ),
        'SWIMMING_OPEN_WATER': (
          HealthWorkoutType.openWaterSwimming,
          ActivityType.openWaterSwimming,
        ),
        'RUNNING_TREADMILL': (
          HealthWorkoutType.treadmill,
          ActivityType.treadmill,
        ),
        'MIXED_CARDIO': (
          HealthWorkoutType.cardioTraining,
          ActivityType.cardioTraining,
        ),
        'WINDSURFING': (HealthWorkoutType.windsurf, ActivityType.windsurf),
        'SURFING': (HealthWorkoutType.surf, ActivityType.surf),
        'SAILING': (HealthWorkoutType.sailing, ActivityType.sailing),
        'SKATEBOARDING': (HealthWorkoutType.other, ActivityType.other),
        'WATER_SKIING': (HealthWorkoutType.other, ActivityType.other),
        'WALKING_TREADMILL': (
          HealthWorkoutType.indoorWalk,
          ActivityType.indoorWalk,
        ),
      };

      for (final entry in cases.entries) {
        final parsed = HealthWorkoutType.fromPlatformValue(entry.key);
        expect(parsed, entry.value.$1, reason: 'platform value: ${entry.key}');
        expect(
          parsed.toActivityType(),
          entry.value.$2,
          reason: 'activity type for: ${entry.key}',
        );
      }
    });
  });
}
