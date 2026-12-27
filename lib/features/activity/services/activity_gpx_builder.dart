import 'package:strivara/core/utils/gpx_document_builder.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_track_segment.dart';
import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_track_outlier_filter.dart';

class ActivityGpxBuilder {
  const ActivityGpxBuilder({
    this.outlierFilter = const ActivityTrackOutlierFilter(),
  });

  final ActivityTrackOutlierFilter outlierFilter;

  /// Builds GPX for a completed recording.
  ///
  /// [trackName] should be the localized bridge-style title when available;
  /// otherwise falls back to the English [ActivityType.apiValue].
  /// [caloriesKcal] / [stepsCount] go into `TrackStatsExtension` when &gt; 0.
  String build(
    ActivityRecordingState state, {
    String? trackName,
    int? caloriesKcal,
    int? stepsCount,
    List<ActivityTrackPoint> heldSensorPoints = const [],
  }) {
    final segments = _segmentsForExport(state, heldSensorPoints);
    return buildGpxDocument(
      name: trackName ?? _defaultTrackName(state.activityType),
      type: _trackType(state.activityType),
      metadataTime: _metadataTime(state),
      bounds: GpxBounds.fromPoints(segments.expand((segment) => segment)),
      caloriesKcal: caloriesKcal,
      stepsCount: stepsCount,
      segments: segments,
    );
  }

  /// GPS segments plus one single-point segment per sample held during an
  /// automatic pause. A one-point segment carries the real sample time and
  /// heart rate without a pair the distance and moving-time sums can cross.
  List<List<GpxTrackPoint>> _segmentsForExport(
    ActivityRecordingState state,
    List<ActivityTrackPoint> heldSensorPoints,
  ) {
    final gpsSegments = <List<GpxTrackPoint>>[
      for (final segment in _segmentsForGpx(state))
        if (segment.points.isNotEmpty)
          segment.points.map(_toGpxPoint).toList(growable: false),
    ];
    final segments = <List<GpxTrackPoint>>[
      ...gpsSegments,
      for (final point in heldSensorPoints)
        if (!_overlapsAnyGpsSegment(point.timestamp, gpsSegments))
          [_toGpxPoint(point)],
    ]..sort((left, right) {
        final leftTime = left.first.time;
        final rightTime = right.first.time;
        return leftTime.compareTo(rightTime);
      });
    if (segments.isEmpty) {
      return const <List<GpxTrackPoint>>[<GpxTrackPoint>[]];
    }
    return segments;
  }

  bool _overlapsAnyGpsSegment(
    DateTime timestamp,
    List<List<GpxTrackPoint>> gpsSegments,
  ) {
    for (final segment in gpsSegments) {
      if (segment.isEmpty) {
        continue;
      }
      if (!timestamp.isBefore(segment.first.time) &&
          !timestamp.isAfter(segment.last.time)) {
        return true;
      }
    }
    return false;
  }

  GpxTrackPoint _toGpxPoint(ActivityTrackPoint point) => GpxTrackPoint(
    latitude: point.latitude,
    longitude: point.longitude,
    elevationMeters: point.elevationMeters,
    time: point.timestamp,
    heartRate: point.heartRateBpm,
    cadence: point.cadenceRpm,
    powerWatts: point.powerWatts,
  );

  String _defaultTrackName(ActivityType? activityType) {
    return activityType?.apiValue ?? ActivityType.other.apiValue;
  }

  String _trackType(ActivityType? activityType) {
    return activityType?.apiValue ?? ActivityType.other.apiValue;
  }

  List<ActivityTrackSegment> _segmentsForGpx(ActivityRecordingState state) {
    final segments = outlierFilter
        .filter(state.segments, state.activityType)
        .where((segment) => segment.points.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) {
      return [ActivityTrackSegment()];
    }
    return segments;
  }

  DateTime? _metadataTime(ActivityRecordingState state) {
    if (state.startedAt != null) {
      return state.startedAt;
    }
    if (state.points.isEmpty) {
      return null;
    }
    return state.points.first.timestamp;
  }
}
