import 'dart:async';

import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_bluetooth_state.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/native_sensor_ble_client.dart';
import 'package:strivara/features/sensors/services/native_sensor_channel_contract.dart';
import 'package:strivara/features/sensors/services/sensor_connection_adapter.dart';
import 'package:strivara/features/sensors/services/sensor_profile.dart';
import 'package:strivara/features/sensors/services/universal_ble_sensor_connection_adapter.dart';

/// Android adapter: `universal_ble` for **scan only**; GATT via SensorBleService.
///
/// Never calls `UniversalBle.connect` — that would fight the native exclusive
/// owner and recreate the Polar handoff failure mode.
class NativeSensorConnectionAdapter implements SensorConnectionAdapter {
  NativeSensorConnectionAdapter({
    required this.kind,
    required List<SensorProfile> profiles,
    NativeSensorBleClient? client,
  }) : assert(profiles.isNotEmpty),
       _scanDelegate = UniversalBleSensorConnectionAdapter(profiles: profiles),
       _client = client ?? NativeSensorBleClient.instance {
    _client.addListener();
    _eventSubscription = _client.eventsForKind(kind.name).listen(_onNativeEvent);
  }

  final SensorMeasurementKind kind;
  final UniversalBleSensorConnectionAdapter _scanDelegate;
  final NativeSensorBleClient _client;

  final StreamController<SensorConnectionStatus> _statusController =
      StreamController<SensorConnectionStatus>.broadcast();
  final StreamController<SensorMeasurement> _measurementController =
      StreamController<SensorMeasurement>.broadcast();

  StreamSubscription<Map<Object?, Object?>>? _eventSubscription;
  String? _deviceId;
  SensorConnectionStatus _status = SensorConnectionStatus.disconnected;

  @override
  Stream<SensorConnectionStatus> get connectionStatus => _statusController.stream;

  @override
  Stream<SensorMeasurement> get measurements => _measurementController.stream;

  @override
  Stream<SensorBluetoothState> get bluetoothState => _scanDelegate.bluetoothState;

  @override
  Future<SensorBluetoothState> currentBluetoothState() =>
      _scanDelegate.currentBluetoothState();

  @override
  Future<bool> ensurePermissions() => _scanDelegate.ensurePermissions();

  @override
  Stream<List<BleSensorDevice>> scanForSensors({
    Duration timeout = const Duration(seconds: 15),
  }) => _scanDelegate.scanForSensors(timeout: timeout);

  @override
  Future<void> stopScan() => _scanDelegate.stopScan();

  @override
  Future<void> connect(BleSensorDevice device) async {
    await stopScan();
    _deviceId = device.id;
    _emitStatus(SensorConnectionStatus.connecting);
    try {
      await _client.connect(deviceId: device.id, kind: kind.name);
    } catch (_) {
      _deviceId = null;
      _emitStatus(SensorConnectionStatus.failed);
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    final id = _deviceId;
    _deviceId = null;
    if (id != null) {
      await _client.disconnect(deviceId: id);
    } else {
      await _client.disconnectKind(kind: kind.name);
    }
    _emitStatus(SensorConnectionStatus.disconnected);
  }

  @override
  Future<void> dispose() async {
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    _client.removeListener();
    await _statusController.close();
    await _measurementController.close();
    await _scanDelegate.dispose();
  }

  void _onNativeEvent(Map<Object?, Object?> event) {
    final type = event[NativeSensorChannelContract.type];
    if (type == NativeSensorChannelContract.typeConnection) {
      final status = event[NativeSensorChannelContract.status];
      final deviceId = event[NativeSensorChannelContract.deviceId];
      if (deviceId is String) {
        _deviceId = deviceId;
      }
      switch (status) {
        case NativeSensorChannelContract.statusConnecting:
          _emitStatus(SensorConnectionStatus.connecting);
        case NativeSensorChannelContract.statusConnected:
          _emitStatus(SensorConnectionStatus.connected);
        case NativeSensorChannelContract.statusDisconnected:
          _emitStatus(SensorConnectionStatus.disconnected);
        case NativeSensorChannelContract.statusFailed:
          _emitStatus(SensorConnectionStatus.failed);
      }
      return;
    }
    if (type == NativeSensorChannelContract.typeMeasurement) {
      final value = event[NativeSensorChannelContract.value];
      final timestampMs = event[NativeSensorChannelContract.timestampMs];
      if (value is! int || value < 0) {
        return;
      }
      final timestamp = timestampMs is int
          ? DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true)
          : DateTime.now().toUtc();
      if (!_measurementController.isClosed) {
        _measurementController.add(
          SensorMeasurement(
            kind: kind,
            value: value,
            timestamp: timestamp,
          ),
        );
      }
      if (_status != SensorConnectionStatus.connected) {
        _emitStatus(SensorConnectionStatus.connected);
      }
      return;
    }
    if (type == NativeSensorChannelContract.typeError) {
      _emitStatus(SensorConnectionStatus.failed);
    }
  }

  void _emitStatus(SensorConnectionStatus status) {
    _status = status;
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }
}
