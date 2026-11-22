import 'dart:async';

import 'package:async/async.dart';
import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/app_infrastructure.dart';
import 'package:strivara/core/services/modules/auth_module.dart';
import 'package:strivara/core/services/modules/sensors_module.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/controllers/local_activity_history_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/recorded_sensor_sample.dart';
import 'package:strivara/features/activity/repositories/activity_retention_settings_repository.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/repositories/auto_pause_settings_repository.dart';
import 'package:strivara/features/activity/repositories/audio_announcement_settings_repository.dart';
import 'package:strivara/features/activity/repositories/connection_cue_settings_repository.dart';
import 'package:strivara/features/activity/repositories/file_active_activity_store.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/repositories/sqflite_activity_store.dart';
import 'package:strivara/features/activity/services/activity_location_recorder.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/activity_upload_queue.dart';
import 'package:strivara/features/activity/services/activity_upload_service.dart';
import 'package:strivara/features/activity/services/audio_announcement_preview_adapter.dart';
import 'package:strivara/features/activity/services/geolocator_activity_location_recorder.dart';
import 'package:strivara/features/activity/services/local_activity_gpx_storage.dart';
import 'package:strivara/features/activity/services/native_activity_recorder_channel.dart';
import 'package:strivara/core/services/platform/share_service.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/settings/controllers/audio_announcement_settings_controller.dart';
import 'package:strivara/features/settings/controllers/connection_cue_settings_controller.dart';
import 'package:flutter/foundation.dart';

/// Wires the activity recording + upload feature: local storage, the durable
/// upload queue, the app-lifetime recording controller, and the platform
/// recorder.
///
/// Also owns the bridge to the sensors feature: it fans the per-kind sensor
/// streams into the recording pipeline, hands sensors off to the native
/// recorder on Android, and reconnects them once a recording releases the
/// handoff. Depends on [AppInfrastructure], [AuthModule], and [SensorsModule].
class ActivityModule {
  ActivityModule({
    required AppInfrastructure infra,
    required AuthModule auth,
    required SensorsModule sensors,
  }) : _infra = infra,
       _auth = auth,
       _sensors = sensors;

  final AppInfrastructure _infra;
  final AuthModule _auth;
  final SensorsModule _sensors;

  late final ActivityUploadService upload = ActivityUploadService(
    uploadFile: _auth.apiClient.uploadFile,
    config: ActivityUploadConfig.fromEndpoints(_infra.endpoints),
    retryPolicy: const ActivityUploadRetryPolicy(maxAttempts: 3),
    activeConnectionProfile: _auth.session.getConnectionProfile,
    fetchIngestionJob: (endpoint, {expectedOrigin, expectedProfileId}) =>
        _auth.apiClient.getJsonObject(
          endpoint,
          failureCode: AppErrorCode.activityUploadFailed,
          expectedOrigin: expectedOrigin,
          expectedProfileId: expectedProfileId,
        ),
  );

  late final LocalActivityGpxStorage gpxStorage = LocalActivityGpxStorage();

  late final LocalActivityRepository localActivities = LocalActivityRepository(
    gpxStorage: gpxStorage,
    store: SqfliteActivityStore(),
  );

  late final ActivityRetentionSettingsRepository retentionSettings =
      ActivityRetentionSettingsRepository(preferences: _infra.preferences);

  late final ActivityTypeSettingsRepository activityTypeSettings =
      ActivityTypeSettingsRepository(preferences: _infra.preferences);

  late final AudioAnnouncementSettingsRepository audioAnnouncementSettings =
      AudioAnnouncementSettingsRepository(preferences: _infra.preferences);

  late final ConnectionCueSettingsRepository connectionCueSettings =
      ConnectionCueSettingsRepository(preferences: _infra.preferences);

  late final ConnectionCueSettingsController connectionCueSettingsController =
      ConnectionCueSettingsController(repository: connectionCueSettings);

  /// App-lifetime controller for the audio-announcement preferences. Owned
  /// here (not the settings screen) so the value configured for the next
  /// recording start always reflects the latest saved preference, even if the
  /// settings screen was never opened this session.
  late final AudioAnnouncementSettingsController
  audioAnnouncementSettingsController = AudioAnnouncementSettingsController(
    repository: audioAnnouncementSettings,
    previewAdapter: createAudioAnnouncementPreviewAdapter(),
  );

