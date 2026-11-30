import 'dart:async';

// Recording type relationships (controller -> service -> recorder):
// the durable session model survives app restarts; the ephemeral state model
// drives the live UI.

import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/core/services/location_settings_builder.dart';
import 'package:strivara/core/utils/id_generation.dart';
import 'package:strivara/features/activity/models/activity_recording_error.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_upload_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/audio_announcement_config.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/activity/repositories/activity_retention_settings_repository.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/repositories/auto_pause_settings_repository.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/services/activity_gpx_builder.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/activity_stats_calculator.dart';
import 'package:strivara/features/activity/services/activity_upload_service.dart';
import 'package:strivara/features/activity/services/local_activity_summary_builder.dart';
import 'package:strivara/features/activity/services/movement_auto_pause_detector.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';
import 'package:strivara/shared/state/safe_notifier.dart';

class ActivityRecordingController extends SafeNotifier {
  ActivityRecordingController({
    required this._recordingService,
    ActivityGpxBuilder gpxBuilder = const ActivityGpxBuilder(),
    ActivityUploadService? uploadService,
    LocalActivityRepository? localActivityRepository,
    LocalActivitySummaryBuilder? localActivitySummaryBuilder,
    this._retentionSettingsRepository,
    this._autoPauseSettingsRepository,
    this._activityTypeSettingsRepository,
    Future<bool> Function()? isUploadAuthorized,
    Future<ConnectionProfile?> Function()? activeConnectionProfile,
    DiagnosticsRecorder? diagnostics,
    String Function()? localActivityIdProvider,
    DateTime Function()? now,
    Future<void> Function({
      required ActivityRecordingState state,
      required LocalActivityRecord record,
      HealthSessionMetrics? metrics,
    })?
    healthWorkoutWriter,
    this._ownsService = true,
  }) : _gpxBuilder = gpxBuilder,
       _uploadService = uploadService ?? ActivityUploadService(),
       _localActivityRepository =
           localActivityRepository ?? LocalActivityRepository(),
       _localActivitySummaryBuilder =
           localActivitySummaryBuilder ?? LocalActivitySummaryBuilder(),
       _isUploadAuthorized = isUploadAuthorized ?? _alwaysAuthorized,
       _activeConnectionProfile = activeConnectionProfile ?? _noActiveProfile,
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _localActivityIdProvider = localActivityIdProvider ?? localActivityId,
       _now = now ?? DateTime.now,
       _healthWorkoutWriter = healthWorkoutWriter {
    _stateSubscription = _recordingService.stateStream.listen((state) {
      _setState(state);
    });
  }

  static Future<bool> _alwaysAuthorized() async => true;
  static Future<ConnectionProfile?> _noActiveProfile() async => null;

  final ActivityRecordingService _recordingService;
  final ActivityGpxBuilder _gpxBuilder;
  final ActivityUploadService _uploadService;
  final LocalActivityRepository _localActivityRepository;
  final LocalActivitySummaryBuilder _localActivitySummaryBuilder;
  final ActivityRetentionSettingsRepository? _retentionSettingsRepository;
  final AutoPauseSettingsRepository? _autoPauseSettingsRepository;
  final ActivityTypeSettingsRepository? _activityTypeSettingsRepository;
  final Future<bool> Function() _isUploadAuthorized;
  final Future<ConnectionProfile?> Function() _activeConnectionProfile;
  final DiagnosticsRecorder _diagnostics;
  final String Function() _localActivityIdProvider;
  final DateTime Function() _now;
  Future<void> Function({
    required ActivityRecordingState state,
    required LocalActivityRecord record,
    HealthSessionMetrics? metrics,
  })?
  _healthWorkoutWriter;
  Future<HealthSessionMetrics> Function({
    required ActivityRecordingState state,
    required DateTime startedAt,
    required DateTime endedAt,
  })?
  _healthSessionMetricsResolver;
  final bool _ownsService;
  late final StreamSubscription<ActivityRecordingState> _stateSubscription;

  ActivityRecordingState _state = ActivityRecordingState();
  ActivityType _selectedActivityType = ActivityType.ride;

  /// Bumps when the user or a start picks a type, so a late preference
  /// restore cannot replace that choice with the first enabled type.
  int _selectionEpoch = 0;

