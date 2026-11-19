import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/services/sensor_measurement_decoder.dart';
import 'package:strivara/features/sensors/services/sensor_profile.dart';
import 'package:universal_ble/universal_ble.dart';

/// One timestamped diagnostic log line from [BleDiagnosticSession].
class BleDiagnosticLogEntry {
  BleDiagnosticLogEntry({
    required this.at,
    required this.event,
    this.detail,
    this.ok,
  });

  final DateTime at;
  final String event;
  final String? detail;

  /// `true` success, `false` failure/timeout, `null` informational.
  final bool? ok;

  String get line {
    final stamp = at.toUtc().toIso8601String();
    final status = switch (ok) {
      true => ' OK',
      false => ' FAIL',
      null => '',
    };
    final extra = detail == null || detail!.isEmpty ? '' : ' | $detail';
    return '$stamp $event$status$extra';
  }
}

/// One live value decoded from a connected sensor.
class BleDiagnosticReading {
  const BleDiagnosticReading({required this.label, required this.value});

  final String label;
  final String value;
}

/// Isolated universal_ble probe: permissions → scan → connect → GATT report.
///
/// Works for any advertiser. Known fitness profiles (heart rate, cycling
/// power, cycling cadence, running cadence, battery, device information) are
/// decoded. Unknown services stay in the log so a new strap can be identified.
///
/// Does **not** use SensorService / adapters so production races cannot hide
/// raw stack behaviour.
class BleDiagnosticSession {
  BleDiagnosticSession({
    this.scanTimeout = const Duration(seconds: 30),
    this.connectTimeout = const Duration(seconds: 20),
  });

  static const List<String> fitnessServiceUuids = <String>[
    '180D',
    '1818',
    '1816',
    '1814',
  ];

  final Duration scanTimeout;
  final Duration connectTimeout;
  final List<BleDiagnosticLogEntry> logs = <BleDiagnosticLogEntry>[];
  final List<BleDevice> devices = <BleDevice>[];

  final _logController = StreamController<BleDiagnosticLogEntry>.broadcast();
  final _devicesController = StreamController<List<BleDevice>>.broadcast();
  final _readingsController =
      StreamController<BleDiagnosticReading>.broadcast();

  StreamSubscription<BleDevice>? _scanSub;
  final List<StreamSubscription<Uint8List>> _valueSubs =
      <StreamSubscription<Uint8List>>[];
  final List<({String serviceId, String characteristicId})> _subscriptions =
      <({String serviceId, String characteristicId})>[];
  StreamSubscription<BleConnectionChange>? _connectionSub;
  Timer? _scanTimer;
  String? connectedDeviceId;
  bool _busy = false;
  bool _scanRequested = false;

  Stream<BleDiagnosticLogEntry> get logStream => _logController.stream;
  Stream<List<BleDevice>> get devicesStream => _devicesController.stream;
  Stream<BleDiagnosticReading> get readingsStream => _readingsController.stream;
  bool get isBusy => _busy;

  void _log(String event, {String? detail, bool? ok}) {
    final entry = BleDiagnosticLogEntry(
      at: DateTime.now().toUtc(),
      event: event,
      detail: detail,
      ok: ok,
    );
    logs.add(entry);
    if (!_logController.isClosed) {
      _logController.add(entry);
    }
  }

  String _errorDetail(Object error, String operation) {
    final buffer = StringBuffer('operation=$operation');
    buffer.write('; type=${error.runtimeType}');
    buffer.write('; message=$error');
    if (error is PlatformException) {
      buffer.write('; platformCode=${error.code}');
      buffer.write('; platformMessage=${error.message}');
      buffer.write('; platformDetails=${error.details}');
    }
    if (error is UniversalBleException) {
      buffer.write('; universalBleErrorCode=${error.code}');
      buffer.write('; universalBleMessage=${error.message}');
      buffer.write('; universalBleDetails=${error.details}');
    }
    return buffer.toString();
  }

  Future<void> checkPermissions() async {
    _busy = true;
    try {
      _log('PERMISSIONS_CHECK_STARTED');
      final before = await UniversalBle.getBluetoothAvailabilityState();
      _log('BLUETOOTH_STATE', detail: before.name);
      await UniversalBle.requestPermissions();
      final after = await UniversalBle.getBluetoothAvailabilityState();
      final ok =
          after == AvailabilityState.poweredOn ||
          after == AvailabilityState.unknown;
      _log('PERMISSIONS_CHECK_DONE', detail: 'state=${after.name}', ok: ok);
      if (!ok) {
        throw StateError('Bluetooth not ready: ${after.name}');
      }
    } catch (error) {
      _log(
        'PERMISSIONS_CHECK_FAILED',
        detail: _errorDetail(error, 'requestPermissions'),
        ok: false,
      );
      rethrow;
    } finally {
      _busy = false;
    }
  }