  /// Builds the announcement preview adapter for the current platform. Only
  /// Android and iOS host the native speech engine.
  AudioAnnouncementPreviewAdapter createAudioAnnouncementPreviewAdapter() {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return MethodChannelAudioAnnouncementPreviewAdapter();
    }
    return const UnsupportedAudioAnnouncementPreviewAdapter();
  }

  late final AutoPauseSettingsRepository autoPauseSettings =
      AutoPauseSettingsRepository(preferences: _infra.preferences);

  /// App-lifetime durable upload queue. Drains locally-stored activities whose
  /// upload has not yet succeeded; triggered on app-resume (see `app.dart`) and
  /// whenever connectivity is restored.
  late final ActivityUploadQueue uploadQueue = ActivityUploadQueue(
    repository: localActivities,
    uploadService: upload,
    retentionSettingsRepository: retentionSettings,
    isUploadAuthorized: _auth.service.isAuthenticated,
    activeConnectionProfile: _auth.session.getConnectionProfile,
    diagnostics: _infra.diagnostics,
    connectivitySignal: _infra.connectivity.onOnlineChanged,
  );

  /// App-lifetime controller for the active recording session. Owned here so it
  /// survives tab navigation and can be used by non-map screens. Consumers
  /// obtain it from the app scope and must NOT dispose it.
  late final ActivityRecordingController recordingController =
      _buildRecordingController();

  ActivityRecordingController _buildRecordingController() {
    final controller = ActivityRecordingController(
      recordingService: createRecordingService(),
      uploadService: upload,
      localActivityRepository: localActivities,
      retentionSettingsRepository: retentionSettings,
      autoPauseSettingsRepository: autoPauseSettings,
      activityTypeSettingsRepository: activityTypeSettings,
      isUploadAuthorized: _auth.service.isAuthenticated,
      activeConnectionProfile: _auth.session.getConnectionProfile,
      diagnostics: _infra.diagnostics,
    );
    // When a recording ends, the native recorder releases the sensor handoff;
    // bring the Dart-side sensor links back so they are ready again without the
    // user reconnecting on the Sensors screen.
    controller.addListener(
      () => _handleRecordingStatusForSensors(controller.state.status),
    );
    // Background drain can mark the row uploaded while the map overlay still
    // says "ready" — sync UI from SQLite when the queue finishes.
    uploadQueue.onDrainCompleted.listen((_) {
      unawaited(controller.syncUploadUiFromLocalRecord());
    });
    return controller;
  }

  /// Builds a route-owned [LocalActivityHistoryController].
  ///
  /// [removeImportProvenance] clears any health-import provenance when a local
  /// activity is deleted; the composition root supplies the health default.
  /// Other overrides (typically injected in tests) take precedence over the
  /// app-lifetime services wired here.
  LocalActivityHistoryController createHistoryController({
    required Future<void> Function(String localActivityId)
    removeImportProvenance,
    LocalActivityRepository? repository,
    ActivityUploadService? uploadService,
    ShareService? shareService,
    ActivityRetentionSettingsRepository? retentionSettingsRepository,
  }) {
    return LocalActivityHistoryController(
      repository: repository ?? localActivities,
      uploadService: uploadService ?? upload,
      shareService: shareService ?? _infra.share,
      retentionSettingsRepository:
          retentionSettingsRepository ?? retentionSettings,
      diagnostics: _infra.diagnostics,
      removeImportProvenance: removeImportProvenance,
    );
  }

  /// Builds the active-recording recorder for the current platform.
  ///
  /// Android and iOS use the native background-capable recorder. Other
  /// environments (such as the test/host runtime) fall back to the geolocator
  /// recorder backed by the durable [FileActiveActivityStore].
  ActivityLocationRecorder createLocationRecorder({
    LocationService? locationService,
  }) {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return NativeActivityRecorderChannel();
    }
    return GeolocatorActivityLocationRecorder(
      store: FileActiveActivityStore(diagnostics: _infra.diagnostics),
      locationService: locationService ?? _infra.location,
      diagnostics: _infra.diagnostics,
    );
  }

  /// Assembles a ready-to-use [ActivityRecordingService] for the current
  /// platform, wiring the correct recorder and the sensor sources.
  ActivityRecordingService createRecordingService({
    LocationService? locationService,
  }) {
    final loc = locationService ?? _infra.location;
    final usesNativeHeartRate = usesNativeHeartRateHandoff(
      defaultTargetPlatform,
    );
    final recorder = createLocationRecorder(locationService: loc);
    return ActivityRecordingService(
      diagnostics: _infra.diagnostics,
      locationService: loc,
      recorder: recorder,
      // Durable native sensor-sample log exists on iOS only. Android's
      // ActivityRecorderChannel has no appendSensorSample handler — invoking it
      // returns notImplemented and the recording service maps that to
      // localSaveFailed as soon as live HR arrives (Polar connected + start).
      // Keep samples in the Dart buffer and stamp them onto GPS points instead.
      sensorRecorder: switch (recorder) {
        final ActivitySensorRecorder sensorRecorder
            when !usesNativeHeartRate &&
                defaultTargetPlatform == TargetPlatform.iOS =>
          sensorRecorder,
        _ => null,
      },
      // Dart owns BLE during recording on every platform (see
      // [usesNativeHeartRateHandoff]). Live readings feed the UI and are
      // overlaid onto track points; the native FGS still owns GPS only.
      sensorReadings: usesNativeHeartRate ? null : _mergedSensorReadings(),
      prepareSensorSources: usesNativeHeartRate
          ? _nativeSensorSourcePreparers()
          : const {},
    );
  }

  /// Merges every Dart-side sensor stream into one [RecordedSensorSample]
  /// stream for the recording pipeline, tagging each reading with its kind.
  Stream<RecordedSensorSample> _mergedSensorReadings() {
    return StreamGroup.merge<RecordedSensorSample>([
      for (final entry in _sensors.services.entries)
        entry.value.measurements.map(
          (measurement) => RecordedSensorSample(
            kind: _recordedKindFor(entry.key),
            timestamp: measurement.timestamp,
            value: measurement.value,
          ),
        ),
    ]);
  }

  /// Native (Android) device-id resolvers per sensor kind, used to hand each
  /// paired sensor off to the foreground-service recorder at recording start.
  Map<RecordedSensorKind, Future<String?> Function()>
  _nativeSensorSourcePreparers() {
    return <RecordedSensorKind, Future<String?> Function()>{
      for (final kind in SensorMeasurementKind.values)
        _recordedKindFor(kind): () => _sensors.prepareNativeSource(kind),
    };
  }

  /// Maps a sensor-layer [SensorMeasurementKind] to the activity-layer
  /// [RecordedSensorKind] the recording pipeline consumes.
  RecordedSensorKind _recordedKindFor(SensorMeasurementKind kind) {
    return switch (kind) {
      SensorMeasurementKind.heartRate => RecordedSensorKind.heartRate,
      SensorMeasurementKind.power => RecordedSensorKind.power,
      SensorMeasurementKind.cadence => RecordedSensorKind.cadence,
    };
  }

  /// Whether the external sensor services may auto-reconnect right now.
  ///
  /// When native handoff is enabled, Dart must not reclaim the GATT link while
  /// recording/paused/stopping. With handoff disabled (current default), Dart
  /// owns the sensors for the whole session so reconnect is always allowed.
  bool canAutoReconnectSensors() {
    if (!usesNativeHeartRateHandoff(defaultTargetPlatform)) {
      return true;
    }
    final status = recordingController.state.status;
    return status != ActivityRecordingStatus.recording &&
        status != ActivityRecordingStatus.paused &&
        status != ActivityRecordingStatus.stopping;
  }

  ActivityRecordingStatus? _previousRecordingStatus;

  /// Reconnects the remembered external sensors when a recording leaves the
  /// phase that owns them (recording/paused/stopping) for a terminal one
  /// (completed/failed/idle). By this point the native recorder has released the
  /// BLE links, so the Dart side can reclaim them. No-ops on the non-native
  /// path, where the links were never handed off.
  void _handleRecordingStatusForSensors(ActivityRecordingStatus status) {
    final previous = _previousRecordingStatus;
    _previousRecordingStatus = status;
    if (heartRateHandoffReleased(previous, status)) {
      unawaited(_sensors.reconnectRemembered());
    }
  }

  /// Whether [platform] hands the paired sensors off to the native recorder for
  /// the duration of a recording.
  ///
  /// Historically Android disconnected Dart BLE and reconnected from
  /// [ActivityRecorderService] so the `connectedDevice` FGS owned the GATT
  /// link. Polar A370 (and similar) still failed that native reconnect after
  /// handoff — live HR dropped on activity start and only returned after stop
  /// when Dart reclaimed the link. Android therefore keeps the Dart
  /// (`universal_ble`) connection for the whole recording (same as iOS); the
  /// location FGS still keeps the process alive for GPS. Native GATT clients
  /// remain in tree for a future opt-in once Polar reconnect is proven.
  @visibleForTesting
  static bool usesNativeHeartRateHandoff(TargetPlatform platform) => false;

  /// Whether a recording status transition from [previous] to [current] means
  /// the native sensor handoff has just been released (the recording left the
  /// recording/paused/stopping phase for a terminal one).
  @visibleForTesting
  static bool heartRateHandoffReleased(
    ActivityRecordingStatus? previous,
    ActivityRecordingStatus current,
  ) {
    if (previous == null) {
      return false;
    }
    const owningSensor = {
      ActivityRecordingStatus.recording,
      ActivityRecordingStatus.paused,
      ActivityRecordingStatus.stopping,
    };
    return owningSensor.contains(previous) && !owningSensor.contains(current);
  }
}
