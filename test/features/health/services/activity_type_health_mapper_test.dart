import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/health/services/activity_type_health_mapper.dart';
import 'package:health/health.dart';

void main() {
  test('maps core outdoor types to cross-platform activity types', () {
    expect(
      healthWorkoutActivityTypeFor(ActivityType.run),
      HealthWorkoutActivityType.RUNNING,
    );
    expect(
      healthWorkoutActivityTypeFor(ActivityType.ride),
      HealthWorkoutActivityType.BIKING,
    );
    expect(
      healthWorkoutActivityTypeFor(ActivityType.walk),
      HealthWorkoutActivityType.WALKING,
    );
  });

  test('uses Android-specific treadmill type when platform is Android', () {
    expect(
      healthWorkoutActivityTypeFor(
        ActivityType.treadmill,
        platform: TargetPlatform.android,
      ),
      HealthWorkoutActivityType.RUNNING_TREADMILL,
    );
    expect(
      healthWorkoutActivityTypeFor(
        ActivityType.treadmill,
        platform: TargetPlatform.iOS,
      ),
      HealthWorkoutActivityType.RUNNING,
    );
  });
}
