import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/models/measurement_system.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/health/models/health_authorization_status.dart';
import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_sdk_status.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';
import 'package:strivara/features/health/models/health_workout.dart';
import 'package:strivara/features/health/models/health_workout_type.dart';
import 'package:strivara/features/health/models/health_workout_write_request.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/activity_type_health_mapper.dart';
import 'package:strivara/features/health/services/health_connect_write_client.dart';
import 'package:strivara/features/health/services/health_platform_adapter.dart';
import 'package:strivara/features/health/services/health_recording_method.dart';
import 'package:strivara/features/health/services/health_settings_client.dart';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:package_info_plus/package_info_plus.dart';

const _coreReadTypes = [
  HealthDataType.WORKOUT,
  HealthDataType.WORKOUT_ROUTE,
  HealthDataType.HEART_RATE,
];

/// Calories + steps for every platform (phone pedometer / HealthKit energy).
const _sessionMetricReadTypes = [
  HealthDataType.ACTIVE_ENERGY_BURNED,
  HealthDataType.TOTAL_CALORIES_BURNED,
  HealthDataType.STEPS,
];

const _androidWorkoutSummaryReadTypes = [
  HealthDataType.DISTANCE_DELTA,
  ..._sessionMetricReadTypes,
];

/// Types requested for write authorization. `WORKOUT_ROUTE` also pulls in
/// `WRITE_EXERCISE_ROUTE` via the health plugin's Android permission mapping.
const _writeTypes = [
  HealthDataType.WORKOUT,
  HealthDataType.WORKOUT_ROUTE,
  HealthDataType.HEART_RATE,
  HealthDataType.DISTANCE_DELTA,
  HealthDataType.ACTIVE_ENERGY_BURNED,
  HealthDataType.TOTAL_CALORIES_BURNED,
  HealthDataType.STEPS,
  HealthDataType.SPEED,
];

const _healthConnectHistoryWindow = Duration(days: 30);

/// Caps route insert batches so large recordings do not overwhelm the native
/// Health Connect / HealthKit bridge in one call.
const _routeWriteBatchSize = 200;

/// Pads each workout-scoped route/HR read so samples that start slightly
/// outside the session window still correlate.
const _workoutScopedReadPad = Duration(minutes: 1);

/// Absorbs the small skew between when a caller computes a read window and when
/// this adapter actually reaches Health Connect. Reading exactly the last 30
/// days must never depend on (or prompt for) the history permission, and the
/// native read rejects the whole window if its start slips a moment past the
/// rolling cutoff. Trimming the oldest few minutes of an unauthorized window is
/// negligible next to guaranteeing recent workouts still load.
const _historyCutoffSafetyMargin = Duration(minutes: 5);

/// [HealthPlatformAdapter] backed by the `health` Flutter package.
///
/// Connects to HealthKit on iOS and Health Connect on Android. Inject a
/// [Health] instance for unit testing (no native calls in tests).
class HealthPackagePlatformAdapter implements HealthPlatformAdapter {
  HealthPackagePlatformAdapter({
    Health? health,
    DiagnosticsRecorder? diagnostics,
    Future<ActivityBodyMetrics> Function()? resolveBodyMetrics,
    HealthWriteProvenanceRepository? writeProvenance,
    Future<String?> Function()? resolveOwnPackageName,
    HealthSettingsClient? healthSettingsClient,
    HealthConnectWriteClient? healthConnectWriteClient,
    TargetPlatform Function()? targetPlatform,
    DateTime Function()? now,
  }) : _health = health ?? Health(),
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _resolveBodyMetrics = resolveBodyMetrics,
       _writeProvenance = writeProvenance,
       _resolveOwnPackageName =
           resolveOwnPackageName ?? _defaultResolveOwnPackageName,
       _healthSettings = healthSettingsClient ?? HealthSettingsClient(),
       _healthConnectWrite =
           healthConnectWriteClient ?? HealthConnectWriteClient(),
       _targetPlatform = targetPlatform ?? _defaultTargetPlatform,
       _now = now ?? DateTime.now;

  final Health _health;
  final DiagnosticsRecorder _diagnostics;
  final Future<ActivityBodyMetrics> Function()? _resolveBodyMetrics;
  final HealthWriteProvenanceRepository? _writeProvenance;
  final Future<String?> Function() _resolveOwnPackageName;
  final HealthSettingsClient _healthSettings;
  final HealthConnectWriteClient _healthConnectWrite;
  final TargetPlatform Function() _targetPlatform;
  final DateTime Function() _now;
  int _routeConsentDeniedCount = 0;
  Future<void>? _configureOnce;
  String? _cachedOwnPackageName;
  Future<String?>? _ownPackageNameInFlight;

  static TargetPlatform _defaultTargetPlatform() => defaultTargetPlatform;

  static Future<String?> _defaultResolveOwnPackageName() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final name = info.packageName.trim();
      return name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _ownPackageName() {
    final cached = _cachedOwnPackageName;
    if (cached != null) return Future.value(cached);
    final inFlight = _ownPackageNameInFlight;
    if (inFlight != null) return inFlight;

    final future = Future<String?>.sync(_resolveOwnPackageName).then(
      (value) {
        final normalized = value?.trim().toLowerCase();
        if (normalized == null || normalized.isEmpty) return null;
        _cachedOwnPackageName = normalized;
        return normalized;
      },
      onError: (_) => null,
    );
    _ownPackageNameInFlight = future;
    return future.whenComplete(() {
      if (identical(_ownPackageNameInFlight, future)) {
        _ownPackageNameInFlight = null;
      }
    });
  }

  List<HealthDataType> get _readTypes => [
    ..._coreReadTypes,
    if (_targetPlatform() == TargetPlatform.android)
      ..._androidWorkoutSummaryReadTypes
    else if (_targetPlatform() == TargetPlatform.iOS)
      ..._sessionMetricReadTypes,
  ];

  List<HealthDataType> get _authTypes => [..._readTypes, ..._writeTypes];

  List<HealthDataAccess> get _authAccess => [
    ...List.filled(_readTypes.length, HealthDataAccess.READ),
    ...List.filled(_writeTypes.length, HealthDataAccess.WRITE),
  ];

  @override
  int get routeConsentDeniedCount => _routeConsentDeniedCount;

