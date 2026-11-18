import 'dart:async';

import 'package:strivara/features/sensors/services/native_sensor_channel_contract.dart';
import 'package:flutter/services.dart';

/// Process-wide Android bridge for sensor presence notification + Store mirror.
class NativeSensorBleClient {
  NativeSensorBleClient({MethodChannel? methodChannel})
    : _methodChannel =
          methodChannel ??
          const MethodChannel(NativeSensorChannelContract.methodChannelName);

  static final NativeSensorBleClient instance = NativeSensorBleClient();

  final MethodChannel _methodChannel;

  Future<void> showPresence({
    required String deviceId,
    required String kind,
    required String label,
  }) {
    return _methodChannel.invokeMethod<void>(
      NativeSensorChannelContract.showPresence,
      {'deviceId': deviceId, 'kind': kind, 'label': label},
    );
  }

  Future<void> updateValue({required String kind, required int value}) {
    return _methodChannel.invokeMethod<void>(
      NativeSensorChannelContract.updateValue,
      {'kind': kind, 'value': value},
    );
  }

  Future<void> hidePresence({required String kind}) {
    return _methodChannel.invokeMethod<void>(
      NativeSensorChannelContract.hidePresence,
      {'kind': kind},
    );
  }

  Future<void> hideAll() {
    return _methodChannel.invokeMethod<void>(
      NativeSensorChannelContract.hideAll,
    );
  }
}
