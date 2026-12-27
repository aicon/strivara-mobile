import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/active_activity_session.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/audio_announcement_config.dart';
import 'package:strivara/features/activity/models/recorded_activity_point.dart';
import 'package:strivara/features/activity/repositories/audio_announcement_settings_repository.dart';
import 'package:strivara/features/activity/repositories/connection_cue_settings_repository.dart';
import 'package:strivara/features/activity/services/activity_location_recorder.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/audio_announcement_preview_adapter.dart';
import 'package:strivara/features/activity/services/recording_cue_engine.dart';
import 'package:strivara/features/activity/services/recording_cue_monitor.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/features/settings/controllers/audio_announcement_settings_controller.dart';
import 'package:strivara/features/settings/controllers/connection_cue_settings_controller.dart';
import 'package:strivara/l10n/app_localizations.dart';

import '../../../helpers/fake_preferences_store.dart';
import '../../../helpers/recording_location_platform_adapter.dart';
import '../../../helpers/sqlite_local_activity_repository.dart';
import '../../sensors/fakes/fake_sensor_connection_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecordingCueMonitor', () {
    late Directory tempDir;
    late _FakeRecorder recorder;
    late ActivityRecordingController recording;
    late SensorService heartRate;
    late FakeSensorConnectionAdapter heartRateAdapter;
    late ConnectionCueSettingsController connectionCues;
    late AudioAnnouncementSettingsController announcements;
    late _RecordingSpeaker speaker;
    late DateTime wallNow;
    late Duration monoNow;
    late RecordingCueMonitor monitor;
    final l10n = lookupAppLocalizations(const Locale('en'));

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cue_monitor_');
      recorder = _FakeRecorder();
      final service = ActivityRecordingService(
        recorder: recorder,
        locationService: LocationService(
          platformAdapter: RecordingLocationPlatformAdapter(),
        ),
        now: () => wallNow,
      );
      recording = ActivityRecordingController(
        recordingService: service,
        localActivityRepository: createTestLocalActivityRepository(tempDir),
      );
      final prefs = FakePreferencesStore();
      heartRateAdapter = FakeSensorConnectionAdapter();
      heartRate = SensorService(
        adapter: heartRateAdapter,
        preferences: SensorPreferencesRepository(preferences: prefs),
        rememberedKey: SensorPreferencesRepository.rememberedHeartRateSensorKey,
        autoReconnectAttempts: 0,
      );
      connectionCues = ConnectionCueSettingsController(
        repository: ConnectionCueSettingsRepository(preferences: prefs),
      );
      await connectionCues.setGpsLost(true);
      await connectionCues.setGpsFound(true);
      announcements = AudioAnnouncementSettingsController(
        repository: AudioAnnouncementSettingsRepository(preferences: prefs),
      );
      speaker = _RecordingSpeaker();
      wallNow = DateTime.utc(2026, 6, 3, 9, 0, 0);
      monoNow = Duration.zero;
      monitor = RecordingCueMonitor(
        recording: recording,
        heartRate: heartRate,
        connectionCues: connectionCues,
        announcements: announcements,
        speaker: speaker,
        l10n: () => l10n,
        languageTag: () => 'en',
        now: () => wallNow,
        monotonicNow: () => monoNow,
      );
    });

    tearDown(() async {
      monitor.dispose();
      recording.dispose();
      await heartRate.dispose();
    });

    Future<void> triggerEvaluate(Duration advance) async {
      wallNow = wallNow.add(advance);
      monoNow = monoNow + advance;
      heartRateAdapter.emitStatus(SensorConnectionStatus.disconnected);
      await pumpEventQueue();
    }

    test('tolerates small negative GPS clock skew up to 5 seconds', () async {
      await recording.start(ActivityType.run);
      // Baseline fresh fix.
      recorder.emitLocationFix(wallNow);
      await pumpEventQueue();
      monitor.start();
      await pumpEventQueue();

      // Fix timestamp 3s ahead of wall clock -> still fresh.
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 3)));
      await pumpEventQueue();
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 3)));
      await pumpEventQueue();
      expect(speaker.spoken, isEmpty);

      // Fix timestamp exactly 5s ahead of wall clock -> still fresh.
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 5)));
      await pumpEventQueue();
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 5)));
      await pumpEventQueue();
      expect(speaker.spoken, isEmpty);
    });

    test('treats skew beyond -5s and staleness beyond 15s as lost', () async {
      await recording.start(ActivityType.run);
      recorder.emitLocationFix(wallNow);
      await pumpEventQueue();
      monitor.start();
      await pumpEventQueue();

      // 6s ahead of wall clock exceeds the -5s tolerance.
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 6)));
      await pumpEventQueue();
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow.add(const Duration(seconds: 6)));
      await pumpEventQueue();
      expect(speaker.spoken, [l10n.connectionCuesGpsLost]);

      // Recover with a fresh fix.
      speaker.spoken.clear();
      recorder.emitLocationFix(wallNow);
      await pumpEventQueue();
      monoNow = monoNow + RecordingCueEngine.settle;
      recorder.emitLocationFix(wallNow);
      await pumpEventQueue();
      expect(speaker.spoken, [l10n.connectionCuesGpsFound]);

      // Advance wall clock by 16s without any new fix -> GPS lost.
      speaker.spoken.clear();
      await triggerEvaluate(const Duration(seconds: 16));
      await triggerEvaluate(RecordingCueEngine.settle);
      expect(speaker.spoken, [l10n.connectionCuesGpsLost]);
    });

    test(
      'keeps GPS fresh using lastLocationFixAt heartbeat while auto-paused',
      () async {
        await recording.start(ActivityType.run);
        final start = wallNow;
        recorder.emitPoints([
          RecordedActivityPoint(
            timestamp: start,
            latitude: 41.1,
            longitude: -8.6,
            segmentIndex: 0,
          ),
        ]);
        await pumpEventQueue();
        monitor.start();
        await pumpEventQueue();

        recorder.emitAutoPaused(
          ActiveActivitySession(
            localSessionId: 'session',
            activityType: ActivityType.run,
            status: ActiveActivityStatus.paused,
            startedAt: start,
            pausedAutomatically: true,
          ),
        );
        await pumpEventQueue();

        // Advance past the 15s freshness window while emitting heartbeats only
        // (no new track points).
        for (var i = 0; i < 4; i++) {
          wallNow = wallNow.add(const Duration(seconds: 5));
          monoNow = monoNow + const Duration(seconds: 5);
          recorder.emitLocationFix(wallNow);
          await pumpEventQueue();
        }
        expect(recording.state.isAutoPaused, isTrue);
        expect(recording.state.points, hasLength(1));
        expect(speaker.spoken, isEmpty);
      },
    );
  });
}

