import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/activity/services/activity_stats_calculator.dart';
import 'package:strivara/features/activity/services/activity_title_formatter.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';
import 'package:strivara/features/health/models/health_workout_write_request.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/health_platform_adapter.dart';
import 'package:strivara/l10n/app_localizations.dart';

/// Writes completed mobile recordings into Health Connect / HealthKit.
///
/// Calories and steps prefer phone Health Connect aggregates, then cadence /
/// distance / HR fallbacks so short walks still upload both fields. Failures
/// are soft so local save / upload never block.
///
/// Google Fit / Health Connect readers: [HealthWorkoutWriteRequest.title] is
/// the activity name (e.g. "Délutáni Séta"). Map thumbnails use the HC heart
/// for Health Connect writers (same path as Fitbit → Google Health).
class HealthWorkoutWriteService {
  HealthWorkoutWriteService({
    required HealthPlatformAdapter adapter,
    required HealthWriteProvenanceRepository provenance,
    Future<ActivityBodyMetrics> Function()? resolveBodyMetrics,
    DiagnosticsRecorder? diagnostics,
    ActivityRecordingMetrics recordingMetrics =
        const ActivityRecordingMetrics(),
    ActivityStatsCalculator? statsCalculator,
    AppLocalizations Function()? resolveLocalizations,
    ActivityTitleFormatter titleFormatter = const ActivityTitleFormatter(),
    bool enabled = true,
    Future<bool> Function()? isWriteEnabled,
  }) : _adapter = adapter,
       _provenance = provenance,
       _resolveBodyMetrics = resolveBodyMetrics,
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _recordingMetrics = recordingMetrics,
       _statsCalculator = statsCalculator ?? ActivityStatsCalculator(),
       _resolveLocalizations = resolveLocalizations,
       _titleFormatter = titleFormatter,
       _enabled = enabled,
       _isWriteEnabled = isWriteEnabled;

  final HealthPlatformAdapter _adapter;
  final HealthWriteProvenanceRepository _provenance;
  final Future<ActivityBodyMetrics> Function()? _resolveBodyMetrics;
  final DiagnosticsRecorder _diagnostics;
  final ActivityRecordingMetrics _recordingMetrics;
  final ActivityStatsCalculator _statsCalculator;
  final AppLocalizations Function()? _resolveLocalizations;
  final ActivityTitleFormatter _titleFormatter;
  final bool _enabled;
  final Future<bool> Function()? _isWriteEnabled;

  /// Resolves calories + steps for GPX / HC write (HC + local fallbacks).
  Future<HealthSessionMetrics> resolveSessionMetrics(
    ActivityRecordingState state, {
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    HealthSessionMetrics phone = HealthSessionMetrics.empty;
    try {
      phone = await _adapter.readSessionMetrics(
        start: startedAt.toUtc(),
        end: endedAt.toUtc(),
      );
    } catch (_) {
      phone = HealthSessionMetrics.empty;
    }

    final stats = _statsCalculator.calculate(
      state.segments,
      activityType: state.activityType,
    );
    final durationSeconds = stats.durationSeconds > 0
        ? stats.durationSeconds
        : (state.elapsedDurationSeconds > 0
              ? state.elapsedDurationSeconds
              : 0);
    final body = await _bodyMetrics();

    final resolved = _recordingMetrics.resolve(
      state: state,
      phone: phone,
      distanceMeters: stats.distanceMeters,
      durationSeconds: durationSeconds,
      averageHeartRateBpm: stats.averageHeartRateBpm,
      elevationGainMeters: stats.elevationGainMeters,
      weightKg: body.weightKg,
      ageYears: body.ageYears,
      heightCm: body.heightCm,
      gender: body.gender,
    );
    final cadence = _recordingMetrics.stepsFromCadence(state);
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.healthMetricsResolved,
      details: {
        'metric': 'recording_metrics',
        'calories_source': phone.hasEnergy
            ? (phone.energyIsTotal ? 'hc_total_net' : phone.energySource ?? 'hc_active')
            : 'local_fallback',
        'steps_source': phone.hasSteps && (cadence == null || (phone.stepsCount ?? 0) >= cadence)
            ? phone.stepsSource ?? 'hc_aggregate'
            : cadence != null
            ? 'cadence'
            : 'local_distance_fallback',
        'energy_is_active': true,
      },
    );
    return resolved;
  }

  /// Best-effort write after a recording is durably saved locally.
  Future<void> writeCompletedRecording({
    required ActivityRecordingState state,
    required LocalActivityRecord record,
    HealthSessionMetrics? metrics,
  }) async {
    if (!_enabled) return;
    if (state.status != ActivityRecordingStatus.completed) return;
    if (!record.endedAt.isAfter(record.startedAt)) return;

    try {
      if (_isWriteEnabled != null && !await _isWriteEnabled()) return;
      final existing = await _provenance.platformUuidFor(record.id);
      if (existing != null && existing.isNotEmpty) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.healthWriteWorkoutSkipped,
          details: {'reason': 'already_written'},
        );
        return;
      }

