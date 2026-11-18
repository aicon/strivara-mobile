import 'package:strivara/core/services/app_infrastructure.dart';
import 'package:strivara/core/services/modules/activity_module.dart';
import 'package:strivara/core/services/modules/auth_module.dart';
import 'package:strivara/features/health/controllers/health_sync_controller.dart';
import 'package:strivara/features/health/repositories/health_import_repository.dart';
import 'package:strivara/features/health/repositories/health_sync_settings_repository.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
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
      diagnostics: _infra.diagnostics,
      resolveLocalizations: _resolveLocalizations,
      enabled: _infra.config.healthSyncEnabled,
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
      );
    }
    return const UnsupportedHealthPlatformAdapter();
  }
}