  /// The picker or a start already chose a type in this process.
  ///
  /// A restore that began after that choice can still read the previous
  /// saved id (ride) and must not write it back over the choice.
  bool _typePinned = false;

  /// Widget finish saves, then releases the summary card so another activity
  /// can start. A map stop leaves that card up until the user dismisses it.
  bool _quietUploadUi = false;
  String? _completedGpx;
  String? _completedLocalActivityId;
  LocalActivityRecord? _completedLocalActivityRecord;
  ActivityUploadStatus _uploadStatus = ActivityUploadStatus.idle;
  AppException? _uploadError;
  Future<void>? _activeUpload;
  Future<bool>? _activeRecovery;
  Future<void>? _startInFlight;
  BackgroundLocationConfig? _backgroundConfig;
  String Function(ActivityType type, DateTime startedAt)? _activityTitleBuilder;

  ActivityRecordingState get state => _state;

  ActivityType get selectedActivityType => _selectedActivityType;

  String? get completedGpx => _completedGpx;

  String? get completedLocalActivityId => _completedLocalActivityId;

  ActivityUploadStatus get uploadStatus => _uploadStatus;

  /// True while a widget finish is saving and has not yet released the card.
  bool get quietUploadUi => _quietUploadUi;

  AppException? get uploadError => _uploadError;

  /// Supplies the localized notification text used to keep location tracking
  /// alive while the app is backgrounded during a recording.
  void configureBackgroundTracking(BackgroundLocationConfig config) {
    _backgroundConfig = config;
    _recordingService.configureBackgroundTracking(config);
  }

  /// Supplies the localized spoken-announcement configuration used for the
  /// next recording start. See `ActivityRecordingService.configureAudioAnnouncements`.
  void configureAudioAnnouncements(AudioAnnouncementConfig config) {
    _recordingService.configureAudioAnnouncements(config);
  }

  /// Supplies a localized GPX `<name>` builder (bridge-style period + type).
  ///
  /// Called from the map UI with the current app localizations. When null,
  /// GPX falls back to the English activity-type `apiValue`.
  void configureActivityTitleBuilder(
    String Function(ActivityType type, DateTime startedAt)? builder,
  ) {
    _activityTitleBuilder = builder;
  }

  /// Best-effort Health Connect / HealthKit writer invoked after a durable
  /// local save. Failures must not block upload; the writer swallows errors.
  void configureHealthWorkoutWriter(
    Future<void> Function({
      required ActivityRecordingState state,
      required LocalActivityRecord record,
      HealthSessionMetrics? metrics,
    })?
    writer,
  ) {
    _healthWorkoutWriter = writer;
  }

  /// Resolves phone step / calorie aggregates (and cadence steps) for GPX + HC.
  void configureHealthSessionMetricsResolver(
    Future<HealthSessionMetrics> Function({
      required ActivityRecordingState state,
      required DateTime startedAt,
      required DateTime endedAt,
    })?
    resolver,
  ) {
    _healthSessionMetricsResolver = resolver;
  }

  void selectActivityType(ActivityType type) {
    if (_state.isActive || _state.status == ActivityRecordingStatus.stopping) {
      return;
    }
    _typePinned = true;
    if (_selectedActivityType == type) {
      return;
    }
    _selectionEpoch++;
    _selectedActivityType = type;
    unawaited(_persistSelectedActivityType(type));
    notify();
  }

  /// Restores the last picker selection (or the first enabled type) after
  /// startup so a walk session does not silently snap back to ride.
  Future<void> restoreSelectedActivityType() async {
    final repo = _activityTypeSettingsRepository;
    if (repo == null || _typePinned || _blocksTypeRestore) return;
    final epoch = _selectionEpoch;
    final enabled = await repo.enabledOrderedTypes();
    if (enabled.isEmpty ||
        _typePinned ||
        _blocksTypeRestore ||
        epoch != _selectionEpoch) {
      return;
    }
    final last = await repo.lastSelectedType();
    if (_typePinned || _blocksTypeRestore || epoch != _selectionEpoch) return;
    final next = (last != null && enabled.contains(last))
        ? last
        : enabled.first;
    if (_selectedActivityType == next) return;
    _selectedActivityType = next;
    notify();
  }

  bool get _blocksTypeRestore {
    return _state.isActive ||
        _state.status == ActivityRecordingStatus.stopping ||
        _state.status == ActivityRecordingStatus.completed;
  }

