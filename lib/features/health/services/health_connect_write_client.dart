import 'package:flutter/services.dart';

/// Dart bridge for [HealthConnectWriteChannel] — Android-only HC session write
/// with correct [Metadata.activelyRecorded] + phone device (bypasses health
/// 13.3.2 plugin recordingMethod switch quirk).
class HealthConnectWriteClient {
  HealthConnectWriteClient({MethodChannel? methodChannel})
    : _methodChannel = methodChannel ?? const MethodChannel(channelName);

  static const String channelName = 'strivara/health_connect_write';
  static const String writeExerciseSessionMethod = 'writeExerciseSession';
  static const String readOwnSessionProvenanceMethod =
      'readOwnSessionProvenance';

  final MethodChannel _methodChannel;

  /// Inserts an [ExerciseSessionRecord] (+ optional distance/calories).
  ///
  /// Returns the session UUID, or `null` when unavailable / failed.
  Future<String?> writeExerciseSession({
    required String exerciseType,
    required DateTime start,
    required DateTime end,
    String? title,
    String? clientRecordId,
    int clientRecordVersion = 0,
    int? totalDistanceMeters,
    int? totalEnergyKilocalories,
    bool activelyRecorded = true,
  }) async {
    try {
      final uuid = await _methodChannel.invokeMethod<String>(
        writeExerciseSessionMethod,
        <String, Object?>{
          'exerciseType': exerciseType,
          'startTimeMs': start.toUtc().millisecondsSinceEpoch,
          'endTimeMs': end.toUtc().millisecondsSinceEpoch,
          'title': title,
          'clientRecordId': clientRecordId,
          'clientRecordVersion': clientRecordVersion,
          'totalDistanceMeters': totalDistanceMeters,
          'totalEnergyKilocalories': totalEnergyKilocalories,
          'activelyRecorded': activelyRecorded,
        },
      );
      if (uuid == null || uuid.isEmpty || uuid == 'null') {
        return null;
      }
      return uuid;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Ground-truth check: newest Strivara [ExerciseSessionRecord] metadata.
  ///
  /// Returns packageName / recordingMethod / deviceType / clientRecordId /
  /// title as stored in Health Connect (not Fit Journal rendering).
  Future<Map<String, Object?>?> readOwnSessionProvenance({
    int lookbackHours = 24,
  }) async {
    try {
      final raw = await _methodChannel.invokeMethod<Object?>(
        readOwnSessionProvenanceMethod,
        <String, Object?>{'lookbackHours': lookbackHours},
      );
      if (raw is Map) {
        return raw.map((key, value) => MapEntry(key.toString(), value));
      }
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
