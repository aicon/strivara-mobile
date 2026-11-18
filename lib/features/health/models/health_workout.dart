import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';

/// An imported workout from the health platform.
///
/// Immutable snapshot of all data read from HealthKit / Health Connect for a
/// single workout session. [route] may be empty when the workout has no GPS
/// data or when consent for third-party exercise routes was not granted.
class HealthWorkout {
  const HealthWorkout({
    required this.sourceId,
    required this.type,
    required this.startedAt,
    required this.endedAt,
    required this.route,
    this.distanceMeters,
    this.energyKilocalories,
    this.stepsCount,
  });

  /// Stable OS-assigned UUID that uniquely identifies this workout.
  ///
  /// Used for deduplication: once a workout is imported its [sourceId] is
  /// persisted so it is never re-imported automatically.
  final String sourceId;

  /// Workout category mapped to an Strivara type.
  final HealthWorkoutType type;

  /// UTC start timestamp of the workout.
  final DateTime startedAt;

  /// UTC end timestamp of the workout.
  final DateTime endedAt;

  /// Total distance covered, in metres. May be null if not recorded.
  final double? distanceMeters;

  /// Total energy burned, in kilocalories. May be null if not recorded.
  ///
  /// Written into GPX `TrackStatsExtension` / `Calories` on import upload so
  /// Strivara can show kcal (FitBridge / bridge parity).
  final double? energyKilocalories;

  /// Step count for the workout window when the platform provides it.
  ///
  /// Not invented from distance. Strivara lap UI still expects FIT
  /// `total_cycles` for the steps column; this feeds HC write / future GPX.
  final int? stepsCount;

  /// GPS route points for this workout, ordered by time.
  ///
  /// Empty when:
  /// - the workout has no GPS data (e.g. indoor treadmill run), or
  /// - the user has not granted "Always allow" exercise-route consent to the
  ///   source app in Health Connect (Android — `ConsentRequired` result).
  final List<HealthRoutePoint> route;

  /// `true` when this workout has at least one GPS route point.
  bool get hasRoute => route.isNotEmpty;

  /// `true` when the workout can be uploaded to Strivara as GPX.
  ///
  /// Route-bearing workouts always qualify. No-route workouts qualify when
  /// the platform provided calories, distance, or steps (empty track segment
  /// + track-level Calories extension) — never invent metrics.
  bool get isImportable {
    if (hasRoute) {
      return true;
    }
    if (energyKilocalories != null && energyKilocalories! > 0) {
      return true;
    }
    if (distanceMeters != null && distanceMeters! > 0) {
      return true;
    }
    if (stepsCount != null && stepsCount! > 0) {
      return true;
    }
    return false;
  }
}
