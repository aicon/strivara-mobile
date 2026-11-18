import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:strivara/core/navigation/app_tab_controller.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:strivara/features/activity/repositories/local_activity_repository.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/geolocator_activity_location_recorder.dart';
import 'package:strivara/features/home_widget/home_widget_controller.dart';
import 'package:strivara/features/home_widget/home_widget_platform.dart';
import 'package:strivara/features/home_widget/home_widget_snapshot.dart';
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
      platform = NoopHomeWidgetPlatform()
        ..configured[1] = ActivityType.ride.id;
      tabs = AppTabController();
      final prefs = FakePreferencesStore();
      final types = ActivityTypeSettingsRepository(preferences: prefs);
      final measurement = MeasurementSystemController(
        repository: MeasurementSettingsRepository(preferences: prefs),
      );
      heartRate = SensorService(
        adapter: FakeSensorConnectionAdapter(),
        preferences: SensorPreferencesRepository(preferences: prefs),
        rememberedKey:
            SensorPreferencesRepository.rememberedHeartRateSensorKey,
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
      expect(platform.catalog, isNotEmpty);
    });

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
  });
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
