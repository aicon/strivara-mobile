import 'dart:async';

import 'package:flutter/services.dart';

/// Receives the Android startup location-permission result.
///
/// [MainActivity] asks for while-in-use location before the map can listen.
/// The map therefore also pulls any result that arrived early, and listens
/// for a grant that happens after the map is already open.
class LocationPermissionBridge {
  LocationPermissionBridge._();

  static const MethodChannel _channel = MethodChannel(
    'com.aicon.strivara/location_permission',
  );

  static final StreamController<bool> _results =
      StreamController<bool>.broadcast();
  static bool _bound = false;

  static Stream<bool> get results {
    _bind();
    return _results.stream;
  }

  /// Reads a grant that the activity stored before Dart was listening.
  static Future<void> deliverPending() async {
    _bind();
    try {
      final pending = await _channel.invokeMethod<bool>('consume');
      if (pending == null || _results.isClosed) {
        return;
      }
      _results.add(pending);
    } on MissingPluginException {
      // Widget tests and non-Android hosts have no native side.
    } on PlatformException {
      // The engine can drop the call while the activity is restarting.
    }
  }

  static void _bind() {
    if (_bound) {
      return;
    }
    _bound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onLocationPermissionResult' || _results.isClosed) {
        return;
      }
      _results.add(call.arguments == true);
    });
  }
}
