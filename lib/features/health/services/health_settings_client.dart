import 'package:flutter/services.dart';

/// Dart bridge for [HealthSettingsChannel] on Android.
///
/// Opens the system Health Connect UI so the user can review or change
/// permissions. Returns `false` when no suitable activity is available
/// (non-Android hosts, missing Health Connect, etc.).
class HealthSettingsClient {
  HealthSettingsClient({MethodChannel? methodChannel})
    : _methodChannel =
          methodChannel ?? const MethodChannel(channelName);

  static const String channelName = 'strivara/health_settings';
  static const String openHealthConnectSettingsMethod =
      'openHealthConnectSettings';

  final MethodChannel _methodChannel;

  Future<bool> openHealthConnectSettings() async {
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        openHealthConnectSettingsMethod,
      );
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
