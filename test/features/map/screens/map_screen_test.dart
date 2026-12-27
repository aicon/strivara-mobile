import 'package:strivara/core/constants/map_constants.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/core/utils/platform_utils.dart';
import 'package:strivara/features/activity/controllers/activity_recording_controller.dart';
import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_recording_service.dart';
import 'package:strivara/features/activity/services/activity_upload_service.dart';
import 'package:strivara/features/activity/services/geolocator_activity_location_recorder.dart';
import 'package:strivara/features/map/screens/map_screen.dart';
import 'package:strivara/features/map/repositories/map_settings_repository.dart';
import 'package:strivara/features/map/controllers/map_sensor_controller.dart';
import 'package:strivara/features/map/controllers/map_state_controller.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/l10n/app_localizations_en.dart';
import 'package:strivara/shared/adaptive/adaptive_floating_action_button.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../helpers/fake_location_platform_adapter.dart';
import '../../../helpers/fake_preferences_store.dart';
import '../../../helpers/in_memory_active_activity_store.dart';
import '../../../helpers/widget_test_app.dart';
import '../../sensors/fakes/fake_sensor_connection_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = AppLocalizationsEn();

  setUp(() {
    debugDefaultTargetPlatformOverride = null;
    PlatformUtils.debugIsApplePlatformOverride = false;
    // The map screen builds a MapSensorController per sensor kind from the
    // sensor services, which reach the (non-secret) preferences store, so the
    // async shared-preferences platform must be mocked here.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    PlatformUtils.debugResetOverrides();
  });

  group('MapScreen', () {
    testWidgets('renders map controls and toggles location lock', (
      tester,
    ) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(
          latitude: 41.1579,
          longitude: -8.6291,
          heading: 30,
        ),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );

      await _pumpMapFrame(tester);

      expect(find.byTooltip(l10n.myLocation), findsOneWidget);
      expect(find.byIcon(Icons.my_location), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.myLocation));
      await tester.pump();

      expect(find.byIcon(Icons.location_searching), findsOneWidget);
      expect(mapController.isLocationLocked, isFalse);

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('shows a live pill for each connected sensor', (tester) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      final heartRate = _fakeSensor(
        SensorPreferencesRepository.rememberedHeartRateSensorKey,
      );
      final power = _fakeSensor(
        SensorPreferencesRepository.rememberedPowerSensorKey,
      );
      addTearDown(() async {
        await heartRate.service.dispose();
        await power.service.dispose();
      });

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
            sensorControllers: {
              SensorMeasurementKind.heartRate: MapSensorController(
                service: heartRate.service,
                kind: SensorMeasurementKind.heartRate,
              ),
              SensorMeasurementKind.power: MapSensorController(
                service: power.service,
                kind: SensorMeasurementKind.power,
              ),
            },
          ),
        ),
      );
      await _pumpMapFrame(tester);

      heartRate.adapter.emitStatus(SensorConnectionStatus.connected);
      heartRate.adapter.emitMeasurement(
        SensorMeasurement(
          kind: SensorMeasurementKind.heartRate,
          value: 142,
          timestamp: DateTime(2026, 1, 1, 12),
        ),
      );
      power.adapter.emitStatus(SensorConnectionStatus.connected);
      power.adapter.emitMeasurement(
        SensorMeasurement(
          kind: SensorMeasurementKind.power,
          value: 210,
          timestamp: DateTime(2026, 1, 1, 12),
        ),
      );
      await tester.pump();
      await tester.pump();

      // One pill per connected sensor, each formatted for its own unit.
      expect(find.text(l10n.sensorsBpm('142')), findsOneWidget);
      expect(find.text(l10n.sensorsWatts('210')), findsOneWidget);

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('recentering resets the map direction to north', (
      tester,
    ) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      final mapStateController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapStateController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);

      final flutterMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final flutterMapController = flutterMap.mapController!;
      flutterMapController.rotate(45);
      await tester.pump();
      expect(flutterMapController.camera.rotation, closeTo(45, 0.0001));

      await tester.tap(find.byTooltip(l10n.myLocation));
      await tester.pump();
      expect(mapStateController.isLocationLocked, isFalse);

      await tester.tap(find.byTooltip(l10n.myLocation));
      await tester.pump();

      expect(mapStateController.isLocationLocked, isTrue);
      expect(flutterMapController.camera.rotation, closeTo(0, 0.0001));

      activityController.dispose();
      mapStateController.dispose();
      await platform.close();
    });

    testWidgets('renders recorded route after two points', (tester) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);

      expect(find.byType(PolylineLayer), findsNothing);

      await activityController.start(ActivityType.run);
      final baseTime = DateTime.utc(2026, 6, 3, 9);
      platform.addPosition(
        testPosition(latitude: 41.1, longitude: -8.6, timestamp: baseTime),
      );
      await tester.pump();

      expect(find.byType(PolylineLayer), findsNothing);

      platform.addPosition(
        testPosition(
          latitude: 41.10005,
          longitude: -8.6,
          timestamp: baseTime.add(const Duration(seconds: 2)),
        ),
      );
      await tester.pump();

      expect(find.byType(PolylineLayer), findsOneWidget);
      final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(layer.polylines, hasLength(1));
      expect(
        layer.polylines.single.color,
        LocationMarkerConstants.activityBlue,
      );

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('filters impossible outlier spikes from live polyline', (
      tester,
    ) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);
      addTearDown(() async {
        activityController.dispose();
        mapController.dispose();
        await platform.close();
      });

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);

      await activityController.start(ActivityType.run);
      final baseTime = DateTime.utc(2026, 6, 3, 9);
      for (final (lat, seconds) in [
        (41.1000, 0),
        (41.10005, 2),
        // Run outlier spike (> 12.5 m/s for running, < 90 m/s segment break):
        // ~40 m in 1 second stays inside the same segment and must be filtered
        // out by ActivityTrackOutlierFilter on the live MapScreen polyline.
        (41.10040, 3),
        (41.10010, 4),
      ]) {
        platform.addPosition(
          testPosition(
            latitude: lat,
            longitude: -8.6000,
            timestamp: baseTime.add(Duration(seconds: seconds)),
          ),
        );
        await tester.pump();
        await tester.pump();
      }

      expect(activityController.state.points, hasLength(4));
      final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(layer.polylines, hasLength(1));
      expect(layer.polylines.single.points, hasLength(3));
      expect(
        layer.polylines.single.points.every((p) => p.latitude < 41.1002),
        isTrue,
      );
    });

    testWidgets('updates marker cone heading while recording', (tester) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(
          latitude: 41.1579,
          longitude: -8.6291,
          heading: 5,
        ),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);

      await activityController.start(ActivityType.run);
      final baseTime = DateTime.utc(2026, 6, 3, 9);
      platform.addPosition(
        testPosition(
          latitude: 41.11000,
          longitude: -8.61000,
          heading: 25,
          timestamp: baseTime,
        ),
      );
      await tester.pump();

      expect(_markerHeading(tester), closeTo(25, 0.0001));

      platform.addPosition(
        testPosition(
          latitude: 41.11005,
          longitude: -8.61000,
          heading: 140,
          timestamp: baseTime.add(const Duration(seconds: 2)),
        ),
      );
      await tester.pump();

      expect(_markerHeading(tester), closeTo(140, 0.0001));

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('renders separate polylines without bridging a paused gap', (
      tester,
    ) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);

      await activityController.start(ActivityType.run);
      final baseTime = DateTime.utc(2026, 6, 3, 9);
      platform.addPosition(
        testPosition(latitude: 41.1000, longitude: -8.6000, timestamp: baseTime),
      );
      await tester.pump();
      platform.addPosition(
        testPosition(
          latitude: 41.10005,
          longitude: -8.6000,
          timestamp: baseTime.add(const Duration(seconds: 2)),
        ),
      );
      await tester.pump();

      expect(activityController.state.points, hasLength(2));
      await _completeRecorderCommand(tester, activityController.pause);
      await _completeRecorderCommand(tester, activityController.resume);

      platform.addPosition(
        testPosition(
          latitude: 41.3000,
          longitude: -8.8000,
          timestamp: baseTime.add(const Duration(seconds: 10)),
        ),
      );
      await tester.pump();
      platform.addPosition(
        testPosition(
          latitude: 41.30005,
          longitude: -8.8000,
          timestamp: baseTime.add(const Duration(seconds: 12)),
        ),
      );
      await tester.pump();

      final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      // Two separate segments render as two polylines; the paused gap is never
      // bridged with a fake straight line.
      expect(layer.polylines, hasLength(2));
      expect(layer.polylines.first.points, hasLength(2));
      expect(layer.polylines.last.points, hasLength(2));

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('shows the loading indicator while location loads', (
      tester,
    ) async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
        completeCurrentPosition: false,
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );

      await _pumpMapFrame(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      platform.addPosition(testPosition(latitude: 41.1579, longitude: -8.6291));
      await _pumpMapFrame(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets('explains iOS background permission before recording', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      PlatformUtils.debugIsApplePlatformOverride = true;
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
        permission: LocationPermission.whileInUse,
      );
      final mapController = await _mapController(platform);
      final activityController = _activityController(platform);

      await tester.pumpWidget(
        _MapTestApp(
          child: MapScreen(
            controller: mapController,
            activityController: activityController,
          ),
        ),
      );
      await _pumpMapFrame(tester);
      platform.addPosition(
        testPosition(latitude: 41.1579, longitude: -8.6291),
      );
      await _pumpMapFrame(tester);

      await tester.tap(find.byTooltip(l10n.activityStart));
      await _pumpMapFrame(tester);

      expect(find.text(l10n.activityBackgroundPermissionTitle), findsOneWidget);
      expect(activityController.state.status, ActivityRecordingStatus.idle);

      await tester.tap(find.text(l10n.activityBackgroundPermissionContinue));
      await _pumpMapFrame(tester);

      expect(
        find.text(l10n.activityBackgroundPermissionSettingsTitle),
        findsOneWidget,
      );

      await tester.tap(find.text(l10n.activityOpenSettings));
      await tester.pumpAndSettle();

      expect(platform.openAppSettingsCallCount, 1);
      expect(activityController.state.status, ActivityRecordingStatus.idle);

      debugDefaultTargetPlatformOverride = null;
      PlatformUtils.debugIsApplePlatformOverride = false;

      activityController.dispose();
      mapController.dispose();
      await platform.close();
    });

    testWidgets(
      'bottom-aligns the activity overlay with the iOS location button',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        PlatformUtils.debugIsApplePlatformOverride = true;
        final platform = FakeLocationPlatformAdapter(
          currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
        );
        final mapController = await _mapController(platform);
        final activityController = _activityController(platform);

        await tester.pumpWidget(
          _MapTestApp(
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.only(bottom: 34),
                  viewPadding: const EdgeInsets.only(bottom: 34),
                ),
                child: MapScreen(
                  controller: mapController,
                  activityController: activityController,
                ),
              ),
            ),
          ),
        );
        await _pumpMapFrame(tester);

        final surfaceRect = tester.getRect(
          find.byKey(const ValueKey('activityRecordingControlsSurface')),
        );
        final buttonRect = tester.getRect(
          find.byType(AdaptiveFloatingActionButton),
        );

        // With a home-indicator inset the overlay and the floating control must
        // share the same bottom edge instead of only matching when the inset is
        // zero.
        expect(buttonRect.bottom, greaterThan(0));
        expect(surfaceRect.bottom, moreOrLessEquals(buttonRect.bottom));

        debugDefaultTargetPlatformOverride = null;
        PlatformUtils.debugIsApplePlatformOverride = false;

        activityController.dispose();
        mapController.dispose();
        await platform.close();
      },
    );

    testWidgets(
      'bottom-aligns the activity overlay with the Android location button',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        PlatformUtils.debugIsApplePlatformOverride = false;
        final platform = FakeLocationPlatformAdapter(
          currentPosition: testPosition(latitude: 41.1579, longitude: -8.6291),
        );
        final mapController = await _mapController(platform);
        final activityController = _activityController(platform);

        await tester.pumpWidget(
          _MapTestApp(
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.only(bottom: 24),
                  viewPadding: const EdgeInsets.only(bottom: 24),
                ),
                child: MapScreen(
                  controller: mapController,
                  activityController: activityController,
                ),
              ),
            ),
          ),
        );
        await _pumpMapFrame(tester);

        final surfaceRect = tester.getRect(
          find.byKey(const ValueKey('activityRecordingControlsSurface')),
        );
        final buttonRect = tester.getRect(
          find.byType(AdaptiveFloatingActionButton),
        );

        // The overlay and the floating location button must share the same
        // bottom edge so the controls line up as a single row, matching iOS.
        expect(buttonRect.bottom, greaterThan(0));
        expect(surfaceRect.bottom, moreOrLessEquals(buttonRect.bottom));

        debugDefaultTargetPlatformOverride = null;
        PlatformUtils.debugIsApplePlatformOverride = false;

        activityController.dispose();
        mapController.dispose();
        await platform.close();
      },
    );
  });
}