      // HC write must not echo phone HC aggregates back into HC (Google writing
      // guidance). Local cadence / distance / HR estimates only.
      // GPX/server upload may still use [resolveSessionMetrics] with phone HC.
      // Ignore caller [metrics] here — it may contain phone HC values.
      final stats = _statsCalculator.calculate(
        state.segments,
        activityType: state.activityType,
      );
      final durationSeconds = stats.durationSeconds > 0
          ? stats.durationSeconds
          : (state.elapsedDurationSeconds > 0
                ? state.elapsedDurationSeconds
                : 0);
      final body = await _bodyMetrics();
      final localOnly = _recordingMetrics.resolve(
        state: state,
        phone: HealthSessionMetrics.empty,
        distanceMeters: stats.distanceMeters > 0
            ? stats.distanceMeters
            : record.distanceMeters,
        durationSeconds: durationSeconds,
        averageHeartRateBpm: stats.averageHeartRateBpm,
        elevationGainMeters: stats.elevationGainMeters,
        weightKg: body.weightKg,
        ageYears: body.ageYears,
        heightCm: body.heightCm,
        gender: body.gender,
      );
      final distance = record.distanceMeters;
      final grossEnergyKcal = localOnly.energyKilocalories;
      int? validGrossEnergy;
      double? activeEnergy;
      if (grossEnergyKcal != null &&
          grossEnergyKcal.isFinite &&
          grossEnergyKcal > 0) {
        final energy = grossEnergyKcal.round();
        if (energy > 0) {
          validGrossEnergy = energy;
          final computed = _recordingMetrics.activeCaloriesFromTotal(
            grossEnergyKcal,
            durationSeconds,
            weightKg: body.weightKg,
            ageYears: body.ageYears,
            heightCm: body.heightCm,
            gender: body.gender,
          );
          if (computed.isFinite && computed > 0) {
            activeEnergy = computed
                .clamp(0.0, validGrossEnergy.toDouble())
                .toDouble();
          }
        }
      }
      final steps = localOnly.stepsCount;
      final startZoneOffsetSeconds =
          record.startedAt.toLocal().timeZoneOffset.inSeconds;
      final endZoneOffsetSeconds =
          record.endedAt.toLocal().timeZoneOffset.inSeconds;
      final request = HealthWorkoutWriteRequest(
        clientRecordId: record.id,
        activityType: record.activityType,
        startedAt: record.startedAt.toUtc(),
        endedAt: record.endedAt.toUtc(),
        distanceMeters: distance.isFinite && distance > 0 ? distance : null,
        energyKilocalories: validGrossEnergy,
        activeEnergyKilocalories: activeEnergy,
        stepsCount: steps != null && steps > 0 ? steps : null,
        startZoneOffsetSeconds: startZoneOffsetSeconds,
        endZoneOffsetSeconds: endZoneOffsetSeconds,
        // Activity name only — do not put the app brand in the title.
        title: _sessionTitle(record),
        route: _routePoints(state.points),
      );

      final uuid = await _adapter.writeWorkout(request);
      if (uuid == null || uuid.isEmpty) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.healthWriteWorkoutFailed,
          details: {'reason': 'null_uuid'},
        );
        return;
      }
      await _provenance.markWritten(
        localActivityId: record.id,
        platformUuid: uuid,
      );
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthWriteWorkout,
        details: {
          'has_route': request.route.isNotEmpty,
          'has_distance': request.distanceMeters != null,
          'has_calories': request.energyKilocalories != null,
          'has_steps': request.stepsCount != null,
          'hr_points': request.route.where((p) => p.heartRate != null).length,
        },
      );
    } on AppException catch (error) {
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthWriteWorkoutFailed,
        details: {
          'code': error.code.name,
          'type': error.runtimeType.toString(),
        },
      );
    } catch (error) {
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.healthWriteWorkoutFailed,
        details: {'type': error.runtimeType.toString()},
      );
    }
  }

  Future<ActivityBodyMetrics> _bodyMetrics() async {
    try {
      return await _resolveBodyMetrics?.call() ?? const ActivityBodyMetrics();
    } catch (_) {
      return const ActivityBodyMetrics();
    }
  }

  List<HealthRoutePoint> _routePoints(List<ActivityTrackPoint> points) {
    return [
      for (final point in points)
        HealthRoutePoint(
          latitude: point.latitude,
          longitude: point.longitude,
          time: point.timestamp.toUtc(),
          elevation: point.elevationMeters,
          horizontalAccuracyMeters: point.horizontalAccuracyMeters,
          verticalAccuracyMeters: point.verticalAccuracyMeters,
          speedMetersPerSecond: point.speedMetersPerSecond,
          heartRate: point.heartRateBpm,
        ),
    ];
  }

  /// Localized Fit-style title, e.g. "Délutáni Séta" / "Afternoon Walk".
  ///
  /// Never includes the app brand in the title.
  String _sessionTitle(LocalActivityRecord record) {
    final l10n = _resolveLocalizations?.call();
    if (l10n != null) {
      return _titleFormatter.format(
        l10n: l10n,
        type: record.activityType,
        startedAt: record.startedAt,
      );
    }
    // Fallback without l10n: still avoid "Strivara · walk" branding.
    return record.activityType.apiValue;
  }
}