  Future<void> startScan({bool filterHeartRateService = false}) async {
    _busy = true;
    _scanRequested = true;
    try {
      await stopScan(logIfIdle: false);
      devices.clear();
      _devicesController.add(const []);
      _log(
        'SCAN_STARTED',
        detail: filterHeartRateService
            ? 'filter=180D|1818|1816|1814'
            : 'filter=none (all advertisers)',
      );
      _scanSub = UniversalBle.scanStream.listen(
        (device) {
          final existing = devices.indexWhere(
            (d) => d.deviceId == device.deviceId,
          );
          if (existing >= 0) {
            devices[existing] = device;
          } else {
            devices.add(device);
            final advertised = device.services.isEmpty
                ? 'none'
                : device.services.map(_gattName).join(',');
            _log(
              'DEVICE_FOUND',
              detail:
                  'name=${device.name ?? "(no name)"} id=${device.deviceId} '
                  'rssi=${device.rssi} connectable=${device.connectable} '
                  'paired=${device.paired} advertised=$advertised',
            );
          }
          devices.sort(
            (a, b) => (b.rssi ?? -1000).compareTo(a.rssi ?? -1000),
          );
          _devicesController.add(List<BleDevice>.from(devices));
        },
        onError: (Object error) {
          _log(
            'SCAN_STREAM_ERROR',
            detail: _errorDetail(error, 'scanStream'),
            ok: false,
          );
        },
      );
      await UniversalBle.startScan(
        scanFilter: filterHeartRateService
            ? ScanFilter(withServices: fitnessServiceUuids)
            : ScanFilter(),
      );
      _scanTimer?.cancel();
      _scanTimer = Timer(scanTimeout, () async {
        if (await UniversalBle.isScanning()) {
          _log(
            'SCAN_TIMEOUT',
            detail: 'auto-stop after ${scanTimeout.inSeconds}s',
          );
          await stopScan();
        }
      });
    } catch (error) {
      _log(
        'SCAN_FAILED',
        detail: _errorDetail(error, 'startScan'),
        ok: false,
      );
      _busy = false;
      rethrow;
    }
  }

  Future<void> stopScan({bool logIfIdle = true}) async {
    if (!_scanRequested && _scanSub == null) {
      _busy = false;
      return;
    }
    _scanTimer?.cancel();
    _scanTimer = null;
    try {
      await _scanSub?.cancel();
      _scanSub = null;
      if (await UniversalBle.isScanning()) {
        await UniversalBle.stopScan();
        _log('SCAN_STOPPED', ok: true);
      } else if (logIfIdle) {
        _log('SCAN_STOPPED', detail: 'already stopped');
      }
      _scanRequested = false;
    } catch (error) {
      _log(
        'SCAN_STOP_FAILED',
        detail: _errorDetail(error, 'stopScan'),
        ok: false,
      );
    } finally {
      _busy = false;
    }
  }