  Future<void> _persistSelectedActivityType(ActivityType type) async {
    final repo = _activityTypeSettingsRepository;
    if (repo == null) return;
    try {
      await repo.setLastSelectedType(type);
    } catch (_) {
      // Preference write failure must not block recording UI.
    }
  }

  /// Starts a new recording, or joins an in-flight start for the same gate.
  ///
  /// Concurrent callers share one [_startInFlight] future (single-flight). No-op
  /// when a session is already [ActivityRecordingState.isActive], stopping, or
  /// completed (until discard/clear).
  Future<void> start(ActivityType type) {
    final inFlight = _startInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    if (_state.isActive ||
        _state.status == ActivityRecordingStatus.stopping ||
        _state.status == ActivityRecordingStatus.completed) {
      return Future<void>.value();
    }

    final flight = _startBody(type);
    _startInFlight = flight;
    flight.whenComplete(() {
      if (identical(_startInFlight, flight)) {
        _startInFlight = null;
      }
    });
    return flight;
  }

  Future<void> _startBody(ActivityType type) async {
    await _activeRecovery;
    if (_state.isActive ||
        _state.status == ActivityRecordingStatus.stopping ||
        _state.status == ActivityRecordingStatus.completed) {
      return;
    }
    _completedGpx = null;
    _completedLocalActivityId = null;
    _completedLocalActivityRecord = null;
    _quietUploadUi = false;
    _setUploadState(ActivityUploadStatus.idle);
    _typePinned = true;
    _selectionEpoch++;
    _selectedActivityType = type;
    unawaited(_persistSelectedActivityType(type));
    final localActivityId = _localActivityIdProvider();
    final profile = await _activeConnectionProfile();
    final autoPauseRepository = _autoPauseSettingsRepository;
    if (autoPauseRepository != null) {
      try {
        _recordingService.configureAutoPause(
          await autoPauseRepository.getConfig(),
        );
      } catch (_) {
        _recordingService.configureAutoPause(
          const MovementAutoPauseConfig(
            enabled: AutoPauseSettingsRepository.defaultEnabled,
            pauseDelay: Duration(
              seconds: AutoPauseSettingsRepository.defaultDelaySeconds,
            ),
          ),
        );
      }
    }
    await _recordingService.start(
      activityType: type,
      backgroundConfig: _backgroundConfig,
      localSessionId: localActivityId,
      connectionOrigin: profile?.origin,
      connectionProfileId: profile?.id,
    );
    _selectedActivityType =
        _recordingService.state.activityType ?? _selectedActivityType;
    _setState(_recordingService.state);
    if (_recordingService.state.status == ActivityRecordingStatus.completed) {
      await _finalizeCompletedState(_recordingService.state);
    }
  }

  /// Widget-ready entry: attach to an active/recovered session, or start one.
  ///
  /// If a recording is already active (including [ActivityRecordingStatus.starting]),
  /// returns without starting another. Otherwise attempts recovery of a durable
  /// session, and only then starts [type] when still idle.
  Future<void> openActiveOrStart(ActivityType type) async {
    if (_state.isActive) {
      return;
    }
    final recovered = await recoverActiveRecording();
    if (recovered && _state.isActive) {
      return;
    }
    if (_state.isActive ||
        _state.status == ActivityRecordingStatus.stopping ||
        _state.status == ActivityRecordingStatus.completed) {
      return;
    }
    await start(type);
  }

  /// Attempts to restore a recoverable active recording left behind by a
  /// previous app run (e.g. after the process was killed mid-recording).
  ///
  /// Returns `true` when an active or completed recording was restored.
  Future<bool> recoverActiveRecording() {
    final existing = _activeRecovery;
    if (existing != null) {
      return existing;
    }
    final recovery = _recoverActiveRecording().whenComplete(() {
      _activeRecovery = null;
    });
    _activeRecovery = recovery;
    return recovery;
  }

  Future<bool> _recoverActiveRecording() async {
    final recovered = await _recordingService.recoverActiveSession();
    if (recovered) {
      _selectedActivityType =
          _recordingService.state.activityType ?? _selectedActivityType;
      _setState(_recordingService.state);
      if (_recordingService.state.status == ActivityRecordingStatus.completed) {
        await _finalizeCompletedState(_recordingService.state);
      }
    }
    return recovered;
  }

