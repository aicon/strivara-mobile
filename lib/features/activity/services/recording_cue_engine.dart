import 'package:strivara/features/activity/models/connection_cue_settings.dart';

/// A cue the recording monitor should speak once.
sealed class RecordingCue {
  const RecordingCue();
}

class GpsLostCue extends RecordingCue {
  const GpsLostCue();
}

class GpsFoundCue extends RecordingCue {
  const GpsFoundCue();
}

class HeartRateLostCue extends RecordingCue {
  const HeartRateLostCue();
}

class HeartRateFoundCue extends RecordingCue {
  const HeartRateFoundCue();
}

class HeartRateThresholdCue extends RecordingCue {
  const HeartRateThresholdCue({
    required this.bpm,
    required this.limitBpm,
    required this.holdSeconds,
  });

  final int bpm;
  final int limitBpm;
  final int holdSeconds;
}

/// Decides connection and heart-rate cues from one observation.
///
/// Connection edges wait [settle] on a monotonic clock before they are spoken,
/// and only while a recording or auto-pause is live. The first observation of
/// a live session is a silent baseline, so opening the app or resuming a
/// manual pause does not repeat the current state. A stale heart-rate sample
/// is not a GATT disconnect.
///
/// The heart-rate alert measures its hold with the same monotonic clock. One
/// continuous stretch above the limit speaks once. A new stretch starts only
/// after the rate has stayed at or below the limit for the same hold. An
/// unfinished hold is cleared when the sample goes stale, the strap link
/// drops, or the session leaves the live window.
class RecordingCueEngine {
  static const Duration settle = Duration(seconds: 3);
  static const Duration freshness = Duration(seconds: 15);

  bool _sessionLive = false;
  bool _seenGpsFix = false;
  bool? _gpsStable;
  bool? _gpsPending;
  Duration? _gpsPendingAt;
  bool? _bleStable;
  bool? _blePending;
  Duration? _blePendingAt;
  _HeartRateAlertPhase _heartPhase = _HeartRateAlertPhase.armed;
  Duration? _heartSince;

  List<RecordingCue> observe({
    required bool sessionLive,
    required bool gpsFresh,
    required bool bleLinkUp,
    required bool heartRateFresh,
    required int? heartRateBpm,
    required ConnectionCueSettings cues,
    required bool heartRateAlertEnabled,
    required int heartRateLimitBpm,
    required int heartRateHoldSeconds,
    required Duration monotonicNow,
  }) {
    if (!sessionLive) {
      _leaveSession();
      return const [];
    }
    final baseline = !_sessionLive;
    _sessionLive = true;
    if (baseline) {
      _baseline(gpsFresh: gpsFresh, bleLinkUp: bleLinkUp);
    }

    final cuesOut = <RecordingCue>[];
    if (baseline) {
      final alert = _observeHeartRate(
        enabled: heartRateAlertEnabled,
        linkUp: bleLinkUp,
        fresh: heartRateFresh,
        bpm: heartRateBpm,
        limitBpm: heartRateLimitBpm,
        hold: Duration(seconds: heartRateHoldSeconds),
        now: monotonicNow,
      );
      if (alert != null) {
        cuesOut.add(alert);
      }
      return cuesOut;
    }

    final gpsEdge = _edge(
      value: gpsFresh,
      stable: _gpsStable,
      pending: _gpsPending,
      pendingAt: _gpsPendingAt,
      now: monotonicNow,
      assign: (stable, pending, pendingAt) {
        _gpsStable = stable;
        _gpsPending = pending;
        _gpsPendingAt = pendingAt;
      },
    );
    if (gpsEdge == true) {
      _seenGpsFix = true;
      if (cues.gpsFound) {
        cuesOut.add(const GpsFoundCue());
      }
    } else if (gpsEdge == false && cues.gpsLost && _seenGpsFix) {
      cuesOut.add(const GpsLostCue());
    }

    final bleEdge = _edge(
      value: bleLinkUp,
      stable: _bleStable,
      pending: _blePending,
      pendingAt: _blePendingAt,
      now: monotonicNow,
      assign: (stable, pending, pendingAt) {
        _bleStable = stable;
        _blePending = pending;
        _blePendingAt = pendingAt;
      },
    );
    if (bleEdge == true && cues.heartRateFound) {
      cuesOut.add(const HeartRateFoundCue());
    } else if (bleEdge == false && cues.heartRateLost) {
      cuesOut.add(const HeartRateLostCue());
    }

    final alert = _observeHeartRate(
      enabled: heartRateAlertEnabled,
      linkUp: bleLinkUp,
      fresh: heartRateFresh,
      bpm: heartRateBpm,
      limitBpm: heartRateLimitBpm,
      hold: Duration(seconds: heartRateHoldSeconds),
      now: monotonicNow,
    );
    if (alert != null) {
      cuesOut.add(alert);
    }
    return cuesOut;
  }

