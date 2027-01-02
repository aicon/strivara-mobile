import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/core/services/secure_storage_service.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/repositories/sqflite_activity_store.dart';
import 'package:strivara/features/activity/services/activity_upload_queue.dart';
import 'package:strivara/features/activity/services/activity_upload_service.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_import_range.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_sdk_status.dart';
import 'package:strivara/features/health/models/health_workout.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';
import 'package:strivara/features/health/repositories/health_import_repository.dart';
import 'package:strivara/features/health/repositories/health_sync_settings_repository.dart';
import 'package:strivara/features/health/services/health_sync_service.dart';
import 'package:strivara/features/health/services/health_workout_gpx_builder.dart';

import '../fakes/fake_health_import_store.dart';
import '../fakes/fake_health_platform_adapter.dart';
import '../../../helpers/fake_preferences_store.dart';

// Fake ActivityUploadQueue that records drain() calls.
class _FakeUploadQueue extends ActivityUploadQueue {
  int drainCount = 0;

  _FakeUploadQueue(LocalActivityRepository repository)
    : super(repository: repository, uploadService: ActivityUploadService());

  @override
  Future<void> drain() async => drainCount++;
}

void main() {
  const origin = 'https://example.test';
  const profile = ConnectionProfile(
    id: 'profile-1',
    origin: origin,
    kind: ConnectionKind.selfHosted,
  );
  sqfliteFfiInit();
  TestWidgetsFlutterBinding.ensureInitialized();

  final start = DateTime.utc(2025, 6, 1, 9, 0);
  final end = DateTime.utc(2025, 6, 1, 10, 0);
  final workoutSlotById = <String, int>{};

  HealthWorkout makeWorkout(String id, {bool hasRoute = true}) {
    final slot = workoutSlotById.putIfAbsent(id, () => workoutSlotById.length);
    final wStart = start.subtract(Duration(hours: slot * 2));
    final wEnd = end.subtract(Duration(hours: slot * 2));
    return HealthWorkout(
      sourceId: id,
      type: HealthWorkoutType.run,
      startedAt: wStart,
      endedAt: wEnd,
      route: hasRoute
          ? [
              HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: wStart),
              HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: wEnd),
            ]
          : const [],
    );
  }

  late Directory tempDir;
  late SqfliteActivityStore activityStore;
  late LocalActivityRepository localActivities;
  late FakeHealthImportStore importStore;
  late FakeHealthPlatformAdapter adapter;
  late _FakeUploadQueue uploadQueue;
  late HealthSyncService service;
  late FakePreferencesStore healthPrefs;
  late SecureStorageService healthStorage;

  HealthSyncSettingsRepository makeSyncSettings() {
    return HealthSyncSettingsRepository(
      preferences: healthPrefs,
      storage: healthStorage,
    );
  }

  setUp(() async {
    workoutSlotById.clear();
    FlutterSecureStorage.setMockInitialValues({});
    healthPrefs = FakePreferencesStore();
    healthStorage = SecureStorageService();
    tempDir = await Directory.systemTemp.createTemp('health_sync_test_');
    activityStore = SqfliteActivityStore(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: '${tempDir.path}${Platform.pathSeparator}activity.db',
    );
    localActivities = LocalActivityRepository(
      supportDirectoryProvider: () async => tempDir,
      store: activityStore,
    );
    importStore = FakeHealthImportStore();
    adapter = FakeHealthPlatformAdapter(
      sdkStatus: HealthSdkStatus.available,
      authStatus: HealthAuthorizationStatus.granted,
    );
    uploadQueue = _FakeUploadQueue(localActivities);

    service = HealthSyncService(
      adapter: adapter,
      importRepository: HealthImportRepository(store: importStore),
      localActivities: localActivities,
      uploadQueue: uploadQueue,
      gpxBuilder: const HealthWorkoutGpxBuilder(),
      syncSettings: makeSyncSettings(),
      diagnostics: const NoopDiagnosticsRecorder(),
      healthSyncEnabled: true,
      activeConnectionProfile: () async => profile,
      now: () => DateTime.utc(2025, 6, 1, 11, 0),
    );
  });

  tearDown(() async {
    await activityStore.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  // ── I1: Feature flag ───────────────────────────────────────────────────────

  group('feature flag off', () {
    late HealthSyncService disabledService;

    setUp(() {
      disabledService = HealthSyncService(
        adapter: adapter,
        importRepository: HealthImportRepository(store: importStore),
        localActivities: localActivities,
        uploadQueue: uploadQueue,
        gpxBuilder: const HealthWorkoutGpxBuilder(),
        syncSettings: makeSyncSettings(),
        diagnostics: const NoopDiagnosticsRecorder(),
        healthSyncEnabled: false,
        activeConnectionProfile: () async => profile,
        now: () => DateTime.utc(2025, 6, 1, 11, 0),
      );
    });

    test('status returns unsupported without calling adapter', () async {
      expect(await disabledService.status(), HealthSdkStatus.unsupported);
      expect(adapter.getSdkStatusCallCount, 0);
    });

    test('listImportable returns empty without calling adapter', () async {
      adapter.workouts = [makeWorkout('w1')];
      final result = await disabledService.listImportable();
      expect(result, isEmpty);
      expect(adapter.readWorkoutsCallCount, 0);
    });

    test('importWorkouts returns zero counts', () async {
      adapter.workouts = [makeWorkout('w1')];
      await disabledService.listImportable();
      final result = await disabledService.importWorkouts(['w1']);
      expect(result.imported, 0);
      expect(result.failed, 0);
    });
  });

  // ── I2: requestAccess ─────────────────────────────────────────────────────

  group('requestAccess', () {
    test('returns granted when adapter grants access', () async {
      adapter.authStatus = HealthAuthorizationStatus.granted;
      final result = await service.requestAccess();
      expect(result, HealthAuthorizationStatus.granted);
      expect(adapter.requestAuthorizationCallCount, 1);
    });

    test('returns denied when adapter denies access', () async {
      adapter.authStatus = HealthAuthorizationStatus.denied;
      final result = await service.requestAccess();
      expect(result, HealthAuthorizationStatus.denied);
    });

    test('persists the connected flag when access is granted', () async {
      adapter.authStatus = HealthAuthorizationStatus.granted;
      await service.requestAccess();

      final settings = makeSyncSettings();
      expect(await settings.isConnected(profile.id), isTrue);
    });

    test('does not persist connected when access is denied', () async {
      adapter.authStatus = HealthAuthorizationStatus.denied;
      await service.requestAccess();

      final settings = makeSyncSettings();
      expect(await settings.isConnected(profile.id), isFalse);
    });
  });

  // ── currentAuthorizationStatus (iOS read-grant resolution) ─────────────────

  group('currentAuthorizationStatus', () {
    test('returns granted when the platform reports granted', () async {
      adapter.authStatus = HealthAuthorizationStatus.granted;
      expect(
        await service.currentAuthorizationStatus(),
        HealthAuthorizationStatus.granted,
      );
    });

    test(
      'treats notDetermined as granted once the user has connected',
      () async {
        adapter.authStatus = HealthAuthorizationStatus.notDetermined;
        await makeSyncSettings().setConnected(profile.id, true);

        expect(
          await service.currentAuthorizationStatus(),
          HealthAuthorizationStatus.granted,
        );
      },
    );

    test('keeps notDetermined when the user has not connected', () async {
      adapter.authStatus = HealthAuthorizationStatus.notDetermined;
      expect(
        await service.currentAuthorizationStatus(),
        HealthAuthorizationStatus.notDetermined,
      );
    });

    test('respects a platform denial even when previously connected', () async {
      adapter.authStatus = HealthAuthorizationStatus.denied;
      await makeSyncSettings().setConnected(profile.id, true);

      expect(
        await service.currentAuthorizationStatus(),
        HealthAuthorizationStatus.denied,
      );
    });
  });

  // ── I3: listImportable ────────────────────────────────────────────────────

  group('listImportable', () {
    test('excludes already-imported workouts', () async {
      adapter.workouts = [makeWorkout('w1'), makeWorkout('w2')];
      await service.importAll();
      adapter.workouts = [makeWorkout('w1'), makeWorkout('w2')];

      final result = await service.listImportable();
      expect(result, isEmpty);
    });

    test('loads a wider range in 30-day chunks', () async {
      adapter.workoutPages = [
        [makeWorkout('recent')],
        [makeWorkout('older')],
      ];

      final first = await service.loadAvailable(
        range: const HealthImportRange.last3Months(),
      );
      final second = await service.loadMoreAvailable();

      expect(adapter.readWindows, hasLength(2));
      expect(
        adapter.readWindows.first.end.difference(
          adapter.readWindows.first.start,
        ),
        lessThanOrEqualTo(const Duration(days: 30)),
      );
      expect(first.items.map((workout) => workout.sourceId), ['recent']);
      expect(second.items.map((workout) => workout.sourceId).toSet(), {
        'recent',
        'older',
      });
      expect(second.hasMore, isTrue);
    });

    test(
      'keeps a missing imported record hidden until explicit restore',
      () async {
        adapter.workouts = [makeWorkout('w1')];
        await importStore.markImported(
          profileId: profile.id,
          sourceId: 'w1',
          localActivityId: 'missing-local',
        );

        final result = await service.listImportable();

        expect(result, isEmpty);
        expect(
          await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
          isTrue,
        );

        final imported = (await service.listImported()).items.single;
        expect(imported.localActivity, isNull);
        await service.restoreMissingImport(imported);

        final restored = await service.listImportable();
        expect(restored.map((workout) => workout.sourceId), ['w1']);
      },
    );

    test('includes no-route workouts as non-importable candidates', () async {
      adapter.workouts = [
        makeWorkout('w1', hasRoute: false),
        makeWorkout('w2'),
      ];
      final result = await service.listImportable();
      expect(result, hasLength(2));
      expect(result.where((w) => w.hasRoute), hasLength(1));
      expect(result.where((w) => !w.hasRoute), hasLength(1));
    });

    test('exposes route consent denied count from adapter', () async {
      adapter.routeConsentDeniedCountValue = 2;
      adapter.workouts = [makeWorkout('w1', hasRoute: false)];

      await service.listImportable();

      expect(service.routeConsentDeniedCount, 2);
    });

    test(
      'clearDiscoveryCache drops cached candidates and consent count',
      () async {
        adapter.routeConsentDeniedCountValue = 2;
        adapter.workouts = [makeWorkout('w1', hasRoute: false)];
        await service.listImportable();
        expect(service.routeConsentDeniedCount, 2);

        await service.clearDiscoveryCache();

        expect(service.routeConsentDeniedCount, 0);
      },
    );

    test('returns empty list when no workouts from adapter', () async {
      adapter.workouts = [];
      expect(await service.listImportable(), isEmpty);
    });

    test('keeps connection flag when reading health data fails', () async {
      final settings = makeSyncSettings();
      await settings.setConnected(profile.id, true);
      adapter.readWorkoutsError = const AppException(
        AppErrorCode.healthReadFailed,
      );

      await expectLater(service.listImportable(), throwsA(isA<AppException>()));

      expect(await settings.isConnected(profile.id), isTrue);
    });
  });

  // ── I4: importWorkouts ────────────────────────────────────────────────────

  group('importWorkouts', () {
    test('persists exactly the selected route-bearing workouts', () async {
      adapter.workouts = [
        makeWorkout('w1'),
        makeWorkout('w2'),
        makeWorkout('w3'),
      ];
      await service.listImportable();

      final result = await service.importWorkouts(['w1', 'w2']);

      expect(result.imported, 2);
      expect(result.failed, 0);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w2'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w3'),
        isFalse,
      );

      final pending = await localActivities.listByUploadStatus({
        LocalActivityUploadStatus.pending,
      });
      expect(pending, hasLength(2));
    });

    test('derives a stable idempotency key from the source workout', () async {
      adapter.workouts = [makeWorkout('w1')];
      await service.listImportable();
      await service.importWorkouts(['w1']);

      final pending = await localActivities.listByUploadStatus({
        LocalActivityUploadStatus.pending,
      });
      expect(pending.single.idempotencyKey, startsWith('health_'));
      expect(pending.single.idempotencyKey, isNot(contains('w1')));
      expect(
        pending.single.effectiveIdempotencyKey,
        pending.single.idempotencyKey,
      );
      expect(pending.single.id, pending.single.idempotencyKey);
    });

    test('skips non-importable no-route workouts', () async {
      adapter.workouts = [makeWorkout('w1', hasRoute: false)];
      await service.listImportable();

      final result = await service.importWorkouts(['w1']);
      expect(result.imported, 0);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isFalse,
      );
    });

    test('skips no-route workouts even when they have calories', () async {
      adapter.workouts = [
        HealthWorkout(
          sourceId: 'w-cal',
          type: HealthWorkoutType.walk,
          startedAt: start,
          endedAt: end,
          route: const [],
          energyKilocalories: 210,
        ),
      ];
      await service.listImportable();

      final result = await service.importWorkouts(['w-cal']);
      expect(result.imported, 0);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w-cal'),
        isFalse,
      );
    });

    test('drain is called after successful imports', () async {
      adapter.workouts = [makeWorkout('w1')];
      await service.listImportable();
      uploadQueue.drainCount = 0;

      await service.importWorkouts(['w1']);
      await Future<void>.delayed(Duration.zero); // let unawaited drain fire
      expect(uploadQueue.drainCount, 1);
    });

    test(
      'unselected workouts are still importable on next listImportable',
      () async {
        adapter.workouts = [makeWorkout('w1'), makeWorkout('w2')];
        await service.listImportable();
        await service.importWorkouts(['w1']);

        final candidates = await service.listImportable();
        expect(candidates.map((w) => w.sourceId), contains('w2'));
        expect(candidates.map((w) => w.sourceId), isNot(contains('w1')));
      },
    );
  });

  // ── I5: importAll ─────────────────────────────────────────────────────────

  group('importAll', () {
    test('always discovers only the default range', () async {
      adapter.workoutPages = [
        [makeWorkout('wide')],
        [makeWorkout('recent')],
      ];
      await service.loadAvailable(range: const HealthImportRange.lastYear());

      final result = await service.importAll();

      expect(result.imported, 1);
      expect(adapter.readWindows, hasLength(2));
      expect(
        adapter.readWindows.last.end.difference(adapter.readWindows.last.start),
        lessThanOrEqualTo(const Duration(days: 30)),
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'recent'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'wide'),
        isFalse,
      );
    });

    test('imports all route-bearing candidates from listImportable', () async {
      adapter.workouts = [
        makeWorkout('w1'),
        makeWorkout('w2'),
        makeWorkout('w3', hasRoute: false),
      ];
      await service.listImportable();

      final result = await service.importAll();

      expect(result.imported, 2);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w2'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w3'),
        isFalse,
      );
    });

    test('loads candidates before importing when no preview was run', () async {
      adapter.workouts = [makeWorkout('w1'), makeWorkout('w2')];

      final result = await service.importAll();

      expect(result.imported, 2);
      expect(adapter.readWorkoutsCallCount, 1);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w2'),
        isTrue,
      );
    });

    test('returns zero when no importable workouts', () async {
      adapter.workouts = [];
      final result = await service.importAll();
      expect(result.imported, 0);
    });
  });

  group('autoSyncOnResume', () {
    test('does nothing while the profile setting is disabled', () async {
      adapter.workouts = [makeWorkout('w1')];

      final result = await service.autoSyncOnResume();

      expect(result, isNull);
      expect(adapter.currentAuthorizationStatusCallCount, 0);
      expect(adapter.readWorkoutsCallCount, 0);
    });

    test('does nothing when health authorization is unavailable', () async {
      await service.setAutoSyncOnResumeEnabled(true);
      adapter.authStatus = HealthAuthorizationStatus.denied;
      adapter.workouts = [makeWorkout('w1')];

      final result = await service.autoSyncOnResume();

      expect(result, isNull);
      expect(adapter.readWorkoutsCallCount, 0);
    });

    test('imports the bounded default range when enabled', () async {
      await service.setAutoSyncOnResumeEnabled(true);
      adapter.workouts = [makeWorkout('w1')];

      final result = await service.autoSyncOnResume();

      expect(result?.imported, 1);
      expect(adapter.readWindows, hasLength(1));
      expect(
        adapter.readWindows.single.end.difference(
          adapter.readWindows.single.start,
        ),
        lessThanOrEqualTo(const Duration(days: 30)),
      );
    });

    test(
      'does not overwrite the shared UI discovery cursor or pagination range',
      () async {
        await service.setAutoSyncOnResumeEnabled(true);
        final olderWorkout = HealthWorkout(
          sourceId: 'older-w1',
          type: HealthWorkoutType.run,
          startedAt: DateTime.utc(2025, 4, 15, 9),
          endedAt: DateTime.utc(2025, 4, 15, 10),
          route: [
            HealthRoutePoint(
              latitude: 38.0,
              longitude: -9.0,
              time: DateTime.utc(2025, 4, 15, 9),
            ),
            HealthRoutePoint(
              latitude: 38.01,
              longitude: -9.01,
              time: DateTime.utc(2025, 4, 15, 10),
            ),
          ],
        );
        adapter.workouts = [makeWorkout('recent-w1')];

        // UI loads first page of a 3-month range (hasMore == true).
        final firstPage = await service.loadAvailable(
          range: const HealthImportRange.last3Months(),
        );
        expect(firstPage.hasMore, isTrue);
        expect(firstPage.items.map((w) => w.sourceId), ['recent-w1']);

        // Background autoSyncOnResume runs while UI cursor is active.
        final autoResult = await service.autoSyncOnResume();
        expect(autoResult?.imported, 1);

        // Next UI page must still continue the 3-month cursor rather than
        // being reset to the 30-day default range.
        adapter.workouts = [olderWorkout];
        final secondPage = await service.loadMoreAvailable();
        expect(secondPage.items.map((w) => w.sourceId), [
          'recent-w1',
          'older-w1',
        ]);
        expect(secondPage.hasMore, isTrue);
      },
    );

    test(
      'enforces cooldown between resume runs and single-flight for concurrent calls',
      () async {
        var currentTime = DateTime.utc(2025, 6, 1, 11, 0);
        final timedService = HealthSyncService(
          adapter: adapter,
          importRepository: HealthImportRepository(store: importStore),
          localActivities: localActivities,
          uploadQueue: uploadQueue,
          gpxBuilder: const HealthWorkoutGpxBuilder(),
          syncSettings: makeSyncSettings(),
          diagnostics: const NoopDiagnosticsRecorder(),
          healthSyncEnabled: true,
          activeConnectionProfile: () async => profile,
          now: () => currentTime,
          autoSyncCooldown: const Duration(seconds: 60),
        );
        await timedService.setAutoSyncOnResumeEnabled(true);
        adapter.workouts = [makeWorkout('w1')];

        // Concurrent calls share one in-flight execution.
        final firstFuture = timedService.autoSyncOnResume();
        final secondFuture = timedService.autoSyncOnResume();
        final results = await Future.wait([firstFuture, secondFuture]);
        expect(results[0]?.imported, 1);
        expect(results[1]?.imported, 1);
        expect(adapter.readWorkoutsCallCount, 1);

        // Another call 30 seconds later is skipped by cooldown.
        currentTime = currentTime.add(const Duration(seconds: 30));
        adapter.workouts = [makeWorkout('w2')];
        final skipped = await timedService.autoSyncOnResume();
        expect(skipped, isNull);
        expect(adapter.readWorkoutsCallCount, 1);

        // After 60 seconds have elapsed, auto-sync runs again.
        currentTime = currentTime.add(const Duration(seconds: 30));
        final allowed = await timedService.autoSyncOnResume();
        expect(allowed?.imported, 1);
        expect(adapter.readWorkoutsCallCount, 2);
      },
    );

    test(
      'does not arm cooldown when autoSyncOnResume fails and allows immediate retry',
      () async {
        var currentTime = DateTime.utc(2025, 6, 1, 11, 0);
        final timedService = HealthSyncService(
          adapter: adapter,
          importRepository: HealthImportRepository(store: importStore),
          localActivities: localActivities,
          uploadQueue: uploadQueue,
          gpxBuilder: const HealthWorkoutGpxBuilder(),
          syncSettings: makeSyncSettings(),
          diagnostics: const NoopDiagnosticsRecorder(),
          healthSyncEnabled: true,
          activeConnectionProfile: () async => profile,
          now: () => currentTime,
          autoSyncCooldown: const Duration(seconds: 60),
        );
        await timedService.setAutoSyncOnResumeEnabled(true);
        adapter.readWorkoutsError = const AppException(
          AppErrorCode.healthReadFailed,
        );

        await expectLater(
          timedService.autoSyncOnResume(),
          throwsA(
            isA<AppException>().having(
              (error) => error.code,
              'code',
              AppErrorCode.healthReadFailed,
            ),
          ),
        );

        // Immediate retry (within 60s) must run instead of being suppressed by cooldown.
        adapter.readWorkoutsError = null;
        adapter.workouts = [makeWorkout('w-retry')];
        currentTime = currentTime.add(const Duration(seconds: 5));
        final retried = await timedService.autoSyncOnResume();
        expect(retried?.imported, 1);
        expect(adapter.readWorkoutsCallCount, 2);
      },
    );

    test('negative clock jump does not block autoSyncOnResume cooldown', () async {
      var currentTime = DateTime.utc(2025, 6, 1, 11, 0);
      final timedService = HealthSyncService(
        adapter: adapter,
        importRepository: HealthImportRepository(store: importStore),
        localActivities: localActivities,
        uploadQueue: uploadQueue,
        gpxBuilder: const HealthWorkoutGpxBuilder(),
        syncSettings: makeSyncSettings(),
        diagnostics: const NoopDiagnosticsRecorder(),
        healthSyncEnabled: true,
        activeConnectionProfile: () async => profile,
        now: () => currentTime,
        autoSyncCooldown: const Duration(seconds: 60),
      );
      await timedService.setAutoSyncOnResumeEnabled(true);
      adapter.workouts = [makeWorkout('w1')];

      final first = await timedService.autoSyncOnResume();
      expect(first?.imported, 1);

      // Clock moves backward by 10 minutes -> must not lock out auto-sync.
      currentTime = currentTime.subtract(const Duration(minutes: 10));
      adapter.workouts = [makeWorkout('w2')];
      final afterClockJump = await timedService.autoSyncOnResume();
      expect(afterClockJump?.imported, 1);
      expect(adapter.readWorkoutsCallCount, 2);
    });

    test('rejects a profile switch while authorization is in flight', () async {
      var activeProfile = const ConnectionProfile(
        id: 'profile-a',
        origin: origin,
        kind: ConnectionKind.selfHosted,
      );
      final scopedService = HealthSyncService(
        adapter: adapter,
        importRepository: HealthImportRepository(store: importStore),
        localActivities: localActivities,
        uploadQueue: uploadQueue,
        gpxBuilder: const HealthWorkoutGpxBuilder(),
        syncSettings: makeSyncSettings(),
        diagnostics: const NoopDiagnosticsRecorder(),
        healthSyncEnabled: true,
        activeConnectionProfile: () async => activeProfile,
        now: () => DateTime.utc(2025, 6, 1, 11),
      );
      await scopedService.setAutoSyncOnResumeEnabled(true);
      final authorization = Completer<HealthAuthorizationStatus>();
      adapter.currentAuthorizationStatusFuture = authorization.future;

      final result = scopedService.autoSyncOnResume();
      while (adapter.currentAuthorizationStatusCallCount == 0) {
        await pumpEventQueue();
      }
      activeProfile = const ConnectionProfile(
        id: 'profile-b',
        origin: origin,
        kind: ConnectionKind.selfHosted,
      );
      authorization.complete(HealthAuthorizationStatus.granted);

      await expectLater(
        result,
        throwsA(
          isA<AppException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.notAuthenticated,
          ),
        ),
      );
      expect(adapter.readWorkoutsCallCount, 0);
    });
  });

  group('connection ownership and coordination', () {
    test('guest mode cannot discover or import health data', () async {
      final guestService = HealthSyncService(
        adapter: adapter,
        importRepository: HealthImportRepository(store: importStore),
        localActivities: localActivities,
        uploadQueue: uploadQueue,
        gpxBuilder: const HealthWorkoutGpxBuilder(),
        syncSettings: makeSyncSettings(),
        diagnostics: const NoopDiagnosticsRecorder(),
        healthSyncEnabled: true,
        activeConnectionProfile: () async => null,
      );
      adapter.workouts = [makeWorkout('w1')];

      await expectLater(
        guestService.listImportable(),
        throwsA(
          isA<AppException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.notAuthenticated,
          ),
        ),
      );
      expect(adapter.readWorkoutsCallCount, 0);
    });

    test(
      'guest mode can still load SDK status and lastSyncAt without throwing',
      () async {
        final guestService = HealthSyncService(
          adapter: adapter,
          importRepository: HealthImportRepository(store: importStore),
          localActivities: localActivities,
          uploadQueue: uploadQueue,
          gpxBuilder: const HealthWorkoutGpxBuilder(),
          syncSettings: makeSyncSettings(),
          diagnostics: const NoopDiagnosticsRecorder(),
          healthSyncEnabled: true,
          activeConnectionProfile: () async => null,
        );

        expect(await guestService.status(), HealthSdkStatus.available);
        expect(await guestService.isAutoSyncOnResumeEnabled(), isFalse);
        expect(await guestService.lastSyncAt(), isNull);
        expect(
          await guestService.currentAuthorizationStatus(),
          HealthAuthorizationStatus.notDetermined,
        );
      },
    );

    test(
      'the same source workout remains independent across login profiles',
      () async {
        var activeProfile = const ConnectionProfile(
          id: 'profile-a',
          origin: 'https://same.example',
          kind: ConnectionKind.selfHosted,
        );
        final scopedService = HealthSyncService(
          adapter: adapter,
          importRepository: HealthImportRepository(store: importStore),
          localActivities: localActivities,
          uploadQueue: uploadQueue,
          gpxBuilder: const HealthWorkoutGpxBuilder(),
          syncSettings: makeSyncSettings(),
          diagnostics: const NoopDiagnosticsRecorder(),
          healthSyncEnabled: true,
          activeConnectionProfile: () async => activeProfile,
          now: () => DateTime.utc(2025, 6, 1, 11),
        );
        adapter.workouts = [makeWorkout('w1')];

        await scopedService.importAll();
        activeProfile = const ConnectionProfile(
          id: 'profile-b',
          origin: 'https://same.example',
          kind: ConnectionKind.selfHosted,
        );
        final candidates = await scopedService.listImportable();

        expect(candidates.map((workout) => workout.sourceId), contains('w1'));
        expect(
          await importStore.isImported(profileId: 'profile-a', sourceId: 'w1'),
          isTrue,
        );
        expect(
          await importStore.isImported(profileId: 'profile-b', sourceId: 'w1'),
          isFalse,
        );
      },
    );

    test('distinct concurrent selections are serialized, not merged', () async {
      adapter.workouts = [makeWorkout('w1'), makeWorkout('w2')];
      await service.listImportable();

      final results = await Future.wait([
        service.importWorkouts(['w1']),
        service.importWorkouts(['w2']),
      ]);

      expect(results.fold<int>(0, (sum, result) => sum + result.imported), 2);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isTrue,
      );
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w2'),
        isTrue,
      );
    });

    test('disconnect revokes access and clears active-origin state', () async {
      await service.requestAccess();
      await service.setAutoSyncOnResumeEnabled(true);
      adapter.workouts = [makeWorkout('w1')];
      await service.importAll();

      await service.disconnect();

      expect(adapter.revokePermissionsCallCount, 1);
      expect(await makeSyncSettings().isConnected(profile.id), isFalse);
      expect(await service.isAutoSyncOnResumeEnabled(), isFalse);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isFalse,
      );
    });
  });

  group('imported history', () {
    test('joins imported rows to local activity status', () async {
      adapter.workouts = [makeWorkout('w1')];
      await service.importAll();

      final page = await service.listImported();

      expect(page.items, hasLength(1));
      expect(page.items.single.sourceId, 'w1');
      expect(page.items.single.localActivity, isNotNull);
      expect(
        page.items.single.localActivity?.uploadStatus,
        LocalActivityUploadStatus.pending,
      );
    });

    test('restores only after the local activity is missing', () async {
      adapter.workouts = [makeWorkout('w1')];
      await service.importAll();
      final imported = (await service.listImported()).items.single;

      await expectLater(
        service.restoreMissingImport(imported),
        throwsA(
          isA<AppException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.healthImportFailed,
          ),
        ),
      );

      await localActivities.delete(imported.localActivityId);
      await service.restoreMissingImport(imported);
      expect(
        await importStore.isImported(profileId: profile.id, sourceId: 'w1'),
        isFalse,
      );
    });

    test('rejects restore after the active profile changes', () async {
      var activeProfile = const ConnectionProfile(
        id: 'profile-a',
        origin: origin,
        kind: ConnectionKind.selfHosted,
      );
      final scopedService = HealthSyncService(
        adapter: adapter,
        importRepository: HealthImportRepository(store: importStore),
        localActivities: localActivities,
        uploadQueue: uploadQueue,
        gpxBuilder: const HealthWorkoutGpxBuilder(),
        syncSettings: makeSyncSettings(),
        diagnostics: const NoopDiagnosticsRecorder(),
        healthSyncEnabled: true,
        activeConnectionProfile: () async => activeProfile,
        now: () => DateTime.utc(2025, 6, 1, 11),
      );
      adapter.workouts = [makeWorkout('w1')];
      await scopedService.importAll();
      final imported = (await scopedService.listImported()).items.single;
      await localActivities.delete(imported.localActivityId);

      activeProfile = const ConnectionProfile(
        id: 'profile-b',
        origin: origin,
        kind: ConnectionKind.selfHosted,
      );

      await expectLater(
        scopedService.restoreMissingImport(imported),
        throwsA(
          isA<AppException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.healthImportFailed,
          ),
        ),
      );
      expect(
        await importStore.isImported(profileId: 'profile-a', sourceId: 'w1'),
        isTrue,
      );
    });
  });

  group('overlap filtering (M1)', () {
    HealthWorkout workoutAt(
      String id, {
      required DateTime startedAt,
      required DateTime endedAt,
      HealthWorkoutType type = HealthWorkoutType.run,
      int pointCount = 2,
      double? distanceMeters,
    }) {
      final totalMs = endedAt.difference(startedAt).inMilliseconds;
      final stepMs = pointCount > 1 ? totalMs ~/ (pointCount - 1) : 0;
      return HealthWorkout(
        sourceId: id,
        type: type,
        startedAt: startedAt,
        endedAt: endedAt,
        distanceMeters: distanceMeters,
        route: [
          for (var i = 0; i < pointCount; i++)
            HealthRoutePoint(
              latitude: 38.0 + i * 0.001,
              longitude: -9.0 - i * 0.001,
              time: startedAt.add(Duration(milliseconds: i * stepMs)),
            ),
        ],
      );
    }

    Future<void> seedLocalActivity({
      required String id,
      required ActivityType type,
      required DateTime startedAt,
      required DateTime endedAt,
      String? profileId,
    }) async {
      await localActivities.upsert(
        LocalActivityRecord(
          id: id,
          activityType: type,
          startedAt: startedAt,
          endedAt: endedAt,
          elapsedDurationSeconds: endedAt.difference(startedAt).inSeconds,
          distanceMeters: 5000,
          pointCount: 10,
          gpxFileName: '$id.gpx',
          uploadStatus: LocalActivityUploadStatus.uploaded,
          createdAt: endedAt,
          updatedAt: endedAt,
          connectionOrigin: profileId == null ? null : origin,
          connectionProfileId: profileId,
        ),
      );
    }

    test(
      'marks >=60% local overlap and excludes it from autoSyncOnResume and import',
      () async {
        // Local run: 09:00 - 10:00 (60 min)
        await seedLocalActivity(
          id: 'local-run-1',
          type: ActivityType.run,
          startedAt: start,
          endedAt: end,
          profileId: profile.id,
        );
        // HC run overlapping 36 min / 60 min = 60% (09:24 - 10:24)
        final overlapping = workoutAt(
          'hc-overlap-60',
          startedAt: start.add(const Duration(minutes: 24)),
          endedAt: end.add(const Duration(minutes: 24)),
        );
        // HC run overlapping 35 min / 60 min = 58.3% (<60%, should be importable)
        final underThreshold = workoutAt(
          'hc-overlap-58',
          startedAt: start.add(const Duration(minutes: 25)),
          endedAt: end.add(const Duration(minutes: 25)),
        );
        // Different sport at identical time (ride vs run -> importable)
        final differentSport = workoutAt(
          'hc-cycling-same-time',
          startedAt: start,
          endedAt: end,
          type: HealthWorkoutType.ride,
        );

        adapter.workouts = [overlapping, underThreshold, differentSport];

        final page = await service.loadAvailable();
        expect(page.overlappingSourceIds, {'hc-overlap-60'});

        // Explicit importWorkouts excludes overlapping sourceId.
        final selected = await service.importWorkouts([
          'hc-overlap-60',
          'hc-cycling-same-time',
        ]);
        expect(selected.imported, 1);
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-overlap-60',
          ),
          isFalse,
        );
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-cycling-same-time',
          ),
          isTrue,
        );

        // autoSyncOnResume also excludes overlapping workout and imports the rest.
        await service.setAutoSyncOnResumeEnabled(true);
        adapter.authStatus = HealthAuthorizationStatus.granted;
        final auto = await service.autoSyncOnResume();
        expect(auto?.imported, 1);
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-overlap-58',
          ),
          isTrue,
        );
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-overlap-60',
          ),
          isFalse,
        );
      },
    );

    test(
      'marks shorter multi-origin HC duplicate and keeps fuller/longer selectable',
      () async {
        // Longer / fuller run: 09:00 - 10:00 (60 min, 10 points)
        final longer = workoutAt(
          'hc-watch-full',
          startedAt: start,
          endedAt: end,
          pointCount: 10,
          distanceMeters: 10000,
        );
        // Shorter duplicate of the same run: 09:05 - 09:55 (50 min, 5 points)
        final shorter = workoutAt(
          'hc-phone-short',
          startedAt: start.add(const Duration(minutes: 5)),
          endedAt: end.subtract(const Duration(minutes: 5)),
          pointCount: 5,
          distanceMeters: 8500,
        );

        adapter.workouts = [shorter, longer];

        final page = await service.loadAvailable();
        expect(page.overlappingSourceIds, {'hc-phone-short'});

        await service.setAutoSyncOnResumeEnabled(true);
        adapter.authStatus = HealthAuthorizationStatus.granted;
        final auto = await service.autoSyncOnResume();
        expect(auto?.imported, 1);
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-watch-full',
          ),
          isTrue,
        );
        expect(
          await importStore.isImported(
            profileId: profile.id,
            sourceId: 'hc-phone-short',
          ),
          isFalse,
        );
      },
    );

    test(
      'zero-duration overlap window matches within +-60s and excludes beyond 60s',
      () async {
        await seedLocalActivity(
          id: 'local-zero',
          type: ActivityType.run,
          startedAt: start,
          endedAt: start,
          profileId: profile.id,
        );

        final within60s = workoutAt(
          'hc-within-60s',
          startedAt: start.add(const Duration(seconds: 60)),
          endedAt: start.add(const Duration(seconds: 60)),
          distanceMeters: 1000,
        );
        final outside60s = workoutAt(
          'hc-outside-60s',
          startedAt: start.add(const Duration(seconds: 61)),
          endedAt: start.add(const Duration(seconds: 61)),
          distanceMeters: 1000,
        );

        adapter.workouts = [within60s, outside60s];
        final page = await service.loadAvailable();
        expect(page.overlappingSourceIds, {'hc-within-60s'});
      },
    );

    test('importAll excludes overlapping workouts', () async {
      await seedLocalActivity(
        id: 'local-run-all',
        type: ActivityType.run,
        startedAt: start,
        endedAt: end,
        profileId: profile.id,
      );
      final overlapping = workoutAt(
        'hc-overlap-all',
        startedAt: start,
        endedAt: end,
      );
      final fresh = workoutAt(
        'hc-fresh-all',
        startedAt: start.add(const Duration(hours: 3)),
        endedAt: end.add(const Duration(hours: 3)),
      );

      adapter.workouts = [overlapping, fresh];
      final result = await service.importAll();

      expect(result.imported, 1);
      expect(result.failed, 0);
      expect(
        await importStore.isImported(
          profileId: profile.id,
          sourceId: 'hc-fresh-all',
        ),
        isTrue,
      );
      expect(
        await importStore.isImported(
          profileId: profile.id,
          sourceId: 'hc-overlap-all',
        ),
        isFalse,
      );
    });

    test(
      'multi-origin tie-breaker is deterministic across points, metrics, sourceId, and input order',
      () async {
        // Equal duration: more route points wins.
        final morePoints = workoutAt(
          'z-more-points',
          startedAt: start,
          endedAt: end,
          pointCount: 6,
          distanceMeters: 5000,
        );
        final fewerPoints = workoutAt(
          'a-fewer-points',
          startedAt: start,
          endedAt: end,
          pointCount: 3,
          distanceMeters: 5000,
        );

        // Equal duration & route points: richer metrics wins.
        final t2Start = start.add(const Duration(hours: 3));
        final t2End = end.add(const Duration(hours: 3));
        final richerMetrics = HealthWorkout(
          sourceId: 'z-richer-metrics',
          type: HealthWorkoutType.run,
          startedAt: t2Start,
          endedAt: t2End,
          distanceMeters: 5000,
          energyKilocalories: 400,
          stepsCount: 6000,
          route: [
            HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: t2Start),
            HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: t2End),
          ],
        );
        final leanerMetrics = HealthWorkout(
          sourceId: 'a-leaner-metrics',
          type: HealthWorkoutType.run,
          startedAt: t2Start,
          endedAt: t2End,
          distanceMeters: 5000,
          route: [
            HealthRoutePoint(latitude: 38.0, longitude: -9.0, time: t2Start),
            HealthRoutePoint(latitude: 38.01, longitude: -9.01, time: t2End),
          ],
        );

        // Equal duration, route points, and metrics: lexicographically smaller sourceId wins.
        final t3Start = start.add(const Duration(hours: 6));
        final t3End = end.add(const Duration(hours: 6));
        final idA = workoutAt(
          'hc-id-a',
          startedAt: t3Start,
          endedAt: t3End,
          pointCount: 2,
          distanceMeters: 3000,
        );
        final idB = workoutAt(
          'hc-id-b',
          startedAt: t3Start,
          endedAt: t3End,
          pointCount: 2,
          distanceMeters: 3000,
        );

        final forward = [
          fewerPoints,
          morePoints,
          leanerMetrics,
          richerMetrics,
          idB,
          idA,
        ];
        adapter.workouts = forward;
        final pageForward = await service.loadAvailable();
        expect(
          pageForward.overlappingSourceIds,
          {'a-fewer-points', 'a-leaner-metrics', 'hc-id-b'},
        );

        adapter.workouts = forward.reversed.toList();
        final pageReversed = await service.loadAvailable();
        expect(
          pageReversed.overlappingSourceIds,
          pageForward.overlappingSourceIds,
        );
      },
    );

    test(
      'marks second HC source overlapping a previously imported workout',
      () async {
        final primary = workoutAt(
          'hc-garmin-1',
          startedAt: start,
          endedAt: end,
          pointCount: 5,
          distanceMeters: 10000,
        );
        final secondary = workoutAt(
          'hc-fitbit-1',
          startedAt: start.add(const Duration(minutes: 2)),
          endedAt: end.subtract(const Duration(minutes: 2)),
          pointCount: 4,
          distanceMeters: 9800,
        );

        adapter.workouts = [primary];
        await service.loadAvailable();
        final imported = await service.importWorkouts(['hc-garmin-1']);
        expect(imported.imported, 1);

        // Now both appear from HC: primary is filtered as imported, and secondary
        // overlaps the local activity created by the earlier import.
        adapter.workouts = [primary, secondary];
        final page = await service.loadAvailable();
        expect(page.items.map((w) => w.sourceId), ['hc-fitbit-1']);
        expect(page.overlappingSourceIds, {'hc-fitbit-1'});
      },
    );
  });
}
