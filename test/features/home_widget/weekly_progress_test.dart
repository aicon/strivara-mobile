import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_week_summary.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/home_widget/weekly_progress.dart';

void main() {
  group('WeeklyProgress', () {
    test('fromRecords without type includes every activity in the week', () {
      final now = DateTime(2026, 11, 18, 12); // Wednesday
      final weekStart = DateTime(2026, 11, 16); // Monday
      final records = [
        _record(
          id: 'a',
          type: ActivityType.ride,
          startedAt: weekStart.add(const Duration(hours: 8)),
          meters: 1000,
        ),
        _record(
          id: 'b',
          type: ActivityType.ride,
          startedAt: weekStart.add(const Duration(days: 2, hours: 9)),
          meters: 2500,
        ),
        _record(
          id: 'c',
          type: ActivityType.run,
          startedAt: weekStart.add(const Duration(days: 2, hours: 10)),
          meters: 9999,
        ),
        _record(
          id: 'd',
          type: ActivityType.ride,
          startedAt: weekStart.subtract(const Duration(days: 1)),
          meters: 5000,
        ),
      ];

      final progress = WeeklyProgress.fromRecords(
        records: records,
        now: now,
      );

      expect(progress.weekStart, weekStart);
      expect(progress.totalDistanceMeters, 1000 + 2500 + 9999);
      expect(progress.days[0].distanceMeters, 1000);
      expect(progress.days[2].distanceMeters, 2500 + 9999);
    });

    test('fromRecords can still filter by activity type', () {
      final now = DateTime(2026, 11, 18, 12);
      final weekStart = DateTime(2026, 11, 16);
      final progress = WeeklyProgress.fromRecords(
        records: [
          _record(
            id: 'a',
            type: ActivityType.ride,
            startedAt: weekStart,
            meters: 1000,
          ),
          _record(
            id: 'b',
            type: ActivityType.run,
            startedAt: weekStart,
            meters: 500,
          ),
        ],
        now: now,
        activityType: ActivityType.ride,
      );
      expect(progress.totalDistanceMeters, 1000);
    });

    test('fromServerSummary maps breakdown and week start from day_of_week', () {
      final now = DateTime(2026, 11, 18, 12);
      final summary = ActivityWeekSummary(
        totalDistanceMeters: 4200,
        breakdown: [
          for (var i = 0; i < 7; i++)
            ActivityDaySummary(
              dayOfWeek: i, // Monday-start week
              distanceMeters: i == 0
                  ? 1000
                  : i == 2
                  ? 3200
                  : 0,
            ),
        ],
      );

      final progress = WeeklyProgress.fromServerSummary(
        summary: summary,
        now: now,
        activityType: ActivityType.walk,
      );

      expect(progress.weekStart, DateTime(2026, 11, 16));
      expect(progress.totalDistanceMeters, 4200);
      expect(progress.days[0].distanceMeters, 1000);
      expect(progress.days[2].distanceMeters, 3200);
      expect(progress.activityType, ActivityType.walk);
    });

    test('startOfWeek respects Monday default', () {
      final wednesday = DateTime(2026, 11, 18);
      expect(
        WeeklyProgress.startOfWeek(wednesday),
        DateTime(2026, 11, 16),
      );
    });
  });

  group('ActivityWeekSummary', () {
    test('parses server JSON', () {
      final summary = ActivityWeekSummary.fromJson({
        'total_distance': 1500.5,
        'breakdown': [
          {'day_of_week': 0, 'total_distance': 500},
          {'day_of_week': 1, 'total_distance': 1000.5},
        ],
      });
      expect(summary.totalDistanceMeters, 1500.5);
      expect(summary.breakdown, hasLength(2));
      expect(summary.breakdown[1].distanceMeters, 1000.5);
    });
  });
}

LocalActivityRecord _record({
  required String id,
  required ActivityType type,
  required DateTime startedAt,
  required double meters,
}) {
  return LocalActivityRecord(
    id: id,
    activityType: type,
    startedAt: startedAt,
    endedAt: startedAt.add(const Duration(minutes: 30)),
    elapsedDurationSeconds: 1800,
    distanceMeters: meters,
    pointCount: 10,
    gpxFileName: '$id.gpx',
    uploadStatus: LocalActivityUploadStatus.pending,
    createdAt: startedAt,
    updatedAt: startedAt,
  );
}
