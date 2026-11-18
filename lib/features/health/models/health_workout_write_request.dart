import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/models/health_route_point.dart';

/// Payload for writing one completed mobile recording into Health Connect /
/// HealthKit.
///
/// Metrics are only set when the recorder actually produced them — never
/// invented (calories/steps stay null unless sourced).
class HealthWorkoutWriteRequest {
  const HealthWorkoutWriteRequest({
    required this.clientRecordId,
    required this.activityType,
    required this.startedAt,
    required this.endedAt,
    this.distanceMeters,
    this.energyKilocalories,
    this.stepsCount,
    this.title,
    this.route = const [],
  });

  /// Stable local activity id used for write idempotency.
  final String clientRecordId;

  final ActivityType activityType;
  final DateTime startedAt;
  final DateTime endedAt;
  final double? distanceMeters;
  final int? energyKilocalories;
  final int? stepsCount;
  final String? title;

  /// GPS (+ optional HR) points; empty for indoor / no-GPS sessions.
  final List<HealthRoutePoint> route;
}
