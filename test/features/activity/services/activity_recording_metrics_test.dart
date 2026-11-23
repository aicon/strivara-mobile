import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_track_segment.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';

void main() {
  const metrics = ActivityRecordingMetrics();
  final start = DateTime.utc(2025, 6, 1, 9);

  test('integrates cadence only across short sample intervals', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.run,
      startedAt: start,
      endedAt: start.add(const Duration(seconds: 10)),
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
          timestamp: start.add(const Duration(seconds: 5)),
          cadenceRpm: 180,
        ),
        ActivityTrackPoint(
          latitude: 1.02,
          longitude: 1.02,
          timestamp: start.add(const Duration(seconds: 10)),
          cadenceRpm: 180,
        ),
      ],
    );

    expect(metrics.stepsCount(state), 30);
  });

  test('does not bridge long cadence gaps or pause segments', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 30)),
      segments: [
        ActivityTrackSegment(
          points: [
            ActivityTrackPoint(
              latitude: 1,
              longitude: 1,
              timestamp: start,
              cadenceRpm: 100,
            ),
            ActivityTrackPoint(
              latitude: 1,
              longitude: 1,
              timestamp: start.add(const Duration(minutes: 15)),
              cadenceRpm: 100,
            ),
          ],
        ),
        ActivityTrackSegment(
          points: [
            ActivityTrackPoint(
              latitude: 1,
              longitude: 1,
              timestamp: start.add(const Duration(minutes: 20)),
              cadenceRpm: 100,
            ),
            ActivityTrackPoint(
              latitude: 1,
              longitude: 1,
              timestamp: start.add(
                const Duration(minutes: 20, seconds: 5),
              ),
              cadenceRpm: 100,
            ),
          ],
        ),
      ],
    );

    expect(metrics.stepsCount(state), 8); // 100 steps/min × 5 sec, rounded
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
    expect(resolved.energyKilocalories! >= 0, isTrue);
  });

  test('prefers phone HC calories and cadence steps over estimates', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 10)),
      points: [
        for (var s = 0; s <= 600; s += 5)
          ActivityTrackPoint(
            latitude: 1.0,
            longitude: 1.0,
            timestamp: start.add(Duration(seconds: s)),
            cadenceRpm: 100,
          ),
      ],
    );

    final resolved = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(
        energyKilocalories: 88,
        energyIsTotal: true,
        stepsCount: 500,
      ),
      distanceMeters: 1000,
      durationSeconds: 600,
      averageHeartRateBpm: 110,
    );

    expect(resolved.energyKilocalories, 88);
    expect(resolved.stepsCount, 1000); // cadence (1000) wins over smaller phone steps (500)
  });

  test('does not estimate cycling calories without heart-rate input', () {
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
    expect(resolved.energyKilocalories, isNull);
  });

  test('walking calories use ACSM gross VO2 and moving time', () {
    const weight = 105.4;
    const distance = 2730.0;
    const movingSeconds = 50 * 60 + 15;
    const elevation = 50.0;
    const speed = distance / movingSeconds * 60;
    const grade = elevation / distance;
    const expected = (0.1 * speed + 1.8 * speed * grade + 3.5) * weight / 200 * movingSeconds / 60;
    final value = metrics.estimateCalories(
      activityType: ActivityType.walk,
      distanceMeters: distance,
      durationSeconds: movingSeconds,
      weightKg: weight,
      ageYears: 61,
      heightCm: 174,
      gender: 'male',
      elevationGainMeters: elevation,
    );
    expect(value, closeTo(expected, 0.001));
  });

  test('walking ACSM stays profile-weight based from ages 15 through 85', () {
    final values = [15, 61, 85].map((age) => metrics.estimateCalories(
      activityType: ActivityType.walk,
      distanceMeters: 3000,
      durationSeconds: 3600,
      weightKg: 70,
      ageYears: age,
    ));
    expect(values.toSet().length, 1);
  });

  test('HR fallback remains finite across ages 15, 61, and 85', () {
    final values = [15, 61, 85].map((age) => metrics.estimateCalories(
      activityType: ActivityType.ride,
      distanceMeters: 10000,
      durationSeconds: 3600,
      averageHeartRateBpm: 120,
      weightKg: 70,
      ageYears: age,
      heightCm: 175,
      gender: 'female',
    ));
    for (final value in values) {
      expect(value, isNotNull);
      expect(value!.isFinite, isTrue);
      expect(value, lessThan(1800));
    }
  });

  test('total calories from phone preserved as gross workout calories directly', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 60)),
    );
    final result = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(energyKilocalories: 500, energyIsTotal: true),
      distanceMeters: 1000,
      durationSeconds: 1800,
      weightKg: 70,
      ageYears: 35,
      heightCm: 170,
      gender: 'male',
    );
    // Preserved directly as gross: 500 kcal
    expect(result.energyKilocalories, 500);
  });

  test('active calories from phone converted to gross with moving-time BMR', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 60)),
    );
    final result = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(energyKilocalories: 466.8229167, energyIsTotal: false),
      distanceMeters: 1000,
      durationSeconds: 1800,
      weightKg: 70,
      ageYears: 35,
      heightCm: 170,
      gender: 'male',
    );
    // Mifflin BMR: 1592.5 kcal/day; add 30 minutes of rest (33.177 kcal) -> 500 kcal.
    expect(result.energyKilocalories, closeTo(500, 0.001));
  });

  test('prioritizes phone Health Connect steps when larger than cadence steps', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 45)),
      segments: [
        ActivityTrackSegment(
          points: [
            for (var s = 0; s <= 2042; s += 5)
              ActivityTrackPoint(
                latitude: 1.0,
                longitude: 1.0,
                timestamp: start.add(Duration(seconds: s)),
                cadenceRpm: 100,
              ),
          ],
        ),
      ],
    );
    // Cadence gives ~3404 steps, phone Health Connect has 4266 steps
    final cadence = metrics.stepsFromCadence(state);
    expect(cadence, isNotNull);
    expect(cadence, closeTo(3404, 50));

    final result = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(stepsCount: 4266),
      distanceMeters: 2650,
      durationSeconds: 2722,
    );
    expect(result.stepsCount, 4266);
  });

  test('keeps cadence steps when phone steps are smaller', () {
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.walk,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 45)),
      segments: [
        ActivityTrackSegment(
          points: [
            for (var s = 0; s <= 2042; s += 5)
              ActivityTrackPoint(
                latitude: 1.0,
                longitude: 1.0,
                timestamp: start.add(Duration(seconds: s)),
                cadenceRpm: 100,
              ),
          ],
        ),
      ],
    );
    final cadence = metrics.stepsFromCadence(state);
    expect(cadence, isNotNull);

    final result = metrics.resolve(
      state: state,
      phone: const HealthSessionMetrics(stepsCount: 2000),
      distanceMeters: 2650,
      durationSeconds: 2722,
    );
    expect(result.stepsCount, cadence);
  });
}