  Future<void> connectAndInspect(BleDevice device) async {
    _busy = true;
    final deviceId = device.deviceId;
    try {
      await stopScan(logIfIdle: false);
      if (connectedDeviceId != null && connectedDeviceId != deviceId) {
        _log('DISCONNECT_PREVIOUS', detail: 'id=$connectedDeviceId');
        await disconnect(logSuccess: false);
      }

      _log(
        'CONNECT_STARTED',
        detail: 'name=${device.name ?? "(no name)"} id=$deviceId timeout=${connectTimeout.inSeconds}s',
      );

      await _connectionSub?.cancel();
      _connectionSub = UniversalBle.connectionChangeStream(deviceId).listen((
        change,
      ) {
        _log(
          'CONNECTION_CHANGE',
          detail:
              'isConnected=${change.isConnected} error=${change.error} '
              'errorCode=${change.errorCode} nativeErrorCode=${change.nativeErrorCode}',
          ok: change.isConnected ? true : (change.error == null ? null : false),
        );
      });

      await UniversalBle.connect(deviceId, timeout: connectTimeout);
      connectedDeviceId = deviceId;
      _log('CONNECT_SUCCESS', detail: 'id=$deviceId', ok: true);

      _log('DISCOVERY_STARTED', detail: 'id=$deviceId');
      final services = await UniversalBle.discoverServices(deviceId);
      _log(
        'DISCOVERY_SUCCESS',
        detail: 'serviceCount=${services.length}',
        ok: true,
      );
      var subscribed = 0;
      for (final service in services) {
        _log(
          'SERVICE',
          detail:
              '${_gattName(service.uuid)} uuid=${service.uuid} '
              'chars=${service.characteristics.length}',
        );
        for (final characteristic in service.characteristics) {
          final props = characteristic.properties.map((p) => p.name).join(',');
          _log(
            'CHARACTERISTIC',
            detail:
                '${_gattName(characteristic.uuid)} uuid=${characteristic.uuid} '
                'properties=$props',
          );
        }
      }

      for (final service in services) {
        for (final characteristic in service.characteristics) {
          if (!_shouldRead(characteristic)) continue;
          try {
            final bytes = await UniversalBle.read(
              deviceId,
              service.uuid,
              characteristic.uuid,
            );
            _log(
              'READ',
              detail:
                  '${_gattName(characteristic.uuid)} ${_formatRead(characteristic.uuid, bytes)}',
              ok: true,
            );
            _emitRead(characteristic.uuid, bytes);
          } catch (error) {
            _log(
              'READ_FAILED',
              detail: _errorDetail(
                error,
                'read ${_gattName(characteristic.uuid)}',
              ),
              ok: false,
            );
          }
        }
      }

      for (final service in services) {
        for (final characteristic in service.characteristics) {
          final decoder = _decoderFor(characteristic.uuid);
          final notify = characteristic.properties.contains(
            CharacteristicProperty.notify,
          );
          final indicate = characteristic.properties.contains(
            CharacteristicProperty.indicate,
          );
          if (decoder == null || (!notify && !indicate)) continue;
          final sub = UniversalBle.characteristicValueStream(
            deviceId,
            characteristic.uuid,
          ).listen(
            (data) => _onMeasurement(characteristic.uuid, decoder, data),
          );
          _valueSubs.add(sub);
          if (notify) {
            await UniversalBle.subscribeNotifications(
              deviceId,
              service.uuid,
              characteristic.uuid,
            );
          } else {
            await UniversalBle.subscribeIndications(
              deviceId,
              service.uuid,
              characteristic.uuid,
            );
          }
          _subscriptions.add((
            serviceId: service.uuid,
            characteristicId: characteristic.uuid,
          ));
          subscribed += 1;
          _log(
            'SUBSCRIBED',
            detail:
                '${_gattName(characteristic.uuid)} '
                'mode=${notify ? 'notify' : 'indicate'}',
            ok: true,
          );
        }
      }
      _log(
        subscribed == 0 ? 'NO_LIVE_MEASUREMENT' : 'INSPECT_DONE',
        detail: 'subscribed=$subscribed services=${services.length}',
        ok: subscribed == 0 ? null : true,
      );
    } catch (error) {
      final failedAt = connectedDeviceId == null
          ? 'CONNECT_FAILED'
          : 'POST_CONNECT_FAILED';
      _log(failedAt, detail: _errorDetail(error, 'connectAndInspect'), ok: false);
      try {
        await disconnect(logSuccess: false);
      } catch (_) {}
      rethrow;
    } finally {
      _busy = false;
    }
  }

  Future<void> disconnect({bool logSuccess = true}) async {
    final deviceId = connectedDeviceId;
    try {
      for (final sub in _valueSubs) {
        await sub.cancel();
      }
      _valueSubs.clear();
      if (deviceId != null) {
        for (final subscription in _subscriptions) {
          try {
            await UniversalBle.unsubscribe(
              deviceId,
              subscription.serviceId,
              subscription.characteristicId,
            );
          } catch (_) {}
        }
      }
      _subscriptions.clear();
      await _connectionSub?.cancel();
      _connectionSub = null;
      if (deviceId != null) {
        _log('DISCONNECT_STARTED', detail: 'id=$deviceId');
        await UniversalBle.disconnect(deviceId);
        if (logSuccess) {
          _log('DISCONNECT_SUCCESS', detail: 'id=$deviceId', ok: true);
        }
      }
    } catch (error) {
      _log(
        'DISCONNECT_FAILED',
        detail: _errorDetail(error, 'disconnect'),
        ok: false,
      );
      rethrow;
    } finally {
      connectedDeviceId = null;
      _busy = false;
    }
  }

  Future<void> dispose() async {
    try {
      if (_scanRequested || _scanSub != null) {
        await stopScan(logIfIdle: false);
      }
    } catch (_) {}
    try {
      if (connectedDeviceId != null) {
        await disconnect(logSuccess: false);
      }
    } catch (_) {}
    await _logController.close();
    await _devicesController.close();
    await _readingsController.close();
  }