  Future<void> pause() async {
    await _recordingService.pause();
    _setState(_recordingService.state);
  }

  Future<void> resume() async {
    if (_state.canRecover &&
        _recordingService.state.status == ActivityRecordingStatus.completed) {
      await _finalizeCompletedState(_recordingService.state);
      return;
    }
    await _recordingService.resume();
    _setState(_recordingService.state);
    if (_recordingService.state.status == ActivityRecordingStatus.completed) {
      await _finalizeCompletedState(_recordingService.state);
    }
  }

  Future<void> stop({bool quietUploadUi = false}) async {
    if (quietUploadUi) {
      _quietUploadUi = true;
    }
    await _recordingService.stop();
    final completedState = _recordingService.state;
    if (completedState.status == ActivityRecordingStatus.completed) {
      await _finalizeCompletedState(completedState);
      return;
    }
    _completedGpx = null;
    _completedLocalActivityId = null;
    _completedLocalActivityRecord = null;
    _setState(completedState);
  }

  Future<void> _finalizeCompletedState(
    ActivityRecordingState completedState,
  ) async {
    final metrics = await _resolveSessionMetrics(completedState);
    final gpx = _buildCompletedGpx(
      completedState,
      caloriesKcal: metrics.energyKilocalories?.round(),
      stepsCount: metrics.stepsCount,
    );
    if (gpx == null) {
      return;
    }
    final localRecord = await _saveCompletedActivity(completedState, gpx);
    if (localRecord == null) {
      return;
    }
    await _recordingService.acknowledgeFinalized();
    _setState(
      completedState.copyWith(localActivityId: localRecord.id),
      isDurablyFinalized: true,
    );
    final healthWriter = _healthWorkoutWriter;
    if (healthWriter != null) {
      unawaited(
        healthWriter(
          state: completedState,
          record: localRecord,
          metrics: metrics,
        ),
      );
    }
    if (_quietUploadUi) {
      // The activity is already in local storage. Release the completed card
      // now so the map and the widget can start another recording. The upload
      // keeps the record it captured and does not need this card.
      if (await _isUploadAuthorized()) {
        final upload = uploadCompletedGpx();
        await clearCompleted();
        unawaited(upload);
      } else {
        await clearCompleted();
      }
      return;
    }
    if (await _isUploadAuthorized()) {
      unawaited(uploadCompletedGpx());
    }
  }

  Future<HealthSessionMetrics> _resolveSessionMetrics(
    ActivityRecordingState state,
  ) async {
    final resolver = _healthSessionMetricsResolver;
    final startedAt = state.startedAt;
    final endedAt = state.endedAt;
    if (resolver != null && startedAt != null && endedAt != null) {
      try {
        return await resolver(
          state: state,
          startedAt: startedAt,
          endedAt: endedAt,
        );
      } catch (_) {
        // Fall through to local distance / HR estimates.
      }
    }
    return _localSessionMetrics(state);
  }

  HealthSessionMetrics _localSessionMetrics(ActivityRecordingState state) {
    final stats = ActivityStatsCalculator().calculate(
      state.segments,
      activityType: state.activityType,
    );
    final startedAt = state.startedAt;
    final endedAt = state.endedAt;
    final wallSeconds = (startedAt != null && endedAt != null)
        ? endedAt.difference(startedAt).inSeconds
        : 0;
    final durationSeconds = stats.durationSeconds > 0
        ? stats.durationSeconds
        : (state.elapsedDurationSeconds > 0
              ? state.elapsedDurationSeconds
              : (wallSeconds > 0 ? wallSeconds : 0));
    return const ActivityRecordingMetrics().resolve(
      state: state,
      distanceMeters: stats.distanceMeters,
      durationSeconds: durationSeconds,
      averageHeartRateBpm: stats.averageHeartRateBpm,
    );
  }

  Future<void> discard() async {
    try {
      final localActivityId =
          _completedLocalActivityId ?? _state.localActivityId;
      if (localActivityId != null) {
        await _localActivityRepository.delete(localActivityId);
      }
    } on AppException catch (error) {
      _setUploadState(ActivityUploadStatus.cleanupFailed, error: error);
      return;
    }
    _completedGpx = null;
    _completedLocalActivityId = null;
    _completedLocalActivityRecord = null;
    _quietUploadUi = false;
    _setUploadState(ActivityUploadStatus.idle);
    await _recordingService.discard();
    _setState(_recordingService.state);
  }

