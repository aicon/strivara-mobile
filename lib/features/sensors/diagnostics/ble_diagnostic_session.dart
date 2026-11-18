import 'dart:async';

import 'package:flutter/services.dart';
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

/// Isolated universal_ble probe: permissions → scan → connect → HR notify.
///
/// Does **not** use SensorService / adapters so production races cannot hide
/// raw stack behaviour.
class BleDiagnosticSession {
  BleDiagnosticSession({
    this.scanTimeout = const Duration(seconds: 15),
    this.connectTimeout = const Duration(seconds: 20),
  });

  static const String hrServiceUuid = '180D';
  static const String hrMeasurementUuid = '2A37';

  final Duration scanTimeout;
  final Duration connectTimeout;
  final List<BleDiagnosticLogEntry> logs = <BleDiagnosticLogEntry>[];
  final List<BleDevice> devices = <BleDevice>[];

  final _logController = StreamController<BleDiagnosticLogEntry>.broadcast();
  final _devicesController = StreamController<List<BleDevice>>.broadcast();
  final _bpmController = StreamController<int>.broadcast();

  StreamSubscription<BleDevice>? _scanSub;
  StreamSubscription<Uint8List>? _hrSub;
  StreamSubscription<BleConnectionChange>? _connectionSub;
  Timer? _scanTimer;
  String? connectedDeviceId;
  String? _hrServiceId;
  String? _hrCharacteristicId;
  int? lastBpm;
  bool _busy = false;

  Stream<BleDiagnosticLogEntry> get logStream => _logController.stream;
  Stream<List<BleDevice>> get devicesStream => _devicesController.stream;
  Stream<int> get bpmStream => _bpmController.stream;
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
    try {
      await stopScan(logIfIdle: false);
      devices.clear();
      _devicesController.add(const []);
      _log(
        'SCAN_STARTED',
        detail: filterHeartRateService
            ? 'filter=180D'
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
            _log(
              'DEVICE_FOUND',
              detail:
                  'name=${device.name ?? "(no name)"} id=${device.deviceId} rssi=${device.rssi}',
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
            ? ScanFilter(withServices: const [hrServiceUuid])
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

  Future<void> connectAndSubscribeHr(BleDevice device) async {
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
      for (final service in services) {
        _log(
          'SERVICE_LISTED',
          detail:
              'uuid=${service.uuid} chars=${service.characteristics.length}',
        );
      }

      BleService? hrService;
      for (final service in services) {
        if (_uuidEquals(service.uuid, hrServiceUuid)) {
          hrService = service;
          break;
        }
      }
      if (hrService == null) {
        _log(
          'HR_SERVICE_MISSING',
          detail: 'expected=$hrServiceUuid',
          ok: false,
        );
        throw StateError('Heart Rate service 180D not found');
      }
      _hrServiceId = hrService.uuid;
      _log('HR_SERVICE_FOUND', detail: 'uuid=${hrService.uuid}', ok: true);

      BleCharacteristic? hrChar;
      for (final characteristic in hrService.characteristics) {
        if (_uuidEquals(characteristic.uuid, hrMeasurementUuid)) {
          hrChar = characteristic;
          break;
        }
      }
      if (hrChar == null) {
        _log(
          'CHARACTERISTIC_MISSING',
          detail: 'expected=$hrMeasurementUuid',
          ok: false,
        );
        throw StateError('HR Measurement 2A37 not found');
      }
      _hrCharacteristicId = hrChar.uuid;
      _log(
        'CHARACTERISTIC_FOUND',
        detail: 'uuid=${hrChar.uuid}',
        ok: true,
      );

      await _hrSub?.cancel();
      _hrSub = UniversalBle.characteristicValueStream(
        deviceId,
        hrChar.uuid,
      ).listen((data) {
        final bpm = _parseHeartRate(data);
        if (bpm == null) {
          _log(
            'HEART_RATE_PARSE_FAILED',
            detail: 'bytes=${data.length}',
            ok: false,
          );
          return;
        }
        lastBpm = bpm;
        _log('HEART_RATE_RECEIVED', detail: 'bpm=$bpm', ok: true);
        if (!_bpmController.isClosed) {
          _bpmController.add(bpm);
        }
      });

      await UniversalBle.subscribeNotifications(
        deviceId,
        hrService.uuid,
        hrChar.uuid,
      );
      _log('NOTIFICATION_SUBSCRIBED', detail: 'char=${hrChar.uuid}', ok: true);
    } catch (error) {
      final failedAt = connectedDeviceId == null
          ? 'CONNECT_FAILED'
          : 'POST_CONNECT_FAILED';
      _log(failedAt, detail: _errorDetail(error, 'connectAndSubscribeHr'), ok: false);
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
      await _hrSub?.cancel();
      _hrSub = null;
      if (deviceId != null &&
          _hrServiceId != null &&
          _hrCharacteristicId != null) {
        try {
          await UniversalBle.unsubscribe(
            deviceId,
            _hrServiceId!,
            _hrCharacteristicId!,
          );
        } catch (_) {}
      }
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
      _hrServiceId = null;
      _hrCharacteristicId = null;
      lastBpm = null;
      _busy = false;
    }
  }

  Future<void> dispose() async {
    try {
      await stopScan(logIfIdle: false);
    } catch (_) {}
    try {
      await disconnect(logSuccess: false);
    } catch (_) {}
    await _logController.close();
    await _devicesController.close();
    await _bpmController.close();
  }

  static bool _uuidEquals(String a, String b) =>
      BleUuidParser.string(a) == BleUuidParser.string(b);

  /// GATT Heart Rate Measurement: flags + 8/16-bit BPM.
  static int? _parseHeartRate(Uint8List data) {
    if (data.isEmpty) {
      return null;
    }
    final flags = data[0];
    final is16Bit = (flags & 0x01) != 0;
    if (is16Bit) {
      if (data.length < 3) {
        return null;
      }
      return data[1] | (data[2] << 8);
    }
    if (data.length < 2) {
      return null;
    }
    return data[1];
  }
}
