import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:strivara/features/health/models/health_sdk_status.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/health_package_platform_adapter.dart';
import 'package:strivara/features/health/services/health_platform_adapter.dart';
import 'package:strivara/features/health/services/health_settings_client.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/models/health_workout.dart';
import 'package:health/health.dart';

import '../../../helpers/fake_preferences_store.dart';

// These tests verify the adapter contract using the
// UnsupportedHealthPlatformAdapter and the HealthWorkoutType mapping logic.
// The concrete HealthPackagePlatformAdapter can only be exercised in
// integration tests with a real native platform.

void main() {
  group('HealthPackagePlatformAdapter authorization status', () {
    test('maps hasPermissions=true to granted', () async {
      final adapter = HealthPackagePlatformAdapter(
        health: _FakeHealth(hasPermissionsResult: true),
      );

      expect(
        await adapter.currentAuthorizationStatus(),
        HealthAuthorizationStatus.granted,
      );
    });

    test(
      'getAccessDetails uses Android granted permissions set when available',
      () async {
        final health = _FakeHealth(hasPermissionsResult: false);
        final settings = _FakeHealthSettingsClient(
          grantedPermissions: {
            'android.permission.health.READ_EXERCISE',
            'android.permission.health.READ_EXERCISE_ROUTES',
            'android.permission.health.WRITE_EXERCISE',
            'android.permission.health.WRITE_EXERCISE_ROUTE',
            'android.permission.health.READ_HEART_RATE',
            'android.permission.health.READ_ACTIVE_CALORIES_BURNED',
            'android.permission.health.READ_STEPS',
          },
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          healthSettingsClient: settings,
          targetPlatform: () => TargetPlatform.android,
        );

        final details = await adapter.getAccessDetails();

        expect(details.canInspectIndividualPermissions, isTrue);
        expect(details.workouts, HealthDataAccessStatus.allowed);
        expect(details.workoutRoutes, HealthDataAccessStatus.allowed);
        expect(details.heartRate, HealthDataAccessStatus.allowed);
        expect(details.distance, HealthDataAccessStatus.needsAttention);
        expect(details.calories, HealthDataAccessStatus.allowed);
        expect(details.steps, HealthDataAccessStatus.allowed);
        expect(details.writeWorkouts, HealthDataAccessStatus.allowed);
        expect(details.writeWorkoutRoutes, HealthDataAccessStatus.allowed);
        // Native channel succeeded — should not fall back to plugin configure.
        expect(health.configureCallCount, 0);
      },
    );

    test(
      'getAccessDetails treats empty granted set as revoked without falling back',
      () async {
        final health = _FakeHealth(hasPermissionsResult: true);
        final settings = _FakeHealthSettingsClient(grantedPermissions: const {});
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          healthSettingsClient: settings,
          targetPlatform: () => TargetPlatform.android,
        );

        final details = await adapter.getAccessDetails();

        expect(details.canInspectIndividualPermissions, isTrue);
        expect(details.workouts, HealthDataAccessStatus.needsAttention);
        expect(details.workoutRoutes, HealthDataAccessStatus.needsAttention);
        expect(details.heartRate, HealthDataAccessStatus.needsAttention);
        expect(details.distance, HealthDataAccessStatus.needsAttention);
        expect(details.calories, HealthDataAccessStatus.needsAttention);
        expect(details.steps, HealthDataAccessStatus.needsAttention);
        expect(details.writeWorkouts, HealthDataAccessStatus.needsAttention);
        expect(details.writeWorkoutRoutes, HealthDataAccessStatus.needsAttention);
        expect(details.hasItemsNeedingAttention, isTrue);
        expect(health.configureCallCount, 0);
      },
    );

    test(
      'getAccessDetails returns systemManaged on iOS without querying Android channel',
      () async {
        final health = _FakeHealth(hasPermissionsResult: true);
        final settings = _FakeHealthSettingsClient(
          grantedPermissions: {'android.permission.health.READ_EXERCISE'},
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          healthSettingsClient: settings,
          targetPlatform: () => TargetPlatform.iOS,
        );

        final details = await adapter.getAccessDetails();

        expect(details.canInspectIndividualPermissions, isFalse);
        expect(settings.getGrantedPermissionsCallCount, 0);
        expect(health.configureCallCount, 0);
      },
    );

    test(
      'getAccessDetails falls back to plugin hasPermissions with OR calories and write checks when native channel returns null',
      () async {
        final health = _FakeHealth(
          hasPermissionsResult: false,
          hasPermissionsHandler: (types, permissions) {
            final type = types.single;
            final access = permissions?.single;
            if (type == HealthDataType.TOTAL_CALORIES_BURNED &&
                access == HealthDataAccess.READ) {
              return true;
            }
            if (type == HealthDataType.WORKOUT &&
                access == HealthDataAccess.WRITE) {
              return true;
            }
            if (type == HealthDataType.WORKOUT_ROUTE &&
                access == HealthDataAccess.WRITE) {
              return false;
            }
            if (access == HealthDataAccess.READ &&
                type != HealthDataType.ACTIVE_ENERGY_BURNED) {
              return true;
            }
            return false;
          },
        );
        final settings = _FakeHealthSettingsClient(grantedPermissions: null);
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          healthSettingsClient: settings,
          targetPlatform: () => TargetPlatform.android,
        );

        final details = await adapter.getAccessDetails();

        expect(details.canInspectIndividualPermissions, isTrue);
        expect(details.workouts, HealthDataAccessStatus.allowed);
        expect(details.workoutRoutes, HealthDataAccessStatus.allowed);
        expect(details.heartRate, HealthDataAccessStatus.allowed);
        expect(details.distance, HealthDataAccessStatus.allowed);
        // ACTIVE_ENERGY_BURNED=false, TOTAL_CALORIES_BURNED=true -> OR => allowed.
        expect(details.calories, HealthDataAccessStatus.allowed);
        expect(details.steps, HealthDataAccessStatus.allowed);
        expect(details.writeWorkouts, HealthDataAccessStatus.allowed);
        expect(details.writeWorkoutRoutes, HealthDataAccessStatus.needsAttention);
        expect(details.hasItemsNeedingAttention, isTrue);
        expect(health.configureCallCount, 1);
      },
    );

    test('maps hasPermissions=false to denied', () async {
      final adapter = HealthPackagePlatformAdapter(
        health: _FakeHealth(hasPermissionsResult: false),
      );

      expect(
        await adapter.currentAuthorizationStatus(),
        HealthAuthorizationStatus.denied,
      );
    });

    test('maps hasPermissions=null to notDetermined', () async {
      final adapter = HealthPackagePlatformAdapter(
        health: _FakeHealth(hasPermissionsResult: null),
      );

      expect(
        await adapter.currentAuthorizationStatus(),
        HealthAuthorizationStatus.notDetermined,
      );
    });

    test('configures the plugin once before reading permissions', () async {
      final health = _FakeHealth(hasPermissionsResult: true);
      final adapter = HealthPackagePlatformAdapter(health: health);

      await adapter.currentAuthorizationStatus();
      await adapter.currentAuthorizationStatus();

      expect(health.configureCallCount, 1);
    });

    test('checks every data type read by the Android workout reader', () async {
      final health = _FakeHealth(hasPermissionsResult: true);
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
      );

      await adapter.currentAuthorizationStatus();

      expect(health.lastHasPermissionTypes, [
        HealthDataType.WORKOUT,
        HealthDataType.WORKOUT_ROUTE,
        HealthDataType.HEART_RATE,
        HealthDataType.DISTANCE_DELTA,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.TOTAL_CALORIES_BURNED,
        HealthDataType.STEPS,
      ]);
      expect(
        health.lastHasPermissionAccess,
        List.filled(7, HealthDataAccess.READ),
      );
    });

    test(
      'requests Android read types plus write types for recording stop',
      () async {
        final health = _FakeHealth(
          hasPermissionsResult: true,
          requestAuthorizationResult: true,
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
        );

        final result = await adapter.requestAuthorization();

        expect(result, HealthAuthorizationStatus.granted);
        expect(health.lastRequestAuthorizationTypes, [
          HealthDataType.WORKOUT,
          HealthDataType.WORKOUT_ROUTE,
          HealthDataType.HEART_RATE,
          HealthDataType.DISTANCE_DELTA,
          HealthDataType.ACTIVE_ENERGY_BURNED,
          HealthDataType.TOTAL_CALORIES_BURNED,
          HealthDataType.STEPS,
          HealthDataType.WORKOUT,
          HealthDataType.WORKOUT_ROUTE,
          HealthDataType.HEART_RATE,
          HealthDataType.DISTANCE_DELTA,
          HealthDataType.ACTIVE_ENERGY_BURNED,
          HealthDataType.TOTAL_CALORIES_BURNED,
          HealthDataType.STEPS,
          HealthDataType.SPEED,
        ]);
        expect(health.lastRequestAuthorizationAccess, [
          ...List.filled(7, HealthDataAccess.READ),
          ...List.filled(8, HealthDataAccess.WRITE),
        ]);
      },
    );

    test('requests iOS workout plus session calorie/step types', () async {
      final health = _FakeHealth(
        hasPermissionsResult: true,
        requestAuthorizationResult: true,
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.iOS,
      );

      await adapter.requestAuthorization();

      expect(health.lastRequestAuthorizationTypes, [
        HealthDataType.WORKOUT,
        HealthDataType.WORKOUT_ROUTE,
        HealthDataType.HEART_RATE,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.TOTAL_CALORIES_BURNED,
        HealthDataType.STEPS,
        HealthDataType.WORKOUT,
        HealthDataType.WORKOUT_ROUTE,
        HealthDataType.HEART_RATE,
        HealthDataType.DISTANCE_DELTA,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.TOTAL_CALORIES_BURNED,
        HealthDataType.STEPS,
        HealthDataType.SPEED,
      ]);
    });

    test('does not accept a partial Android grant callback', () async {
      final health = _FakeHealth(
        hasPermissionsResult: false,
        requestAuthorizationResult: true,
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(
        await adapter.requestAuthorization(),
        HealthAuthorizationStatus.denied,
      );
    });
  });

  group('HealthPackagePlatformAdapter — via UnsupportedAdapter contract', () {
    // Verify the adapter interface contract is satisfied
    const adapter = UnsupportedHealthPlatformAdapter();

    test('getSdkStatus completes without throwing', () async {
      final status = await adapter.getSdkStatus();
      expect(status, isA<HealthSdkStatus>());
    });

    test('requestAuthorization completes without throwing', () async {
      final result = await adapter.requestAuthorization();
      expect(result, isA<HealthAuthorizationStatus>());
    });

    test('readWorkouts returns a list', () async {
      final workouts = await adapter.readWorkouts(
        start: DateTime.utc(2025, 6, 1),
        end: DateTime.utc(2025, 6, 2),
      );
      expect(workouts, isA<List<HealthWorkout>>());
    });
  });

  group('HealthWorkoutType mapping — platform value round-trip', () {
    test('RUNNING maps to run -> ActivityType.run', () {
      final type = HealthWorkoutType.fromPlatformValue('RUNNING');
      expect(type.toActivityType(), ActivityType.run);
    });

    test('CYCLING maps to ride -> ActivityType.ride', () {
      final type = HealthWorkoutType.fromPlatformValue('CYCLING');
      expect(type.toActivityType(), ActivityType.ride);
    });

    test('WALKING maps to walk -> ActivityType.walk', () {
      final type = HealthWorkoutType.fromPlatformValue('WALKING');
      expect(type.toActivityType(), ActivityType.walk);
    });

    test('HIKING maps to hike -> ActivityType.hike', () {
      final type = HealthWorkoutType.fromPlatformValue('HIKING');
      expect(type.toActivityType(), ActivityType.hike);
    });

    test('unknown type maps to other -> ActivityType.other', () {
      final type = HealthWorkoutType.fromPlatformValue('UNKNOWN_SPORT');
      expect(type, HealthWorkoutType.other);
      expect(type.toActivityType(), ActivityType.other);
    });
  });

  group('HealthPackagePlatformAdapter route metadata', () {
    final start = DateTime.utc(2026, 7, 1, 9);
    final end = DateTime.utc(2026, 7, 1, 10);

    test('uses metadata workout UUID to attach the route', () async {
      final health = _FakeHealth(
        hasPermissionsResult: true,
        dataByType: {
          HealthDataType.WORKOUT: [_workoutPoint(start: start, end: end)],
          HealthDataType.WORKOUT_ROUTE: [
            _routePoint(
              start: start,
              end: end,
              metadata: const {'workout_uuid': 'workout-1'},
              locations: [
                WorkoutRouteLocation(
                  latitude: 41.1,
                  longitude: -8.6,
                  timestamp: start,
                ),
              ],
            ),
          ],
        },
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
      );

      final workouts = await adapter.readWorkouts(start: start, end: end);

      expect(workouts, hasLength(1));
      expect(workouts.single.route, hasLength(1));
      expect(workouts.single.route.single.latitude, 41.1);
      expect(adapter.routeConsentDeniedCount, 0);
    });

    test('counts explicit consent metadata on an empty route', () async {
      final health = _FakeHealth(
        hasPermissionsResult: true,
        dataByType: {
          HealthDataType.WORKOUT: [_workoutPoint(start: start, end: end)],
          HealthDataType.WORKOUT_ROUTE: [
            _routePoint(
              start: start,
              end: end,
              metadata: const {
                'workout_uuid': 'workout-1',
                'route_requires_consent': true,
              },
            ),
          ],
        },
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
      );

      final workouts = await adapter.readWorkouts(start: start, end: end);

      expect(workouts.single.route, isEmpty);
      expect(adapter.routeConsentDeniedCount, 1);
    });
  });

  group('HealthPackagePlatformAdapter — Health Connect history window', () {
    final now = DateTime.utc(2026, 7, 17, 12);
    final cutoff = now.subtract(const Duration(days: 30));
    final safeRecentStart = cutoff.add(const Duration(minutes: 5));

    _FakeHealth fakeWith({
      required DateTime workoutStart,
      bool historyAvailable = false,
      bool historyAuthorized = false,
      bool requestHistoryResult = false,
    }) {
      return _FakeHealth(
        hasPermissionsResult: true,
        historyAvailable: historyAvailable,
        historyAuthorized: historyAuthorized,
        requestHistoryResult: requestHistoryResult,
        dataByType: {
          HealthDataType.WORKOUT: [
            _workoutPoint(
              start: workoutStart,
              end: workoutStart.add(const Duration(hours: 1)),
            ),
          ],
        },
      );
    }

    test('recent window reads as-is without touching history', () async {
      final requestedStart = now.subtract(const Duration(days: 10));
      final health = fakeWith(workoutStart: requestedStart);
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
        now: () => now,
      );

      final workouts = await adapter.readWorkouts(
        start: requestedStart,
        end: now,
      );

      expect(workouts, hasLength(1));
      expect(health.lastWorkoutReadStart, requestedStart);
      expect(health.historyAvailableCallCount, 0);
      expect(health.requestHistoryCallCount, 0);
    });

    test(
      'historical window reads full range when already authorized',
      () async {
        final requestedStart = now.subtract(const Duration(days: 90));
        final health = fakeWith(
          workoutStart: requestedStart,
          historyAvailable: true,
          historyAuthorized: true,
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => now,
        );

        final workouts = await adapter.readWorkouts(
          start: requestedStart,
          end: now,
        );

        expect(workouts, hasLength(1));
        expect(health.lastWorkoutReadStart, requestedStart);
        expect(health.requestHistoryCallCount, 0);
      },
    );

    test('historical window requests history and reads full range when '
        'granted', () async {
      final requestedStart = now.subtract(const Duration(days: 90));
      final health = fakeWith(
        workoutStart: requestedStart,
        historyAvailable: true,
        requestHistoryResult: true,
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
        now: () => now,
      );

      final workouts = await adapter.readWorkouts(
        start: requestedStart,
        end: now,
      );

      expect(workouts, hasLength(1));
      expect(health.requestHistoryCallCount, 1);
      expect(health.lastWorkoutReadStart, requestedStart);
    });

    test(
      'clamps to the recent window when history is declined (no throw)',
      () async {
        final requestedStart = now.subtract(const Duration(days: 90));
        final health = fakeWith(
          workoutStart: now.subtract(const Duration(days: 10)),
          historyAvailable: true,
          requestHistoryResult: false,
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => now,
        );

        final workouts = await adapter.readWorkouts(
          start: requestedStart,
          end: now,
        );

        expect(workouts, hasLength(1));
        expect(health.requestHistoryCallCount, 1);
        expect(health.lastWorkoutReadStart, safeRecentStart);
      },
    );

    test('reads full range when the history feature is unavailable', () async {
      final requestedStart = now.subtract(const Duration(days: 90));
      final health = fakeWith(workoutStart: requestedStart);
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.android,
        now: () => now,
      );

      final workouts = await adapter.readWorkouts(
        start: requestedStart,
        end: now,
      );

      expect(workouts, hasLength(1));
      expect(health.lastWorkoutReadStart, requestedStart);
      expect(health.requestHistoryCallCount, 0);
    });

    test(
      'older-than-window page skips the read when history is declined',
      () async {
        final requestedStart = now.subtract(const Duration(days: 90));
        final pageEnd = now.subtract(const Duration(days: 40));
        final health = fakeWith(
          workoutStart: requestedStart,
          historyAvailable: true,
          requestHistoryResult: false,
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => now,
        );

        final workouts = await adapter.readWorkouts(
          start: requestedStart,
          end: pageEnd,
        );

        expect(workouts, isEmpty);
        expect(health.lastWorkoutReadStart, isNull);
      },
    );

    test('non-Android platforms ignore the 30-day window', () async {
      final requestedStart = now.subtract(const Duration(days: 365));
      final health = fakeWith(
        workoutStart: requestedStart,
        historyAvailable: true,
      );
      final adapter = HealthPackagePlatformAdapter(
        health: health,
        targetPlatform: () => TargetPlatform.iOS,
        now: () => now,
      );

      final workouts = await adapter.readWorkouts(
        start: requestedStart,
        end: now,
      );

      expect(workouts, hasLength(1));
      expect(health.lastWorkoutReadStart, requestedStart);
      expect(health.historyAvailableCallCount, 0);
      expect(health.requestHistoryCallCount, 0);
    });
  });

  group('healthRouteMatchesWorkout', () {
    final workoutStart = DateTime.utc(2025, 6, 1, 9, 0);
    final workoutEnd = DateTime.utc(2025, 6, 1, 10, 0);

    test('matches by UUID when the route carries the workout UUID', () {
      expect(
        healthRouteMatchesWorkout(
          routeWorkoutUuid: 'w1',
          routeStart: DateTime.utc(2030), // time ignored when UUID present
          routeEnd: DateTime.utc(2030),
          workoutUuid: 'w1',
          workoutStart: workoutStart,
          workoutEnd: workoutEnd,
        ),
        isTrue,
      );
    });

    test('rejects a different UUID even if the times overlap', () {
      expect(
        healthRouteMatchesWorkout(
          routeWorkoutUuid: 'other',
          routeStart: workoutStart,
          routeEnd: workoutEnd,
          workoutUuid: 'w1',
          workoutStart: workoutStart,
          workoutEnd: workoutEnd,
        ),
        isFalse,
      );
    });

    test('matches by time overlap when UUID is absent (iOS)', () {
      expect(
        healthRouteMatchesWorkout(
          routeWorkoutUuid: null,
          routeStart: DateTime.utc(2025, 6, 1, 9, 5),
          routeEnd: DateTime.utc(2025, 6, 1, 9, 55),
          workoutUuid: 'w1',
          workoutStart: workoutStart,
          workoutEnd: workoutEnd,
        ),
        isTrue,
      );
    });

    test('does not match a route well outside the workout window', () {
      expect(
        healthRouteMatchesWorkout(
          routeWorkoutUuid: null,
          routeStart: DateTime.utc(2025, 6, 1, 12, 0),
          routeEnd: DateTime.utc(2025, 6, 1, 13, 0),
          workoutUuid: 'w1',
          workoutStart: workoutStart,
          workoutEnd: workoutEnd,
        ),
        isFalse,
      );
    });

    test('tolerates a small clock skew at the window edge', () {
      // Route ends 30s before the workout starts — within the 60s tolerance.
      expect(
        healthRouteMatchesWorkout(
          routeWorkoutUuid: null,
          routeStart: DateTime.utc(2025, 6, 1, 8, 58, 30),
          routeEnd: DateTime.utc(2025, 6, 1, 8, 59, 30),
          workoutUuid: 'w1',
          workoutStart: workoutStart,
          workoutEnd: workoutEnd,
        ),
        isTrue,
      );
    });
  });

  test('Android session metrics use native aggregate values and origins', () async {
    final health = _FakeHealth(
      hasPermissionsResult: true,
      aggregateDataByType: {
        HealthDataType.ACTIVE_ENERGY_BURNED: [
          _aggregatePoint(
            type: HealthDataType.ACTIVE_ENERGY_BURNED,
            value: 321,
            unit: HealthDataUnit.KILOCALORIE,
            sourceName: 'watch.app',
          ),
        ],
        HealthDataType.STEPS: [
          _aggregatePoint(
            type: HealthDataType.STEPS,
            value: 7130,
            unit: HealthDataUnit.COUNT,
            sourceName: 'fit.app',
          ),
        ],
      },
    );
    final adapter = HealthPackagePlatformAdapter(
      health: health,
      targetPlatform: () => TargetPlatform.android,
    );

    final result = await adapter.readSessionMetrics(
      start: DateTime.utc(2025, 6, 1, 9),
      end: DateTime.utc(2025, 6, 1, 10),
    );

    expect(result.energyKilocalories, 321);
    expect(result.energyIsTotal, isFalse);
    expect(result.stepsCount, 7130);
    expect(result.energySource, 'hc_active_aggregate');
    expect(result.dataOrigins, ['fit.app', 'watch.app']);
  });

  test('deduplicates multi-origin health samples prioritizing dedicated fitness sources', () async {
    final start = DateTime.utc(2025, 6, 1, 9);
    final end = DateTime.utc(2025, 6, 1, 10);
    final health = _FakeHealth(
      hasPermissionsResult: true,
      dataByType: {
        HealthDataType.WORKOUT: [
          _workoutPoint(start: start, end: end),
        ],
        HealthDataType.TOTAL_CALORIES_BURNED: [
          HealthDataPoint(
            uuid: 'cal-google-fit',
            value: NumericHealthValue(numericValue: 560),
            type: HealthDataType.TOTAL_CALORIES_BURNED,
            unit: HealthDataUnit.KILOCALORIE,
            dateFrom: start,
            dateTo: end,
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: '',
            sourceId: 'com.google.android.apps.fitness',
            sourceName: 'Google Fit',
          ),
          HealthDataPoint(
            uuid: 'cal-phone-pedometer',
            value: NumericHealthValue(numericValue: 468),
            type: HealthDataType.TOTAL_CALORIES_BURNED,
            unit: HealthDataUnit.KILOCALORIE,
            dateFrom: start,
            dateTo: end,
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: '',
            sourceId: 'com.phone.pedometer',
            sourceName: 'Phone Pedometer',
          ),
        ],
      },
      aggregateDataByType: {
        HealthDataType.TOTAL_CALORIES_BURNED: [
          _aggregatePoint(
            type: HealthDataType.TOTAL_CALORIES_BURNED,
            value: 1028,
            unit: HealthDataUnit.KILOCALORIE,
            sourceName: 'Google Fit, Phone Pedometer',
          ),
        ],
      },
    );

    final adapter = HealthPackagePlatformAdapter(
      health: health,
      targetPlatform: () => TargetPlatform.android,
    );

    final workouts = await adapter.readWorkouts(
      start: start,
      end: end,
    );

    expect(workouts.length, 1);
    expect(workouts.first.energyKilocalories, 560);
  });

  group('HealthPackagePlatformAdapter own-origin echo protection (C1)', () {
    final start = DateTime.utc(2026, 7, 1, 9);
    final end = DateTime.utc(2026, 7, 1, 10);

    test(
      'filters out own packageName (case-insensitive) and known written provenance UUIDs while keeping third-party workouts',
      () async {
        final provenance = HealthWriteProvenanceRepository(
          preferences: FakePreferencesStore(),
        );
        await provenance.markWritten(
          localActivityId: 'local-42',
          platformUuid: 'written-uuid-1',
        );

        final health = _FakeHealth(
          hasPermissionsResult: true,
          dataByType: {
            HealthDataType.WORKOUT: [
              _workoutPoint(
                uuid: 'own-pkg-workout',
                sourceName: 'COM.AICON.STRIVARA',
                start: start,
                end: end,
              ),
              _workoutPoint(
                uuid: 'written-uuid-1',
                sourceName: 'com.other.retagged',
                start: start,
                end: end,
              ),
              _workoutPoint(
                uuid: 'google-fit-workout',
                sourceName: 'com.google.android.apps.fitness',
                start: start,
                end: end,
              ),
            ],
          },
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => end,
          resolveOwnPackageName: () async => 'com.aicon.strivara',
          writeProvenance: provenance,
        );

        final workouts = await adapter.readWorkouts(start: start, end: end);

        expect(workouts.map((w) => w.sourceId).toList(), [
          'google-fit-workout',
        ]);
      },
    );

    test(
      'filters own echo workout matched by sourceId (iOS bundle ID) and legacy health_write_uuid_* keys',
      () async {
        final start = DateTime.utc(2026, 7, 1, 9);
        final end = DateTime.utc(2026, 7, 1, 10);
        final prefs = FakePreferencesStore();
        // Simulate a pre-update provenance entry (forward key only, no reverse index).
        await prefs.write(
          key: 'health_write_uuid_legacy-local-1',
          value: 'legacy-written-uuid',
        );
        final provenance = HealthWriteProvenanceRepository(preferences: prefs);

        final health = _FakeHealth(
          hasPermissionsResult: true,
          dataByType: {
            HealthDataType.WORKOUT: [
              _workoutPoint(
                uuid: 'ios-bundle-echo',
                sourceName: 'Strivara',
                sourceId: 'com.aicon.strivara',
                start: start,
                end: end,
              ),
              _workoutPoint(
                uuid: 'legacy-written-uuid',
                sourceName: 'com.other.retagged',
                sourceId: 'com.other.retagged',
                start: start,
                end: end,
              ),
              _workoutPoint(
                uuid: 'external-workout',
                sourceName: 'Garmin Connect',
                sourceId: 'com.garmin.connect.mobile',
                start: start,
                end: end,
              ),
            ],
          },
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.iOS,
          now: () => end,
          resolveOwnPackageName: () async => 'com.aicon.strivara',
          writeProvenance: provenance,
        );

        final workouts = await adapter.readWorkouts(start: start, end: end);

        expect(workouts.map((w) => w.sourceId).toList(), ['external-workout']);
        // Reverse index was lazily backfilled.
        expect(
          await provenance.isWrittenPlatformUuid('legacy-written-uuid'),
          isTrue,
        );
      },
    );

    test(
      'does not permanently cache null when resolveOwnPackageName fails transiently',
      () async {
        final start = DateTime.utc(2026, 7, 1, 9);
        final end = DateTime.utc(2026, 7, 1, 10);
        var resolveCalls = 0;

        final health = _FakeHealth(
          hasPermissionsResult: true,
          dataByType: {
            HealthDataType.WORKOUT: [
              _workoutPoint(
                uuid: 'own-workout',
                sourceName: 'com.aicon.strivara',
                start: start,
                end: end,
              ),
              _workoutPoint(
                uuid: 'fit-workout',
                sourceName: 'com.google.android.apps.fitness',
                start: start,
                end: end,
              ),
            ],
          },
        );
        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => end,
          resolveOwnPackageName: () async {
            resolveCalls++;
            if (resolveCalls == 1) {
              throw StateError('plugin not ready');
            }
            return 'com.aicon.strivara';
          },
        );

        // First call fails to resolve package name -> returns both workouts.
        final first = await adapter.readWorkouts(start: start, end: end);
        expect(first.map((w) => w.sourceId), ['own-workout', 'fit-workout']);

        // Second call retries package name resolution -> succeeds and filters echo.
        final second = await adapter.readWorkouts(start: start, end: end);
        expect(second.map((w) => w.sourceId), ['fit-workout']);

        // Third call uses cached valid package name without re-invoking resolver.
        final third = await adapter.readWorkouts(start: start, end: end);
        expect(third.map((w) => w.sourceId), ['fit-workout']);
        expect(resolveCalls, 2);
      },
    );
  });

  group('HealthPackagePlatformAdapter multi-origin TOTAL_CALORIES_BURNED (H4)', () {
    test(
      'does not add BMR a second time when multi-origin deduplication falls back to TOTAL_CALORIES_BURNED',
      () async {
        final start = DateTime.utc(2026, 7, 1, 9);
        final end = DateTime.utc(2026, 7, 1, 10);

        final health = _FakeHealth(
          hasPermissionsResult: true,
          dataByType: {
            HealthDataType.WORKOUT: [
              _workoutPoint(
                uuid: 'multi-origin-total',
                sourceName: 'com.google.android.apps.fitness',
                start: start,
                end: end,
              ),
            ],
            HealthDataType.ACTIVE_ENERGY_BURNED: const [],
            HealthDataType.TOTAL_CALORIES_BURNED: [
              HealthDataPoint(
                uuid: 'total-garmin',
                value: NumericHealthValue(numericValue: 500),
                type: HealthDataType.TOTAL_CALORIES_BURNED,
                unit: HealthDataUnit.KILOCALORIE,
                dateFrom: start,
                dateTo: end,
                sourcePlatform: HealthPlatformType.googleHealthConnect,
                sourceDeviceId: 'watch',
                sourceId: 'com.garmin.android.apps.connectmobile',
                sourceName: 'com.garmin.android.apps.connectmobile',
              ),
              HealthDataPoint(
                uuid: 'total-fit',
                value: NumericHealthValue(numericValue: 480),
                type: HealthDataType.TOTAL_CALORIES_BURNED,
                unit: HealthDataUnit.KILOCALORIE,
                dateFrom: start,
                dateTo: end,
                sourcePlatform: HealthPlatformType.googleHealthConnect,
                sourceDeviceId: 'phone',
                sourceId: 'com.google.android.apps.fitness',
                sourceName: 'com.google.android.apps.fitness',
              ),
            ],
          },
          aggregateDataByType: {
            // Multi-origin active aggregate triggers deduplication fallback,
            // which then finds no raw ACTIVE_ENERGY_BURNED samples and falls
            // back to raw TOTAL_CALORIES_BURNED (500 kcal from Garmin).
            HealthDataType.ACTIVE_ENERGY_BURNED: [
              _aggregatePoint(
                type: HealthDataType.ACTIVE_ENERGY_BURNED,
                value: 920,
                unit: HealthDataUnit.KILOCALORIE,
                sourceName:
                    'com.garmin.android.apps.connectmobile,com.google.android.apps.fitness',
              ),
            ],
          },
        );

        final adapter = HealthPackagePlatformAdapter(
          health: health,
          targetPlatform: () => TargetPlatform.android,
          now: () => end,
          resolveOwnPackageName: () async => 'com.aicon.strivara',
        );

        final workouts = await adapter.readWorkouts(start: start, end: end);

        expect(workouts, hasLength(1));
        // Must remain exact gross 500 kcal (no double-BMR added on top).
        expect(workouts.first.energyKilocalories, 500);
      },
    );
  });
}