  /// The `health` plugin requires [Health.configure] to be called exactly once
  /// before any other call. Without it, iOS HealthKit calls fail before a
  /// permission prompt can be shown. The future is cached so configuration
  /// runs only once for the lifetime of this adapter.
  Future<void> _ensureConfigured() {
    return _configureOnce ??= _health.configure();
  }

  // ── Status & authorization ──────────────────────────────────────────────

  @override
  Future<HealthSdkStatus> getSdkStatus() async {
    try {
      await _ensureConfigured();
      if (_targetPlatform() == TargetPlatform.iOS) {
        return HealthSdkStatus.available;
      }
      if (_targetPlatform() != TargetPlatform.android) {
        return HealthSdkStatus.unsupported;
      }

      final status = await _health.getHealthConnectSdkStatus();
      // Record the raw platform SDK status (sanitized enum name only) so the
      // Diagnostics screen shows the ground-truth Health Connect availability.
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthConnectSdkStatus,
        details: {'status': status?.name ?? 'null'},
      );
      return switch (status) {
        HealthConnectSdkStatus.sdkAvailable => HealthSdkStatus.available,
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired =>
          HealthSdkStatus.needsProviderInstall,
        _ => HealthSdkStatus.unsupported,
      };
    } catch (_) {
      return HealthSdkStatus.unsupported;
    }
  }

  @override
  Future<HealthAuthorizationStatus> requestAuthorization() async {
    try {
      await _ensureConfigured();
      var granted = await _health.requestAuthorization(
        _authTypes,
        permissions: _authAccess,
      );
      if (granted && _targetPlatform() == TargetPlatform.android) {
        // Android: require the read set; write may be partially declined and
        // recording-stop write will then no-op / fail softly.
        granted =
            await _health.hasPermissions(
              _readTypes,
              permissions: List.filled(
                _readTypes.length,
                HealthDataAccess.READ,
              ),
            ) ==
            true;
      }
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthRequestAuthorization,
        details: {'granted': granted},
      );
      return granted
          ? HealthAuthorizationStatus.granted
          : HealthAuthorizationStatus.denied;
    } catch (e) {
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthRequestAuthorizationError,
        details: {'type': e.runtimeType.toString()},
      );
      throw const AppException(AppErrorCode.healthPermissionDenied);
    }
  }

  @override
  Future<HealthAuthorizationStatus> currentAuthorizationStatus() async {
    try {
      await _ensureConfigured();
      final hasPermissions = await _health.hasPermissions(
        _readTypes,
        permissions: List.filled(_readTypes.length, HealthDataAccess.READ),
      );
      if (hasPermissions == true) {
        return HealthAuthorizationStatus.granted;
      }
      if (hasPermissions == false) {
        return HealthAuthorizationStatus.denied;
      }
      // Combined check often returns null on Android after grants done in the
      // HC settings UI. Treat WORKOUT read as the coarse connection signal.
      if (_targetPlatform() == TargetPlatform.android) {
        final workout = await _health.hasPermissions(
          [HealthDataType.WORKOUT],
          permissions: const [HealthDataAccess.READ],
        );
        if (workout == true) {
          return HealthAuthorizationStatus.granted;
        }
        if (workout == false) {
          return HealthAuthorizationStatus.denied;
        }
      }
      return HealthAuthorizationStatus.notDetermined;
    } catch (_) {
      return HealthAuthorizationStatus.denied;
    }
  }

  @override
  Future<HealthDataAccessDetails> getAccessDetails() async {
    // HealthKit deliberately hides read grants, including when authorization
    // has succeeded. Never infer or display individual iOS read permissions.
    if (_targetPlatform() == TargetPlatform.iOS) {
      return const HealthDataAccessDetails.systemManaged();
    }
    if (_targetPlatform() != TargetPlatform.android) {
      return const HealthDataAccessDetails.systemManaged();
    }

    try {
      final granted = await _healthSettings.getGrantedPermissions();
      if (granted != null) {
        return HealthDataAccessDetails(
          canInspectIndividualPermissions: true,
          workouts: _accessStatus(_hasPermission(granted, 'READ_EXERCISE')),
          workoutRoutes: _accessStatus(
            _hasPermission(granted, 'READ_EXERCISE_ROUTES'),
          ),
          heartRate: _accessStatus(_hasPermission(granted, 'READ_HEART_RATE')),
          distance: _accessStatus(_hasPermission(granted, 'READ_DISTANCE')),
          calories: _accessStatus(
            _hasPermission(granted, 'READ_ACTIVE_CALORIES_BURNED') ||
                _hasPermission(granted, 'READ_TOTAL_CALORIES_BURNED'),
          ),
          steps: _accessStatus(_hasPermission(granted, 'READ_STEPS')),
          writeWorkouts: _accessStatus(
            _hasPermission(granted, 'WRITE_EXERCISE'),
          ),
          writeWorkoutRoutes: _accessStatus(
            _hasPermission(granted, 'WRITE_EXERCISE_ROUTE'),
          ),
        );
      }

      await _ensureConfigured();
      // Fallback when the native HealthSettingsChannel is unavailable:
      // inspect categories individually via the health plugin.
      final results = await Future.wait([
        _health.hasPermissions(
          [HealthDataType.WORKOUT],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.WORKOUT_ROUTE],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.HEART_RATE],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.DISTANCE_DELTA],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.ACTIVE_ENERGY_BURNED],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.TOTAL_CALORIES_BURNED],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.STEPS],
          permissions: const [HealthDataAccess.READ],
        ),
        _health.hasPermissions(
          [HealthDataType.WORKOUT],
          permissions: const [HealthDataAccess.WRITE],
        ),
        _health.hasPermissions(
          [HealthDataType.WORKOUT_ROUTE],
          permissions: const [HealthDataAccess.WRITE],
        ),
      ]);
      return HealthDataAccessDetails(
        canInspectIndividualPermissions: true,
        workouts: _accessStatus(results[0]),
        workoutRoutes: _accessStatus(results[1]),
        heartRate: _accessStatus(results[2]),
        distance: _accessStatus(results[3]),
        calories: _accessStatus(results[4] == true || results[5] == true),
        steps: _accessStatus(results[6]),
        writeWorkouts: _accessStatus(results[7]),
        writeWorkoutRoutes: _accessStatus(results[8]),
      );
    } catch (_) {
      return const HealthDataAccessDetails(
        canInspectIndividualPermissions: true,
      );
    }
  }

  bool _hasPermission(Set<String> granted, String permission) {
    return granted.contains('android.permission.health.$permission') ||
        granted.contains(permission);
  }

  HealthDataAccessStatus _accessStatus(bool? granted) {
    return granted == true
        ? HealthDataAccessStatus.allowed
        : HealthDataAccessStatus.needsAttention;
  }

  @override
  Future<void> installHealthConnect() async {
    if (_targetPlatform() != TargetPlatform.android) return;
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.healthInstallProviderRequested,
    );
    await _health.installHealthConnect();
  }

  @override
  Future<bool> openHealthConnectSettings() async {
    if (_targetPlatform() != TargetPlatform.android) return false;
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.healthOpenSettingsRequested,
    );
    return _healthSettings.openHealthConnectSettings();
  }

  @override
  Future<void> revokePermissions() async {
    try {
      await _ensureConfigured();
      await _health.revokePermissions();
    } catch (error) {
      throw AppException(AppErrorCode.healthPermissionDenied, cause: error);
    }
  }

  // ── Workout reading ─────────────────────────────────────────────────────

  @override
  Future<List<HealthWorkout>> readWorkouts({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      await _ensureConfigured();
      final window = await _resolveReadWindow(start);
      final effectiveStart = window.start;
      // An unauthorized historical page can clamp its start past [end]; reading
      // an inverted window would only return an empty list, so skip it.
      if (!effectiveStart.isBefore(end)) return const [];
      _routeConsentDeniedCount = 0;
      // Step 1 — Fetch workout metadata.
      final workoutPoints = await _health.getHealthDataFromTypes(
        types: [HealthDataType.WORKOUT],
        startTime: effectiveStart,
        endTime: end,
      );

      if (workoutPoints.isEmpty) return const [];

      // Step 2 — Per-workout route + HR (avoids holding the whole discovery
      // window's samples in memory at once — OOM risk on large histories).
      final ownPackageName = await _ownPackageName();
      final workouts = <HealthWorkout>[];
      var routeSampleCount = 0;
      var routeLocationCount = 0;
      var routesWithUuid = 0;
      for (final pt in workoutPoints) {
        if (await _isOwnEchoWorkout(pt, ownPackageName: ownPackageName)) {
          continue;
        }
        final workoutStart = pt.dateFrom.toUtc();
        final workoutEnd = pt.dateTo.toUtc();
        final scopedStart = workoutStart.subtract(_workoutScopedReadPad);
        final scopedEnd = workoutEnd.add(_workoutScopedReadPad);
        final routes = await _fetchRoutes(
          start: scopedStart,
          end: scopedEnd,
          workoutCount: 1,
        );
        routeSampleCount += routes.length;
        routeLocationCount += routes.fold<int>(
          0,
          (sum, r) => sum + r.locations.length,
        );
        routesWithUuid += routes.where((r) => r.workoutUuid != null).length;
        final hrPoints = await _fetchHeartRateSamples(
          start: scopedStart,
          end: scopedEnd,
        );
        final mapped = _mapWorkout(
          point: pt,
          routes: routes,
          hrSamples: hrPoints,
        );
        if (mapped == null) continue;
        // FitBridge parity: session summary often omits energy/steps on
        // Android — fill from ACTIVE_ENERGY (fallback TOTAL) + STEPS in the
        // workout window.
        workouts.add(
          await _enrichWorkoutMetrics(
            mapped,
            start: workoutStart,
            end: workoutEnd,
          ),
        );
      }

      // Sanitized observability (counts only, never coordinates/PII): lets the
      // Diagnostics screen show where route correlation may be failing.
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthReadWorkouts,
        details: {
          'workouts': workouts.length,
          'route_samples': routeSampleCount,
          'route_locations': routeLocationCount,
          'routes_with_uuid': routesWithUuid,
          'workouts_with_route': workouts.where((w) => w.hasRoute).length,
          'workouts_with_calories': workouts
              .where(
                (w) =>
                    w.energyKilocalories != null && w.energyKilocalories! > 0,
              )
              .length,
          'workouts_with_steps': workouts
              .where((w) => w.stepsCount != null && w.stepsCount! > 0)
              .length,
          'route_read_failed': _routeConsentDeniedCount > 0,
          'history_clamped': window.historyClamped,
          'scoped_reads': true,
        },
      );

      return workouts;
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException(AppErrorCode.healthReadFailed, cause: e);
    }
  }

  /// Resolves the widest start Strivara can actually read for [requestedStart].
  ///
  /// Health Connect only grants access to the last [_healthConnectHistoryWindow]
  /// unless the app holds `READ_HEALTH_DATA_HISTORY`. Reading a window that
  /// begins before that rolling cutoff without the permission makes Health
  /// Connect reject the whole request (the plugin then returns an empty list),
  /// so recent workouts would silently vanish too. This requests history access
  /// only when a window genuinely reaches older data, and clamps to the safe
  /// recent start when that access is unavailable or declined — never throwing,
  /// so the readable window always loads.
  Future<({DateTime start, bool historyClamped})> _resolveReadWindow(
    DateTime requestedStart,
  ) async {
    if (_targetPlatform() != TargetPlatform.android) {
      return (start: requestedStart, historyClamped: false);
    }
    final cutoff = _now().toUtc().subtract(_healthConnectHistoryWindow);
    final safeRecentStart = cutoff.add(_historyCutoffSafetyMargin);
    // Comfortably inside the always-readable 30-day window: never touch (or
    // prompt for) the history permission.
    if (!requestedStart.isBefore(safeRecentStart)) {
      return (start: requestedStart, historyClamped: false);
    }
    // Wants data meaningfully older than the cutoff (beyond clock skew): Health
    // Connect needs the history permission to return it.
    final wantsHistory = requestedStart.isBefore(
      cutoff.subtract(_historyCutoffSafetyMargin),
    );
    if (wantsHistory && await _hasHistoryAccess()) {
      return (start: requestedStart, historyClamped: false);
    }
    // Either history is needed but unavailable/declined, or the requested start
    // straddles the boundary where skew could push the native read just outside
    // the window. Clamp so the readable recent workouts still load.
    return (start: safeRecentStart, historyClamped: wantsHistory);
  }

  /// Whether Strivara can read Health Connect data older than the 30-day window.
  ///
  /// Devices without the history feature do not enforce the window, so older
  /// data is already readable. Otherwise the permission must be held, requesting
  /// it when it has not yet been granted.
  Future<bool> _hasHistoryAccess() async {
    if (!await _health.isHealthDataHistoryAvailable()) return true;
    if (await _health.isHealthDataHistoryAuthorized()) return true;
    return _health.requestHealthDataHistoryAuthorization();
  }

  // ── Workout writing ─────────────────────────────────────────────────────

  @override
  Future<String?> writeWorkout(HealthWorkoutWriteRequest request) async {
    try {
      final platform = _targetPlatform();
      final activityType = healthWorkoutActivityTypeFor(
        request.activityType,
        platform: platform,
      );
      final energy = request.energyKilocalories;
      // Title = activity name only (e.g. "Délutáni Séta"). HC writers show the
      // Health Connect heart on map thumbnails (Fitbit / Google Health style).
      final title = request.title?.trim();
      final resolvedTitle = (title != null && title.isNotEmpty)
          ? title
          : activityType.name;

      if (platform == TargetPlatform.android) {
        // Native atomic batch path: Metadata.activelyRecorded(Device.TYPE_PHONE),
        // route, metrics, HR, and speed are written in one native call. Never
        // invoke plugin _writeRoute or _writeSessionSamples on Android.
        final distanceMeters = request.distanceMeters;
        final activeEnergy = request.activeEnergyKilocalories;
        final steps = request.stepsCount;
        final routePoints = <Map<String, Object?>>[
          for (final point in request.route)
            {
              'timeMs': point.time.toUtc().millisecondsSinceEpoch,
              'latitude': point.latitude,
              'longitude': point.longitude,
              if (point.horizontalAccuracyMeters != null)
                'horizontalAccuracyMeters': point.horizontalAccuracyMeters,
              if (point.verticalAccuracyMeters != null)
                'verticalAccuracyMeters': point.verticalAccuracyMeters,
              if (point.elevation != null) 'altitudeMeters': point.elevation,
            },
        ];
        final heartRateSamples = <Map<String, Object?>>[
          for (final point in request.route)
            if (point.heartRate != null && point.heartRate! > 0)
              {
                'timeMs': point.time.toUtc().millisecondsSinceEpoch,
                'beatsPerMinute': point.heartRate,
              },
        ];
        final speedSamples = <Map<String, Object?>>[
          for (final point in request.route)
            if (point.speedMetersPerSecond != null &&
                point.speedMetersPerSecond!.isFinite &&
                point.speedMetersPerSecond! >= 0)
              {
                'timeMs': point.time.toUtc().millisecondsSinceEpoch,
                'metersPerSecond': point.speedMetersPerSecond,
              },
        ];

        final result = await _healthConnectWrite.writeExerciseSessionDetailed(
          exerciseType: request.activityType.apiValue.toUpperCase(),
          start: request.startedAt,
          end: request.endedAt,
          title: resolvedTitle,
          clientRecordId: request.clientRecordId,
          totalDistanceMeters:
              distanceMeters != null &&
                  distanceMeters.isFinite &&
                  distanceMeters > 0
              ? distanceMeters
              : null,
          totalEnergyKilocalories: energy != null && energy > 0
              ? energy.toDouble()
              : null,
          activeEnergyKilocalories:
              activeEnergy != null && activeEnergy.isFinite && activeEnergy > 0
              ? activeEnergy
              : null,
          stepsCount: steps != null && steps > 0 ? steps : null,
          startZoneOffsetSeconds: request.startZoneOffsetSeconds,
          endZoneOffsetSeconds: request.endZoneOffsetSeconds,
          routePoints: routePoints,
          heartRateSamples: heartRateSamples,
          speedSamples: speedSamples,
          activelyRecorded: true,
        );
        if (!result.isSuccess ||
            result.sessionUuid == null ||
            result.sessionUuid!.isEmpty) {
          _diagnostics.recordBreadcrumbSync(
            DiagnosticsEvents.healthWriteWorkoutFailed,
            details: {
              'platform': 'android',
              'error_code': result.errorCode ?? 'unknown',
              if (result.errorMessage != null &&
                  result.errorMessage!.isNotEmpty)
                'error_message': result.errorMessage,
            },
          );
          return null;
        }
        return result.sessionUuid;
      }

      // iOS HealthKit path (unchanged plugin write + route + samples).
      await _ensureConfigured();
      final distanceMeters = request.distanceMeters;
      final totalDistance =
          distanceMeters != null &&
              distanceMeters.isFinite &&
              distanceMeters > 0
          ? distanceMeters.round()
          : null;
      final uuid = await _health.writeWorkoutDataUUID(
        activityType: activityType,
        start: request.startedAt,
        end: request.endedAt,
        totalDistance: totalDistance != null && totalDistance > 0
            ? totalDistance
            : null,
        totalEnergyBurned: energy != null && energy > 0 ? energy : null,
        title: resolvedTitle,
        recordingMethod: RecordingMethod.automatic,
      );
      if (uuid == null || uuid.isEmpty || uuid == 'null') {
        return null;
      }

      final clampedRoute = _clampRouteToSession(
        route: request.route,
        start: request.startedAt,
        end: request.endedAt,
      );

      if (clampedRoute.isNotEmpty) {
        await _writeRoute(workoutUuid: uuid, route: clampedRoute);
      }

      final sampleMethod = healthPluginRecordingMethod(
        activelyRecorded: true,
        platform: platform,
      );
      await _writeSessionSamples(
        request: request,
        route: clampedRoute,
        recordingMethod: sampleMethod,
      );

      return uuid;
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(AppErrorCode.healthWriteFailed, cause: error);
    }
  }

  /// Optional metrics aligned to the session window (soft-fail per sample).
  Future<void> _writeSessionSamples({
    required HealthWorkoutWriteRequest request,
    required List<HealthRoutePoint> route,
    required RecordingMethod recordingMethod,
  }) async {
    final start = request.startedAt;
    final end = request.endedAt;

    for (final point in route) {
      final hr = point.heartRate;
      if (hr != null && hr > 0) {
        try {
          await _health.writeHealthData(
            value: hr.toDouble(),
            type: HealthDataType.HEART_RATE,
            startTime: point.time,
            endTime: point.time,
            recordingMethod: recordingMethod,
          );
        } catch (_) {}
      }

      final speed = point.speedMetersPerSecond;
      if (speed != null && speed > 0 && speed.isFinite) {
        try {
          await _health.writeHealthData(
            value: speed,
            type: HealthDataType.SPEED,
            unit: HealthDataUnit.METER_PER_SECOND,
            startTime: point.time,
            endTime: point.time,
            recordingMethod: recordingMethod,
          );
        } catch (_) {}
      }
    }

    final activeEnergy = request.activeEnergyKilocalories;
    if (activeEnergy != null && activeEnergy.isFinite && activeEnergy > 0) {
      try {
        await _health.writeHealthData(
          value: activeEnergy,
          type: HealthDataType.ACTIVE_ENERGY_BURNED,
          unit: HealthDataUnit.KILOCALORIE,
          startTime: start,
          endTime: end,
          recordingMethod: recordingMethod,
          clientRecordId: '${request.clientRecordId}_active_energy',
        );
      } catch (_) {}
    }

    final steps = request.stepsCount;
    if (steps != null && steps > 0) {
      try {
        await _health.writeHealthData(
          value: steps.toDouble(),
          type: HealthDataType.STEPS,
          startTime: start,
          endTime: end,
          recordingMethod: recordingMethod,
          clientRecordId: '${request.clientRecordId}_steps',
        );
      } catch (_) {}
    }
  }

  Future<void> _writeRoute({
    required String workoutUuid,
    required List<HealthRoutePoint> route,
  }) async {
    String? builderId;
    try {
      builderId = await _health.startWorkoutRoute();
      for (var i = 0; i < route.length; i += _routeWriteBatchSize) {
        final end = (i + _routeWriteBatchSize).clamp(0, route.length);
        final batch = route.sublist(i, end);
        await _health.insertWorkoutRouteData(
          builderId: builderId,
          locations: [
            for (final point in batch)
              WorkoutRouteLocation(
                latitude: point.latitude,
                longitude: point.longitude,
                timestamp: point.time,
                altitude: point.elevation,
                horizontalAccuracy: point.horizontalAccuracyMeters,
                verticalAccuracy: point.verticalAccuracyMeters,
              ),
          ],
        );
      }
      await _health.finishWorkoutRoute(
        builderId: builderId,
        workoutUuid: workoutUuid,
      );
      builderId = null;
    } catch (_) {
      if (builderId != null) {
        try {
          await _health.discardWorkoutRoute(builderId);
        } catch (_) {}
      }
      // Route is optional: missing WRITE_EXERCISE_ROUTE or empty GPS must not
      // fail the ExerciseSessionRecord already inserted.
    }
  }

  /// Keeps sample times inside [start]..[end] so Health Connect accepts them.
  List<HealthRoutePoint> _clampRouteToSession({
    required List<HealthRoutePoint> route,
    required DateTime start,
    required DateTime end,
  }) {
    if (route.isEmpty) return const [];
    return [
      for (final point in route)
        HealthRoutePoint(
          latitude: point.latitude,
          longitude: point.longitude,
          time: _clampDateTime(point.time, start, end),
          elevation: point.elevation,
          horizontalAccuracyMeters: point.horizontalAccuracyMeters,
          verticalAccuracyMeters: point.verticalAccuracyMeters,
          speedMetersPerSecond: point.speedMetersPerSecond,
          heartRate: point.heartRate,
        ),
    ];
  }

  DateTime _clampDateTime(DateTime value, DateTime start, DateTime end) {
    if (value.isBefore(start)) return start;
    if (value.isAfter(end)) return end;
    return value;
  }

  // ── Private helpers ─────────────────────────────────────────────────────

  /// Fetches GPS route samples for the window.
  ///
  /// Each route is returned with its own time window so it can be correlated
  /// to a workout either by `workoutUuid` (Android / Health Connect) or, when
  /// that is absent, by time overlap (iOS — `HKWorkoutRoute` does not expose
  /// the owning workout's UUID).
  ///
  /// If the platform returns a consent-required error for third-party app
  /// routes, the affected workouts will simply have no route points
  /// (handled gracefully rather than throwing).
  Future<List<_RouteData>> _fetchRoutes({
    required DateTime start,
    required DateTime end,
    required int workoutCount,
  }) async {
    final result = <_RouteData>[];
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.WORKOUT_ROUTE],
        startTime: start,
        endTime: end,
      );
      for (final pt in points) {
        final value = pt.value;
        if (value is! WorkoutRouteHealthValue) continue;
        final metadata = pt.metadata;
        if (metadata?['route_requires_consent'] == true) {
          _routeConsentDeniedCount++;
          continue;
        }
        if (value.locations.isEmpty) continue;
        result.add(
          _RouteData(
            start: pt.dateFrom.toUtc(),
            end: pt.dateTo.toUtc(),
            workoutUuid:
                metadata?['workout_uuid'] as String? ?? value.workoutUuid,
            locations: value.locations,
          ),
        );
      }
    } catch (error) {
      throw AppException(AppErrorCode.healthReadFailed, cause: error);
    }
    return result;
  }

  /// Fetches heart rate samples and returns them sorted by time.
  Future<List<_HrSample>> _fetchHeartRateSamples({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [HealthDataType.HEART_RATE],
        startTime: start,
        endTime: end,
      );
      final samples = <_HrSample>[];
      for (final pt in points) {
        final value = pt.value;
        if (value is! NumericHealthValue) continue;
        samples.add(
          _HrSample(time: pt.dateFrom, bpm: value.numericValue.round()),
        );
      }
      samples.sort((a, b) => a.time.compareTo(b.time));
      return samples;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> _isOwnEchoWorkout(
    HealthDataPoint point, {
    required String? ownPackageName,
  }) async {
    if (ownPackageName != null) {
      final sourceName = point.sourceName.trim().toLowerCase();
      final sourceId = point.sourceId.trim().toLowerCase();
      if (sourceName == ownPackageName || sourceId == ownPackageName) {
        return true;
      }
    }
    final provenance = _writeProvenance;
    if (provenance != null &&
        await provenance.isWrittenPlatformUuid(point.uuid)) {
      return true;
    }
    return false;
  }

  /// Maps a WORKOUT [HealthDataPoint] into a [HealthWorkout].
  ///
  /// Returns `null` when the data point is not a workout type (should not
  /// happen in practice but guards against API changes).
  HealthWorkout? _mapWorkout({
    required HealthDataPoint point,
    required List<_RouteData> routes,
    required List<_HrSample> hrSamples,
  }) {
    final value = point.value;
    if (value is! WorkoutHealthValue) return null;

    final type = HealthWorkoutType.fromPlatformValue(
      value.workoutActivityType.name,
    );

    // Convert total distance to meters.
    double? distanceMeters;
    final rawDist = value.totalDistance;
    if (rawDist != null) {
      distanceMeters = switch (value.totalDistanceUnit) {
        HealthDataUnit.METER => rawDist.toDouble(),
        HealthDataUnit.MILE => rawDist * UnitConversions.metersPerMile,
        _ => rawDist.toDouble(), // default: assume metres
      };
    }

    // Convert total energy to kilocalories (from the workout summary itself).
    double? energyKcal;
    final rawEnergy = value.totalEnergyBurned;
    if (rawEnergy != null && rawEnergy > 0) {
      energyKcal = switch (value.totalEnergyBurnedUnit) {
        HealthDataUnit.KILOCALORIE => rawEnergy.toDouble(),
        HealthDataUnit.JOULE => rawEnergy / 4184.0,
        _ => rawEnergy.toDouble(), // default: assume kcal
      };
    }

    // Steps from the workout summary when the platform fills them (not invented).
    final rawSteps = value.totalSteps;
    final stepsCount = rawSteps != null && rawSteps > 0 ? rawSteps.round() : null;

    final workoutStart = point.dateFrom.toUtc();
    final workoutEnd = point.dateTo.toUtc();

    // Merge GPS route + HR. Match routes by UUID when available (Android),
    // otherwise by time overlap (iOS).
    final locations = <WorkoutRouteLocation>[];
    for (final r in routes) {
      final matches = healthRouteMatchesWorkout(
        routeWorkoutUuid: r.workoutUuid,
        routeStart: r.start,
        routeEnd: r.end,
        workoutUuid: point.uuid,
        workoutStart: workoutStart,
        workoutEnd: workoutEnd,
      );
      if (matches) locations.addAll(r.locations);
    }
    final route = locations
        .map((loc) => _mergeHr(loc: loc, hrSamples: hrSamples))
        .toList();

    return HealthWorkout(
      sourceId: point.uuid,
      type: type,
      startedAt: workoutStart,
      endedAt: workoutEnd,
      distanceMeters: distanceMeters,
      energyKilocalories: energyKcal,
      stepsCount: stepsCount,
      route: route,
    );
  }

  /// Fills missing distance / calories / steps from window aggregates.
  ///
  /// Matches FitBridge `HealthConnectGateway`: prefer ActiveCalories, fall
  /// back to TotalCalories; sum STEPS and DISTANCE_DELTA when the exercise
  /// session summary left them empty.
  @override
  Future<HealthSessionMetrics> readSessionMetrics({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!end.isAfter(start)) return HealthSessionMetrics.empty;
    try {
      await _ensureConfigured();
      if (_targetPlatform() == TargetPlatform.android) {
        final metrics = await _readAggregatedSessionMetrics(
          start: start,
          end: end,
        );
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.healthMetricsResolved,
          details: {
            'metric': 'session_metrics',
            'energy_source': metrics.energySource ?? 'none',
            'energy_kind': metrics.energyIsTotal ? 'total' : 'active',
            'steps_source': metrics.stepsSource ?? 'none',
            'data_origins': metrics.dataOrigins.join(','),
          },
        );
        return metrics;
      }
      final energyResult = await _sumEnergyKilocalories(
        start: start,
        end: end,
      );
      final energy = energyResult?.kcal;
      final energyIsTotal = energyResult?.isTotal ?? false;
      final stepsRaw = await _sumNumericSamples(
        type: HealthDataType.STEPS,
        start: start,
        end: end,
      );
      final steps = stepsRaw != null && stepsRaw > 0 ? stepsRaw.round() : null;
      return HealthSessionMetrics(
        energyKilocalories: energy,
        energyIsTotal: energyIsTotal,
        stepsCount: steps,
        energySource: energy == null ? null : 'raw_platform_records',
        stepsSource: steps == null ? null : 'raw_platform_records',
      );
    } catch (_) {
      return HealthSessionMetrics.empty;
    }
  }

  Future<HealthSessionMetrics> _readAggregatedSessionMetrics({
    required DateTime start,
    required DateTime end,
  }) async {
    final seconds = end.difference(start).inSeconds.clamp(1, 86400 * 30).toInt();
    Future<HealthDataPoint?> readOne(HealthDataType type) async {
      try {
        final points = await _health.getHealthAggregateDataFromTypes(
          types: [type],
          startDate: start,
          endDate: end,
          activitySegmentDuration: seconds,
          includeManualEntry: false,
        );
        for (final point in points) {
          if (point.type == type) return point;
        }
      } catch (_) {}
      return null;
    }

    double? amount(HealthDataPoint? point, HealthDataType type) {
      final value = point?.value;
      if (value is! NumericHealthValue) return null;
      final normalized = _normalizeNumericSample(
        type: type,
        unit: point!.unit,
        raw: value.numericValue.toDouble(),
      );
      return normalized > 0 ? normalized : null;
    }

    final activePoint = await readOne(HealthDataType.ACTIVE_ENERGY_BURNED);
    final active = amount(activePoint, HealthDataType.ACTIVE_ENERGY_BURNED);
    final totalPoint = active == null
        ? await readOne(HealthDataType.TOTAL_CALORIES_BURNED)
        : null;
    final total = amount(totalPoint, HealthDataType.TOTAL_CALORIES_BURNED);
    final stepsPoint = await readOne(HealthDataType.STEPS);
    final stepAmount = amount(stepsPoint, HealthDataType.STEPS);
    final origins = <String>{
      for (final point in [activePoint, totalPoint, stepsPoint])
        if (point != null && point.sourceName.isNotEmpty)
          ...point.sourceName.split(',').map((value) => value.trim()),
    }.toList()..sort();
    return HealthSessionMetrics(
      energyKilocalories: active ?? total,
      energyIsTotal: active == null && total != null,
      energySource: active != null
          ? 'hc_active_aggregate'
          : total != null
          ? 'hc_total_aggregate'
          : null,
      stepsCount: stepAmount?.round(),
      stepsSource: stepAmount == null ? null : 'hc_aggregate',
      dataOrigins: origins,
    );
  }

  Future<HealthWorkout> _enrichWorkoutMetrics(
    HealthWorkout workout, {
    required DateTime start,
    required DateTime end,
  }) async {
    var energy = _targetPlatform() == TargetPlatform.android
        ? null
        : workout.energyKilocalories;
    var steps = _targetPlatform() == TargetPlatform.android
        ? null
        : workout.stepsCount;
    var distance = workout.distanceMeters;

    var energyIsTotal = false;
    var energySource = _targetPlatform() == TargetPlatform.android
        ? 'none'
        : 'workout_summary';
    var stepsSource = _targetPlatform() == TargetPlatform.android
        ? 'none'
        : 'workout_summary';
    var origins = const <String>[];
    if (_targetPlatform() == TargetPlatform.android) {
      // Android health plugin creates WorkoutSummary by summing raw records;
      // always replace these totals with native aggregate query results.
      final aggregate = await _readAggregatedSessionMetrics(
        start: start,
        end: end,
      );
      if (aggregate.energyKilocalories != null) {
        energy = aggregate.energyKilocalories;
        energyIsTotal = aggregate.energyIsTotal;
        energySource = aggregate.energySource ?? 'hc_aggregate';
      }
      if (aggregate.stepsCount != null) {
        steps = aggregate.stepsCount;
        stepsSource = aggregate.stepsSource ?? 'hc_aggregate';
      }
      origins = aggregate.dataOrigins;
      if (origins.length > 1) {
        // Multi-origin overlap detected: Health Connect aggregate blindly sums
        // all origins (e.g. Google Fit + Samsung Health = 1028 kcal).
        // Fall back to sample deduplication prioritizing dedicated fitness apps.
        final deduplicatedEnergy = await _sumEnergyKilocalories(
          start: start,
          end: end,
        );
        if (deduplicatedEnergy != null && deduplicatedEnergy.kcal > 0) {
          energy = deduplicatedEnergy.kcal;
          energyIsTotal = deduplicatedEnergy.isTotal;
          energySource = 'hc_deduplicated_origin';
        }
        final deduplicatedSteps = await _sumNumericSamples(
          type: HealthDataType.STEPS,
          start: start,
          end: end,
        );
        if (deduplicatedSteps != null && deduplicatedSteps > 0) {
          steps = deduplicatedSteps.round();
          stepsSource = 'hc_deduplicated_origin';
        }
      }
    } else {
      if (energy == null || energy <= 0) {
        final summedEnergy = await _sumEnergyKilocalories(
          start: start,
          end: end,
        );
        if (summedEnergy != null && summedEnergy.kcal > 0) {
          energy = summedEnergy.kcal;
          energyIsTotal = summedEnergy.isTotal;
          energySource = 'raw_platform_records';
        }
      }
      if (steps == null || steps <= 0) {
        final summed = await _sumNumericSamples(
          type: HealthDataType.STEPS,
          start: start,
          end: end,
        );
        if (summed != null && summed > 0) steps = summed.round();
        stepsSource = 'raw_platform_records';
      }
    }
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.healthMetricsResolved,
      details: {
        'metric': 'workout_import',
        'energy_source': energySource,
        'energy_kind': energyIsTotal ? 'total' : 'active_or_summary',
        'steps_source': stepsSource,
        'data_origins': origins.join(','),
        'summary_energy_kcal': workout.energyKilocalories,
        'summary_steps': workout.stepsCount,
      },
    );
    // Distance_DELTA fill is Android Health Connect oriented; skip inventing
    // on platforms where the workout summary already carries distance.
    if ((distance == null || distance <= 0) &&
        _targetPlatform() == TargetPlatform.android) {
      final summed = await _sumNumericSamples(
        type: HealthDataType.DISTANCE_DELTA,
        start: start,
        end: end,
      );
      if (summed != null && summed > 0) {
        distance = summed;
      }
    }

    // Many watch vendors sync exercise sessions without a StepsRecord in the
    // same window. For foot sports, fall back to the same distance/duration
    // estimate used when writing Strivara recordings so the server GPX gets
    // gpxtpx:Steps → total_cycles.
    if (steps == null || steps <= 0) {
      final durationSeconds = end.difference(start).inSeconds;
      steps = const ActivityRecordingMetrics().estimateSteps(
        activityType: workout.type.toActivityType(),
        distanceMeters: distance ?? 0,
        durationSeconds: durationSeconds,
      );
    }

    // TotalCaloriesBurned from Health Connect / watch is already gross calories;
    // if only ActiveEnergyBurned is available, add moving-time BMR to obtain gross.
    if (!energyIsTotal && energy != null && energy > 0) {
      final body =
          await _resolveBodyMetrics?.call() ?? const ActivityBodyMetrics();
      final routeMovingSeconds = _routeMovingSeconds(workout.route);
      final elapsedSeconds = end.difference(start).inSeconds;
      energy = const ActivityRecordingMetrics().grossEnergyFromActive(
        energy,
        routeMovingSeconds > 0 ? routeMovingSeconds : elapsedSeconds,
        weightKg: body.weightKg,
        ageYears: body.ageYears,
        heightCm: body.heightCm,
        gender: body.gender,
      );
    }

    if (energy == workout.energyKilocalories &&
        steps == workout.stepsCount &&
        distance == workout.distanceMeters) {
      return workout;
    }
    return HealthWorkout(
      sourceId: workout.sourceId,
      type: workout.type,
      startedAt: workout.startedAt,
      endedAt: workout.endedAt,
      distanceMeters: distance,
      energyKilocalories: energy,
      stepsCount: steps,
      route: workout.route,
    );
  }

  int _routeMovingSeconds(List<HealthRoutePoint> route) {
    var seconds = 0;
    for (var i = 1; i < route.length; i++) {
      final delta = route[i].time
          .difference(route[i - 1].time)
          .inSeconds;
      if (delta > 0 && delta <= 15) seconds += delta;
    }
    return seconds;
  }

  Future<({double kcal, bool isTotal})?> _sumEnergyKilocalories({
    required DateTime start,
    required DateTime end,
  }) async {
    final active = await _sumNumericSamples(
      type: HealthDataType.ACTIVE_ENERGY_BURNED,
      start: start,
      end: end,
    );
    if (active != null && active > 0) {
      return (kcal: active, isTotal: false);
    }
    final total = await _sumNumericSamples(
      type: HealthDataType.TOTAL_CALORIES_BURNED,
      start: start,
      end: end,
    );
    if (total != null && total > 0) {
      return (kcal: total, isTotal: true);
    }
    return null;
  }

  Future<double?> _sumNumericSamples({
    required HealthDataType type,
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      final points = await _health.getHealthDataFromTypes(
        types: [type],
        startTime: start,
        endTime: end,
      );
      if (points.isEmpty) return null;

      final samplesBySource = <String, double>{};
      for (final pt in points) {
        final value = pt.value;
        if (value is! NumericHealthValue) continue;
        final raw = value.numericValue.toDouble();
        if (raw <= 0) continue;
        final amount = _normalizeNumericSample(
          type: type,
          unit: pt.unit,
          raw: raw,
        );
        if (amount <= 0) continue;
        final source = (pt.sourceId.isNotEmpty ? pt.sourceId : pt.sourceName).toLowerCase().trim();
        final key = source.isEmpty ? 'unknown' : source;
        samplesBySource[key] = (samplesBySource[key] ?? 0.0) + amount;
      }
      if (samplesBySource.isEmpty) return null;
      if (samplesBySource.length == 1) return samplesBySource.values.first;

      return _selectPrimarySourceValue(samplesBySource);
    } catch (_) {
      return null;
    }
  }

  double _selectPrimarySourceValue(Map<String, double> samplesBySource) {
    const sportsKeywords = [
      'garmin',
      'polar',
      'suunto',
      'coros',
      'wahoo',
      'fitbit',
      'strava',
      'amazfit',
      'zepp',
      'hammerhead',
      'bryton',
      'sigma',
    ];
    for (final kw in sportsKeywords) {
      for (final entry in samplesBySource.entries) {
        if (entry.key.contains(kw)) {
          return entry.value;
        }
      }
    }

    const fitnessKeywords = [
      'fitness', // Google Fit
      'fit',
      'shealth', // Samsung Health
      'samsung',
      'health',
    ];
    for (final kw in fitnessKeywords) {
      for (final entry in samplesBySource.entries) {
        if (entry.key.contains(kw)) {
          return entry.value;
        }
      }
    }

    return samplesBySource.values.reduce((a, b) => a > b ? a : b);
  }

  double _normalizeNumericSample({
    required HealthDataType type,
    required HealthDataUnit unit,
    required double raw,
  }) {
    if (type == HealthDataType.ACTIVE_ENERGY_BURNED ||
        type == HealthDataType.TOTAL_CALORIES_BURNED) {
      return switch (unit) {
        HealthDataUnit.KILOCALORIE => raw,
        HealthDataUnit.JOULE => raw / 4184.0,
        _ => raw,
      };
    }
    return raw;
  }

  /// Attaches a heart rate reading to a route point when a matching HR sample
  /// exists within ±5 seconds.
  HealthRoutePoint _mergeHr({
    required WorkoutRouteLocation loc,
    required List<_HrSample> hrSamples,
  }) {
    const toleranceMs = 5000;
    final targetMs = loc.timestamp.millisecondsSinceEpoch;
    final index = _lowerBound(hrSamples, targetMs);
    final candidates = <_HrSample>[
      if (index > 0) hrSamples[index - 1],
      if (index < hrSamples.length) hrSamples[index],
    ];
    int? hr;
    var closestDiff = toleranceMs + 1;
    for (final sample in candidates) {
      final diff = (sample.time.millisecondsSinceEpoch - targetMs).abs();
      if (diff <= toleranceMs && diff < closestDiff) {
        hr = sample.bpm;
        closestDiff = diff;
      }
    }
    return HealthRoutePoint(
      latitude: loc.latitude,
      longitude: loc.longitude,
      time: loc.timestamp.toUtc(),
      elevation: loc.altitude,
      heartRate: hr,
    );
  }

  int _lowerBound(List<_HrSample> samples, int targetMs) {
    var low = 0;
    var high = samples.length;
    while (low < high) {
      final middle = low + (high - low) ~/ 2;
      if (samples[middle].time.millisecondsSinceEpoch < targetMs) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }
}

