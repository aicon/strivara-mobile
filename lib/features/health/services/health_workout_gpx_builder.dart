import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/utils/gpx_document_builder.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_workout.dart';

/// Converts a [HealthWorkout] into a GPX 1.1 string for upload to the
/// Strivara server.
///
/// Serializes [HealthWorkout.validRoutePoints] (valid WGS-84 coordinates with
/// strictly increasing timestamps) plus optional heart rate and track-level
/// `Calories` / `Steps` extensions.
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
    final validRoute = workout.validRoutePoints;
    if (validRoute.length < 2) {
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
      final points = validRoute.map(_toGpxPoint).toList(growable: false);
      return buildGpxDocument(
        name: trackName ?? trackType,
        type: trackType,
        metadataTime: workout.startedAt,
        bounds: GpxBounds.fromPoints(points),
        caloriesKcal: kcal,
        stepsCount: steps,
        segments: [points],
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
