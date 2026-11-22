import 'dart:async';

import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/sensors/models/ble_sensor_device.dart';
import 'package:strivara/features/sensors/models/sensor_bluetooth_state.dart';
import 'package:strivara/features/sensors/models/sensor_connection_status.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_connection_adapter.dart';

/// App-lifetime coordinator for a single external sensor (a heart-rate strap,
/// power meter, or cadence sensor).
///
/// Wraps a [SensorConnectionAdapter] and adds the small amount of state the rest
/// of the app needs: the latest measurement, the current connection status, the
/// connected device, and a remembered device for reconnecting. One instance is
/// created per measurement (heart rate, power, cadence), each remembering its
/// device under a distinct preferences `rememberedKey`.
///
/// It is owned by `AppServices` so a live connection survives navigation between
/// screens. Route controllers observe it; they must not dispose it.
class SensorService {
  SensorService({
    required SensorConnectionAdapter adapter,
    required SensorPreferencesRepository preferences,
    required String rememberedKey,
    bool Function()? canAutoReconnect,
    int autoReconnectAttempts = 4,
    Duration autoReconnectRetryDelay = const Duration(seconds: 2),
    DiagnosticsRecorder? diagnostics,
  }) : _adapter = adapter,
       _preferences = preferences,
       _rememberedKey = rememberedKey,
       _canAutoReconnect = canAutoReconnect ?? _alwaysAllowReconnect,
       _autoReconnectAttempts = autoReconnectAttempts,
       _autoReconnectRetryDelay = autoReconnectRetryDelay,
       _diagnostics = diagnostics ?? const NoopDiagnosticsRecorder() {
    _statusSubscription = _adapter.connectionStatus.listen(_handleStatus);
    _measurementSubscription = _adapter.measurements.listen(_handleMeasurement);
    _bluetoothSubscription = _adapter.bluetoothState.listen(
      _handleBluetoothState,
    );
  }

  static bool _alwaysAllowReconnect() => true;

  final SensorConnectionAdapter _adapter;
  final SensorPreferencesRepository _preferences;
  final String _rememberedKey;

  /// Gate for automatic reconnection. Returns `false` while another owner (the
  /// native recorder during an Android recording) holds the sensor, so
  /// best-effort reconnect attempts never fight that handoff connection.
  final bool Function() _canAutoReconnect;

  /// Auto-connect retry policy. Right after a cold launch the platform may not
  /// yet expose a previously-paired peripheral (on iOS `retrievePeripherals`
  /// returns empty until the central settles), so a single attempt can fail
  /// where a manual retry a moment later succeeds; a few spaced retries make
  /// reconnection reliable without user interaction.
  final int _autoReconnectAttempts;
  final Duration _autoReconnectRetryDelay;
  final DiagnosticsRecorder _diagnostics;
  final Stopwatch _uptime = Stopwatch()..start();
  int _dropGeneration = 0;
  bool _explicitDisconnect = false;
  bool _dropReconnectActive = false;
  int? _lastSampleUptimeMs;
  bool _awaitingSampleAfterReconnect = false;

  /// Connected, and a measurement arrived within [maxAge].
  ///
  /// Callers that draw a connection mark must not treat a false result as a
  /// dropped GATT link. A missing or old sample is a freshness signal only.
  bool hasFreshSample(
    DateTime now, {
    Duration maxAge = const Duration(seconds: 15),
  }) {
    final sample = _latestMeasurement;
    if (!isConnected || sample == null) return false;
    final age = now.difference(sample.timestamp);
    return age >= Duration.zero && age <= maxAge;
  }

  final StreamController<SensorConnectionStatus> _statusController =
      StreamController<SensorConnectionStatus>.broadcast();
  final StreamController<SensorMeasurement> _measurementController =
      StreamController<SensorMeasurement>.broadcast();
  final StreamController<SensorBluetoothState> _bluetoothController =
      StreamController<SensorBluetoothState>.broadcast();

  StreamSubscription<SensorConnectionStatus>? _statusSubscription;
  StreamSubscription<SensorMeasurement>? _measurementSubscription;
  StreamSubscription<SensorBluetoothState>? _bluetoothSubscription;