class _RecordingSpeaker implements AudioAnnouncementPreviewAdapter {
  final List<String> spoken = [];

  @override
  Future<void> speakPreview(AudioAnnouncementConfig config) async {}

  @override
  Future<void> speakCue({
    required String text,
    required bool duck,
    required String languageTag,
  }) async {
    spoken.add(text);
  }

  @override
  Future<void> dropQueuedCue(String text) async {}
}

class _FakeRecorder implements ActivityLocationRecorder {
  final StreamController<ActivityRecorderEvent> _events =
      StreamController<ActivityRecorderEvent>.broadcast();
  String? _sessionId;

  @override
  Stream<ActivityRecorderEvent> get events => _events.stream;

  @override
  Future<void> start(ActivityRecorderStartRequest request) async {
    _sessionId = request.localSessionId;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> discard() async {}

  @override
  Future<List<RecordedActivityPoint>> drain({int sinceOffset = 0}) async =>
      const [];

  @override
  Future<ActiveActivitySession?> recoverActiveSession() async => null;

  @override
  Future<void> dispose() async {
    if (!_events.isClosed) {
      await _events.close();
    }
  }

  void emitLocationFix(DateTime at) {
    _events.add(ActivityRecorderEvent.locationFix(at));
  }

  void emitPoints(List<RecordedActivityPoint> points) {
    _events.add(
      ActivityRecorderEvent.pointBatchAvailable(
        points,
        localSessionId: _sessionId ?? 'session',
        pointOffset: 0,
      ),
    );
  }

  void emitAutoPaused(ActiveActivitySession session) {
    _events.add(ActivityRecorderEvent.autoPaused(session));
  }
}
