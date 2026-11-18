import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/utils/gpx_document_builder.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_workout.dart';

/// Converts a [HealthWorkout] into a GPX 1.1 string for upload to the
/// Strivara server.
///
/// Route-bearing workouts emit track points (with optional HR). No-route
/// importable workouts emit an empty `<trkseg>` plus optional track-level
/// `Calories` (no synthetic lat/lon).
///
/// Throws [AppException] with [AppErrorCode.healthGpxBuildFailed] if the
/// workout is not [HealthWorkout.isImportable].
class HealthWorkoutGpxBuilder {
  const HealthWorkoutGpxBuilder();

  /// Builds a GPX 1.1 document from [workout].
  ///
  /// [trackName] overrides the default English `apiValue` name (use a
  /// localized bridge-style title). Calories / steps come from overrides or
  /// [HealthWorkout.energyKilocalories] / [HealthWorkout.stepsCount].
  String build(
    HealthWorkout workout, {
    String? trackName,
    int? caloriesKcal,
    int? stepsCount,
  }) {
    if (!workout.isImportable) {
      throw AppException(
        AppErrorCode.healthGpxBuildFailed,
        details: 'workout is not importable: ${workout.sourceId}',
      );
    }

    try {
      final trackType = workout.type.toActivityType().apiValue;
      final kcal =
          caloriesKcal ?? workout.energyKilocalories?.round();
      final steps = stepsCount ?? workout.stepsCount;
      if (workout.hasRoute) {
        final points = workout.route.map(_toGpxPoint).toList(growable: false);
        return buildGpxDocument(
          name: trackName ?? trackType,
          type: trackType,
          metadataTime: workout.startedAt,
          bounds: GpxBounds.fromPoints(points),
          caloriesKcal: kcal,
          stepsCount: steps,
          segments: [points],
        );
      }
      // No GPS: empty segment, track-level stats/name only (no fake coords).
      return buildGpxDocument(
        name: trackName ?? trackType,
        type: trackType,
        metadataTime: workout.startedAt,
        caloriesKcal: kcal,
        stepsCount: steps,
        segments: const [<GpxTrackPoint>[]],
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(AppErrorCode.healthGpxBuildFailed, cause: e);
    }
  }

  GpxTrackPoint _toGpxPoint(HealthRoutePoint point) => GpxTrackPoint(
    latitude: point.latitude,
    longitude: point.longitude,
    elevationMeters: point.elevation,
    time: point.time,
    heartRate: point.heartRate,
  );
}
