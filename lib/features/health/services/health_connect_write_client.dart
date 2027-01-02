import 'package:flutter/services.dart';

/// Structured outcome of a native Android Health Connect workout write.
class HealthConnectWriteResult {
  const HealthConnectWriteResult({
    this.sessionUuid,
    this.errorCode,
    this.errorMessage,
  });

  final String? sessionUuid;
  final String? errorCode;
  final String? errorMessage;

  bool get isSuccess =>
      errorCode == null && sessionUuid != null && sessionUuid!.isNotEmpty;
}

/// Dart bridge for `HealthConnectWriteChannel` — Android-only HC session write
/// with correct `Metadata.activelyRecorded` + phone device (bypasses health
/// 13.3.2 plugin recordingMethod switch quirk).
class HealthConnectWriteClient {
  HealthConnectWriteClient({MethodChannel? methodChannel})
    : _methodChannel = methodChannel ?? const MethodChannel(channelName);

  static const String channelName = 'strivara/health_connect_write';
  static const String writeExerciseSessionMethod = 'writeExerciseSession';
  static const String readOwnSessionProvenanceMethod =
      'readOwnSessionProvenance';

  static const String missingPluginErrorCode = 'MISSING_PLUGIN';
  static const String emptyResultErrorCode = 'EMPTY_RESULT';

  final MethodChannel _methodChannel;

  /// Inserts an `ExerciseSessionRecord` with optional route, distance,
  /// calories, steps, heart-rate, and speed records in a single native call.
  ///
  /// Returns a [HealthConnectWriteResult] containing either `sessionUuid` or
  /// the native structured `errorCode` / `errorMessage`.
  Future<HealthConnectWriteResult> writeExerciseSessionDetailed({
    required String exerciseType,
    required DateTime start,
    required DateTime end,
    String? title,
    String? clientRecordId,
    int clientRecordVersion = 0,
    double? totalDistanceMeters,
    double? totalEnergyKilocalories,
    double? activeEnergyKilocalories,
    int? stepsCount,
    int? startZoneOffsetSeconds,
    int? endZoneOffsetSeconds,
    List<Map<String, Object?>> routePoints = const [],
    List<Map<String, Object?>> heartRateSamples = const [],
    List<Map<String, Object?>> speedSamples = const [],
    bool activelyRecorded = true,
  }) async {
    try {
      final arguments = <String, Object?>{
        'exerciseType': exerciseType,
        'startTimeMs': start.toUtc().millisecondsSinceEpoch,
        'endTimeMs': end.toUtc().millisecondsSinceEpoch,
        'title': title,
        'clientRecordId': clientRecordId,
        'clientRecordVersion': clientRecordVersion,
        'totalDistanceMeters': totalDistanceMeters,
        'totalEnergyKilocalories': totalEnergyKilocalories,
        'activeEnergyKilocalories': activeEnergyKilocalories,
        'stepsCount': stepsCount,
        'startZoneOffsetSeconds': startZoneOffsetSeconds,
        'endZoneOffsetSeconds': endZoneOffsetSeconds,
        'activelyRecorded': activelyRecorded,
        if (routePoints.isNotEmpty) 'routePoints': routePoints,
        if (heartRateSamples.isNotEmpty) 'heartRateSamples': heartRateSamples,
        if (speedSamples.isNotEmpty) 'speedSamples': speedSamples,
      };
      final uuid = await _methodChannel.invokeMethod<String>(
        writeExerciseSessionMethod,
        arguments,
      );
      if (uuid == null || uuid.isEmpty || uuid == 'null') {
        return const HealthConnectWriteResult(
          errorCode: emptyResultErrorCode,
          errorMessage: 'Native channel returned an empty session UUID',
        );
      }
      return HealthConnectWriteResult(sessionUuid: uuid);
    } on MissingPluginException catch (error) {
      return HealthConnectWriteResult(
        errorCode: missingPluginErrorCode,
        errorMessage: error.message,
      );
    } on PlatformException catch (error) {
      return HealthConnectWriteResult(
        errorCode: error.code,
        errorMessage: error.message,
      );
    }
  }

  /// Inserts an `ExerciseSessionRecord` (+ optional distance/calories).
  ///
  /// Backwards-compatible soft-fail wrapper over [writeExerciseSessionDetailed].
  /// Returns the session UUID, or `null` when unavailable / failed.
  Future<String?> writeExerciseSession({
    required String exerciseType,
    required DateTime start,
    required DateTime end,
    String? title,
    String? clientRecordId,
    int clientRecordVersion = 0,
    num? totalDistanceMeters,
    num? totalEnergyKilocalories,
    bool activelyRecorded = true,
  }) async {
    final result = await writeExerciseSessionDetailed(
      exerciseType: exerciseType,
      start: start,
      end: end,
      title: title,
      clientRecordId: clientRecordId,
      clientRecordVersion: clientRecordVersion,
      totalDistanceMeters: totalDistanceMeters?.toDouble(),
      totalEnergyKilocalories: totalEnergyKilocalories?.toDouble(),
      activelyRecorded: activelyRecorded,
    );
    return result.isSuccess ? result.sessionUuid : null;
  }

  /// Ground-truth check: newest Strivara `ExerciseSessionRecord` metadata.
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
