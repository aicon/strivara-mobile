import 'package:strivara/core/services/app_infrastructure.dart';
import 'package:strivara/core/services/diagnostics_service.dart';
import 'package:strivara/features/sensors/models/sensor_measurement.dart';
import 'package:strivara/features/sensors/repositories/sensor_preferences_repository.dart';
import 'package:strivara/features/sensors/services/sensor_connection_adapter.dart';
import 'package:strivara/features/sensors/services/sensor_profile.dart';
import 'package:strivara/features/sensors/services/sensor_service.dart';
import 'package:strivara/features/sensors/services/universal_ble_sensor_connection_adapter.dart';
import 'package:flutter/foundation.dart';

/// Wires the external Bluetooth sensors feature: one app-lifetime
/// [SensorService] per kind (heart rate, power, cadence), plus the platform BLE
/// adapter factory and the shared reconnect/native-handoff helpers.
///
/// Depends only on [AppInfrastructure] and a `canAutoReconnect` gate. The gate
/// lets an owner (the activity feature) suppress automatic reconnects while a
/// recording holds the sensor handoff, without this module knowing anything
/// about recording — keeping the sensors → activity direction a callback, not
/// an import.
class SensorsModule {
  SensorsModule({
    required AppInfrastructure infra,
    required bool Function() canAutoReconnect,
  }) : _infra = infra,
       _canAutoReconnect = canAutoReconnect;

  final AppInfrastructure _infra;
  final bool Function() _canAutoReconnect;

  /// App-lifetime sensor coordinators keyed by kind. Owned here so a live BLE
  /// connection survives navigation between screens and can feed the recording
  /// pipeline. Route controllers observe these but must not dispose them.
  late final Map<SensorMeasurementKind, SensorService> services =
      <SensorMeasurementKind, SensorService>{
        for (final kind in SensorMeasurementKind.values)
          kind: SensorService(
            adapter: createAdapter(kind, _profilesFor(kind)),
            preferences: SensorPreferencesRepository(
              preferences: _infra.preferences,
            ),
            rememberedKey: _rememberedKey(kind),
            canAutoReconnect: _canAutoReconnect,
            diagnostics: _infra.diagnostics,
          ),
      };

  /// The coordinator for [kind].
  SensorService service(SensorMeasurementKind kind) => services[kind]!;

  SensorService get heartRate => services[SensorMeasurementKind.heartRate]!;
  SensorService get power => services[SensorMeasurementKind.power]!;
  SensorService get cadence => services[SensorMeasurementKind.cadence]!;

  /// Best-effort reconnect of every remembered sensor. A no-op per kind when
  /// nothing is remembered, one is already connected, Bluetooth is off, or the
  /// `canAutoReconnect` gate currently forbids it.
  Future<void> reconnectRemembered() async {
    await Future.wait([
      for (final sensor in services.values) sensor.tryReconnectRemembered(),
    ]);
  }

  /// Settle delay after Dart disconnect so Polar-class peripherals release the
  /// GATT link before the native foreground service connects. Tuned empirically
  /// for handoff races; keep short so recording start stays snappy.
  static const Duration nativeHandoffSettle = Duration(milliseconds: 400);

  /// Hands the paired sensor of [kind] off to the native recorder for the
  /// duration of a recording: disconnects the Dart-side BLE link (so the native
  /// foreground service can own the single GATT connection) and returns the
  /// device id to record from, or `null` when no sensor of that kind is paired.
  Future<String?> prepareNativeSource(SensorMeasurementKind kind) async {
    final sensor = services[kind]!;
    final device = sensor.connectedDevice ?? await sensor.rememberedDevice();
    if (device == null) {
      _infra.diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.bleHandoff,
        details: {'kind': kind.name, 'status': 'skipped_no_device'},
      );
      return null;
    }
    _infra.diagnostics.recordBreadcrumbSync(
      DiagnosticsEvents.bleHandoff,
      details: {'kind': kind.name, 'status': 'disconnect_begin'},
    );
    try {
      await sensor.disconnect();
      // Give the peripheral time to drop the Dart central before native connect.
      await Future<void>.delayed(nativeHandoffSettle);
      _infra.diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.bleHandoff,
        details: {'kind': kind.name, 'status': 'ok'},
      );
      return device.id;
    } catch (_) {
      _infra.diagnostics.recordBreadcrumbSync(
        DiagnosticsEvents.bleHandoff,
        details: {'kind': kind.name, 'status': 'fail'},
      );
      rethrow;
    }
  }

  /// Builds a BLE sensor adapter for [kind]/[profiles] on the current platform.
  ///
  /// Android and iOS both use `universal_ble` for scan+GATT. Native SensorBle
  /// FGS is intentionally not in the connect path — starting a connectedDevice
  /// service around connect dropped Polar A370 links (shade icon, no HR).
  /// Activity handoff stays off ([ActivityModule.usesNativeHeartRateHandoff]).
  SensorConnectionAdapter createAdapter(
    SensorMeasurementKind kind,
    List<SensorProfile> profiles,
  ) {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return UniversalBleSensorConnectionAdapter(
        profiles: profiles,
        diagnostics: _infra.diagnostics,
        slot: kind.name,
      );
    }
    return const UnsupportedSensorConnectionAdapter();
  }

  /// The BLE GATT profiles offered for [kind].
  List<SensorProfile> _profilesFor(SensorMeasurementKind kind) {
    return switch (kind) {
      SensorMeasurementKind.heartRate => SensorProfiles.heartRate,
      SensorMeasurementKind.power => SensorProfiles.power,
      SensorMeasurementKind.cadence => SensorProfiles.cadence,
    };
  }

  /// The preferences key under which the remembered sensor of [kind] is stored.
  String _rememberedKey(SensorMeasurementKind kind) {
    return switch (kind) {
      SensorMeasurementKind.heartRate =>
        SensorPreferencesRepository.rememberedHeartRateSensorKey,
      SensorMeasurementKind.power =>
        SensorPreferencesRepository.rememberedPowerSensorKey,
      SensorMeasurementKind.cadence =>
        SensorPreferencesRepository.rememberedCadenceSensorKey,
    };
  }
}
