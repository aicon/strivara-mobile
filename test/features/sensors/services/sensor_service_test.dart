import 'dart:async';

import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_bluetooth_state.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_preferences_store.dart';
import '../fakes/fake_sensor_connection_adapter.dart';

void main() {
  group('SensorService', () {
    late FakeSensorConnectionAdapter adapter;
    late SensorPreferencesRepository preferences;
    late SensorService service;

    const key = SensorPreferencesRepository.rememberedPowerSensorKey;
    const device = BleSensorDevice(id: 'P1', name: 'Power Meter');

    setUp(() {
      adapter = FakeSensorConnectionAdapter();
      preferences = SensorPreferencesRepository(
        preferences: FakePreferencesStore(),
      );
      service = SensorService(
        adapter: adapter,
        preferences: preferences,
        rememberedKey: key,
      );
    });

    tearDown(() async {
      await service.dispose();
    });

    test('connect sets the device, status, and remembers it', () async {
      await service.connect(device);
      await Future<void>.delayed(Duration.zero);

      expect(service.isConnected, isTrue);
      expect(service.connectedDevice, device);
      expect(await service.rememberedDevice(), device);
    });

    test('connect failure clears the device and rethrows', () async {
      adapter.connectShouldFail = true;

      await expectLater(service.connect(device), throwsA(isA<StateError>()));
      expect(service.connectedDevice, isNull);
      expect(await service.hasRememberedDevice(), isFalse);
    });

    test('latest measurement updates from the stream', () async {
      await service.connect(device);
      adapter.emitMeasurement(
        SensorMeasurement(
          kind: SensorMeasurementKind.power,
          value: 240,
          timestamp: DateTime.utc(2026),
        ),
      );

      expect(service.latestMeasurement?.value, 240);
    });

    test('measurement is cleared when the sensor disconnects', () async {
      await service.connect(device);
      adapter.emitMeasurement(
        SensorMeasurement(
          kind: SensorMeasurementKind.power,
          value: 240,
          timestamp: DateTime.utc(2026),
        ),
      );

      await service.disconnect();
      await Future<void>.delayed(Duration.zero);

      expect(service.latestMeasurement, isNull);
      expect(service.connectedDevice, isNull);
    });

    test('forget clears the remembered device', () async {
      await service.connect(device);
      await Future<void>.delayed(Duration.zero);

      await service.forget();

      expect(await service.hasRememberedDevice(), isFalse);
    });

    test('tryReconnectRemembered connects when ready and remembered', () async {
      await preferences.saveRemembered(key: key, device: device);
      adapter.bluetoothStateValue = SensorBluetoothState.ready;

      final attempted = await service.tryReconnectRemembered();
      await Future<void>.delayed(Duration.zero);

      expect(attempted, isTrue);
      expect(service.isConnected, isTrue);
    });

    test('tryReconnectRemembered no-ops when nothing is remembered', () async {
      adapter.bluetoothStateValue = SensorBluetoothState.ready;

      expect(await service.tryReconnectRemembered(), isFalse);
    });

    test('tryReconnectRemembered no-ops when Bluetooth is not ready', () async {
      await preferences.saveRemembered(key: key, device: device);
      adapter.bluetoothStateValue = SensorBluetoothState.off;

      expect(await service.tryReconnectRemembered(), isFalse);
    });

    test('reconnects when Bluetooth transitions to ready', () async {
      await preferences.saveRemembered(key: key, device: device);
      adapter.bluetoothStateValue = SensorBluetoothState.ready;

      adapter.emitBluetoothState(SensorBluetoothState.ready);
      await Future<void>.delayed(Duration.zero);

      expect(service.isConnected, isTrue);
    });

    test('re-broadcasts Bluetooth state changes', () async {
      final states = <SensorBluetoothState>[];
      service.bluetoothState.listen(states.add);

      adapter.emitBluetoothState(SensorBluetoothState.off);
      await Future<void>.delayed(Duration.zero);

      expect(states, contains(SensorBluetoothState.off));
    });

    test('scan forwards the requested timeout to the adapter', () async {
      await service.scan(timeout: const Duration(seconds: 42)).first;

      expect(adapter.lastScanTimeout, const Duration(seconds: 42));
    });

    test('exposes connection status transitions', () async {
      final statuses = <SensorConnectionStatus>[];
      service.connectionStatus.listen(statuses.add);

      await service.connect(device);
      await Future<void>.delayed(Duration.zero);

      expect(statuses, contains(SensorConnectionStatus.connected));
    });

    test('autoConnectRemembered activates permissions then reconnects', () async {
      await preferences.saveRemembered(key: key, device: device);
      adapter.bluetoothStateValue = SensorBluetoothState.ready;

      await service.autoConnectRemembered();

      // Activates the Bluetooth stack (what iOS needs to reach ready) and then
      // reconnects the remembered sensor without visiting the Sensors screen.
      expect(adapter.ensurePermissionsCalls, greaterThanOrEqualTo(1));
      expect(adapter.connectCalls, [device]);
    });

    test('autoConnectRemembered no-ops without a remembered device', () async {
      await service.autoConnectRemembered();

      expect(adapter.ensurePermissionsCalls, 0);
      expect(adapter.connectCalls, isEmpty);
    });

    test('autoConnectRemembered retries until the sensor connects', () async {
      final retryAdapter = FakeSensorConnectionAdapter()
        ..bluetoothStateValue = SensorBluetoothState.ready
        ..connectFailuresBeforeSuccess = 2;
      final retryPreferences = SensorPreferencesRepository(
        preferences: FakePreferencesStore(),
      );
      await retryPreferences.saveRemembered(key: key, device: device);
      final retryService = SensorService(
        adapter: retryAdapter,
        preferences: retryPreferences,
        rememberedKey: key,
        autoReconnectRetryDelay: Duration.zero,
      );
      addTearDown(retryService.dispose);

      await retryService.autoConnectRemembered();

      // The first two attempts fail; a later one connects, no user interaction.
      expect(retryAdapter.connectCalls.length, greaterThanOrEqualTo(3));
      expect(retryService.isConnected, isTrue);
    });

    test(
      'does not auto-reconnect while suppressed by canAutoReconnect',
      () async {
        final suppressed = SensorService(
          adapter: adapter,
          preferences: preferences,
          rememberedKey: key,
          canAutoReconnect: () => false,
        );
        addTearDown(suppressed.dispose);
        await preferences.saveRemembered(key: key, device: device);
        adapter.bluetoothStateValue = SensorBluetoothState.ready;

        final attempted = await suppressed.tryReconnectRemembered();

        expect(attempted, isFalse);
        expect(adapter.connectCalls, isEmpty);
      },
    );

    test(
      'concurrent connect calls for the same device share one adapter connect',
      () async {
        adapter.connectGate = Completer<void>();

        final first = service.connect(device);
        final second = service.connect(device);

        await Future<void>.delayed(Duration.zero);
        expect(adapter.connectCalls, [device]);

        adapter.connectGate!.complete();
        await Future.wait([first, second]);
        await Future<void>.delayed(Duration.zero);

        expect(adapter.connectCalls, [device]);
        expect(service.isConnected, isTrue);
      },
    );

    test(
      'manual connect and tryReconnectRemembered share one adapter connect',
      () async {
        await preferences.saveRemembered(key: key, device: device);
        adapter.bluetoothStateValue = SensorBluetoothState.ready;
        adapter.connectGate = Completer<void>();

        final manual = service.connect(device);
        final reconnect = service.tryReconnectRemembered();

        await Future<void>.delayed(Duration.zero);
        expect(adapter.connectCalls, [device]);

        adapter.connectGate!.complete();
        await Future.wait([manual, reconnect]);
        await Future<void>.delayed(Duration.zero);

        expect(adapter.connectCalls, [device]);
        expect(service.isConnected, isTrue);
      },
    );

    test(
      'concurrent tryReconnectRemembered calls claim before await and join',
      () async {
        await preferences.saveRemembered(key: key, device: device);
        adapter.bluetoothStateValue = SensorBluetoothState.ready;
        adapter.connectGate = Completer<void>();

        final first = service.tryReconnectRemembered();
        final second = service.tryReconnectRemembered();

        await Future<void>.delayed(Duration.zero);
        expect(adapter.connectCalls, [device]);

        adapter.connectGate!.complete();
        final results = await Future.wait([first, second]);
        await Future<void>.delayed(Duration.zero);

        expect(results, [isTrue, isTrue]);
        expect(adapter.connectCalls, [device]);
        expect(service.isConnected, isTrue);
      },
    );

    test(
      'failed connect clears the flight so a later retry can connect',
      () async {
        adapter.connectShouldFail = true;
        await expectLater(service.connect(device), throwsA(isA<StateError>()));
        expect(adapter.connectCalls, [device]);

        adapter.connectShouldFail = false;
        await service.connect(device);
        await Future<void>.delayed(Duration.zero);

        expect(adapter.connectCalls, [device, device]);
        expect(service.isConnected, isTrue);
      },
    );

    test(
      'autoConnectRemembered joins an in-flight connect instead of stacking',
      () async {
        await preferences.saveRemembered(key: key, device: device);
        adapter.bluetoothStateValue = SensorBluetoothState.ready;
        adapter.connectGate = Completer<void>();

        final manual = service.connect(device);
        final auto = service.autoConnectRemembered();

        await Future<void>.delayed(Duration.zero);
        expect(adapter.connectCalls, [device]);

        adapter.connectGate!.complete();
        await Future.wait([manual, auto]);
        await Future<void>.delayed(Duration.zero);

        expect(adapter.connectCalls, [device]);
        expect(service.isConnected, isTrue);
      },
    );

    test('hasFreshSample requires a connected sensor and a recent sample', () async {
      final now = DateTime.utc(2026, 11, 21, 14);
      expect(service.hasFreshSample(now), isFalse);

      await service.connect(device);
      expect(service.hasFreshSample(now), isFalse);

      adapter.emitMeasurement(
        SensorMeasurement(
          kind: SensorMeasurementKind.power,
          value: 200,
          timestamp: now,
        ),
      );

      expect(service.hasFreshSample(now), isTrue);
      expect(
        service.hasFreshSample(now.add(const Duration(seconds: 16))),
        isFalse,
      );
    });

    test(
      'an unexpected disconnect reconnects and accepts the next sample',
      () async {
        final dropAdapter = FakeSensorConnectionAdapter()
          ..bluetoothStateValue = SensorBluetoothState.ready;
        final dropPreferences = SensorPreferencesRepository(
          preferences: FakePreferencesStore(),
        );
        final diagnostics = _CapturingDiagnostics();
        final dropService = SensorService(
          adapter: dropAdapter,
          preferences: dropPreferences,
          rememberedKey: key,
          autoReconnectRetryDelay: Duration.zero,
          diagnostics: diagnostics,
        );
        addTearDown(dropService.dispose);

        await dropService.connect(device);
        dropAdapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 100,
            timestamp: DateTime.utc(2026, 11, 21, 14),
          ),
        );
        expect(dropAdapter.connectCalls, [device]);

        dropAdapter.emitStatus(SensorConnectionStatus.disconnected);
        for (var attempt = 0; attempt < 8 && !dropService.isConnected; attempt++) {
          await pumpEventQueue();
        }

        expect(dropAdapter.disconnectCalls, 0);
        expect(dropAdapter.connectCalls.length, greaterThanOrEqualTo(2));
        expect(dropService.isConnected, isTrue);

        final sampleAt = DateTime.utc(2026, 11, 21, 14, 1);
        dropAdapter.emitMeasurement(
          SensorMeasurement(
            kind: SensorMeasurementKind.heartRate,
            value: 108,
            timestamp: sampleAt,
          ),
        );

        expect(dropService.latestMeasurement?.timestamp, sampleAt);
        expect(dropService.hasFreshSample(sampleAt), isTrue);
        final sampleDetails = diagnostics.detailsForAction('sample');
        expect(sampleDetails, isNotNull);
        expect(sampleDetails!.containsKey('value'), isFalse);
        expect(sampleDetails.containsKey('bpm'), isFalse);
        expect(sampleDetails['firstSampleUptimeMs'], isA<int>());
      },
    );

    test('an explicit disconnect does not reconnect', () async {
      final dropAdapter = FakeSensorConnectionAdapter()
        ..bluetoothStateValue = SensorBluetoothState.ready;
      final dropPreferences = SensorPreferencesRepository(
        preferences: FakePreferencesStore(),
      );
      final dropService = SensorService(
        adapter: dropAdapter,
        preferences: dropPreferences,
        rememberedKey: key,
        autoReconnectRetryDelay: Duration.zero,
      );
      addTearDown(dropService.dispose);

      await dropService.connect(device);
      await dropService.disconnect();
      await pumpEventQueue();

      expect(dropService.isConnected, isFalse);
      expect(dropAdapter.connectCalls, [device]);
    });
  });
}

class _CapturingDiagnostics implements DiagnosticsRecorder {
  final List<String> events = [];
  final List<Map<String, Object?>> details = [];

  Map<String, Object?>? detailsForAction(String action) {
    for (var index = events.length - 1; index >= 0; index -= 1) {
      if (events[index] == DiagnosticsEvents.bleLink &&
          details[index]['action'] == action) {
        return details[index];
      }
    }
    return null;
  }

  @override
  void recordBreadcrumbSync(
    String event, {
    Map<String, Object?> details = const {},
  }) {
    events.add(event);
    this.details.add(details);
  }

  @override
  void recordErrorSync(
    Object error,
    StackTrace stackTrace, {
    String source = DiagnosticsSources.uncaught,
  }) {}
}