class _FakeHealth extends Health {
  _FakeHealth({
    required this.hasPermissionsResult,
    this.hasPermissionsHandler,
    this.requestAuthorizationResult = false,
    this.dataByType = const {},
    this.aggregateDataByType = const {},
    this.historyAvailable = false,
    this.historyAuthorized = false,
    this.requestHistoryResult = false,
  });

  final bool? hasPermissionsResult;
  final bool? Function(
    List<HealthDataType> types,
    List<HealthDataAccess>? permissions,
  )?
  hasPermissionsHandler;
  final bool requestAuthorizationResult;
  final Map<HealthDataType, List<HealthDataPoint>> dataByType;
  final Map<HealthDataType, List<HealthDataPoint>> aggregateDataByType;
  final bool historyAvailable;
  final bool historyAuthorized;
  final bool requestHistoryResult;
  int configureCallCount = 0;
  int historyAvailableCallCount = 0;
  int historyAuthorizedCallCount = 0;
  int requestHistoryCallCount = 0;
  DateTime? lastWorkoutReadStart;
  List<HealthDataType>? lastHasPermissionTypes;
  List<HealthDataAccess>? lastHasPermissionAccess;
  List<HealthDataType>? lastRequestAuthorizationTypes;
  List<HealthDataAccess>? lastRequestAuthorizationAccess;

