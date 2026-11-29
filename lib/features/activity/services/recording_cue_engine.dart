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

class HeartRateRecoveredCue extends RecordingCue {
  const HeartRateRecoveredCue({required this.bpm, required this.limitBpm});

  final int bpm;
  final int limitBpm;
}

class HeartRateNoPulseCue extends RecordingCue {
  const HeartRateNoPulseCue();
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
/// continuous stretch above the limit speaks once. When the rate then stays
/// at or below the limit for the same hold, the recovery is spoken once and
/// a new stretch can start. An unfinished hold is cleared when the sample
/// goes stale, the reading is zero, the strap link drops, or the session
/// leaves the live window.
///
/// A connected strap with no positive reading (zero, missing, or stale) is
/// not a disconnect. The countdown starts only after the link itself has
/// settled, so it is not queued behind the connection phrase. Until the first
/// reading above zero, the wait is [initialNoPulseGrace]. Any later dropout
/// uses [settle], and a reading above zero clears that countdown immediately.
class RecordingCueEngine {
  static const Duration settle = Duration(seconds: 3);
  static const Duration initialNoPulseGrace = Duration(seconds: 10);
  static const Duration freshness = Duration(seconds: 15);

  bool _sessionLive = false;
  bool _seenGpsFix = false;
  bool? _gpsStable;
  bool? _gpsPending;
  Duration? _gpsPendingAt;
  bool? _bleStable;
  bool? _blePending;
  Duration? _blePendingAt;
  bool? _pulseStable;
  bool? _pulsePending;
  Duration? _pulsePendingAt;
  bool _linkSettled = false;
  bool _pulseSeen = false;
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
      if (bleLinkUp && heartRateFresh && (heartRateBpm ?? 0) > 0) {
        _pulseSeen = true;
      }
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

    final readable = bleLinkUp && heartRateFresh && (heartRateBpm ?? 0) > 0;
    if (bleEdge == true) {
      _linkSettled = true;
      _pulseSeen = false;
      _expectPulse();
    } else if (!bleLinkUp) {
      _linkSettled = false;
      _pulseSeen = false;
      _expectPulse();
    } else if (_linkSettled && readable) {
      _pulseSeen = true;
      _expectPulse();
    } else if (_linkSettled) {
      final pulseEdge = _edge(
        value: false,
        stable: _pulseStable,
        pending: _pulsePending,
        pendingAt: _pulsePendingAt,
        now: monotonicNow,
        hold: _pulseSeen ? settle : initialNoPulseGrace,
        assign: (stable, pending, pendingAt) {
          _pulseStable = stable;
          _pulsePending = pending;
          _pulsePendingAt = pendingAt;
        },
      );
      if (pulseEdge == false && (cues.heartRateLost || cues.heartRateFound)) {
        cuesOut.add(const HeartRateNoPulseCue());
      }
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
    _linkSettled = bleLinkUp;
    _pulseSeen = false;
    _expectPulse();
    _heartPhase = _HeartRateAlertPhase.armed;
    _heartSince = null;
  }

  void _expectPulse() {
    _pulseStable = true;
    _pulsePending = null;
    _pulsePendingAt = null;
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
    _pulseStable = null;
    _pulsePending = null;
    _pulsePendingAt = null;
    _linkSettled = false;
    _pulseSeen = false;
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
    Duration hold = settle,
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
    if (since == null || now - since < hold) {
      return null;
    }
    assign(value, null, null);
    return value;
  }

  RecordingCue? _observeHeartRate({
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
    final usable = linkUp && fresh && bpm != null && bpm > 0;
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
          return HeartRateRecoveredCue(bpm: bpm, limitBpm: limitBpm);
        }
        return null;
    }
  }
}

enum _HeartRateAlertPhase { armed, pendingAbove, latched, pendingBelow }
