import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:strivara/core/navigation/app_tab_controller.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/active_activity_session.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/core/models/measurement_system.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/models/activity_week_summary.dart';
import 'package:strivara/features/activity/models/recorded_activity_point.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/services/activity_location_recorder.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/geolocator_activity_location_recorder.dart';
import 'package:strivara/features/home_widget/home_widget_controller.dart';
import 'package:strivara/features/home_widget/home_widget_platform.dart';
import 'package:strivara/features/home_widget/home_widget_snapshot.dart';
import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/features/settings/controllers/measurement_system_controller.dart';
import 'package:strivara/features/settings/repositories/measurement_settings_repository.dart';
import 'package:strivara/l10n/app_localizations.dart';

import '../../helpers/fake_preferences_store.dart';
import '../../helpers/in_memory_active_activity_store.dart';
import '../../helpers/recording_location_platform_adapter.dart';
import '../../helpers/sqlite_local_activity_repository.dart';
import '../sensors/fakes/fake_sensor_connection_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  group('HomeWidgetController', () {
    late Directory tempDir;
    late RecordingLocationPlatformAdapter adapter;
    late ActivityRecordingController recording;
    late NoopHomeWidgetPlatform platform;
    late AppTabController tabs;
    late HomeWidgetController widgetController;
    late SensorService heartRate;
    late FakeSensorConnectionAdapter heartRateAdapter;
    late LocalActivityRepository localActivities;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('home_widget_');
      adapter = RecordingLocationPlatformAdapter();
      final locationService = LocationService(platformAdapter: adapter);
      final activeStore = InMemoryActiveActivityStore();
      final service = ActivityRecordingService(
        recorder: GeolocatorActivityLocationRecorder(
          store: activeStore,
          locationService: locationService,
        ),
        locationService: locationService,
      );
      localActivities = createTestLocalActivityRepository(tempDir);
      recording = ActivityRecordingController(
        recordingService: service,
        localActivityRepository: localActivities,
      );
      platform = NoopHomeWidgetPlatform()..configured[1] = ActivityType.ride.id;
      tabs = AppTabController();
      final prefs = FakePreferencesStore();
      final types = ActivityTypeSettingsRepository(preferences: prefs);
      final measurement = MeasurementSystemController(
        repository: MeasurementSettingsRepository(preferences: prefs),
      );
      heartRateAdapter = FakeSensorConnectionAdapter();
      heartRate = SensorService(
        adapter: heartRateAdapter,
        preferences: SensorPreferencesRepository(preferences: prefs),
        rememberedKey: SensorPreferencesRepository.rememberedHeartRateSensorKey,
      );

      widgetController = HomeWidgetController(
        recording: recording,
        localActivities: localActivities,
        activityTypes: types,
        measurement: measurement,
        tabs: tabs,
        heartRateSensor: heartRate,
        l10nProvider: () => lookupAppLocalizations(const Locale('en')),
        localeTagProvider: () => 'en',
        platform: platform,
        now: () => DateTime(2026, 11, 18, 12),
      );
    });

    tearDown(() async {
      widgetController.dispose();
      recording.dispose();
      await heartRate.dispose();
    });

    test('refresh writes idle snapshot for configured type', () async {
      await widgetController.start();
      await pumpEventQueue();

      expect(platform.lastSnapshot, isNotNull);
      expect(platform.lastSnapshot!.mode, HomeWidgetMode.idle);
      expect(platform.lastSnapshot!.activityTypeId, ActivityType.ride.id);
      expect(platform.lastSnapshot!.bindsSessionType, isFalse);
      expect(platform.catalog, isNotEmpty);
    });

    test('a live walk stays a walk even when the widget binding is ride', () async {
      platform.configured[1] = ActivityType.ride.id;
      await widgetController.start();
      await recording.start(ActivityType.walk);
      await _settleWidget(widgetController);

      expect(recording.state.activityType, ActivityType.walk);
      expect(platform.lastSnapshot!.activityTypeId, ActivityType.walk.id);
      expect(platform.lastSnapshot!.bindsSessionType, isTrue);
      expect(platform.lastSnapshot!.mode, HomeWidgetMode.recording);
    });

    test(
      'a connected strap with an old sample stays linked and shows stale',
      () async {
        await widgetController.start();
        await recording.start(ActivityType.walk);
        await pumpEventQueue();
        await heartRate.connect(
          const BleSensorDevice(id: 'strap', name: 'Strap'),
        );

        final now = DateTime(2026, 11, 18, 12);
        heartRateAdapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 90,
            timestamp: now.subtract(const Duration(seconds: 20)),
          ),
        );
        await _settleWidget(widgetController);

        expect(platform.lastSnapshot!.mode, HomeWidgetMode.recording);
        expect(platform.lastSnapshot!.bluetoothActive, isTrue);
        expect(platform.lastSnapshot!.heartRateStale, isTrue);
        expect(platform.lastSnapshot!.heartRateLabel, '--');

        heartRateAdapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 96,
            timestamp: now,
          ),
        );
        await _settleWidget(widgetController);

        expect(platform.lastSnapshot!.bluetoothActive, isTrue);
        expect(platform.lastSnapshot!.heartRateStale, isFalse);
        expect(platform.lastSnapshot!.heartRateLabel, '96');

        await heartRate.disconnect();
        await _settleWidget(widgetController);

        expect(platform.lastSnapshot!.bluetoothActive, isFalse);
        expect(platform.lastSnapshot!.heartRateStale, isFalse);
        expect(platform.lastSnapshot!.heartRateLabel, '--');
      },
    );

    test(
      'auto-pause keeps a live GATT heart rate, and a real drop clears it',
      () async {
        final recorder = _WidgetRecorder();
        final location = LocationService(
          platformAdapter: RecordingLocationPlatformAdapter(),
        );
        final service = ActivityRecordingService(
          recorder: recorder,
          locationService: location,
        );
        final localRecording = ActivityRecordingController(
          recordingService: service,
          localActivityRepository: localActivities,
        );
        final adapter = FakeSensorConnectionAdapter();
        final prefs = FakePreferencesStore();
        final sensor = SensorService(
          adapter: adapter,
          preferences: SensorPreferencesRepository(preferences: prefs),
          rememberedKey:
              SensorPreferencesRepository.rememberedHeartRateSensorKey,
          autoReconnectAttempts: 0,
        );
        final localPlatform = NoopHomeWidgetPlatform()
          ..configured[1] = ActivityType.walk.id;
        final now = DateTime(2026, 11, 22, 15, 41);
        final controller = HomeWidgetController(
          recording: localRecording,
          localActivities: localActivities,
          activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
          measurement: MeasurementSystemController(
            repository: MeasurementSettingsRepository(preferences: prefs),
          ),
          tabs: tabs,
          heartRateSensor: sensor,
          l10nProvider: () => lookupAppLocalizations(const Locale('en')),
          localeTagProvider: () => 'en',
          platform: localPlatform,
          now: () => now,
        );
        addTearDown(() async {
          controller.dispose();
          localRecording.dispose();
          await sensor.dispose();
        });

        await controller.start();
        await localRecording.start(ActivityType.walk);
        await pumpEventQueue();
        await sensor.connect(const BleSensorDevice(id: 'strap', name: 'Strap'));
        final connectsWhileLinked = adapter.connectCalls.length;
        expect(connectsWhileLinked, greaterThan(0));

        adapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 118,
            timestamp: now,
          ),
        );
        recorder.emitAutoPaused();
        await _settleWidget(controller);

        expect(localRecording.state.status, ActivityRecordingStatus.paused);
        expect(localRecording.state.isAutoPaused, isTrue);
        expect(adapter.connectCalls, hasLength(connectsWhileLinked));
        expect(adapter.disconnectCalls, 0);
        expect(localPlatform.lastSnapshot!.mode, HomeWidgetMode.paused);
        expect(localPlatform.lastSnapshot!.bluetoothActive, isTrue);
        expect(localPlatform.lastSnapshot!.heartRateStale, isFalse);
        expect(localPlatform.lastSnapshot!.heartRateLabel, '118');

        adapter.emitStatus(SensorConnectionStatus.disconnected);
        adapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 121,
            timestamp: now,
          ),
        );
        await _settleWidget(controller);

        expect(sensor.isConnected, isFalse);
        expect(adapter.connectCalls, hasLength(connectsWhileLinked));
        expect(adapter.disconnectCalls, 0);
        expect(localPlatform.lastSnapshot!.mode, HomeWidgetMode.paused);
        expect(localPlatform.lastSnapshot!.bluetoothActive, isTrue);
        expect(localPlatform.lastSnapshot!.heartRateStale, isFalse);
        expect(localPlatform.lastSnapshot!.heartRateLabel, '121');

        await sensor.disconnect();
        await _settleWidget(controller);

        expect(localPlatform.lastSnapshot!.bluetoothActive, isFalse);
        expect(localPlatform.lastSnapshot!.heartRateStale, isFalse);
        expect(localPlatform.lastSnapshot!.heartRateLabel, '--');
        expect(adapter.connectCalls, hasLength(connectsWhileLinked));
      },
    );

    test('start deep link begins recording and opens map tab', () async {
      await widgetController.start();
      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=start&typeId=4'),
      );
      await pumpEventQueue();

      expect(recording.state.status, ActivityRecordingStatus.recording);
      expect(tabs.index, 1);
      expect(platform.lastSnapshot?.mode, HomeWidgetMode.recording);
    });

    test('pause and resume deep links map to controller', () async {
      await widgetController.start();
      await recording.start(ActivityType.ride);
      await pumpEventQueue();

      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=pause'),
      );
      await pumpEventQueue();
      expect(recording.state.status, ActivityRecordingStatus.paused);

      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=resume'),
      );
      await pumpEventQueue();
      expect(recording.state.status, ActivityRecordingStatus.recording);
    });

    test('finish deep link stops and opens map tab', () async {
      await widgetController.start();
      await recording.start(ActivityType.ride);
      await pumpEventQueue();

      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=finish'),
      );
      await pumpEventQueue();

      // Stop may complete or fail in this harness (no GPS points / GPX); the
      // widget contract is that Finish leaves the active recording states and
      // switches to the Map tab.
      expect(
        recording.state.status,
        isNot(
          anyOf(
            ActivityRecordingStatus.recording,
            ActivityRecordingStatus.paused,
            ActivityRecordingStatus.starting,
          ),
        ),
      );
      expect(tabs.index, 1);
    });

    test('widget background open switches to the map tab', () async {
      await widgetController.start();
      expect(tabs.index, 0);

      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=open'),
      );
      await pumpEventQueue();

      expect(tabs.index, 1);
      expect(recording.state.status, isNot(ActivityRecordingStatus.recording));
      expect(recording.state.status, isNot(ActivityRecordingStatus.paused));
    });

    test('unknown widget actions are ignored', () async {
      await widgetController.start();
      await widgetController.handleDeepLink(
        Uri.parse('strivara-mobile://widget?action=stop'),
      );
      await pumpEventQueue();

      expect(tabs.index, 0);
      expect(recording.state.status, isNot(ActivityRecordingStatus.recording));
      expect(recording.state.status, isNot(ActivityRecordingStatus.paused));
    });

    test('stale refresh does not overwrite a newer snapshot', () async {
      final gated = _GatedConfiguredTypesPlatform()
        ..configured[1] = ActivityType.ride.id;
      final prefs = FakePreferencesStore();
      final gatedController = HomeWidgetController(
        recording: recording,
        localActivities: localActivities,
        activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
        measurement: MeasurementSystemController(
          repository: MeasurementSettingsRepository(preferences: prefs),
        ),
        tabs: tabs,
        heartRateSensor: heartRate,
        l10nProvider: () => lookupAppLocalizations(const Locale('en')),
        localeTagProvider: () => 'en',
        platform: gated,
        now: () => DateTime(2026, 11, 18, 12),
      );

      final slow = gatedController.refresh();
      await pumpEventQueue();
      expect(gated.pendingGates, 1);

      await gatedController.refresh();
      await pumpEventQueue();
      final newerLabel = gated.lastSnapshot?.weeklyDistanceLabel;
      expect(newerLabel, isNotNull);
      final writesAfterFast = gated.writeCount;

      gated.releaseNext();
      await slow;
      await pumpEventQueue();

      expect(gated.writeCount, writesAfterFast);
      expect(gated.lastSnapshot?.weeklyDistanceLabel, newerLabel);
      gatedController.dispose();
    });

    test('a failed server refresh keeps the account week', () async {
      var calls = 0;
      final weekPlatform = NoopHomeWidgetPlatform()
        ..configured[1] = ActivityType.ride.id;
      final prefs = FakePreferencesStore();
      final measurement = MeasurementSystemController(
        repository: MeasurementSettingsRepository(preferences: prefs),
      );
      await measurement.setPreference(MeasurementSystem.metric);
      final controller = HomeWidgetController(
        recording: recording,
        localActivities: localActivities,
        activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
        measurement: measurement,
        tabs: tabs,
        heartRateSensor: heartRate,
        l10nProvider: () => lookupAppLocalizations(const Locale('en')),
        localeTagProvider: () => 'en',
        platform: weekPlatform,
        now: () => DateTime(2026, 11, 18, 12),
        serverWeek: (_) async {
          calls++;
          if (calls == 1) {
            return const ActivityWeekSummary(
              totalDistanceMeters: 4200,
              breakdown: [
                ActivityDaySummary(dayOfWeek: 0, distanceMeters: 4200),
              ],
            );
          }
          if (calls == 2) throw StateError('offline');
          if (calls == 3) {
            return const ActivityWeekSummary(
              totalDistanceMeters: 2100,
              breakdown: [
                ActivityDaySummary(dayOfWeek: 0, distanceMeters: 2100),
              ],
            );
          }
          return null;
        },
      );
      addTearDown(controller.dispose);

      await controller.refresh();
      expect(weekPlatform.lastSnapshot?.weeklyDistanceLabel, '4.2 km');

      await controller.refresh();
      expect(weekPlatform.lastSnapshot?.weeklyDistanceLabel, '4.2 km');

      await controller.refresh();
      expect(weekPlatform.lastSnapshot?.weeklyDistanceLabel, '2.1 km');

      await controller.refresh();
      expect(weekPlatform.lastSnapshot?.weeklyDistanceLabel, '0.0 km');
    });

    test(
      'gpsActive uses lastLocationFixAt heartbeat and tolerates small negative skew',
      () async {
        final recorder = _WidgetRecorder();
        final location = LocationService(
          platformAdapter: RecordingLocationPlatformAdapter(),
        );
        final service = ActivityRecordingService(
          recorder: recorder,
          locationService: location,
        );
        final localRecording = ActivityRecordingController(
          recordingService: service,
          localActivityRepository: localActivities,
        );
        final prefs = FakePreferencesStore();
        final localPlatform = NoopHomeWidgetPlatform()
          ..configured[1] = ActivityType.walk.id;
        final now = DateTime.utc(2026, 11, 22, 15, 41);
        final controller = HomeWidgetController(
          recording: localRecording,
          localActivities: localActivities,
          activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
          measurement: MeasurementSystemController(
            repository: MeasurementSettingsRepository(preferences: prefs),
          ),
          tabs: tabs,
          heartRateSensor: heartRate,
          l10nProvider: () => lookupAppLocalizations(const Locale('en')),
          localeTagProvider: () => 'en',
          platform: localPlatform,
          now: () => now,
        );
        addTearDown(() async {
          controller.dispose();
          localRecording.dispose();
        });

        await controller.start();
        await localRecording.start(ActivityType.walk);
        await pumpEventQueue();
        recorder.emitAutoPaused();
        await _settleWidget(controller);

        // No points and no heartbeat yet -> inactive.
        expect(localPlatform.lastSnapshot!.gpsActive, isFalse);

        // Fresh heartbeat with no stored points -> active.
        recorder.emitLocationFix(now.subtract(const Duration(seconds: 4)));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isTrue);

        // Heartbeat slightly ahead of wall clock (-3s) -> still active.
        recorder.emitLocationFix(now.add(const Duration(seconds: 3)));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isTrue);

        // Stale heartbeat (> 15s old) -> inactive.
        recorder.emitLocationFix(now.subtract(const Duration(seconds: 16)));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isFalse);
      },
    );

    test(
      'manual pause and post-resume keep speed at 0.0 km/h until new point lands',
      () async {
        final recorder = _WidgetRecorder();
        final location = LocationService(
          platformAdapter: RecordingLocationPlatformAdapter(),
        );
        final service = ActivityRecordingService(
          recorder: recorder,
          locationService: location,
        );
        final localRecording = ActivityRecordingController(
          recordingService: service,
          localActivityRepository: localActivities,
        );
        final prefs = FakePreferencesStore();
        final localPlatform = NoopHomeWidgetPlatform()
          ..configured[1] = ActivityType.ride.id;
        final now = DateTime.utc(2026, 11, 22, 15, 41);
        final controller = HomeWidgetController(
          recording: localRecording,
          localActivities: localActivities,
          activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
          measurement: MeasurementSystemController(
            repository: MeasurementSettingsRepository(preferences: prefs),
          ),
          tabs: tabs,
          heartRateSensor: heartRate,
          l10nProvider: () => lookupAppLocalizations(const Locale('en')),
          localeTagProvider: () => 'en',
          platform: localPlatform,
          now: () => now,
        );
        addTearDown(() async {
          controller.dispose();
          localRecording.dispose();
        });

        await controller.start();
        await localRecording.start(ActivityType.ride);
        await pumpEventQueue();
        recorder.emitPoints(
          localRecording.state.localActivityId ?? '',
          [
            RecordedActivityPoint(
              timestamp: now.subtract(const Duration(seconds: 10)),
              latitude: 41.1,
              longitude: -8.6,
              segmentIndex: 0,
              speedMetersPerSecond: 5,
            ),
            RecordedActivityPoint(
              timestamp: now.subtract(const Duration(seconds: 2)),
              latitude: 41.1003,
              longitude: -8.6,
              segmentIndex: 0,
              speedMetersPerSecond: 5,
            ),
          ],
          service.localSessionId!,
        );
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.speedLabel, '18.0 km/h');

        await localRecording.pause();
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.mode, HomeWidgetMode.paused);
        expect(localPlatform.lastSnapshot!.speedLabel, '0.0 km/h');

        await localRecording.resume();
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.mode, HomeWidgetMode.recording);
        expect(localPlatform.lastSnapshot!.speedLabel, '0.0 km/h');
      },
    );

    test(
      'recording zeros speed on real GPS dropout (> 15s) while keeping minor skew',
      () async {
        final recorder = _WidgetRecorder();
        final location = LocationService(
          platformAdapter: RecordingLocationPlatformAdapter(),
        );
        final service = ActivityRecordingService(
          recorder: recorder,
          locationService: location,
        );
        final localRecording = ActivityRecordingController(
          recordingService: service,
          localActivityRepository: localActivities,
        );
        final prefs = FakePreferencesStore();
        final localPlatform = NoopHomeWidgetPlatform()
          ..configured[1] = ActivityType.ride.id;
        var now = DateTime.utc(2026, 11, 22, 15, 41);
        final controller = HomeWidgetController(
          recording: localRecording,
          localActivities: localActivities,
          activityTypes: ActivityTypeSettingsRepository(preferences: prefs),
          measurement: MeasurementSystemController(
            repository: MeasurementSettingsRepository(preferences: prefs),
          ),
          tabs: tabs,
          heartRateSensor: heartRate,
          l10nProvider: () => lookupAppLocalizations(const Locale('en')),
          localeTagProvider: () => 'en',
          platform: localPlatform,
          now: () => now,
        );
        addTearDown(() async {
          controller.dispose();
          localRecording.dispose();
        });

        await controller.start();
        await localRecording.start(ActivityType.ride);
        await pumpEventQueue();
        final fixAt = now;
        recorder.emitPoints(
          localRecording.state.localActivityId ?? '',
          [
            RecordedActivityPoint(
              timestamp: fixAt.subtract(const Duration(seconds: 10)),
              latitude: 41.1,
              longitude: -8.6,
              segmentIndex: 0,
              speedMetersPerSecond: 5,
            ),
            RecordedActivityPoint(
              timestamp: fixAt,
              latitude: 41.1003,
              longitude: -8.6,
              segmentIndex: 0,
              speedMetersPerSecond: 5,
            ),
          ],
          service.localSessionId!,
        );

        // Fresh (+4s) and negative skew (-3s) retain live speed.
        now = fixAt.add(const Duration(seconds: 4));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isTrue);
        expect(localPlatform.lastSnapshot!.speedLabel, '18.0 km/h');

        now = fixAt.subtract(const Duration(seconds: 3));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isTrue);
        expect(localPlatform.lastSnapshot!.speedLabel, '18.0 km/h');

        // Real GPS dropout (> 15s) clears gpsActive and zeros speed.
        now = fixAt.add(const Duration(seconds: 16));
        await _settleWidget(controller);
        expect(localPlatform.lastSnapshot!.gpsActive, isFalse);
        expect(localPlatform.lastSnapshot!.speedLabel, '0.0 km/h');
      },
    );
  });
}

