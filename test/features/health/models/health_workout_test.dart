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

    test('isImportable is true with route', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-4',
        type: HealthWorkoutType.run,
        startedAt: start,
        endedAt: end,
        route: [
          HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: start),
        ],
      );
      expect(workout.isImportable, isTrue);
    });

    test('isImportable is true for no-route with calories', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-5',
        type: HealthWorkoutType.walk,
        startedAt: start,
        endedAt: end,
        route: const [],
        energyKilocalories: 120,
      );
      expect(workout.hasRoute, isFalse);
      expect(workout.isImportable, isTrue);
    });

    test('isImportable is false for empty no-route workout', () {
      final workout = HealthWorkout(
        sourceId: 'uuid-6',
        type: HealthWorkoutType.other,
        startedAt: start,
        endedAt: end,
        route: const [],
      );
      expect(workout.isImportable, isFalse);
    });
  });
}
