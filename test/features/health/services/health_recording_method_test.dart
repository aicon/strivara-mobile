import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:strivara/features/health/services/health_recording_method.dart';

void main() {
  group('healthPluginRecordingMethod', () {
    test('Android live capture maps to Dart.manual (HC activelyRecorded)', () {
      expect(
        healthPluginRecordingMethod(
          activelyRecorded: true,
          platform: TargetPlatform.android,
        ),
        RecordingMethod.manual,
      );
      expect(
        healthPluginRecordingMethod(
          activelyRecorded: false,
          platform: TargetPlatform.android,
        ),
        RecordingMethod.active,
      );
    });

    test('iOS live capture uses automatic', () {
      expect(
        healthPluginRecordingMethod(
          activelyRecorded: true,
          platform: TargetPlatform.iOS,
        ),
        RecordingMethod.automatic,
      );
      expect(
        healthPluginRecordingMethod(
          activelyRecorded: false,
          platform: TargetPlatform.iOS,
        ),
        RecordingMethod.manual,
      );
    });
  });
}