Future<MapStateController> _mapController(
  FakeLocationPlatformAdapter platform,
) async {
  final prefs = FakePreferencesStore();
  await prefs.write(
    key: 'tile_server_url',
    value: 'https://tiles.example.test/{z}/{x}/{y}.png',
  );

  final controller = MapStateController(
    locationService: LocationService(platformAdapter: platform),
    mapSettingsRepository: MapSettingsRepository(preferences: prefs),
  );
  return controller;
}

ActivityRecordingController _activityController(
  FakeLocationPlatformAdapter platform,
) {
  final locationService = LocationService(platformAdapter: platform);
  return ActivityRecordingController(
    recordingService: ActivityRecordingService(
      locationService: locationService,
      recorder: GeolocatorActivityLocationRecorder(
        store: InMemoryActiveActivityStore(),
        locationService: locationService,
      ),
    ),
    uploadService: ActivityUploadService(
      config: const ActivityUploadConfig(endpoint: '', fieldName: ''),
    ),
    ownsService: true,
  );
}

class _MapTestApp extends TestMaterialApp {
  const _MapTestApp({required super.child});
}

({SensorService service, FakeSensorConnectionAdapter adapter}) _fakeSensor(
  String rememberedKey,
) {
  final adapter = FakeSensorConnectionAdapter();
  final service = SensorService(
    adapter: adapter,
    preferences: SensorPreferencesRepository(
      preferences: FakePreferencesStore(),
    ),
    rememberedKey: rememberedKey,
  );
  return (service: service, adapter: adapter);
}

Future<void> _pumpMapFrame(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _completeRecorderCommand(
  WidgetTester tester,
  Future<void> Function() command,
) async {
  var completed = false;
  final result = command().whenComplete(() => completed = true);
  for (var frame = 0; frame < 20 && !completed; frame++) {
    await tester.pump();
    await tester.runAsync(() async {});
  }
  expect(completed, isTrue, reason: 'Recorder command did not complete.');
  await result;
  await tester.pump();
}

double _markerHeading(WidgetTester tester) {
  final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
  final marker = markerLayer.markers.single;
  final dynamic markerChild = marker.child;
  return markerChild.heading as double;
}
