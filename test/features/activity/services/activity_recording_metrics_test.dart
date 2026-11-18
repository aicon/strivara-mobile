import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';

void main() {
  const metrics = ActivityRecordingMetrics();
  final start = DateTime.utc(2025, 6, 1, 9);

  test('integrates running cadence into step count', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.run,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 5)),
      points: [
        ActivityTrackPoint(
          latitude: 1,
          longitude: 1,
          timestamp: start,
          cadenceRpm: 180,
        ),
        ActivityTrackPoint(
          latitude: 1.01,
          longitude: 1.01,
          timestamp: start.add(const Duration(minutes: 5)),
          cadenceRpm: 180,
        ),
      ],
    );

    expect(metrics.stepsCount(state), 900);
  });

  test('ignores cycling cadence', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.ride,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 5)),
      points: [
        ActivityTrackPoint(
          latitude: 1,
          longitude: 1,
          timestamp: start,
          cadenceRpm: 90,
        ),
        ActivityTrackPoint(
          latitude: 1.01,
          longitude: 1.01,
          timestamp: start.add(const Duration(minutes: 5)),
          cadenceRpm: 90,
        ),
      ],
    );

    expect(metrics.stepsCount(state), isNull);
  });

  test('estimates walk steps from distance when HC and cadence are empty', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(seconds: 69)),
    );

    final resolved = metrics.resolve(
      state: state,
      phone: HealthSessionMetrics.empty,
      distanceMeters: 40,
      durationSeconds: 69,
      averageHeartRateBpm: 100,
    );

    expect(resolved.stepsCount, 51); // 40 / 0.78
    expect(resolved.energyKilocalories, isNotNull);
    expect(resolved.energyKilocalories! >= 1, isTrue);
  });

  test('prefers phone HC calories and cadence steps over estimates', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 10)),
      points: [
        ActivityTrackPoint(
          latitude: 1,
          longitude: 1,
          timestamp: start,
          cadenceRpm: 100,
        ),
        ActivityTrackPoint(
          latitude: 1.01,
          longitude: 1.01,
          timestamp: start.add(const Duration(minutes: 10)),
          cadenceRpm: 100,
        ),
      ],
    );

    final resolved = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(
        energyKilocalories: 88,
        stepsCount: 9999,
      ),
      distanceMeters: 1000,
      durationSeconds: 600,
      averageHeartRateBpm: 110,
    );

    expect(resolved.energyKilocalories, 88);
    expect(resolved.stepsCount, 1000); // cadence wins over phone steps
  });

  test('estimates ride calories from distance without inventing steps', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.ride,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 30)),
    );

    final resolved = metrics.resolve(
      state: state,
      distanceMeters: 10000,
      durationSeconds: 1800,
    );

    expect(resolved.stepsCount, isNull);
    expect(resolved.energyKilocalories, 250); // 10 km * 25
  });
}