  SensorConnectionStatus _status = SensorConnectionStatus.disconnected;
  SensorMeasurement? _latestMeasurement;
  BleSensorDevice? _connectedDevice;
  SensorBluetoothState _bluetoothState = SensorBluetoothState.unknown;

  /// Single-flight GATT connect: at most one [SensorConnectionAdapter.connect]
  /// per service. Concurrent callers for the same device join this future;
  /// cleared when the attempt finishes (success or failure) so retries work.
  Future<void>? _connectFlight;
  String? _connectFlightDeviceId;

  /// Single-flight automatic reconnect. Claimed synchronously before the first
  /// await so concurrent [tryReconnectRemembered] callers cannot race past a
  /// late boolean flag.
  Future<bool>? _reconnectFlight;

  /// Single-flight [autoConnectRemembered] so map/app open paths share one
  /// permission + retry loop instead of stacking parallel reconnect storms.
  Future<void>? _autoConnectFlight;

  /// The most recent connection status.
  SensorConnectionStatus get status => _status;

  /// The most recent measurement, or `null` before the first reading.
  SensorMeasurement? get latestMeasurement => _latestMeasurement;

  /// The device currently connected or being connected to, or `null`.
  BleSensorDevice? get connectedDevice => _connectedDevice;

  /// Whether a sensor is currently connected.
  bool get isConnected => _status == SensorConnectionStatus.connected;

  /// Connection status transitions.
  Stream<SensorConnectionStatus> get connectionStatus =>
      _statusController.stream;

  /// Live measurements from the connected sensor.
  Stream<SensorMeasurement> get measurements => _measurementController.stream;

  /// Host Bluetooth adapter state changes.
  Stream<SensorBluetoothState> get bluetoothState =>
      _bluetoothController.stream;

  /// Resolves the current Bluetooth adapter state once.
  Future<SensorBluetoothState> currentBluetoothState() =>
      _adapter.currentBluetoothState();

  /// Requests the runtime permissions needed to scan and connect.
  Future<bool> ensurePermissions() => _adapter.ensurePermissions();

  /// Scans for nearby sensors of this service's kind.
  Stream<List<BleSensorDevice>> scan({
    Duration timeout = const Duration(seconds: 15),
  }) => _adapter.scanForSensors(timeout: timeout);

  /// Stops an in-progress scan.
  Future<void> stopScan() => _adapter.stopScan();

  /// Connects to [device] and remembers it for future reconnects.
  ///
  /// Concurrent calls for the same device share one in-flight attempt
  /// (single-flight): callers await the same result and only one adapter
  /// [SensorConnectionAdapter.connect] runs. A call for a different device
  /// waits for the in-flight attempt to finish, then starts its own.
  ///
  /// Rethrows if the connection attempt fails, in which case the device is not
  /// remembered. The flight is cleared after failure so a later retry can run.
  Future<void> connect(BleSensorDevice device) {
    final inFlight = _connectFlight;
    if (inFlight != null) {
      if (_connectFlightDeviceId == device.id) {
        return inFlight;
      }
      return inFlight.then(
        (_) => _beginConnect(device),
        onError: (_) => _beginConnect(device),
      );
    }
    return _beginConnect(device);
  }

  Future<void> _beginConnect(BleSensorDevice device) {
    // Completer-owned flight so cleanup lives in finally without a dangling
    // whenComplete future that would rethrow as an unhandled async error.
    final completer = Completer<void>();
    final flight = completer.future;
    _connectFlight = flight;
    _connectFlightDeviceId = device.id;
    unawaited((() async {
      try {
        await _runConnect(device);
        if (!completer.isCompleted) {
          completer.complete();
        }
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      } finally {
        if (identical(_connectFlight, flight)) {
          _connectFlight = null;
          _connectFlightDeviceId = null;
        }
      }
    })());
    return flight;
  }

  Future<void> _runConnect(BleSensorDevice device) async {
    _connectedDevice = device;
    try {
      await _adapter.connect(device);
    } catch (_) {
      _connectedDevice = null;
      rethrow;
    }
    await _preferences.saveRemembered(key: _rememberedKey, device: device);
  }