  @override
  Future<void> configure() async {
    configureCallCount++;
  }

  @override
  Future<bool> isHealthDataHistoryAvailable() async {
    historyAvailableCallCount++;
    return historyAvailable;
  }

  @override
  Future<bool> isHealthDataHistoryAuthorized() async {
    historyAuthorizedCallCount++;
    return historyAuthorized;
  }

  @override
  Future<bool> requestHealthDataHistoryAuthorization() async {
    requestHistoryCallCount++;
    return requestHistoryResult;
  }

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    lastHasPermissionTypes = types;
    lastHasPermissionAccess = permissions;
    if (hasPermissionsHandler != null) {
      return hasPermissionsHandler!(types, permissions);
    }
    return hasPermissionsResult;
  }

  @override
  Future<bool> requestAuthorization(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async {
    lastRequestAuthorizationTypes = types;
    lastRequestAuthorizationAccess = permissions;
    return requestAuthorizationResult;
  }

  @override
  Future<List<HealthDataPoint>> getHealthDataFromTypes({
    required List<HealthDataType> types,
    Map<HealthDataType, HealthDataUnit>? preferredUnits,
    required DateTime startTime,
    required DateTime endTime,
    List<RecordingMethod> recordingMethodsToFilter = const [],
  }) async {
    if (types.contains(HealthDataType.WORKOUT)) {
      lastWorkoutReadStart = startTime;
    }
    return [for (final type in types) ...?dataByType[type]];
  }

  @override
  Future<List<HealthDataPoint>> getHealthAggregateDataFromTypes({
    required List<HealthDataType> types,
    required DateTime startDate,
    required DateTime endDate,
    int activitySegmentDuration = 1,
    bool includeManualEntry = true,
  }) async => [for (final type in types) ...?aggregateDataByType[type]];
}

