/// One day inside a server weekly activity summary.
class ActivityDaySummary {
  const ActivityDaySummary({
    required this.dayOfWeek,
    required this.distanceMeters,
  });

  /// Weekday index from the server: `0=Monday` … `6=Sunday`.
  final int dayOfWeek;
  final double distanceMeters;

  factory ActivityDaySummary.fromJson(Map<String, dynamic> json) {
    return ActivityDaySummary(
      dayOfWeek: (json['day_of_week'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['total_distance'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Parsed `GET /activities/summaries?period=week` payload.
class ActivityWeekSummary {
  const ActivityWeekSummary({
    required this.totalDistanceMeters,
    required this.breakdown,
  });

  final double totalDistanceMeters;

  /// Ordered from the user's week start (index 0) through 6 more days.
  final List<ActivityDaySummary> breakdown;

  factory ActivityWeekSummary.fromJson(Map<String, dynamic> json) {
    final raw = json['breakdown'];
    final days = <ActivityDaySummary>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          days.add(ActivityDaySummary.fromJson(item));
        } else if (item is Map) {
          days.add(
            ActivityDaySummary.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }
    return ActivityWeekSummary(
      totalDistanceMeters:
          (json['total_distance'] as num?)?.toDouble() ?? 0,
      breakdown: days,
    );
  }
}