  /// Disconnects the active sensor without forgetting it.
  Future<void> disconnect() async {
    _dropGeneration += 1;
    _explicitDisconnect = true;
    try {
      await _adapter.disconnect();
    } finally {
      _connectedDevice = null;
      _explicitDisconnect = false;
    }
  }

  /// Returns the remembered sensor, if any.
  Future<BleSensorDevice?> rememberedDevice() =>
      _preferences.getRemembered(key: _rememberedKey);

  /// Whether a sensor has been paired and remembered.
  Future<bool> hasRememberedDevice() async =>
      await _preferences.getRemembered(key: _rememberedKey) != null;

  /// Disconnects and clears the remembered sensor.
  Future<void> forget() async {
    await disconnect();
    await _preferences.clearRemembered(key: _rememberedKey);
  }

  /// Attempts to reconnect to the remembered sensor when Bluetooth is ready.
  ///
  /// Returns `true` when a reconnect was attempted (including when this call
  /// joined an in-flight reconnect/connect). Returns `false` when nothing is
  /// remembered, Bluetooth is not ready, a sensor is already connected, or
  /// auto-reconnect is suppressed.
  ///
  /// The reconnect flight is claimed synchronously before any await so
  /// concurrent callers share one attempt. The actual GATT connect goes through
  /// [connect], so manual and automatic paths cannot open parallel links to the
  /// same device. Failures are swallowed: automatic reconnection is best-effort.
  Future<bool> tryReconnectRemembered() {
    final reconnectInFlight = _reconnectFlight;
    if (reconnectInFlight != null) {
      return reconnectInFlight;
    }
    final connectInFlight = _connectFlight;
    if (connectInFlight != null) {
      return connectInFlight.then((_) => true, onError: (_) => true);
    }
    if (!_canAutoReconnect() ||
        _status == SensorConnectionStatus.connected ||
        _status == SensorConnectionStatus.connecting) {
      return Future<bool>.value(false);
    }

    final flight = _tryReconnectRememberedBody();
    _reconnectFlight = flight;
    flight.whenComplete(() {
      if (identical(_reconnectFlight, flight)) {
        _reconnectFlight = null;
      }
    });
    return flight;
  }

  Future<bool> _tryReconnectRememberedBody() async {
    final remembered = await _preferences.getRemembered(key: _rememberedKey);
    if (remembered == null) {
      return false;
    }
    if (await _adapter.currentBluetoothState() != SensorBluetoothState.ready) {
      return false;
    }
    try {
      await connect(remembered);
    } catch (_) {
      // Best-effort reconnect.
    }
    return true;
  }

  /// Best-effort automatic reconnect for app/screen open.
  ///
  /// Activates the Bluetooth stack — requesting permission is a no-op when it
  /// was already granted for a previously-paired sensor — and reconnects the
  /// remembered sensor. Unlike [tryReconnectRemembered] it does not require the
  /// adapter to already report ready: activating the stack is what transitions
  /// iOS to ready, after which the ready-triggered reconnect (or the immediate
  /// attempt below) establishes the link without the user visiting the Sensors
  /// screen. Concurrent callers join the same in-flight auto-connect (or an
  /// already running [connect]) instead of returning early. A no-op when
  /// nothing is remembered or a link already exists.
  Future<void> autoConnectRemembered() {
    final autoInFlight = _autoConnectFlight;
    if (autoInFlight != null) {
      return autoInFlight;
    }
    final connectInFlight = _connectFlight;
    if (connectInFlight != null) {
      return connectInFlight.then((_) {}, onError: (_) {});
    }
    if (!_canAutoReconnect() || _status == SensorConnectionStatus.connected) {
      return Future<void>.value();
    }

    final flight = _autoConnectRememberedBody();
    _autoConnectFlight = flight;
    flight.whenComplete(() {
      if (identical(_autoConnectFlight, flight)) {
        _autoConnectFlight = null;
      }
    });
    return flight;
  }

