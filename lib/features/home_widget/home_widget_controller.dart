import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:strivara/core/models/measurement_system.dart';
import 'package:strivara/core/navigation/app_tab_controller.dart';
import 'package:strivara/core/services/auth_service.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_week_summary.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/services/activity_stats_calculator.dart';
import 'package:strivara/features/activity/services/activity_summaries_service.dart';
import 'package:strivara/features/activity/services/activity_upload_queue.dart';
import 'package:strivara/features/activity/widgets/activity_type_label.dart';
import 'package:strivara/features/home_widget/home_widget_platform.dart';
import 'package:strivara/features/home_widget/home_widget_snapshot.dart';
import 'package:strivara/features/home_widget/weekly_progress.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/features/settings/controllers/measurement_system_controller.dart';
import 'package:strivara/l10n/app_localizations.dart';

/// Orchestrates Android home-widget snapshots and deep-link actions.
class HomeWidgetController {
  HomeWidgetController({
    required ActivityRecordingController recording,
    required LocalActivityRepository localActivities,
    required ActivityTypeSettingsRepository activityTypes,
    required MeasurementSystemController measurement,
    required AppTabController tabs,
    required SensorService heartRateSensor,
    required AppLocalizations Function() l10nProvider,
    required String Function() localeTagProvider,
    AuthService? auth,
    ActivitySummariesService? summaries,
    ActivityUploadQueue? uploadQueue,
    Future<ActivityWeekSummary?> Function(DateTime now)? serverWeek,
    HomeWidgetPlatform? platform,
    ActivityStatsCalculator? statsCalculator,
    DateTime Function()? now,
  }) : _recording = recording,
       _localActivities = localActivities,
       _activityTypes = activityTypes,
       _measurement = measurement,
       _tabs = tabs,
       _heartRateSensor = heartRateSensor,
       _l10nProvider = l10nProvider,
       _localeTagProvider = localeTagProvider,
       _auth = auth,
       _summaries = summaries,
       _uploadQueue = uploadQueue,
       _serverWeek = serverWeek,
       _platform = platform ?? MethodChannelHomeWidgetPlatform(),
       _stats = statsCalculator ?? ActivityStatsCalculator(),
       _now = now ?? DateTime.now;

  final ActivityRecordingController _recording;
  final LocalActivityRepository _localActivities;
  final ActivityTypeSettingsRepository _activityTypes;
  final MeasurementSystemController _measurement;
  final AppTabController _tabs;
  final SensorService _heartRateSensor;
  final AppLocalizations Function() _l10nProvider;
  final String Function() _localeTagProvider;
  final AuthService? _auth;
  final ActivitySummariesService? _summaries;
  final ActivityUploadQueue? _uploadQueue;
  final Future<ActivityWeekSummary?> Function(DateTime now)? _serverWeek;

  /// Last week the server returned. A later refresh that cannot reach the
  /// server keeps this, so the widget does not drop to the smaller local sum.
  WeeklyProgress? _cachedServerWeek;
  final HomeWidgetPlatform _platform;
  final ActivityStatsCalculator _stats;
  final DateTime Function() _now;

  StreamSubscription<Uri>? _actions;
  StreamSubscription<void>? _uploadDrainSub;
  StreamSubscription<SensorConnectionStatus>? _heartRateStatusSub;
  StreamSubscription<SensorMeasurement>? _heartRateSampleSub;
  Timer? _tick;
  var _started = false;

  /// Monotonic id so a slower guest refresh cannot overwrite a newer snapshot.
  var _refreshGeneration = 0;

