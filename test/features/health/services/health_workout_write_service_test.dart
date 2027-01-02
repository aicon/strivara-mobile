import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/app_preferences_store.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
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

  test(
    'populates gross and active calories, local zone offsets, and full-precision double distance',
    () async {
      final fractionalRecord = LocalActivityRecord(
        id: 'local-fractional',
        activityType: ActivityType.run,
        startedAt: start,
        endedAt: end,
        elapsedDurationSeconds: 3600,
        distanceMeters: 5123.75,
        pointCount: 2,
        gpxFileName: 'local-fractional.gpx',
        uploadStatus: LocalActivityUploadStatus.pending,
        createdAt: end,
        updatedAt: end,
      );

      await service.writeCompletedRecording(
        state: makeState(),
        record: fractionalRecord,
      );

      final req = adapter.lastWriteRequest;
      expect(req, isNotNull);
      expect(req!.distanceMeters, 5123.75);
      expect(req.startedAt.isUtc, isTrue);
      expect(req.endedAt.isUtc, isTrue);
      expect(
        req.startZoneOffsetSeconds,
        fractionalRecord.startedAt.toLocal().timeZoneOffset.inSeconds,
      );
      expect(
        req.endZoneOffsetSeconds,
        fractionalRecord.endedAt.toLocal().timeZoneOffset.inSeconds,
      );
      expect(req.energyKilocalories, isNotNull);
      expect(req.energyKilocalories, greaterThan(0));
      expect(req.activeEnergyKilocalories, isNotNull);
      expect(req.activeEnergyKilocalories, greaterThan(0));
      expect(
        req.activeEnergyKilocalories,
        lessThan(req.energyKilocalories!.toDouble()),
      );
    },
  );

  test(
    'sets activeEnergyKilocalories to null when no positive gross energy is estimated',
    () async {
      final zeroDistanceRecord = LocalActivityRecord(
        id: 'local-zero',
        activityType: ActivityType.run,
        startedAt: start,
        endedAt: end,
        elapsedDurationSeconds: 3600,
        distanceMeters: 0,
        pointCount: 0,
        gpxFileName: 'local-zero.gpx',
        uploadStatus: LocalActivityUploadStatus.pending,
        createdAt: end,
        updatedAt: end,
      );
      final emptyState = ActivityRecordingState(
        status: ActivityRecordingStatus.completed,
        activityType: ActivityType.run,
        startedAt: start,
        endedAt: end,
      );

      await service.writeCompletedRecording(
        state: emptyState,
        record: zeroDistanceRecord,
      );

      final req = adapter.lastWriteRequest;
      expect(req, isNotNull);
      expect(req!.distanceMeters, isNull);
      expect(req.energyKilocalories, isNull);
      expect(req.activeEnergyKilocalories, isNull);
    },
  );

  test(
    'omits both gross and active calories when gross energy rounds to zero (< 0.5 kcal)',
    () async {
      service = HealthWorkoutWriteService(
        adapter: adapter,
        provenance: provenance,
        diagnostics: const NoopDiagnosticsRecorder(),
        recordingMetrics: const _StubRecordingMetrics(
          resolvedEnergy: 0.4,
          activeCaloriesResult: 0.2,
        ),
      );

      await service.writeCompletedRecording(
        state: makeState(),
        record: makeRecord(),
      );

      final req = adapter.lastWriteRequest;
      expect(req, isNotNull);
      expect(req!.energyKilocalories, isNull);
      expect(req.activeEnergyKilocalories, isNull);
    },
  );

  test(
    'sets activeEnergyKilocalories to null when valid gross energy yields zero active calories',
    () async {
      service = HealthWorkoutWriteService(
        adapter: adapter,
        provenance: provenance,
        diagnostics: const NoopDiagnosticsRecorder(),
        recordingMetrics: const _StubRecordingMetrics(
          resolvedEnergy: 12.0,
          activeCaloriesResult: 0.0,
        ),
      );

      await service.writeCompletedRecording(
        state: makeState(),
        record: makeRecord(),
      );

      final req = adapter.lastWriteRequest;
      expect(req, isNotNull);
      expect(req!.energyKilocalories, 12);
      expect(req.activeEnergyKilocalories, isNull);
    },
  );

  test(
    'clamps activeEnergyKilocalories to rounded validGrossEnergy when computed exceeds it',
    () async {
      service = HealthWorkoutWriteService(
        adapter: adapter,
        provenance: provenance,
        diagnostics: const NoopDiagnosticsRecorder(),
        recordingMetrics: const _StubRecordingMetrics(
          resolvedEnergy: 10.4,
          activeCaloriesResult: 10.35,
        ),
      );

      await service.writeCompletedRecording(
        state: makeState(),
        record: makeRecord(),
      );

      final req = adapter.lastWriteRequest;
      expect(req, isNotNull);
      expect(req!.energyKilocalories, 10);
      expect(req.activeEnergyKilocalories, 10.0);
    },
  );

  test(
    'passes resolved body metrics into activeCaloriesFromTotal calculation',
    () async {
      const heavyMale = ActivityBodyMetrics(
        weightKg: 95,
        ageYears: 25,
        heightCm: 190,
        gender: 'male',
      );
      const lightFemale = ActivityBodyMetrics(
        weightKg: 52,
        ageYears: 45,
        heightCm: 160,
        gender: 'female',
      );

      final heavyService = HealthWorkoutWriteService(
        adapter: adapter,
        provenance: provenance,
        diagnostics: const NoopDiagnosticsRecorder(),
        recordingMetrics: const _StubRecordingMetrics(resolvedEnergy: 400.0),
        resolveBodyMetrics: () async => heavyMale,
      );
      await heavyService.writeCompletedRecording(
        state: makeState(),
        record: LocalActivityRecord(
          id: 'local-body-heavy',
          activityType: ActivityType.run,
          startedAt: start,
          endedAt: end,
          elapsedDurationSeconds: 3600,
          distanceMeters: 5000,
          pointCount: 2,
          gpxFileName: 'local-body-heavy.gpx',
          uploadStatus: LocalActivityUploadStatus.pending,
          createdAt: end,
          updatedAt: end,
        ),
      );
      final heavyActive = adapter.lastWriteRequest!.activeEnergyKilocalories!;

      final lightService = HealthWorkoutWriteService(
        adapter: adapter,
        provenance: provenance,
        diagnostics: const NoopDiagnosticsRecorder(),
        recordingMetrics: const _StubRecordingMetrics(resolvedEnergy: 400.0),
        resolveBodyMetrics: () async => lightFemale,
      );
      await lightService.writeCompletedRecording(
        state: makeState(),
        record: LocalActivityRecord(
          id: 'local-body-light',
          activityType: ActivityType.run,
          startedAt: start,
          endedAt: end,
          elapsedDurationSeconds: 3600,
          distanceMeters: 5000,
          pointCount: 2,
          gpxFileName: 'local-body-light.gpx',
          uploadStatus: LocalActivityUploadStatus.pending,
          createdAt: end,
          updatedAt: end,
        ),
      );
      final lightActive = adapter.lastWriteRequest!.activeEnergyKilocalories!;

      // Higher BMR subtracts more resting energy from the same 400 kcal gross.
      expect(heavyActive, lessThan(lightActive));
      expect(heavyActive, greaterThan(0));
      expect(lightActive, lessThan(400.0));
    },
  );

  test(
    'safely drops NaN/Infinity calories and Infinity distance without failing the write',
    () async {
      for (final badEnergy in [double.nan, double.infinity]) {
        final recordId = 'local-nonfinite-${badEnergy.isNaN ? 'nan' : 'inf'}';
        service = HealthWorkoutWriteService(
          adapter: adapter,
          provenance: provenance,
          diagnostics: const NoopDiagnosticsRecorder(),
          recordingMetrics: _StubRecordingMetrics(resolvedEnergy: badEnergy),
        );

        await service.writeCompletedRecording(
          state: makeState(),
          record: LocalActivityRecord(
            id: recordId,
            activityType: ActivityType.run,
            startedAt: start,
            endedAt: end,
            elapsedDurationSeconds: 3600,
            distanceMeters: double.infinity,
            pointCount: 2,
            gpxFileName: '$recordId.gpx',
            uploadStatus: LocalActivityUploadStatus.pending,
            createdAt: end,
            updatedAt: end,
          ),
        );

        final req = adapter.lastWriteRequest;
        expect(req, isNotNull);
        expect(req!.clientRecordId, recordId);
        expect(req.distanceMeters, isNull);
        expect(req.energyKilocalories, isNull);
        expect(req.activeEnergyKilocalories, isNull);
        expect(await provenance.platformUuidFor(recordId), 'fake-hc-uuid');
      }
    },
  );
}

class _StubRecordingMetrics extends ActivityRecordingMetrics {
  const _StubRecordingMetrics({
    this.resolvedEnergy,
    this.activeCaloriesResult,
  });

  final double? resolvedEnergy;
  final double? activeCaloriesResult;

  @override
  HealthSessionMetrics resolve({
    required ActivityRecordingState state,
    HealthSessionMetrics phone = HealthSessionMetrics.empty,
    required double distanceMeters,
    required int durationSeconds,
    int? averageHeartRateBpm,
    double? elevationGainMeters,
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) {
    return HealthSessionMetrics(
      energyKilocalories: resolvedEnergy,
      stepsCount: 1000,
    );
  }

  @override
  double activeCaloriesFromTotal(
    double totalKcal,
    int movingSeconds, {
    double? weightKg,
    int? ageYears,
    double? heightCm,
    String? gender,
  }) {
    if (activeCaloriesResult != null) return activeCaloriesResult!;
    return super.activeCaloriesFromTotal(
      totalKcal,
      movingSeconds,
      weightKg: weightKg,
      ageYears: ageYears,
      heightCm: heightCm,
      gender: gender,
    );
  }
}