Future<void> _settleWidget(HomeWidgetController controller) async {
  await controller.refresh();
  await pumpEventQueue();
}

class _WidgetRecorder implements ActivityLocationRecorder {
  final StreamController<ActivityRecorderEvent> _events =
      StreamController<ActivityRecorderEvent>.broadcast();

  @override
  Stream<ActivityRecorderEvent> get events => _events.stream;

  @override
  Future<void> start(ActivityRecorderStartRequest request) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> discard() async {}

  @override
  Future<List<RecordedActivityPoint>> drain({int sinceOffset = 0}) async {
    return const <RecordedActivityPoint>[];
  }

  @override
  Future<ActiveActivitySession?> recoverActiveSession() async => null;

  @override
  Future<void> dispose() async {
    if (!_events.isClosed) await _events.close();
  }

  void emitAutoPaused() {
    _events.add(
      const ActivityRecorderEvent(type: ActivityRecorderEventType.autoPaused),
    );
  }

  void emitLocationFix(DateTime at) {
    _events.add(ActivityRecorderEvent.locationFix(at));
  }

  void emitPoints(
    String _,
    List<RecordedActivityPoint> points,
    String localSessionId, {
    int pointOffset = 0,
  }) {
    _events.add(
      ActivityRecorderEvent.pointBatchAvailable(
        points,
        localSessionId: localSessionId,
        pointOffset: pointOffset,
      ),
    );
  }
}

class _GatedConfiguredTypesPlatform extends NoopHomeWidgetPlatform {
  Completer<void>? _firstReadGate;
  var _configuredReads = 0;
  var writeCount = 0;

  int get pendingGates =>
      _firstReadGate != null && !_firstReadGate!.isCompleted ? 1 : 0;

  void releaseNext() {
    final gate = _firstReadGate;
    if (gate != null && !gate.isCompleted) {
      gate.complete();
    }
  }

  @override
  Future<Map<int, int>> readConfiguredTypes() async {
    _configuredReads++;
    if (_configuredReads == 1) {
      _firstReadGate = Completer<void>();
      await _firstReadGate!.future;
    }
    return Map.of(configured);
  }

  @override
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot) async {
    writeCount++;
    lastSnapshot = snapshot;
  }
}
