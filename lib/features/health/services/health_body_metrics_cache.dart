import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';

/// Profile-scoped in-memory TTL cache for [ActivityBodyMetrics].
///
/// Prevents per-workout HTTP bursts when enriching a list of Health Connect
/// workouts while keeping cached metrics strictly isolated by profile id.
class HealthBodyMetricsCache {
  HealthBodyMetricsCache({
    required Future<ActivityBodyMetrics> Function(ConnectionProfile profile)
    loader,
    Duration ttl = const Duration(minutes: 30),
    DateTime Function()? now,
  }) : _loader = loader,
       _ttl = ttl,
       _now = now ?? DateTime.now;

  final Future<ActivityBodyMetrics> Function(ConnectionProfile profile) _loader;
  final Duration _ttl;
  final DateTime Function() _now;

  final Map<String, ({ActivityBodyMetrics metrics, DateTime cachedAt})>
  _entries = {};
  final Map<String, Future<ActivityBodyMetrics>> _inFlight = {};

  /// Returns cached metrics for [profile] when within [_ttl], otherwise loads
  /// and caches fresh metrics for that profile.
  Future<ActivityBodyMetrics> resolve(ConnectionProfile? profile) {
    if (profile == null) {
      return Future.value(const ActivityBodyMetrics());
    }
    final profileId = profile.id;
    final entry = _entries[profileId];
    if (entry != null) {
      final elapsed = _now().difference(entry.cachedAt);
      if (elapsed >= Duration.zero && elapsed < _ttl) {
        return Future.value(entry.metrics);
      }
    }

    final existing = _inFlight[profileId];
    if (existing != null) {
      return existing;
    }

    final future = _loader(profile).then((metrics) {
      if (!_isEmpty(metrics)) {
        _entries[profileId] = (metrics: metrics, cachedAt: _now());
      }
      return metrics;
    });
    _inFlight[profileId] = future;
    return future.whenComplete(() {
      if (identical(_inFlight[profileId], future)) {
        _inFlight.remove(profileId);
      }
    });
  }

  static bool _isEmpty(ActivityBodyMetrics metrics) {
    return metrics.weightKg == null &&
        metrics.ageYears == null &&
        metrics.heightCm == null &&
        metrics.gender == null;
  }

  /// Clears cached metrics for [profileId], or all profiles when omitted.
  void invalidate([String? profileId]) {
    if (profileId == null) {
      _entries.clear();
    } else {
      _entries.remove(profileId);
    }
  }
}
