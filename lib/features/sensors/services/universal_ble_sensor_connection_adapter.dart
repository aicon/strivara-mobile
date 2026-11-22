import 'dart:async';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_bluetooth_state.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/sensor_connection_adapter.dart';
import 'package:strivara/features/sensors/services/sensor_measurement_decoder.dart';
import 'package:strivara/features/sensors/services/sensor_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

/// [SensorConnectionAdapter] backed by `universal_ble` (BSD-3-Clause, no Google
/// Play Services, F-Droid compatible).
///
/// This is the concrete BLE boundary for cycling/running sensors. It keeps all
/// plugin types contained here so nothing else in the app imports the Bluetooth
/// stack, and it requests the runtime BLE permissions itself. An instance is
/// constructed for one measurement's [SensorProfile]s (power, or cadence): it
/// scans without an OS-level service UUID filter (Polar A370 and similar omit
/// `180D` from advertising), soft-filters named / matching advertisers, and on
/// connect subscribes to whichever profile the device actually exposes.
class UniversalBleSensorConnectionAdapter implements SensorConnectionAdapter {
  UniversalBleSensorConnectionAdapter({
    required List<SensorProfile> profiles,
    DiagnosticsRecorder? diagnostics,
    String slot = 'sensor',
  }) : assert(profiles.isNotEmpty),
       _profiles = List<SensorProfile>.unmodifiable(profiles),
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder(),
       _slot = slot;

  final List<SensorProfile> _profiles;
  final DiagnosticsRecorder _diagnostics;
  final String _slot;
  final Stopwatch _uptime = Stopwatch()..start();

  static const Duration _connectTimeout = Duration(seconds: 20);

  /// How long to wait for a fresh advertisement before `connectGatt`.
  /// Android often requires a recent scan hit for the target address.
  static const Duration _preConnectScanTimeout = Duration(seconds: 10);

  final StreamController<SensorConnectionStatus> _statusController =
      StreamController<SensorConnectionStatus>.broadcast();
  final StreamController<SensorMeasurement> _measurementController =
      StreamController<SensorMeasurement>.broadcast();

  String? _deviceId;
  String? _serviceUuid;
  String? _characteristicUuid;
  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<Uint8List>? _valueSubscription;

  @override
  Stream<SensorConnectionStatus> get connectionStatus =>
      _statusController.stream;

  @override
  Stream<SensorMeasurement> get measurements => _measurementController.stream;

  @override
  Stream<SensorBluetoothState> get bluetoothState =>
      UniversalBle.availabilityStream.map(_mapAvailability);

  @override
  Future<SensorBluetoothState> currentBluetoothState() async {
    return _mapAvailability(await UniversalBle.getBluetoothAvailabilityState());
  }