  Future<void> clearCompleted() async {
    _completedGpx = null;
    _completedLocalActivityId = null;
    _completedLocalActivityRecord = null;
    _quietUploadUi = false;
    _setUploadState(ActivityUploadStatus.idle);
    await _recordingService.discard();
    _setState(_recordingService.state);
  }

  Future<void> uploadCompletedGpx() {
    if (_uploadStatus == ActivityUploadStatus.uploading) {
      return _activeUpload ?? Future<void>.value();
    }
    final localActivityId = _completedLocalActivityId ?? _state.localActivityId;
    if (localActivityId == null ||
        _state.status != ActivityRecordingStatus.completed) {
      return Future<void>.value();
    }
    final cached = _completedLocalActivityRecord;
    final preset = cached != null && cached.id == localActivityId
        ? cached
        : null;

    final upload = _uploadCompletedGpx(presetRecord: preset);
    _activeUpload = upload.whenComplete(() => _activeUpload = null);
    return _activeUpload!;
  }

  Future<bool> openLocationSettings() {
    return _recordingService.openAppSettings();
  }

  Future<bool> isBackgroundTrackingReady() {
    return _recordingService.isBackgroundTrackingReady();
  }

  Future<bool> requestBackgroundTrackingPermission() {
    return _recordingService.requestBackgroundTrackingPermission();
  }

