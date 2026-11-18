import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_week_summary.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';

/// One day of distance within the current week (widget bar chart).
class WeeklyDayProgress {
  const WeeklyDayProgress({
    required this.date,
    required this.distanceMeters,
  });

  final DateTime date;
  final double distanceMeters;

  bool get hasActivity => distanceMeters > 0;
}

/// Aggregated weekly distance for the home widget calendar.
///
/// [activityType] is only a label hint for the Start button binding; weekly
/// totals include **all** activity types (1A).
class WeeklyProgress {
  const WeeklyProgress({
    required this.activityType,
    required this.weekStart,
    required this.totalDistanceMeters,
    required this.days,
  });

  final ActivityType activityType;
  final DateTime weekStart;
  final double totalDistanceMeters;
  final List<WeeklyDayProgress> days;

  /// Builds progress from local records in the week of [now].
  ///
  /// When [activityType] is null, every local activity is included.
  /// [weekStartsOn] is weekday 1–7 (Monday=1 … Sunday=7).
  static WeeklyProgress fromRecords({
    required List<LocalActivityRecord> records,
    required DateTime now,
    ActivityType? activityType,
    int weekStartsOn = DateTime.monday,
  }) {
    final start = startOfWeek(now, weekStartsOn: weekStartsOn);
    final end = start.add(const Duration(days: 7));
    final daily = List<double>.filled(7, 0);
    var total = 0.0;

    for (final record in records) {
      if (activityType != null && record.activityType != activityType) {
        continue;
      }
      final started = record.startedAt.toLocal();
      if (started.isBefore(start) || !started.isBefore(end)) continue;
      final dayIndex = started.difference(start).inDays;
      if (dayIndex < 0 || dayIndex > 6) continue;
      daily[dayIndex] += record.distanceMeters;
      total += record.distanceMeters;
    }

    return WeeklyProgress(
      activityType: activityType ?? ActivityType.ride,
      weekStart: start,
      totalDistanceMeters: total,
      days: [
        for (var i = 0; i < 7; i++)
          WeeklyDayProgress(
            date: start.add(Duration(days: i)),
            distanceMeters: daily[i],
          ),
      ],
    );
  }

  /// Maps a server weekly summary into widget progress.
  ///
  /// [summary.breakdown] is ordered from the user's week start. The first
  /// entry's [ActivityDaySummary.dayOfWeek] (`0=Mon`) selects [weekStartsOn].
  static WeeklyProgress fromServerSummary({
    required ActivityWeekSummary summary,
    required DateTime now,
    ActivityType activityType = ActivityType.ride,
  }) {
    final weekStartsOn = summary.breakdown.isEmpty
        ? DateTime.monday
        : (summary.breakdown.first.dayOfWeek % 7) + 1;
    final start = startOfWeek(now, weekStartsOn: weekStartsOn);
    final daily = List<double>.filled(7, 0);
    for (var i = 0; i < 7 && i < summary.breakdown.length; i++) {
      daily[i] = summary.breakdown[i].distanceMeters;
    }
    final total = summary.totalDistanceMeters > 0
        ? summary.totalDistanceMeters
        : daily.fold<double>(0, (sum, value) => sum + value);

    return WeeklyProgress(
      activityType: activityType,
      weekStart: start,
      totalDistanceMeters: total,
      days: [
        for (var i = 0; i < 7; i++)
          WeeklyDayProgress(
            date: start.add(Duration(days: i)),
            distanceMeters: daily[i],
          ),
      ],
    );
  }

  /// Midnight at the start of the week containing [date], in local time.
  static DateTime startOfWeek(
    DateTime date, {
    int weekStartsOn = DateTime.monday,
  }) {
    final local = DateTime(date.year, date.month, date.day);
    final delta = (local.weekday - weekStartsOn + 7) % 7;
    return local.subtract(Duration(days: delta));
  }
}