  void _baseline({required bool gpsFresh, required bool bleLinkUp}) {
    _seenGpsFix = gpsFresh;
    _gpsStable = gpsFresh;
    _gpsPending = null;
    _gpsPendingAt = null;
    _bleStable = bleLinkUp;
    _blePending = null;
    _blePendingAt = null;
    _heartPhase = _HeartRateAlertPhase.armed;
    _heartSince = null;
  }

  void _leaveSession() {
    _sessionLive = false;
    _seenGpsFix = false;
    _gpsStable = null;
    _gpsPending = null;
    _gpsPendingAt = null;
    _bleStable = null;
    _blePending = null;
    _blePendingAt = null;
    _heartPhase = _HeartRateAlertPhase.armed;
    _heartSince = null;
  }

  /// Returns the confirmed new value, or null while the edge is still settling
  /// or unchanged. [assign] writes the stable/pending fields back.
  bool? _edge({
    required bool value,
    required bool? stable,
    required bool? pending,
    required Duration? pendingAt,
    required Duration now,
    required void Function(bool? stable, bool? pending, Duration? pendingAt)
    assign,
  }) {
    if (stable == null || value == stable) {
      assign(value, null, null);
      return null;
    }
    if (pending != value) {
      assign(stable, value, now);
      return null;
    }
    final since = pendingAt;
    if (since == null || now - since < settle) {
      return null;
    }
    assign(value, null, null);
    return value;
  }

  HeartRateThresholdCue? _observeHeartRate({
    required bool enabled,
    required bool linkUp,
    required bool fresh,
    required int? bpm,
    required int limitBpm,
    required Duration hold,
    required Duration now,
  }) {
    if (!enabled) {
      _heartPhase = _HeartRateAlertPhase.armed;
      _heartSince = null;
      return null;
    }
    final usable = linkUp && fresh && bpm != null;
    if (!usable) {
      if (_heartPhase == _HeartRateAlertPhase.pendingAbove) {
        _heartPhase = _HeartRateAlertPhase.armed;
        _heartSince = null;
      } else if (_heartPhase == _HeartRateAlertPhase.pendingBelow) {
        _heartPhase = _HeartRateAlertPhase.latched;
        _heartSince = null;
      }
      return null;
    }
    final above = bpm > limitBpm;
    switch (_heartPhase) {
      case _HeartRateAlertPhase.armed:
        if (!above) {
          return null;
        }
        _heartPhase = _HeartRateAlertPhase.pendingAbove;
        _heartSince = now;
        return null;
      case _HeartRateAlertPhase.pendingAbove:
        if (!above) {
          _heartPhase = _HeartRateAlertPhase.armed;
          _heartSince = null;
          return null;
        }
        final since = _heartSince;
        if (since == null || now - since < hold) {
          return null;
        }
        _heartPhase = _HeartRateAlertPhase.latched;
        _heartSince = null;
        return HeartRateThresholdCue(
          bpm: bpm,
          limitBpm: limitBpm,
          holdSeconds: hold.inSeconds,
        );
      case _HeartRateAlertPhase.latched:
        if (above) {
          return null;
        }
        _heartPhase = _HeartRateAlertPhase.pendingBelow;
        _heartSince = now;
        return null;
      case _HeartRateAlertPhase.pendingBelow:
        if (above) {
          _heartPhase = _HeartRateAlertPhase.latched;
          _heartSince = null;
          return null;
        }
        final since = _heartSince;
        if (since != null && now - since >= hold) {
          _heartPhase = _HeartRateAlertPhase.armed;
          _heartSince = null;
        }
        return null;
    }
  }
}

enum _HeartRateAlertPhase { armed, pendingAbove, latched, pendingBelow }
