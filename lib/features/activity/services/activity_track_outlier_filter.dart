import 'package:strivara/features/activity/models/activity_track_point.dart';
import 'package:strivara/features/activity/models/activity_track_segment.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_type_icon.dart';
import 'package:strivara/features/activity/services/geo_distance.dart';

/// Removes GPS fixes that imply a speed the activity cannot reach.
///
/// Every recorder (Dart, Android, iOS) only rejects jumps above ~90 m/s, so a
/// fix that is a few tens of metres off still reaches the track. Because speed
/// is derived from position deltas, one such fix, especially the first fix after
/// a pause or one closely following its predecessor, becomes the activity's
/// max speed and a spike in the pace chart.
///
/// The filter runs where all recorders converge: when building the GPX for
/// upload and when computing the on-device stats, so both show the same data.
class ActivityTrackOutlierFilter {
  const ActivityTrackOutlierFilter({
    this.minimumIntervalSeconds = 1,
    this.maxConsecutiveDrops = 3,
  });

  /// Time deltas shorter than this are treated as this long, so a pair of
  /// fixes a fraction of a second apart cannot inflate the speed.
  final double minimumIntervalSeconds;

  /// After this many rejected fixes in a row the next one is accepted, so a
  /// genuine relocation (tunnel, signal loss) cannot erase the rest of a track.
  /// If it still breaks the speed limit it starts a new segment, so the jump
  /// is never counted as distance or speed.
  final int maxConsecutiveDrops;

  /// Fastest speed (m/s) considered plausible for [type], with headroom above
  /// elite performance (running ~12.5 m/s, cycling downhill ~28 m/s).
  static double maxSpeedMetersPerSecond(ActivityType? type) {
    if (type == null) return 90;
    return switch (type.iconGroup) {
      ActivityTypeIconGroup.footprints => switch (type) {
        ActivityType.walk || ActivityType.indoorWalk => 5,
        ActivityType.hike || ActivityType.snowShoeing => 6,
        _ => 12.5,
      },
      ActivityTypeIconGroup.bike => 28,
      ActivityTypeIconGroup.waves ||
      ActivityTypeIconGroup.sailboat ||
      ActivityTypeIconGroup.wind =>
        20,
      ActivityTypeIconGroup.mountainSnow => 40,
      ActivityTypeIconGroup.snowflake => 20,
      ActivityTypeIconGroup.dumbbell || ActivityTypeIconGroup.activity => 90,
    };
  }

  /// Returns [segments] without implausible fixes. Segments are filtered
  /// independently, and one is split where the track relocated. A segment that
  /// ends up empty is kept so segment counts match.
  List<ActivityTrackSegment> filter(
    List<ActivityTrackSegment> segments,
    ActivityType? type,
  ) {
    final cap = maxSpeedMetersPerSecond(type);
    return [
      for (final segment in segments)
        for (final points in _filterPoints(segment.points, cap))
          ActivityTrackSegment(points: points),
    ];
  }

  List<List<ActivityTrackPoint>> _filterPoints(
    List<ActivityTrackPoint> points,
    double cap,
  ) {
    if (points.length < 2) {
      return [points];
    }
    var start = 0;
    if (points.length >= 3 &&
        !_isForwardStepValid(points[0], points[1], cap)) {
      var lastValidPairStart = -1;
      for (var i = points.length - 2; i >= 1; i -= 1) {
        if (_isForwardStepValid(points[i], points[i + 1], cap)) {
          lastValidPairStart = i;
          break;
        }
      }
      // Handle one or more bad starting fixes without discarding a valid first
      // fix that happens to be followed by a single spike. When points[start+1]
      // already begins a valid trajectory (points[start+1] -> points[start+2]),
      // points[start] is a cold-start glitch and must be dropped.
      while (points.length - start >= 3 &&
          !_isForwardStepValid(points[start], points[start + 1], cap)) {
        if (lastValidPairStart < start + 1) {
          break;
        }
        // A non-monotonic P1 (timestamp <= P0) is an out-of-order fix rather
        // than the start of a valid trajectory, so still let startConnectsLater
        // rescue P0 and leave P1 for the main loop to drop.
        final nextIsMonotonic = points[start + 1].timestamp.isAfter(
          points[start].timestamp,
        );
        final nextStepValid =
            nextIsMonotonic &&
            _isForwardStepValid(points[start + 1], points[start + 2], cap);
        if (!nextStepValid) {
          final lookaheadEnd = (start + maxConsecutiveDrops + 1) < points.length
              ? (start + maxConsecutiveDrops + 1)
              : points.length - 1;
          var startConnectsLater = false;
          for (var k = start + 2; k <= lookaheadEnd; k += 1) {
            if (_isForwardStepValid(points[start], points[k], cap)) {
              startConnectsLater = true;
              break;
            }
          }
          if (startConnectsLater) {
            break;
          }
        }
        start += 1;
      }
    }

    final filtered = <List<ActivityTrackPoint>>[];
    var kept = <ActivityTrackPoint>[points[start]];
    final rejectedCandidates = <ActivityTrackPoint>[];
    for (var index = start + 1; index < points.length; index += 1) {
      final candidate = points[index];
      final secondsFromKept =
          candidate.timestamp.difference(kept.last.timestamp).inMicroseconds /
          Duration.microsecondsPerSecond;
      if (secondsFromKept <= 0) {
        continue;
      }
      if (_isForwardStepValid(kept.last, candidate, cap)) {
        kept.add(candidate);
        rejectedCandidates.clear();
        continue;
      }
      if (rejectedCandidates.isNotEmpty &&
          !_isForwardStepValid(rejectedCandidates.last, candidate, cap)) {
        rejectedCandidates
          ..clear()
          ..add(candidate);
      } else if (rejectedCandidates.length >= maxConsecutiveDrops) {
        filtered.add(kept);
        kept = [candidate];
        rejectedCandidates.clear();
      } else {
        rejectedCandidates.add(candidate);
      }
    }
    filtered.add(kept);
    return filtered;
  }

  bool _isForwardStepValid(
    ActivityTrackPoint from,
    ActivityTrackPoint to,
    double cap,
  ) {
    final seconds =
        to.timestamp.difference(from.timestamp).inMicroseconds /
        Duration.microsecondsPerSecond;
    if (seconds <= 0) {
      return false;
    }
    final meters = geoDistanceMeters(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );
    final effectiveSeconds = seconds < minimumIntervalSeconds
        ? minimumIntervalSeconds
        : seconds;
    return meters / effectiveSeconds <= cap;
  }
}