  @override
  Future<bool> ensurePermissions() async {
    try {
      await UniversalBle.requestPermissions();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<List<BleSensorDevice>> scanForSensors({
    Duration timeout = const Duration(seconds: 15),
  }) {
    late final StreamController<List<BleSensorDevice>> controller;
    StreamSubscription<BleDevice>? scanSubscription;
    Timer? timeoutTimer;
    final discovered = <String, BleSensorDevice>{};
    final profileServiceUuids = _profiles
        .map((profile) => profile.serviceUuid)
        .toList(growable: false);

    Future<void> beginScan() async {
      scanSubscription = UniversalBle.scanStream.listen((device) {
        if (controller.isClosed) {
          return;
        }
        if (!isScanCandidate(
          advertisedServices: device.services,
          name: device.name,
          profileServiceUuids: profileServiceUuids,
        )) {
          return;
        }
        discovered[device.deviceId] = BleSensorDevice(
          id: device.deviceId,
          name: device.name ?? '',
          rssi: device.rssi,
        );
        final devices = discovered.values.toList(growable: false)
          ..sort((a, b) => (b.rssi ?? -1000).compareTo(a.rssi ?? -1000));
        controller.add(devices);
      }, onError: controller.addError);
      try {
        // Do not pass withServices to the OS scanner: Polar A370 (and similar
        // watches) expose Heart Rate only after GATT connect and omit 180D from
        // advertising. On-device diagnostic with filter=none found + connected
        // the A370; withServices=[180D] did not surface it.
        // null => no Android ScanFilter (avoids UniversalBlePlugin "scanFilters:" log).
        await UniversalBle.startScan(scanFilter: null);
      } catch (error, stackTrace) {
        if (!controller.isClosed) {
          controller.addError(error, stackTrace);
          await controller.close();
        }
        return;
      }
      // universal_ble scans until stopped, so end the stream after [timeout] so
      // listeners can reset their "scanning" state.
      timeoutTimer = Timer(timeout, () {
        if (!controller.isClosed) {
          controller.close();
        }
      });
    }

    controller = StreamController<List<BleSensorDevice>>(
      onListen: beginScan,
      onCancel: () async {
        timeoutTimer?.cancel();
        await scanSubscription?.cancel();
        await stopScan();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> stopScan() async {
    if (await UniversalBle.isScanning()) {
      await UniversalBle.stopScan();
    }
  }

  @override
  Future<void> connect(BleSensorDevice device) async {
    _trace('connect');
    // Ensure no leftover scan holds the adapter (common hang before connectGatt).
    await stopScan();
    await _teardownConnection();
    final deviceId = device.id;
    _deviceId = deviceId;
    _emitStatus(SensorConnectionStatus.connecting);

    _connectionSubscription = UniversalBle.connectionStream(deviceId).listen((
      isConnected,
    ) {
      if (!isConnected && _deviceId == deviceId && _valueSubscription != null) {
        // The link dropped after we had subscribed; surface the loss.
        // universal_ble reports a boolean here, not a GATT status code.
        _trace('link', status: 'disconnected', gattStatus: 'unavailable');
        _emitStatus(SensorConnectionStatus.disconnected);
      }
    });

    try {
      // Match the working diagnostic path: see the device in a scan, then
      // connect. Remembered / auto-reconnect taps skip the UI scan otherwise.
      await _ensureRecentlyDiscovered(deviceId);
      await UniversalBle.connect(deviceId, timeout: _connectTimeout);
      await _subscribeToMeasurements(deviceId);
      _emitStatus(SensorConnectionStatus.connected);
    } catch (error) {
      _emitStatus(SensorConnectionStatus.failed);
      await _teardownConnection();
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    _trace('disconnect');
    await _teardownConnection();
    _emitStatus(SensorConnectionStatus.disconnected);
  }

  @override
  Future<void> dispose() async {
    await _teardownConnection();
    await _statusController.close();
    await _measurementController.close();
  }

  /// Waits until [deviceId] appears in scan results (or times out).
  ///
  /// On timeout the connect attempt still proceeds — bonded peripherals may
  /// connect without a fresh advertisement.
  Future<void> _ensureRecentlyDiscovered(String deviceId) async {
    _trace('scan');
    final target = UniversalBle.canonicalDeviceId(deviceId);
    final seen = Completer<void>();
    StreamSubscription<BleDevice>? subscription;
    try {
      subscription = UniversalBle.scanStream.listen((device) {
        if (UniversalBle.canonicalDeviceId(device.deviceId) == target &&
            !seen.isCompleted) {
          seen.complete();
        }
      });
      await UniversalBle.startScan(scanFilter: null);
      await seen.future.timeout(_preConnectScanTimeout);
    } on TimeoutException {
      // Fall through to connect(); bonded devices can still succeed.
    } finally {
      await subscription?.cancel();
      await stopScan();
    }
  }

  Future<void> _subscribeToMeasurements(String deviceId) async {
    final services = await UniversalBle.discoverServices(deviceId);

    // Pick the first supported profile the device actually exposes (a cadence
    // adapter may support both CSC and RSC; a device advertises one of them).
    for (final profile in _profiles) {
      final service = _firstOrNull(
        services,
        (candidate) => _uuidEquals(candidate.uuid, profile.serviceUuid),
      );
      if (service == null) {
        continue;
      }
      final characteristic = _firstOrNull(
        service.characteristics,
        (candidate) =>
            _uuidEquals(candidate.uuid, profile.measurementCharacteristicUuid),
      );
      if (characteristic == null) {
        continue;
      }

      _serviceUuid = service.uuid;
      _characteristicUuid = characteristic.uuid;
      final decoder = profile.createDecoder();

      _valueSubscription = UniversalBle.characteristicValueStream(
        deviceId,
        characteristic.uuid,
      ).listen((data) => _onValue(decoder, data));

      await UniversalBle.subscribeNotifications(
        deviceId,
        service.uuid,
        characteristic.uuid,
      );
      _trace(
        'subscribe',
        status: 'ok',
        kind: profile.kind.name,
      );
      return;
    }

    _trace('subscribe', status: 'fail');
    throw StateError('No supported sensor profile found on device');
  }

  void _onValue(SensorMeasurementDecoder decoder, List<int> data) {
    if (_measurementController.isClosed) {
      return;
    }
    for (final measurement in decoder.decode(data, DateTime.now())) {
      _measurementController.add(measurement);
    }
  }

  Future<void> _teardownConnection() async {
    await _valueSubscription?.cancel();
    _valueSubscription = null;
    await _connectionSubscription?.cancel();
    _connectionSubscription = null;

    final deviceId = _deviceId;
    final serviceUuid = _serviceUuid;
    final characteristicUuid = _characteristicUuid;
    _deviceId = null;
    _serviceUuid = null;
    _characteristicUuid = null;

    if (deviceId != null) {
      _trace('gatt-disconnect');
      if (serviceUuid != null && characteristicUuid != null) {
        try {
          await UniversalBle.unsubscribe(
            deviceId,
            serviceUuid,
            characteristicUuid,
          );
        } catch (_) {
          // Best-effort: a device that is already gone must not throw out of
          // teardown/dispose.
        }
      }
      try {
        await UniversalBle.disconnect(deviceId);
      } catch (_) {
        // Best-effort teardown.
      }
    }
  }

  void _trace(
    String action, {
    String? status,
    String? gattStatus,
    String? kind,
  }) {
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.bleLink,
      details: {
        'slot': _slot,
        'action': action,
        'uptimeMs': _uptime.elapsedMilliseconds,
        'status': ?status,
        'gattStatus': ?gattStatus,
        'kind': ?kind,
      },
    );
  }

  void _emitStatus(SensorConnectionStatus status) {
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }

  SensorBluetoothState _mapAvailability(AvailabilityState state) {
    switch (state) {
      case AvailabilityState.poweredOn:
        return SensorBluetoothState.ready;
      case AvailabilityState.poweredOff:
      case AvailabilityState.resetting:
        return SensorBluetoothState.off;
      case AvailabilityState.unauthorized:
        return SensorBluetoothState.unauthorized;
      case AvailabilityState.unsupported:
        return SensorBluetoothState.unsupported;
      case AvailabilityState.unknown:
        return SensorBluetoothState.unknown;
    }
  }

  /// Soft-filter for unfiltered OS scans: keep advertisers that mention a
  /// profile service UUID, or any named device (Polar omits `180D` from ADV).
  @visibleForTesting
  static bool isScanCandidate({
    required List<String> advertisedServices,
    required String? name,
    required List<String> profileServiceUuids,
  }) {
    for (final advertised in advertisedServices) {
      for (final profileUuid in profileServiceUuids) {
        if (_uuidEquals(advertised, profileUuid)) {
          return true;
        }
      }
    }
    return (name ?? '').trim().isNotEmpty;
  }

  /// Compares two BLE UUIDs regardless of short (16-bit) vs long (128-bit) form.
  static bool _uuidEquals(String a, String b) =>
      BleUuidParser.string(a) == BleUuidParser.string(b);

  static T? _firstOrNull<T>(Iterable<T> items, bool Function(T) test) {
    for (final item in items) {
      if (test(item)) {
        return item;
      }
    }
    return null;
  }
}
