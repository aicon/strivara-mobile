import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/app_preferences_store.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/health_workout_write_service.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_health_platform_adapter.dart';

class _MemoryPreferencesBackend implements AppPreferencesBackend {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  // Local afternoon so title band is stable across CI timezones.
  final start = DateTime(2025, 6, 1, 14, 0);
  final end = DateTime(2025, 6, 1, 15, 0);

  LocalActivityRecord makeRecord() => LocalActivityRecord(
    id: 'local-1',
    activityType: ActivityType.run,
    startedAt: start,
    endedAt: end,
    elapsedDurationSeconds: 3600,
    distanceMeters: 5000,
    pointCount: 2,
    gpxFileName: 'local-1.gpx',
    uploadStatus: LocalActivityUploadStatus.pending,
    createdAt: end,
    updatedAt: end,
  );

  ActivityRecordingState makeState() => ActivityRecordingState(
    status: ActivityRecordingStatus.completed,
    activityType: ActivityType.run,
    startedAt: start,
    endedAt: end,
    points: [
      ActivityTrackPoint(
        latitude: 38.71,
        longitude: -9.13,
        timestamp: start,
        heartRateBpm: 140,
      ),
      ActivityTrackPoint(
        latitude: 38.72,
        longitude: -9.14,
        timestamp: end,
        heartRateBpm: 150,
      ),
    ],
  );

  late Directory tempDir;
  late FakeHealthPlatformAdapter adapter;
  late HealthWriteProvenanceRepository provenance;
  late HealthWorkoutWriteService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hc_write_test_');
    adapter = FakeHealthPlatformAdapter();
    provenance = HealthWriteProvenanceRepository(
      preferences: AppPreferencesStore(
        backend: _MemoryPreferencesBackend(),
        supportDirectoryProvider: () async => tempDir,
      ),
    );
    service = HealthWorkoutWriteService(
      adapter: adapter,
      provenance: provenance,
      diagnostics: const NoopDiagnosticsRecorder(),
      resolveLocalizations: () => lookupAppLocalizations(const Locale('en')),
    );
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('writes workout and stores provenance uuid', () async {
    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    expect(adapter.writeWorkoutCallCount, 1);
    expect(adapter.lastWriteRequest?.clientRecordId, 'local-1');
    expect(adapter.lastWriteRequest?.distanceMeters, 5000);
    expect(adapter.lastWriteRequest?.route, hasLength(2));
    // Afternoon local → Fit-style activity name only (no brand in title).
    expect(adapter.lastWriteRequest?.title, 'Afternoon Run');
    expect(adapter.lastWriteRequest?.title, isNot(contains('Strivara')));
    expect(await provenance.platformUuidFor('local-1'), 'fake-hc-uuid');
  });

  test('does not echo phone HC calories/steps into the HC write', () async {
    adapter.nextSessionMetrics = const HealthSessionMetrics(
      energyKilocalories: 421.4,
      stepsCount: 6120,
    );

    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    // HC write uses local estimates only (Google: do not write HC data back).
    expect(adapter.readSessionMetricsCallCount, 0);
    expect(adapter.lastWriteRequest?.energyKilocalories, isNot(421));
    expect(adapter.lastWriteRequest?.stepsCount, isNot(6120));
    expect(adapter.lastWriteRequest?.energyKilocalories, isNotNull);
    expect(adapter.lastWriteRequest?.stepsCount, isNotNull);
  });

  test('uses cadence-derived steps for HC write (ignores phone HC)', () async {
    adapter.nextSessionMetrics = const HealthSessionMetrics(
      energyKilocalories: 200,
      stepsCount: 9999,
    );
    final state = ActivityRecordingState(
      status: ActivityRecordingStatus.completed,
      activityType: ActivityType.run,
      startedAt: start,
      endedAt: end,
      points: [
        for (var i = 0; i <= 120; i++)
          ActivityTrackPoint(
            latitude: 38.71 + i * 0.00008,
            longitude: -9.13 - i * 0.00008,
            timestamp: start.add(Duration(seconds: i * 5)),
            cadenceRpm: 160,
          ),
      ],
    );

    await service.writeCompletedRecording(
      state: state,
      record: makeRecord(),
    );

    // 160 steps/min * 10 min = 1600; phone 9999 / 200 must not be echoed.
    expect(adapter.lastWriteRequest?.stepsCount, 1600);
    expect(adapter.lastWriteRequest?.energyKilocalories, isNot(200));
    expect(adapter.readSessionMetricsCallCount, 0);
  });

  test('skips duplicate write when provenance exists', () async {
    await provenance.markWritten(
      localActivityId: 'local-1',
      platformUuid: 'already',
    );

    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    expect(adapter.writeWorkoutCallCount, 0);
  });

  test('swallows adapter failures without rethrowing', () async {
    adapter.writeWorkoutError = const AppException(
      AppErrorCode.healthWriteFailed,
    );

    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    expect(await provenance.platformUuidFor('local-1'), isNull);
  });

  test('no-ops when disabled', () async {
    service = HealthWorkoutWriteService(
      adapter: adapter,
      provenance: provenance,
      enabled: false,
    );

    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    expect(adapter.writeWorkoutCallCount, 0);
  });

  test('no-ops and does not save provenance when isWriteEnabled returns false', () async {
    service = HealthWorkoutWriteService(
      adapter: adapter,
      provenance: provenance,
      isWriteEnabled: () async => false,
    );

    await service.writeCompletedRecording(
      state: makeState(),
      record: makeRecord(),
    );

    expect(adapter.writeWorkoutCallCount, 0);
    expect(await provenance.platformUuidFor('local-1'), isNull);
  });

  test('soft-fails when isWriteEnabled throws an exception', () async {
    service = HealthWorkoutWriteService(
      adapter: adapter,
      provenance: provenance,
      isWriteEnabled: () async => throw StateError('storage unavailable'),
    );

    await expectLater(
      service.writeCompletedRecording(
        state: makeState(),
        record: makeRecord(),
      ),
      completes,
    );

    expect(adapter.writeWorkoutCallCount, 0);
    expect(await provenance.platformUuidFor('local-1'), isNull);
  });
}
