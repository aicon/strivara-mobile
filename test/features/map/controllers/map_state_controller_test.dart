import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:strivara/core/services/location_service.dart';
import 'package:strivara/features/map/repositories/map_settings_repository.dart';
import 'package:strivara/features/map/controllers/map_state_controller.dart';

import '../../../helpers/fake_location_platform_adapter.dart';
import '../../../helpers/fake_preferences_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MapSettingsRepository makeSettings() {
    return MapSettingsRepository(preferences: FakePreferencesStore());
  }

  group('MapStateController', () {
    test('loads tile settings and current location', () async {
      final settings = makeSettings();
      await settings.saveTileServerUrl(
        'https://tiles.example.test/{z}/{x}/{y}.png',
      );
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(
          latitude: 41.1,
          longitude: -8.6,
          heading: 45,
        ),
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: settings,
      );

      await controller.initialize();

      expect(
        controller.tileServerUrl,
        'https://tiles.example.test/{z}/{x}/{y}.png',
      );
      expect(controller.hasLocationPermission, isTrue);
      expect(controller.isLoadingLocation, isTrue);
      expect(platform.streamListenCount, 1);

      platform.addPosition(
        testPosition(latitude: 41.1, longitude: -8.6, heading: 45),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentLocation.latitude, 41.1);
      expect(controller.currentLocation.longitude, -8.6);
      expect(controller.heading, 45);
      expect(controller.isLoadingLocation, isFalse);
      controller.dispose();
      await platform.close();
    });

    test('updates location from the position stream', () async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1, longitude: -8.6),
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();
      platform.addPosition(
        testPosition(latitude: 42.0, longitude: -9.0, heading: 180),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentLocation.latitude, 42.0);
      expect(controller.currentLocation.longitude, -9.0);
      expect(controller.heading, 180);
      controller.dispose();
      await platform.close();
    });

    test('surfaces position stream errors without throwing', () async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1, longitude: -8.6),
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();
      platform.addPositionError(StateError('stream stopped'));
      await pumpEventQueue();

      expect(controller.hasLocationError, isTrue);
      expect(controller.hasLocationPermission, isFalse);
      expect(controller.isLoadingLocation, isFalse);
      expect(platform.streamListenCount, 1);
      controller.dispose();
      await platform.close();
    });

    test('restarts one stream after an error when the app resumes', () async {
      final platform = FakeLocationPlatformAdapter(
        currentPosition: testPosition(latitude: 41.1, longitude: -8.6),
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();
      platform.addPositionError(StateError('location service disabled'));
      await pumpEventQueue();
      await controller.onAppResumed();

      expect(platform.streamListenCount, 2);
      expect(controller.isLoadingLocation, isTrue);
      expect(controller.hasLocationError, isFalse);

      platform.addPosition(testPosition(latitude: 47.5, longitude: 19.0));
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentLocation.latitude, closeTo(47.5, 0.001));
      expect(controller.isLoadingLocation, isFalse);
      controller.dispose();
      await platform.close();
    });

    test('toggles and unlocks location lock', () {
      final controller = MapStateController(
        locationService: LocationService(
          platformAdapter: FakeLocationPlatformAdapter(),
        ),
        mapSettingsRepository: makeSettings(),
      );

      expect(controller.isLocationLocked, isTrue);
      controller.toggleLocationLock();
      expect(controller.isLocationLocked, isFalse);
      controller.unlockLocation();
      expect(controller.isLocationLocked, isFalse);
      controller.dispose();
    });

    test(
      'setRecordingActive(true) stops position updates from stream',
      () async {
        final platform = FakeLocationPlatformAdapter(
          currentPosition: testPosition(latitude: 41.1, longitude: -8.6),
        );
        final controller = MapStateController(
          locationService: LocationService(platformAdapter: platform),
          mapSettingsRepository: makeSettings(),
        );

        await controller.initialize();
        final locationAfterInit = controller.currentLocation;

        controller.setRecordingActive(true);

        // Emit a new position; the stream is cancelled so it must not update.
        platform.addPosition(testPosition(latitude: 99.0, longitude: 0.0));
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentLocation, locationAfterInit);
        controller.dispose();
        await platform.close();
      },
    );

    test(
      'setRecordingActive(false) resumes position updates from stream',
      () async {
        final platform = FakeLocationPlatformAdapter(
          currentPosition: testPosition(latitude: 41.1, longitude: -8.6),
        );
        final controller = MapStateController(
          locationService: LocationService(platformAdapter: platform),
          mapSettingsRepository: makeSettings(),
        );

        await controller.initialize();

        await controller.setRecordingActive(true);
        await controller.setRecordingActive(false);

        // Stream is re-subscribed; new positions must be applied.
        platform.addPosition(testPosition(latitude: 52.0, longitude: 13.0));
        await Future<void>.delayed(Duration.zero);

        expect(controller.currentLocation.latitude, closeTo(52.0, 0.001));
        expect(controller.currentLocation.longitude, closeTo(13.0, 0.001));
        expect(platform.streamListenCount, 2);
        controller.dispose();
        await platform.close();
      },
    );

    test('does not spin when permission is missing', () async {
      final platform = FakeLocationPlatformAdapter(
        permission: LocationPermission.denied,
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();

      expect(controller.isLoadingLocation, isFalse);
      expect(controller.hasLocationPermission, isFalse);
      expect(controller.hasLocationError, isFalse);
      expect(platform.streamListenCount, 0);
      controller.dispose();
      await platform.close();
    });

    test('does not spin when location services are off', () async {
      final platform = FakeLocationPlatformAdapter(serviceEnabled: false);
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();

      expect(controller.isLoadingLocation, isFalse);
      expect(controller.hasLocationPermission, isFalse);
      expect(controller.hasLocationError, isTrue);
      expect(platform.streamListenCount, 0);
      controller.dispose();
      await platform.close();
    });

    test('starts one stream after permission is granted', () async {
      final platform = FakeLocationPlatformAdapter(
        permission: LocationPermission.denied,
      );
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();
      platform.permission = LocationPermission.whileInUse;
      await controller.onLocationPermissionResult(true);
      await controller.onAppResumed();

      expect(platform.streamListenCount, 1);
      expect(controller.isLoadingLocation, isTrue);

      platform.addPosition(testPosition(latitude: 47.5, longitude: 19.0));
      await Future<void>.delayed(Duration.zero);

      expect(controller.currentLocation.latitude, closeTo(47.5, 0.001));
      expect(controller.isLoadingLocation, isFalse);
      controller.dispose();
      await platform.close();
    });

    test('retries a single stream when returning from settings', () async {
      final platform = FakeLocationPlatformAdapter(serviceEnabled: false);
      final controller = MapStateController(
        locationService: LocationService(platformAdapter: platform),
        mapSettingsRepository: makeSettings(),
      );

      await controller.initialize();
      platform.serviceEnabled = true;
      await controller.onAppResumed();
      await controller.onAppResumed();

      expect(platform.streamListenCount, 1);
      expect(controller.hasLocationError, isFalse);
      expect(controller.isLoadingLocation, isTrue);
      controller.dispose();
      await platform.close();
    });
  });
}
