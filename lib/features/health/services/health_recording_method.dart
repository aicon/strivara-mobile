import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Resolves [RecordingMethod] for Flutter `health` **plugin** writes only.
///
/// ## Official Health Connect constants (androidx / platform SDK)
/// - `RECORDING_METHOD_UNKNOWN` = 0
/// - `RECORDING_METHOD_ACTIVELY_RECORDED` = 1
/// - `RECORDING_METHOD_AUTOMATICALLY_RECORDED` = 2
/// - `RECORDING_METHOD_MANUAL_ENTRY` = 3
///
/// Dart [RecordingMethod] ints match that table (`active`=1, `manual`=3).
///
/// ## Flutter `health` **13.3.2** Android quirk
/// `HealthDataWriter.buildMetadata` uses a local switch where
/// `1 → Metadata.manualEntry()` and `3 → Metadata.activelyRecorded()`.
/// So passing Dart [RecordingMethod.active] ends up as **kézi bevitel** in HC.
///
/// Prefer the native [HealthConnectWriteClient] for ExerciseSessionRecord
/// (correct `Metadata.activelyRecorded(Device.TYPE_PHONE)`). Use this helper
/// only when writing ancillary samples through the plugin, and **only on
/// Android**. iOS must keep automatic/manual (HealthKit rejects `active`).
///
/// If you upgrade `health` past 13.3.2, re-check
/// `HealthDataWriter.kt` `buildMetadata` before relying on this remap.
RecordingMethod healthPluginRecordingMethod({
  required bool activelyRecorded,
  TargetPlatform? platform,
}) {
  final resolved = platform ?? defaultTargetPlatform;
  if (resolved == TargetPlatform.iOS) {
    return activelyRecorded
        ? RecordingMethod.automatic
        : RecordingMethod.manual;
  }
  if (resolved != TargetPlatform.android) {
    return RecordingMethod.automatic;
  }
  // health 13.3.2 only: invert active↔manual so Metadata factories match intent.
  return activelyRecorded
      ? RecordingMethod.manual
      : RecordingMethod.active;
}
