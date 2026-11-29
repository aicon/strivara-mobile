import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/connection_cue_settings.dart';
import 'package:strivara/features/activity/services/recording_cue_engine.dart';

void main() {
  const cues = ConnectionCueSettings(
    gpsLost: true,
    gpsFound: true,
    heartRateLost: true,
    heartRateFound: true,
  );
  const settle = RecordingCueEngine.settle;

  RecordingCueEngine engine() => RecordingCueEngine();

  List<RecordingCue> observe(
    RecordingCueEngine engine, {
    required Duration at,
    bool sessionLive = true,
    bool gpsFresh = true,
    bool bleLinkUp = true,
    bool heartRateFresh = true,
    int? heartRateBpm = 100,
    ConnectionCueSettings cueSettings = cues,
    bool heartRateAlertEnabled = false,
    int limit = 120,
    int holdSeconds = 20,
  }) {
    return engine.observe(
      sessionLive: sessionLive,
      gpsFresh: gpsFresh,
      bleLinkUp: bleLinkUp,
      heartRateFresh: heartRateFresh,
      heartRateBpm: heartRateBpm,
      cues: cueSettings,
      heartRateAlertEnabled: heartRateAlertEnabled,
      heartRateLimitBpm: limit,
      heartRateHoldSeconds: holdSeconds,
      monotonicNow: at,
    );
  }

  test('the first live observation is a silent baseline', () {
    final spoken = observe(engine(), at: Duration.zero, gpsFresh: true);

    expect(spoken, isEmpty);
  });

  test('GPS loss waits out a short drop and requires an earlier fix', () {
    final subject = engine();
    observe(subject, at: Duration.zero, gpsFresh: false);
    observe(subject, at: const Duration(seconds: 1), gpsFresh: false);
    expect(
      observe(subject, at: settle, gpsFresh: false),
      isEmpty,
      reason: 'no fix has arrived yet',
    );

    observe(subject, at: const Duration(seconds: 4), gpsFresh: true);
    expect(observe(subject, at: const Duration(seconds: 7), gpsFresh: true), [
      isA<GpsFoundCue>(),
    ]);

    expect(
      observe(subject, at: const Duration(seconds: 8), gpsFresh: false),
      isEmpty,
    );
    expect(
      observe(subject, at: const Duration(seconds: 10), gpsFresh: true),
      isEmpty,
      reason: 'the loss did not stay past the settle window',
    );

    observe(subject, at: const Duration(seconds: 11), gpsFresh: false);
    expect(observe(subject, at: const Duration(seconds: 14), gpsFresh: false), [
      isA<GpsLostCue>(),
    ]);
    expect(
      observe(subject, at: const Duration(seconds: 20), gpsFresh: false),
      isEmpty,
    );
  });

  test('a heart-rate status blip shorter than the settle window is silent', () {
    final subject = engine();
    observe(subject, at: Duration.zero, bleLinkUp: true);
    observe(subject, at: const Duration(seconds: 1), bleLinkUp: false);
    expect(
      observe(subject, at: const Duration(seconds: 2), bleLinkUp: true),
      isEmpty,
    );
    expect(
      observe(subject, at: const Duration(seconds: 6), bleLinkUp: true),
      isEmpty,
    );
  });

  test('a real strap drop and return are spoken once each', () {
    final subject = engine();
    observe(subject, at: Duration.zero, bleLinkUp: true);
    observe(subject, at: const Duration(seconds: 1), bleLinkUp: false);
    expect(observe(subject, at: const Duration(seconds: 4), bleLinkUp: false), [
      isA<HeartRateLostCue>(),
    ]);
    observe(subject, at: const Duration(seconds: 5), bleLinkUp: true);
    expect(observe(subject, at: const Duration(seconds: 8), bleLinkUp: true), [
      isA<HeartRateFoundCue>(),
    ]);
  });

  test('leaving the live session and coming back does not repeat the state', () {
    final subject = engine();
    observe(subject, at: Duration.zero, bleLinkUp: true, gpsFresh: true);
    observe(subject, at: const Duration(seconds: 1), sessionLive: false);
    expect(
      observe(
        subject,
        at: const Duration(seconds: 2),
        bleLinkUp: false,
        gpsFresh: false,
      ),
      isEmpty,
    );
  });

  test('heart rate speaks once per continuous stretch above the limit', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      heartRateAlertEnabled: true,
      heartRateBpm: 128,
    );

    expect(
      observe(
        subject,
        at: const Duration(seconds: 19),
        heartRateAlertEnabled: true,
        heartRateBpm: 128,
      ),
      isEmpty,
    );
    final spoken = observe(
      subject,
      at: const Duration(seconds: 20),
      heartRateAlertEnabled: true,
      heartRateBpm: 128,
    );
    expect(spoken, hasLength(1));
    final cue = spoken.single as HeartRateThresholdCue;
    expect(cue.bpm, 128);
    expect(cue.limitBpm, 120);
    expect(cue.holdSeconds, 20);
    expect(
      observe(
        subject,
        at: const Duration(seconds: 40),
        heartRateAlertEnabled: true,
        heartRateBpm: 130,
      ),
      isEmpty,
    );

    observe(
      subject,
      at: const Duration(seconds: 41),
      heartRateAlertEnabled: true,
      heartRateBpm: 110,
    );
    final recovered = observe(
      subject,
      at: const Duration(seconds: 61),
      heartRateAlertEnabled: true,
      heartRateBpm: 110,
    );
    expect(recovered, hasLength(1));
    final recoveredCue = recovered.single as HeartRateRecoveredCue;
    expect(recoveredCue.bpm, 110);
    expect(recoveredCue.limitBpm, 120);
    observe(
      subject,
      at: const Duration(seconds: 62),
      heartRateAlertEnabled: true,
      heartRateBpm: 129,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 82),
        heartRateAlertEnabled: true,
        heartRateBpm: 129,
      ),
      isA<List<RecordingCue>>().having(
        (cues) => cues.whereType<HeartRateThresholdCue>(),
        'second stretch',
        hasLength(1),
      ),
    );
  });

  test('a stale sample or a dropped link clears an unfinished heart-rate hold', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      heartRateAlertEnabled: true,
      heartRateBpm: 140,
    );
    observe(
      subject,
      at: const Duration(seconds: 10),
      heartRateAlertEnabled: true,
      heartRateFresh: false,
      heartRateBpm: 140,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 12),
        heartRateAlertEnabled: true,
        heartRateBpm: 140,
      ),
      isEmpty,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 32),
        heartRateAlertEnabled: true,
        heartRateBpm: 140,
      ),
      isNotEmpty,
    );
  });

  test('auto-pause still evaluates a fresh strap sample', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      sessionLive: true,
      heartRateAlertEnabled: true,
      heartRateBpm: 130,
    );
    final spoken = observe(
      subject,
      at: const Duration(seconds: 20),
      sessionLive: true,
      heartRateAlertEnabled: true,
      heartRateBpm: 130,
    );

    expect(spoken.whereType<HeartRateThresholdCue>(), hasLength(1));
  });

  test('manual pause does not start a heart-rate alert', () {
    final subject = engine();
    expect(
      observe(
        subject,
        at: Duration.zero,
        sessionLive: false,
        heartRateAlertEnabled: true,
        heartRateBpm: 180,
      ),
      isEmpty,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 30),
        sessionLive: false,
        heartRateAlertEnabled: true,
        heartRateBpm: 180,
      ),
      isEmpty,
    );
  });

  test('a short dip below the limit does not announce recovery', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      heartRateAlertEnabled: true,
      heartRateBpm: 130,
    );
    observe(
      subject,
      at: const Duration(seconds: 20),
      heartRateAlertEnabled: true,
      heartRateBpm: 130,
    );
    observe(
      subject,
      at: const Duration(seconds: 21),
      heartRateAlertEnabled: true,
      heartRateBpm: 110,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 25),
        heartRateAlertEnabled: true,
        heartRateBpm: 130,
      ),
      isEmpty,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 45),
        heartRateAlertEnabled: true,
        heartRateBpm: 130,
      ),
      isEmpty,
    );
  });

  test('a connected strap with no positive reading speaks once', () {
    final subject = engine();
    observe(subject, at: Duration.zero, heartRateBpm: 0);
    expect(
      observe(subject, at: const Duration(seconds: 1), heartRateBpm: 0),
      isEmpty,
    );
    expect(
      observe(subject, at: const Duration(seconds: 4), heartRateBpm: 0),
      isEmpty,
    );
    expect(
      observe(subject, at: const Duration(seconds: 11), heartRateBpm: 0),
      [isA<HeartRateNoPulseCue>()],
    );
    expect(
      observe(subject, at: const Duration(seconds: 15), heartRateBpm: 0),
      isEmpty,
    );

    observe(subject, at: const Duration(seconds: 16), heartRateBpm: 72);
    expect(
      observe(subject, at: const Duration(seconds: 19), heartRateBpm: 72),
      isEmpty,
    );
    observe(subject, at: const Duration(seconds: 20), heartRateBpm: 0);
    expect(
      observe(subject, at: const Duration(seconds: 23), heartRateBpm: 0),
      [isA<HeartRateNoPulseCue>()],
    );
  });

  test('a zero reading does not speak the threshold alert', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      heartRateAlertEnabled: true,
      heartRateBpm: 0,
    );
    observe(
      subject,
      at: const Duration(seconds: 1),
      heartRateAlertEnabled: true,
      heartRateBpm: 0,
    );
    final spoken = observe(
      subject,
      at: const Duration(seconds: 4),
      heartRateAlertEnabled: true,
      heartRateBpm: 0,
    );

    expect(spoken.whereType<HeartRateThresholdCue>(), isEmpty);
    expect(spoken.whereType<HeartRateRecoveredCue>(), isEmpty);
    expect(spoken.whereType<HeartRateNoPulseCue>(), isEmpty);
  });

  test('a startup zero that becomes a real pulse is not a missing pulse', () {
    final subject = engine();
    observe(subject, at: Duration.zero, bleLinkUp: false, heartRateBpm: 0);
    observe(
      subject,
      at: const Duration(seconds: 1),
      bleLinkUp: true,
      heartRateBpm: 0,
    );
    final connected = observe(
      subject,
      at: const Duration(seconds: 4),
      bleLinkUp: true,
      heartRateBpm: 0,
    );
    expect(connected, [isA<HeartRateFoundCue>()]);

    observe(
      subject,
      at: const Duration(seconds: 6),
      bleLinkUp: true,
      heartRateBpm: 88,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 20),
        bleLinkUp: true,
        heartRateBpm: 88,
      ),
      isEmpty,
    );
  });

  test('a disconnected strap does not speak the missing-pulse cue', () {
    final subject = engine();
    observe(subject, at: Duration.zero, bleLinkUp: false, heartRateBpm: 0);
    observe(
      subject,
      at: const Duration(seconds: 1),
      bleLinkUp: false,
      heartRateBpm: 0,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 4),
        bleLinkUp: false,
        heartRateBpm: 0,
      ),
      isEmpty,
    );
  });

  test('the limit itself is not above the limit', () {
    final subject = engine();
    observe(
      subject,
      at: Duration.zero,
      heartRateAlertEnabled: true,
      heartRateBpm: 120,
    );
    expect(
      observe(
        subject,
        at: const Duration(seconds: 20),
        heartRateAlertEnabled: true,
        heartRateBpm: 120,
      ),
      isEmpty,
    );
  });
}
