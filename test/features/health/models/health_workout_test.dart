import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_workout.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';

void main() {
  group('HealthWorkout', () {
    final start = DateTime.utc(2025, 6, 1, 9, 0);
    final end = DateTime.utc(2025, 6, 1, 10, 0);

    test('constructs with route — hasRoute is true', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-1',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(
            latitude: 38.0,
            longitude: -9.0,
            time: DateTime.utc(2025, 6, 1, 9, 0),
          ),
        ],
      );
      expect(workout.hasRoute, isTrue);
      expect(workout.sourceId, 'uuid-1');
      expect(workout.type, HealthWorkoutType.run);
      expect(workout.distanceMeters, isNull);
      expect(workout.energyKilocalories, isNull);
    });

    test('constructs without route — hasRoute is false', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-2',
        type: HealthWorkoutType.other,
        startedAt: start,
        endedAt: end,
        route: const [],
      );
      expect(workout.hasRoute, isFalse);
    });

    test('optional fields are stored', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-3',
        type: HealthWorkoutType.ride,
        startedAt: start,
        endedAt: end,
        route: const [],
        distanceMeters: 15000,
        energyKilocalories: 450,
      );
      expect(workout.distanceMeters, 15000);
      expect(workout.energyKilocalories, 450);
    });

    test('isImportable is false for 0 route points even with metrics', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-4',
        type: HealthWorkoutType.walk,
        startedAt: start,
        endedAt: end,
        route: const [],
        distanceMeters: 5000,
        energyKilocalories: 320,
        stepsCount: 6000,
      );
      expect(workout.hasRoute, isFalse);
      expect(workout.isImportable, isFalse);
    });

    test('isImportable is false for 1 route point', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-5',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: start),
        ],
      );
      expect(workout.hasRoute, isTrue);
      expect(workout.isImportable, isFalse);
    });

    test('isImportable is false when fewer than 2 route points are valid', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-5b',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: start),
          HealthRoutePoint(latitude: double.nan, longitude: -9.1, time: end),
          HealthRoutePoint(latitude: 95.0, longitude: -9.1, time: end),
        ],
      );
      expect(workout.isImportable, isFalse);
    });

    test('isImportable is true for 2 or more valid route points', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-6',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: start),
          HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: end),
        ],
      );
      expect(workout.hasRoute, isTrue);
      expect(workout.isImportable, isTrue);
      expect(workout.validRoutePoints, hasLength(2));
    });

    test('isImportable is false when 2 valid coordinate points have identical timestamps', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-7',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: start),
          HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: start),
        ],
      );
      expect(workout.validRoutePoints, hasLength(1));
      expect(workout.isImportable, isFalse);
    });

    test('isImportable is false when 2 valid coordinate points have decreasing timestamps', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-8',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: end),
          HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: start),
        ],
      );
      expect(workout.validRoutePoints, hasLength(1));
      expect(workout.isImportable, isFalse);
    });
  });
}
