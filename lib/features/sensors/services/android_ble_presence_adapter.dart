import 'dart:async';

import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_bluetooth_state.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/native_sensor_ble_client.dart';
import 'package:strivara/features/sensors/services/sensor_connection_adapter.dart';
import 'package:strivara/features/sensors/services/sensor_profile.dart';
import 'package:strivara/features/sensors/services/universal_ble_sensor_connection_adapter.dart';

/// Android BLE: GATT via `universal_ble` (proven stable for Polar A370).
/// Shade icon via SensorBleService presence FGS — no native GATT / no handoff.
class AndroidBlePresenceAdapter implements SensorConnectionAdapter {
  AndroidBlePresenceAdapter({
    required this.kind,
    required List<SensorProfile> profiles,
    NativeSensorBleClient? client,
  }) : _inner = UniversalBleSensorConnectionAdapter(profiles: profiles),
       _client = client ?? NativeSensorBleClient.instance {
    _measurementSub = _inner.measurements.listen(_onMeasurement);
    _statusSub = _inner.connectionStatus.listen(_onStatus);
  }

  final SensorMeasurementKind kind;
  final UniversalBleSensorConnectionAdapter _inner;
  final NativeSensorBleClient _client;

  StreamSubscription<SensorMeasurement>? _measurementSub;
  StreamSubscription<SensorConnectionStatus>? _statusSub;
  String? _deviceId;

  static String _labelFor(SensorMeasurementKind kind) {
    return switch (kind) {
      SensorMeasurementKind.heartRate => 'Pulzus',
      SensorMeasurementKind.power => 'Teljesítmény',
      SensorMeasurementKind.cadence => 'Kadencia',
    };
  }

  @override
  Stream<SensorBluetoothState> get bluetoothState => _inner.bluetoothState;

  @override
  Future<SensorBluetoothState> currentBluetoothState() =>
      _inner.currentBluetoothState();

  @override
  Future<bool> ensurePermissions() => _inner.ensurePermissions();

  @override
  Stream<List<BleSensorDevice>> scanForSensors({
    Duration timeout = const Duration(seconds: 15),
  }) => _inner.scanForSensors(timeout: timeout);

  @override
  Future<void> stopScan() => _inner.stopScan();

  @override
  Stream<SensorConnectionStatus> get connectionStatus => _inner.connectionStatus;

  @override
  Stream<SensorMeasurement> get measurements => _inner.measurements;

  @override
  Future<void> connect(BleSensorDevice device) async {
    _deviceId = device.id;
    await _inner.connect(device);
    await _client.showPresence(
      deviceId: device.id,
      kind: kind.name,
      label: _labelFor(kind),
    );
  }

  @override
  Future<void> disconnect() async {
    try {
      await _client.hidePresence(kind: kind.name);
    } catch (_) {
      // Presence is best-effort; GATT disconnect must still run.
    }
    _deviceId = null;
    await _inner.disconnect();
  }

  @override
  Future<void> dispose() async {
    await _measurementSub?.cancel();
    await _statusSub?.cancel();
    await _inner.dispose();
  }

  void _onMeasurement(SensorMeasurement measurement) {
    unawaited(
      _client.updateValue(kind: kind.name, value: measurement.value).catchError(
        (_) {},
      ),
    );
  }

  void _onStatus(SensorConnectionStatus status) {
    if (status == SensorConnectionStatus.disconnected ||
        status == SensorConnectionStatus.failed) {
      unawaited(_client.hidePresence(kind: kind.name).catchError((_) {}));
      _deviceId = null;
    }
  }
}