  void _onMeasurement(
    String characteristicUuid,
    SensorMeasurementDecoder decoder,
    Uint8List data,
  ) {
    final measurements = decoder.decode(data, DateTime.now().toUtc());
    if (measurements.isEmpty) {
      _log(
        'NOTIFY_NO_VALUE',
        detail: '${_gattName(characteristicUuid)} bytes=${data.length}',
      );
      return;
    }
    for (final measurement in measurements) {
      final reading = _readingFor(characteristicUuid, measurement);
      _log('MEASUREMENT', detail: '${reading.label}=${reading.value}', ok: true);
      if (!_readingsController.isClosed) {
        _readingsController.add(reading);
      }
    }
  }

  void _emitRead(String characteristicUuid, Uint8List bytes) {
    if (!_uuidEquals(characteristicUuid, '2A19') || bytes.isEmpty) return;
    final reading = BleDiagnosticReading(
      label: 'Battery',
      value: '${bytes[0]}%',
    );
    if (!_readingsController.isClosed) {
      _readingsController.add(reading);
    }
  }

  static bool _uuidEquals(String a, String b) =>
      BleUuidParser.string(a) == BleUuidParser.string(b);

  static SensorMeasurementDecoder? _decoderFor(String uuid) {
    if (_uuidEquals(uuid, SensorProfiles.heartRateMonitor.measurementCharacteristicUuid)) {
      return HeartRateMeasurementDecoder();
    }
    if (_uuidEquals(uuid, SensorProfiles.cyclingPower.measurementCharacteristicUuid)) {
      return CyclingPowerMeasurementDecoder();
    }
    if (_uuidEquals(uuid, SensorProfiles.cyclingSpeedCadence.measurementCharacteristicUuid)) {
      return CyclingSpeedCadenceMeasurementDecoder();
    }
    if (_uuidEquals(uuid, SensorProfiles.runningSpeedCadence.measurementCharacteristicUuid)) {
      return RunningSpeedCadenceMeasurementDecoder();
    }
    return null;
  }

  static bool _shouldRead(BleCharacteristic characteristic) {
    if (!characteristic.properties.contains(CharacteristicProperty.read)) {
      return false;
    }
    const readable = <String>[
      '2A00',
      '2A19',
      '2A24',
      '2A25',
      '2A26',
      '2A27',
      '2A28',
      '2A29',
      '2A38',
    ];
    return readable.any((uuid) => _uuidEquals(characteristic.uuid, uuid));
  }

  static BleDiagnosticReading _readingFor(
    String characteristicUuid,
    SensorMeasurement measurement,
  ) {
    return switch (measurement.kind) {
      SensorMeasurementKind.heartRate => BleDiagnosticReading(
        label: 'Heart rate',
        value: '${measurement.value} bpm',
      ),
      SensorMeasurementKind.power => BleDiagnosticReading(
        label: 'Power',
        value: '${measurement.value} W',
      ),
      SensorMeasurementKind.cadence => BleDiagnosticReading(
        label: 'Cadence',
        value: _uuidEquals(characteristicUuid, '2A53')
            ? '${measurement.value} spm'
            : '${measurement.value} rpm',
      ),
    };
  }

  static String _formatRead(String uuid, Uint8List bytes) {
    if (_uuidEquals(uuid, '2A19') && bytes.isNotEmpty) {
      return 'battery=${bytes[0]}%';
    }
    if (_uuidEquals(uuid, '2A38') && bytes.isNotEmpty) {
      return 'bodySensorLocation=${bytes[0]}';
    }
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    final printable = text.replaceAll(RegExp(r'[\u0000-\u001F]'), '');
    if (printable.isNotEmpty) return 'text=$printable';
    return 'hex=${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
  }

  static String _gattName(String uuid) {
    const names = <String, String>{
      '1800': 'Generic Access',
      '1801': 'Generic Attribute',
      '180A': 'Device Information',
      '180D': 'Heart Rate',
      '180F': 'Battery',
      '1814': 'Running Speed and Cadence',
      '1816': 'Cycling Speed and Cadence',
      '1818': 'Cycling Power',
      '2A00': 'Device Name',
      '2A19': 'Battery Level',
      '2A24': 'Model Number',
      '2A25': 'Serial Number',
      '2A26': 'Firmware Revision',
      '2A27': 'Hardware Revision',
      '2A28': 'Software Revision',
      '2A29': 'Manufacturer Name',
      '2A37': 'Heart Rate Measurement',
      '2A38': 'Body Sensor Location',
      '2A53': 'RSC Measurement',
      '2A5B': 'CSC Measurement',
      '2A5C': 'CSC Feature',
      '2A63': 'Cycling Power Measurement',
      '2A64': 'Cycling Power Feature',
    };
    for (final entry in names.entries) {
      if (_uuidEquals(uuid, entry.key)) return entry.value;
    }
    return 'Unknown';
  }
}