  Future<void> start() async {
    if (_started) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        _platform is MethodChannelHomeWidgetPlatform) {
      return;
    }
    _started = true;
    _recording.addListener(_onRecordingChanged);
    _activityTypes.addListener(_onTypesChanged);
    _measurement.addListener(_scheduleRefresh);
    _heartRateStatusSub = _heartRateSensor.connectionStatus.listen((_) {
      _scheduleRefresh();
    });
    _heartRateSampleSub = _heartRateSensor.measurements.listen((_) {
      _scheduleRefresh();
    });
    _actions = _platform.actionStream.listen(_handleActionUri);
    _uploadDrainSub = _uploadQueue?.onDrainCompleted.listen((_) {
      _scheduleRefresh();
    });
    await _syncCatalog();
    await refresh();
    _restartTick();
  }

  void dispose() {
    _recording.removeListener(_onRecordingChanged);
    _activityTypes.removeListener(_onTypesChanged);
    _measurement.removeListener(_scheduleRefresh);
    _heartRateStatusSub?.cancel();
    _heartRateSampleSub?.cancel();
    _actions?.cancel();
    _uploadDrainSub?.cancel();
    _tick?.cancel();
  }

  Future<void> refresh() async {
    final generation = ++_refreshGeneration;
    final configured = await _platform.readConfiguredTypes();
    if (generation != _refreshGeneration) return;
    final state = _recording.state;
    final configuredType = await _configuredType(configured);
    final sessionType = state.activityType;
    final bindsSessionType =
        sessionType != null &&
        state.status != ActivityRecordingStatus.idle &&
        state.status != ActivityRecordingStatus.failed;
    final type = bindsSessionType ? sessionType : configuredType;
    final l10n = _l10nProvider();
    final imperial = _measurement.resolve(null) == MeasurementSystem.imperial;
    final weekly = await _resolveWeeklyProgress(type);
    if (generation != _refreshGeneration) return;
    final live = _recording.state;
    final liveSessionType = live.activityType;
    final liveBindsSession =
        liveSessionType != null &&
        live.status != ActivityRecordingStatus.idle &&
        live.status != ActivityRecordingStatus.failed;
    final shownType = liveBindsSession ? liveSessionType : type;
    final mode = HomeWidgetSnapshot.modeFor(live);
    final stats = _stats.calculate(
      live.segments,
      activityType: shownType,
      asOf: live.status == ActivityRecordingStatus.recording
          ? live.lastLocationFixAt
          : null,
    );
    final lastFixAt =
        live.lastLocationFixAt ??
        (live.points.isEmpty ? null : live.points.last.timestamp);
    final fixAge = lastFixAt == null ? null : _now().difference(lastFixAt);
    final gpsActive =
        mode != HomeWidgetMode.idle &&
        fixAge != null &&
        fixAge >= const Duration(seconds: -5) &&
        fixAge <= const Duration(seconds: 15);
    final awaitingFirstSegmentPoint =
        live.status == ActivityRecordingStatus.recording &&
        live.segments.isNotEmpty &&
        live.segments.last.points.isEmpty;
    final double? displayedSpeedMps;
    if (mode == HomeWidgetMode.paused ||
        (mode == HomeWidgetMode.recording &&
            (!gpsActive || awaitingFirstSegmentPoint))) {
      displayedSpeedMps = 0.0;
    } else {
      displayedSpeedMps =
          stats.currentSpeedMetersPerSecond ??
          stats.averageSpeedMetersPerSecond;
    }
    final sample = _heartRateSensor.latestMeasurement;
    // A status blip can mark the service disconnected while 0x2A37
    // notifications are still arriving. Those samples are the live GATT link.
    final gattConnected = _heartRateSensor.isConnected || sample != null;
    final sampleFresh = _heartRateSampleIsFresh(sample?.timestamp);
    final heartRateStale = gattConnected && !sampleFresh;
    final heartRateLabel = _heartRateLabel(
      mode,
      gattConnected && sampleFresh,
      sample?.value,
    );
    final dayLabels = _weekdayLabels(weekly);

    final snapshot = HomeWidgetSnapshot(
      mode: mode,
      activityTypeId: shownType.id,
      activityTypeLabel: shownType.localizedLabel(l10n),
      weeklyDistanceLabel: HomeWidgetSnapshot.formatDistanceMeters(
        weekly.totalDistanceMeters,
        imperial: imperial,
      ),
      weeklyProgressLabel: l10n.widgetWeeklyProgress,
      dayLabels: dayLabels,
      dayHeights: HomeWidgetSnapshot.heightsFor(weekly),
      todayIndex: _now().difference(weekly.weekStart).inDays.clamp(0, 6),
      startRecordingLabel: l10n.widgetStartRecording,
      stopLabel: l10n.widgetStop,
      resumeLabel: l10n.widgetResume,
      finishLabel: l10n.widgetFinish,
      elapsedLabel: HomeWidgetSnapshot.formatElapsed(
        live.elapsedDurationSeconds,
      ),
      elapsedStatusLabel: mode == HomeWidgetMode.paused
          ? l10n.widgetPaused
          : l10n.widgetTime,
      distanceLabel: HomeWidgetSnapshot.formatDistanceMeters(
        stats.distanceMeters,
        imperial: imperial,
      ),
      speedLabel: HomeWidgetSnapshot.formatSpeedMps(
        displayedSpeedMps,
        imperial: imperial,
      ),
      bluetoothActive: gattConnected,
      heartRateStale: heartRateStale,
      heartRateLabel: heartRateLabel,
      gpsActive: gpsActive,
      bindsSessionType: liveBindsSession,
    );
    if (generation != _refreshGeneration) return;
    await _platform.updateSnapshot(snapshot);
  }

  Future<void> handleDeepLink(Uri uri) => _handleActionUri(uri);

  Future<WeeklyProgress> _resolveWeeklyProgress(ActivityType type) async {
    final now = _now();
    try {
      final summary = await _loadServerWeek(now);
      if (summary != null) {
        final progress = WeeklyProgress.fromServerSummary(
          summary: summary,
          now: now,
          activityType: type,
        );
        _cachedServerWeek = progress;
        return progress;
      }
      // Signed out, or this build has no account client: drop the account week.
      _cachedServerWeek = null;
    } catch (_) {
      final cached = _cachedServerWeek;
      if (cached != null && _weekContains(cached, now)) return cached;
    }
    final records = await _localActivities.list();
    return WeeklyProgress.fromRecords(
      records: records,
      now: now,
      // All local types (1A); configured type is only the Start binding.
    );
  }

  Future<ActivityWeekSummary?> _loadServerWeek(DateTime now) {
    final override = _serverWeek;
    if (override != null) return override(now);
    final summaries = _summaries;
    final auth = _auth;
    if (summaries == null || auth == null) {
      return Future<ActivityWeekSummary?>.value(null);
    }
    return _fetchAuthenticatedWeek(summaries, auth, now);
  }

  Future<ActivityWeekSummary?> _fetchAuthenticatedWeek(
    ActivitySummariesService summaries,
    AuthService auth,
    DateTime now,
  ) async {
    if (!await auth.isAuthenticated()) return null;
    return summaries.fetchWeekSummary(anchorDate: now);
  }

  bool _weekContains(WeeklyProgress progress, DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    final end = progress.weekStart.add(const Duration(days: 7));
    return !day.isBefore(progress.weekStart) && day.isBefore(end);
  }

  Future<void> _handleActionUri(Uri uri) async {
    if (uri.scheme != 'strivara-mobile' || uri.host != 'widget') {
      return;
    }
    final action = uri.queryParameters['action'] ?? '';
    const allowed = {'start', 'pause', 'resume', 'finish', 'open'};
    if (!allowed.contains(action)) {
      return;
    }
    final typeId =
        int.tryParse(uri.queryParameters['typeId'] ?? '') ??
        (await _platform.readConfiguredTypes()).values.firstOrNull ??
        ActivityType.ride.id;
    final type = ActivityType.fromId(typeId) ?? ActivityType.ride;

    switch (action) {
      case 'start':
        await _recording.openActiveOrStart(type);
        _tabs.goToMap();
        break;
      case 'pause':
        await _recording.pause();
        break;
      case 'resume':
        await _recording.resume();
        break;
      case 'finish':
        await _recording.stop(quietUploadUi: true);
        _tabs.goToMap();
        break;
      case 'open':
        _tabs.goToMap();
        break;
    }
    await refresh();
    _restartTick();
  }

  void _onRecordingChanged() {
    _scheduleRefresh();
    _restartTick();
  }

  void _onTypesChanged() {
    unawaited(_syncCatalog());
    _scheduleRefresh();
  }

  void _scheduleRefresh() => unawaited(refresh());

  static const Duration _heartRateFreshness = Duration(seconds: 15);

  bool _heartRateSampleIsFresh(DateTime? timestamp) {
    if (timestamp == null) return false;
    final age = _now().difference(timestamp);
    return age >= Duration.zero && age <= _heartRateFreshness;
  }

  String _heartRateLabel(HomeWidgetMode mode, bool gattConnected, int? bpm) {
    if (gattConnected && bpm != null) return '$bpm';
    if (mode == HomeWidgetMode.idle) return '';
    return '--';
  }

  Future<ActivityType> _configuredType(Map<int, int> configured) async {
    final typeId = configured.values.isNotEmpty
        ? configured.values.first
        : (await _activityTypes.lastSelectedType())?.id ?? ActivityType.ride.id;
    return ActivityType.fromId(typeId) ?? ActivityType.ride;
  }

  Future<void> _syncCatalog() async {
    final l10n = _l10nProvider();
    final enabled = await _activityTypes.enabledOrderedTypes();
    await _platform.syncEnabledTypesCatalog([
      for (final type in enabled)
        {'id': type.id, 'label': type.localizedLabel(l10n)},
    ]);
  }

  void _restartTick() {
    _tick?.cancel();
    if (!_recording.state.isActive) return;
    _tick = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(refresh());
    });
  }

  List<String> _weekdayLabels(WeeklyProgress weekly) {
    try {
      final dayFmt = DateFormat.E(_localeTagProvider());
      return [for (final day in weekly.days) dayFmt.format(day.date)];
    } catch (_) {
      const fallback = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return [for (final day in weekly.days) fallback[day.date.weekday - 1]];
    }
  }
}