  String? _buildCompletedGpx(
    ActivityRecordingState completedState, {
    int? caloriesKcal,
    int? stepsCount,
  }) {
    try {
      final startedAt =
          completedState.startedAt ??
          (completedState.points.isNotEmpty
              ? completedState.points.first.timestamp
              : null);
      final type = completedState.activityType ?? _selectedActivityType;
      final trackName = startedAt == null
          ? null
          : _activityTitleBuilder?.call(type, startedAt);
      final gpx = _gpxBuilder.build(
        completedState,
        trackName: trackName,
        caloriesKcal: caloriesKcal,
        stepsCount: stepsCount,
        heldSensorPoints: _recordingService.heldSensorPoints,
      );
      _completedGpx = gpx;
      return gpx;
    } catch (error) {
      // Sanitized breadcrumb only — record the error type, never coordinates,
      // so a field report can pinpoint a GPX-generation failure (the one path
      // that can lose a just-finished workout) without leaking GPS data.
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.activityGpxGenerationFailed,
        details: {'type': error.runtimeType.toString()},
      );
      _completedGpx = null;
      _setState(
        completedState.copyWith(
          status: ActivityRecordingStatus.failed,
          lastError: ActivityRecordingError.gpxGenerationFailed,
        ),
      );
      return null;
    }
  }

  Future<LocalActivityRecord?> _saveCompletedActivity(
    ActivityRecordingState completedState,
    String gpx,
  ) async {
    try {
      final createdAt = _now().toUtc();
      final localActivityId =
          _recordingService.localSessionId ?? _localActivityIdProvider();
      final gpxFileName = await _localActivityRepository.writeGpx(
        id: localActivityId,
        gpx: gpx,
      );
      final localRecord = _localActivitySummaryBuilder
          .build(
            state: completedState,
            id: localActivityId,
            gpxFileName: gpxFileName,
            createdAt: createdAt,
          )
          .copyWith(
            connectionOrigin: _recordingService.connectionOrigin,
            connectionProfileId: _recordingService.connectionProfileId,
          );
      await _localActivityRepository.upsert(localRecord);
      _completedLocalActivityId = localRecord.id;
      _completedLocalActivityRecord = localRecord;
      return localRecord;
    } on AppException catch (error) {
      _failLocalSave(completedState, error);
      return null;
    } catch (error) {
      _failLocalSave(
        completedState,
        AppException(AppErrorCode.activityLocalSaveFailed, cause: error),
      );
      return null;
    }
  }

  void _failLocalSave(
    ActivityRecordingState completedState,
    AppException error,
  ) {
    _completedGpx = null;
    _completedLocalActivityId = null;
    _completedLocalActivityRecord = null;
    _setUploadState(ActivityUploadStatus.failed, error: error);
    _setState(
      completedState.copyWith(
        status: ActivityRecordingStatus.failed,
        lastError: ActivityRecordingError.localSaveFailed,
      ),
    );
  }

  Future<void> _uploadCompletedGpx({LocalActivityRecord? presetRecord}) async {
    _setUploadState(ActivityUploadStatus.uploading);
    try {
      final record = presetRecord ?? await _completedRecordForUpload();
      final uploaded = await _uploadService.performUploadAttempt(
        record: record,
        repository: _localActivityRepository,
        retentionRepository: _retentionSettingsRepository,
        now: _now,
      );
      _completedLocalActivityRecord = uploaded;
      if (uploaded.lastUploadErrorCode ==
          AppErrorCode.activityGpxCleanupFailed) {
        _setUploadState(
          ActivityUploadStatus.cleanupFailed,
          error: const AppException(AppErrorCode.activityGpxCleanupFailed),
        );
        return;
      }
      _setUploadState(ActivityUploadStatus.uploaded);
    } catch (error) {
      final appError = error is AppException
          ? error
          : AppException(AppErrorCode.activityUploadFailed, cause: error);
      _uploadError = appError;
      _setUploadState(ActivityUploadStatus.failed, error: appError);
    } finally {
      // Queue drain may have won the race; prefer durable DB truth.
      await syncUploadUiFromLocalRecord();
    }
  }

  /// Aligns the map completion overlay with SQLite after a background drain
  /// (or a concurrent upload) marked the local row uploaded/failed.
  Future<void> syncUploadUiFromLocalRecord() async {
    if (_state.status != ActivityRecordingStatus.completed) return;
    final id = _completedLocalActivityId ?? _state.localActivityId;
    if (id == null) return;
    if (_uploadStatus == ActivityUploadStatus.uploading) return;

    final record = await _localActivityRepository.get(id);
    if (record == null) return;
    _completedLocalActivityRecord = record;

    switch (record.uploadStatus) {
      case LocalActivityUploadStatus.uploaded:
        if (record.lastUploadErrorCode ==
            AppErrorCode.activityGpxCleanupFailed) {
          _setUploadState(
            ActivityUploadStatus.cleanupFailed,
            error: const AppException(AppErrorCode.activityGpxCleanupFailed),
          );
        } else {
          _setUploadState(ActivityUploadStatus.uploaded);
        }
      case LocalActivityUploadStatus.failed:
        _setUploadState(
          ActivityUploadStatus.failed,
          error: record.lastUploadErrorCode != null
              ? AppException(record.lastUploadErrorCode!)
              : _uploadError,
        );
      case LocalActivityUploadStatus.pending:
        break;
    }
  }

  Future<LocalActivityRecord> _completedRecordForUpload() async {
    final localActivityId = _completedLocalActivityId ?? _state.localActivityId;
    if (localActivityId == null) {
      throw const AppException(AppErrorCode.activityLocalActivityNotFound);
    }
    final cachedRecord = _completedLocalActivityRecord;
    if (cachedRecord != null && cachedRecord.id == localActivityId) {
      return cachedRecord;
    }
    final record = await _localActivityRepository.get(localActivityId);
    if (record == null) {
      throw const AppException(AppErrorCode.activityLocalActivityNotFound);
    }
    _completedLocalActivityRecord = record;
    return record;
  }

  /// Updates the recorded state and notifies listeners.
  ///
  /// Failed finalization remains visible until an explicit retry has committed
  /// the activity durably. Recorder events alone cannot claim save success.
  void _setState(
    ActivityRecordingState state, {
    bool isDurablyFinalized = false,
  }) {
    if (!isDurablyFinalized &&
        _state.status == ActivityRecordingStatus.failed &&
        (_state.lastError == ActivityRecordingError.localSaveFailed ||
            _state.lastError == ActivityRecordingError.gpxGenerationFailed) &&
        (state.status == ActivityRecordingStatus.stopping ||
            state.status == ActivityRecordingStatus.completed)) {
      return;
    }
    if (state.status == ActivityRecordingStatus.completed &&
        state.localActivityId == null &&
        _state.localActivityId != null) {
      state = state.copyWith(localActivityId: _state.localActivityId);
    }
    _state = state;
    notify();
  }

  void _setUploadState(ActivityUploadStatus status, {AppException? error}) {
    _uploadStatus = status;
    _uploadError = error;
    notify();
  }

  @override
  void dispose() {
    unawaited(_stateSubscription.cancel());
    if (_ownsService) {
      _recordingService.dispose();
    }
    super.dispose();
  }
}
