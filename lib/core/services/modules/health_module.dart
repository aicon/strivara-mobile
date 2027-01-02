import 'dart:convert';

import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/core/services/app_infrastructure.dart';
import 'package:strivara/core/services/modules/activity_module.dart';
import 'package:strivara/core/services/modules/auth_module.dart';
import 'package:strivara/core/utils/scoped_storage_key.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/repositories/health_import_repository.dart';
import 'package:strivara/features/health/repositories/health_sync_settings_repository.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/health_body_metrics_cache.dart';
import 'package:strivara/features/health/services/health_package_platform_adapter.dart';
import 'package:strivara/features/health/services/health_platform_adapter.dart';
import 'package:strivara/features/health/services/health_sync_service.dart';
import 'package:strivara/features/health/services/health_workout_gpx_builder.dart';
import 'package:strivara/features/health/services/health_workout_write_service.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:health/health.dart';

/// Wires the Health platform sync feature (Apple HealthKit / Android Health
/// Connect): import provenance, sync settings, the sync service, write-on-stop,
/// and the route-owned sync controller.
///
/// Depends on [AppInfrastructure], [AuthModule] (for the active connection
/// profile), and [ActivityModule] (imported workouts become local activities
/// fed into the shared upload queue; recording stop triggers HC write).
class HealthModule {
  HealthModule({
    required AppInfrastructure infra,
    required AuthModule auth,
    required ActivityModule activity,
  }) : _infra = infra,
       _auth = auth,
       _activity = activity;

  final AppInfrastructure _infra;
  final AuthModule _auth;
  final ActivityModule _activity;

  late final HealthSyncSettingsRepository syncSettings =
      HealthSyncSettingsRepository(
        preferences: _infra.preferences,
        storage: _infra.secureStorage,
      );

  late final HealthImportRepository importRepository = HealthImportRepository();

  late final HealthWriteProvenanceRepository writeProvenance =
      HealthWriteProvenanceRepository(preferences: _infra.preferences);

  late final HealthPlatformAdapter _sharedAdapter = createPlatformAdapter();

  late final HealthWorkoutWriteService workoutWriteService =
      _buildWorkoutWriteService();

  late final HealthSyncService syncService = HealthSyncService(
    adapter: _sharedAdapter,
    importRepository: importRepository,
    localActivities: _activity.localActivities,
    uploadQueue: _activity.uploadQueue,
    gpxBuilder: const HealthWorkoutGpxBuilder(),
    syncSettings: syncSettings,
    diagnostics: _infra.diagnostics,
    healthSyncEnabled: _infra.config.healthSyncEnabled,
    activeConnectionProfile: _auth.session.getConnectionProfile,
    resolveLocalizations: _resolveLocalizations,
  );

  HealthWorkoutWriteService _buildWorkoutWriteService() {
    final service = HealthWorkoutWriteService(
      adapter: _sharedAdapter,
      provenance: writeProvenance,
      resolveBodyMetrics: _resolveBodyMetrics,
      diagnostics: _infra.diagnostics,
      resolveLocalizations: _resolveLocalizations,
      enabled: _infra.config.healthSyncEnabled,
      isWriteEnabled: _isWriteWorkoutsEnabled,
    );
    _activity.recordingController.configureHealthSessionMetricsResolver(
      ({
        required state,
        required startedAt,
        required endedAt,
      }) => service.resolveSessionMetrics(
        state,
        startedAt: startedAt,
        endedAt: endedAt,
      ),
    );
    // Bidirectional Health Connect: write completed recordings back (HC heart
    // attribution in Fit / Google Health, same model as Fitbit sync).
    _activity.recordingController.configureHealthWorkoutWriter(
      ({required state, required record, metrics}) =>
          service.writeCompletedRecording(
            state: state,
            record: record,
            metrics: metrics,
          ),
    );
    return service;
  }

  Future<bool> _isWriteWorkoutsEnabled() async {
    final profile = await _auth.session.getConnectionProfile();
    if (profile == null) return true;
    return syncSettings.isWriteWorkoutsEnabled(profile.id);
  }