HealthDataPoint _aggregatePoint({
  required HealthDataType type,
  required num value,
  required HealthDataUnit unit,
  required String sourceName,
}) {
  final time = DateTime.utc(2025, 6, 1, 9);
  return HealthDataPoint(
    uuid: 'aggregate-${type.name}',
    value: NumericHealthValue(numericValue: value),
    type: type,
    unit: unit,
    dateFrom: time,
    dateTo: time.add(const Duration(minutes: 30)),
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: '',
    sourceId: '',
    sourceName: sourceName,
  );
}

HealthDataPoint _workoutPoint({
  String uuid = 'workout-1',
  String sourceName = 'source',
  String sourceId = 'source',
  required DateTime start,
  required DateTime end,
}) {
  return HealthDataPoint(
    uuid: uuid,
    value: WorkoutHealthValue(
      workoutActivityType: HealthWorkoutActivityType.RUNNING,
    ),
    type: HealthDataType.WORKOUT,
    unit: HealthDataUnit.NO_UNIT,
    dateFrom: start,
    dateTo: end,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'device',
    sourceId: sourceId,
    sourceName: sourceName,
  );
}

HealthDataPoint _routePoint({
  required DateTime start,
  required DateTime end,
  required Map<String, dynamic> metadata,
  List<WorkoutRouteLocation> locations = const [],
}) {
  return HealthDataPoint(
    uuid: 'route-1',
    value: WorkoutRouteHealthValue(locations: locations),
    type: HealthDataType.WORKOUT_ROUTE,
    unit: HealthDataUnit.NO_UNIT,
    dateFrom: start,
    dateTo: end,
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'device',
    sourceId: 'source',
    sourceName: 'source',
    metadata: metadata,
  );
}

class _FakeHealthSettingsClient extends HealthSettingsClient {
  _FakeHealthSettingsClient({this.grantedPermissions});

  final Set<String>? grantedPermissions;
  int getGrantedPermissionsCallCount = 0;

  @override
  Future<Set<String>?> getGrantedPermissions() async {
    getGrantedPermissionsCallCount++;
    return grantedPermissions;
  }
}