/// Lightweight heart-rate sample (private to this file).
class _HrSample {
  const _HrSample({required this.time, required this.bpm});
  final DateTime time;
  final int bpm;
}

/// A GPS route sample with its own time window, used to correlate it to a
/// workout (private to this file).
class _RouteData {
  const _RouteData({
    required this.start,
    required this.end,
    required this.workoutUuid,
    required this.locations,
  });
  final DateTime start;
  final DateTime end;
  final String? workoutUuid;
  final List<WorkoutRouteLocation> locations;
}

/// Tolerance applied to the workout window when correlating a route by time.
const int _routeMatchToleranceMs = 60000;

/// Decides whether a GPS route belongs to a workout.
///
/// When the route carries its owning workout's UUID (Android / Health Connect)
/// the match is exact. On iOS `HKWorkoutRoute` does not expose that UUID, so we
/// fall back to time-overlap: a route belongs to the workout whose time window
/// it overlaps (workouts do not overlap one another), with a small tolerance
/// to absorb clock/rounding differences between the route and workout samples.
@visibleForTesting
bool healthRouteMatchesWorkout({
  required String? routeWorkoutUuid,
  required DateTime routeStart,
  required DateTime routeEnd,
  required String workoutUuid,
  required DateTime workoutStart,
  required DateTime workoutEnd,
}) {
  if (routeWorkoutUuid != null) {
    return routeWorkoutUuid == workoutUuid;
  }
  final routeStartMs = routeStart.millisecondsSinceEpoch;
  final routeEndMs = routeEnd.millisecondsSinceEpoch;
  final windowStartMs =
      workoutStart.millisecondsSinceEpoch - _routeMatchToleranceMs;
  final windowEndMs =
      workoutEnd.millisecondsSinceEpoch + _routeMatchToleranceMs;
  return routeStartMs <= windowEndMs && windowStartMs <= routeEndMs;
}