  late final HealthBodyMetricsCache _bodyMetricsCache = HealthBodyMetricsCache(
    loader: _loadBodyMetricsForProfile,
  );

  Future<ActivityBodyMetrics> _resolveBodyMetrics() async {
    final connection = await _auth.session.getConnectionProfile();
    return _bodyMetricsCache.resolve(connection);
  }

  Future<ActivityBodyMetrics> _loadBodyMetricsForProfile(
    ConnectionProfile connection,
  ) async {
    final key = scopedStorageKey('activity_body_metrics', connection.id);
    Map<String, dynamic> cached = {};
    try {
      final raw = await _infra.secureStorage.read(key: key);
      if (raw != null) {
        cached = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      }
    } catch (_) {}
    try {
      final profile = await _auth.apiClient.getJsonObject(
        _infra.endpoints.profileEndpoint,
        failureCode: AppErrorCode.healthReadFailed,
        expectedOrigin: connection.origin,
        expectedProfileId: connection.id,
      );
      cached.addAll({
        'birthdate': profile['birthdate'],
        'gender': profile['gender'],
        'height': profile['height'],
      }..removeWhere((_, value) => value == null));
    } catch (_) {}
    try {
      final query = Uri(
        queryParameters: {'page_number': '1', 'num_records': '1'},
      ).query;
      final result = await _auth.apiClient.getJsonObject(
        '${_infra.endpoints.healthWeightEndpoint}?$query',
        failureCode: AppErrorCode.healthReadFailed,
        expectedOrigin: connection.origin,
        expectedProfileId: connection.id,
      );
      final records = result['records'];
      if (records is List && records.isNotEmpty && records.first is Map) {
        final value = (records.first as Map)['weight'];
        if (value is num && value > 0) cached['weight'] = value;
      }
    } catch (_) {}
    try {
      await _infra.secureStorage.write(key: key, value: jsonEncode(cached));
    } catch (_) {}
    final birthdate = DateTime.tryParse(cached['birthdate']?.toString() ?? '');
    final now = DateTime.now();
    final age = birthdate == null
        ? null
        : now.year - birthdate.year -
              ((now.month < birthdate.month ||
                      (now.month == birthdate.month && now.day < birthdate.day))
                  ? 1
                  : 0);
    final weight = cached['weight'];
    final height = cached['height'];
    return ActivityBodyMetrics(
      weightKg: weight is num ? weight.toDouble() : null,
      ageYears: age,
      heightCm: height is num ? height.toDouble() : null,
      gender: cached['gender']?.toString(),
    );
  }

  AppLocalizations _resolveLocalizations() {
    final selected = _infra.localeController.locale;
    final locale = selected ??
        WidgetsBinding.instance.platformDispatcher.locale;
    return lookupAppLocalizations(locale);
  }

  /// Creates a route-owned controller for health-platform workout sync.
  ///
  /// Health UI state contains profile-scoped rows and selections, so it must
  /// not outlive the route or survive a logout/login transition.
  HealthSyncController createSyncController() {
    return HealthSyncController(
      service: syncService,
      diagnostics: _infra.diagnostics,
      uploadCompletedSignal: _activity.uploadQueue.onDrainCompleted,
    );
  }

  /// Builds the concrete health-platform adapter for the current platform.
  ///
  /// Returns [HealthPackagePlatformAdapter] on Android/iOS; falls back to
  /// [UnsupportedHealthPlatformAdapter] on all other platforms (e.g. macOS,
  /// Linux, Windows, or the host test runner).
  HealthPlatformAdapter createPlatformAdapter() {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return HealthPackagePlatformAdapter(
        health: Health(),
        diagnostics: _infra.diagnostics,
        resolveBodyMetrics: _resolveBodyMetrics,
        writeProvenance: writeProvenance,
      );
    }
    return const UnsupportedHealthPlatformAdapter();
  }
}