  Future<void> _autoConnectRememberedBody() async {
    if (await _preferences.getRemembered(key: _rememberedKey) == null) {
      return;
    }
    try {
      await _adapter.ensurePermissions();
    } catch (_) {
      // Best-effort activation; the reconnect attempts below still run.
    }
    for (var attempt = 0; attempt < _autoReconnectAttempts; attempt++) {
      if (isConnected) {
        return;
      }
      await tryReconnectRemembered();
      if (isConnected || attempt == _autoReconnectAttempts - 1) {
        return;
      }
      // Give the platform a moment to expose the peripheral before retrying.
      await Future<void>.delayed(_autoReconnectRetryDelay);
    }
  }

  Future<void> dispose() async {
    _dropGeneration += 1;
    await _statusSubscription?.cancel();
    await _measurementSubscription?.cancel();
    await _bluetoothSubscription?.cancel();
    await _statusController.close();
    await _measurementController.close();
    await _bluetoothController.close();
    await _adapter.dispose();
  }

  void _handleStatus(SensorConnectionStatus status) {
    final previous = _status;
    _status = status;
    if (status == SensorConnectionStatus.disconnected ||
        status == SensorConnectionStatus.failed) {
      _latestMeasurement = null;
    }
    _diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.bleLink,
      details: {
        'slot': _rememberedKey,
        'action': 'status',
        'status': status.name,
        'uptimeMs': _uptime.elapsedMilliseconds,
        'lastSampleUptimeMs': _lastSampleUptimeMs,
      },
    );
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
    final dropped =
        status == SensorConnectionStatus.disconnected &&
        previous == SensorConnectionStatus.connected &&
        !_explicitDisconnect &&
        _canAutoReconnect();
    if (dropped && !_dropReconnectActive) {
      _awaitingSampleAfterReconnect = true;
      _dropReconnectActive = true;
      unawaited(
        _reconnectAfterUnexpectedDrop().whenComplete(() {
          _dropReconnectActive = false;
        }),
      );
    }
  }

  /// Backoff reconnect after the OS reports the link gone. [connect] rediscovers
  /// services and writes the measurement notification again. An explicit
  /// [disconnect] bumps [_dropGeneration] so this loop stops.
  Future<void> _reconnectAfterUnexpectedDrop() async {
    final generation = _dropGeneration;
    for (var attempt = 0; attempt < _autoReconnectAttempts; attempt += 1) {
      if (generation != _dropGeneration || isConnected) return;
      if (attempt > 0) {
        await Future<void>.delayed(_autoReconnectRetryDelay * attempt);
      }
      if (generation != _dropGeneration || isConnected) return;
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.bleLink,
        details: {
          'slot': _rememberedKey,
          'action': 'reconnect',
          'attempt': attempt + 1,
          'status': _status.name,
          'uptimeMs': _uptime.elapsedMilliseconds,
          'lastSampleUptimeMs': _lastSampleUptimeMs,
        },
      );
      final attempted = await tryReconnectRemembered();
      if (isConnected || !attempted) return;
    }
  }

  void _handleMeasurement(SensorMeasurement measurement) {
    final sampleUptimeMs = _uptime.elapsedMilliseconds;
    if (_awaitingSampleAfterReconnect) {
      _awaitingSampleAfterReconnect = false;
      _diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.bleLink,
        details: {
          'slot': _rememberedKey,
          'action': 'sample',
          'uptimeMs': sampleUptimeMs,
          'lastSampleUptimeMs': _lastSampleUptimeMs,
          'firstSampleUptimeMs': sampleUptimeMs,
        },
      );
    }
    _lastSampleUptimeMs = sampleUptimeMs;
    _latestMeasurement = measurement;
    if (!_measurementController.isClosed) {
      _measurementController.add(measurement);
    }
  }

  void _handleBluetoothState(SensorBluetoothState state) {
    final previous = _bluetoothState;
    _bluetoothState = state;
    if (!_bluetoothController.isClosed) {
      _bluetoothController.add(state);
    }
    // Re-establish a remembered connection as soon as Bluetooth becomes ready
    // again (the user re-enabled it, or it powered up shortly after launch).
    if (state == SensorBluetoothState.ready &&
        previous != SensorBluetoothState.ready) {
      unawaited(tryReconnectRemembered());
    }
  }
}
