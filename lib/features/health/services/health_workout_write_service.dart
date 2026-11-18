import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/local_activity_record.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/activity/services/activity_stats_calculator.dart';
import 'package:strivara/features/health/models/health_route_point.dart';
import 'package:strivara/features/health/models/health_session_metrics.dart';
import 'package:strivara/features/health/models/health_workout_write_request.dart';
import 'package:strivara/features/health/repositories/health_write_provenance_repository.dart';
import 'package:strivara/features/health/services/health_platform_adapter.dart';

/// Writes completed mobile recordings into Health Connect / HealthKit.
///
/// Calories and steps prefer phone Health Connect aggregates, then cadence /
/// distance / HR fallbacks so short walks still upload both fields. Failures
/// are soft so local save / upload never block.
class HealthWorkoutWriteService {
  HealthWorkoutWriteService({
    required HealthPlatformAdapter adapter,
    required HealthWriteProvenanceRepository provenance,
    DiagnosticsRecorder? diagnostics,
    ActivityRecordingMetrics recordingMetrics =
        const ActivityRecordingMetrics(),
    ActivityStatsCalculator? statsCalculator,
    bool enabled = true,
  }) : _adapter = adapter,
       _provenance = provenance,
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _recordingMetrics = recordingMetrics,
       _statsCalculator = statsCalculator ?? ActivityStatsCalculator(),
       _enabled = enabled;

  final HealthPlatformAdapter _adapter;
  final HealthWriteProvenanceRepository _provenance;
  final DiagnosticsRecorder _diagnostics;
  final ActivityRecordingMetrics _recordingMetrics;
  final ActivityStatsCalculator _statsCalculator;
  final bool _enabled;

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
    final wallSeconds = endedAt.difference(startedAt).inSeconds;
    final durationSeconds = stats.durationSeconds > 0
        ? stats.durationSeconds
        : (state.elapsedDurationSeconds > 0
              ? state.elapsedDurationSeconds
              : (wallSeconds > 0 ? wallSeconds : 0));

    return _recordingMetrics.resolve(
      state: state,
      phone: phone,
      distanceMeters: stats.distanceMeters,
      durationSeconds: durationSeconds,
      averageHeartRateBpm: stats.averageHeartRateBpm,
    );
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
      final existing = await _provenance.platformUuidFor(record.id);
      if (existing != null && existing.isNotEmpty) {
        _diagnostics.recordBreadcrumbSync(
          DiagnosticsEvents.healthWriteWorkoutSkipped,
          details: {'reason': 'already_written'},
        );
        return;
      }

      final resolved =
          metrics ??
          await resolveSessionMetrics(
            state,
            startedAt: record.startedAt,
            endedAt: record.endedAt,
          );
      final distance = record.distanceMeters;
      final energy = resolved.energyKilocalories?.round();
      final steps = resolved.stepsCount;
      final request = HealthWorkoutWriteRequest(
        clientRecordId: record.id,
        activityType: record.activityType,
        startedAt: record.startedAt.toUtc(),
        endedAt: record.endedAt.toUtc(),
        distanceMeters: distance > 0 ? distance : null,
        energyKilocalories: energy != null && energy > 0 ? energy : null,
        stepsCount: steps != null && steps > 0 ? steps : null,
        // Exercise session title shown in Health Connect / Fit aggregators.
        // Package-level dataOrigin (com.aicon.strivara → "Strivara" + app icon)
        // is set by the OS; the title makes the session recognizable in lists.
        title: 'Strivara · ${record.activityType.apiValue}',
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

  List<HealthRoutePoint> _routePoints(List<ActivityTrackPoint> points) {
    return [
      for (final point in points)
        HealthRoutePoint(
          latitude: point.latitude,
          longitude: point.longitude,
          time: point.timestamp.toUtc(),
          elevation: point.elevationMeters,
          heartRate: point.heartRateBpm,
        ),
    ];
  }
}
