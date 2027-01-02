import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Dart bridge for `HealthSettingsChannel` on Android.
///
/// Opens the system Health Connect UI so the user can review or change
/// permissions, and reads the currently granted Health Connect permissions.
class HealthSettingsClient {
  HealthSettingsClient({
    MethodChannel? methodChannel,
    TargetPlatform Function()? targetPlatform,
  }) : _methodChannel = methodChannel ?? const MethodChannel(channelName),
       _targetPlatform = targetPlatform ?? _defaultTargetPlatform;

  static const String channelName = 'strivara/health_settings';
  static const String openHealthConnectSettingsMethod =
      'openHealthConnectSettings';
  static const String getGrantedPermissionsMethod = 'getGrantedPermissions';

  final MethodChannel _methodChannel;
  final TargetPlatform Function() _targetPlatform;

  static TargetPlatform _defaultTargetPlatform() => defaultTargetPlatform;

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

  /// Returns the set of granted Android Health Connect permission strings,
  /// or `null` on non-Android platforms or when the native channel fails.
  Future<Set<String>?> getGrantedPermissions() async {
    if (_targetPlatform() != TargetPlatform.android) {
      return null;
    }
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        getGrantedPermissionsMethod,
      );
      if (raw == null) return null;
      return raw.whereType<String>().toSet();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
