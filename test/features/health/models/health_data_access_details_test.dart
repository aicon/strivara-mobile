import 'package:strivara/features/health/models/health_data_access_details.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HealthDataAccessDetails', () {
    test('system-managed access does not claim individual grants', () {
      const details = HealthDataAccessDetails.systemManaged();

      expect(details.canInspectIndividualPermissions, isFalse);
      expect(details.workouts, HealthDataAccessStatus.needsAttention);
      expect(details.workoutRoutes, HealthDataAccessStatus.needsAttention);
      expect(details.heartRate, HealthDataAccessStatus.needsAttention);
      expect(details.hasItemsNeedingAttention, isTrue);
    });

    test('reports when every inspectable category is allowed', () {
      const details = HealthDataAccessDetails(
        canInspectIndividualPermissions: true,
        workouts: HealthDataAccessStatus.allowed,
        workoutRoutes: HealthDataAccessStatus.allowed,
        heartRate: HealthDataAccessStatus.allowed,
        distance: HealthDataAccessStatus.allowed,
        calories: HealthDataAccessStatus.allowed,
        steps: HealthDataAccessStatus.allowed,
        writeWorkouts: HealthDataAccessStatus.allowed,
        writeWorkoutRoutes: HealthDataAccessStatus.allowed,
      );

      expect(details.hasItemsNeedingAttention, isFalse);
    });

    test('reports needing attention when write permissions are missing', () {
      const missingWriteWorkouts = HealthDataAccessDetails(
        canInspectIndividualPermissions: true,
        workouts: HealthDataAccessStatus.allowed,
        workoutRoutes: HealthDataAccessStatus.allowed,
        heartRate: HealthDataAccessStatus.allowed,
        distance: HealthDataAccessStatus.allowed,
        calories: HealthDataAccessStatus.allowed,
        steps: HealthDataAccessStatus.allowed,
        writeWorkouts: HealthDataAccessStatus.needsAttention,
        writeWorkoutRoutes: HealthDataAccessStatus.allowed,
      );
      const missingWriteRoutes = HealthDataAccessDetails(
        canInspectIndividualPermissions: true,
        workouts: HealthDataAccessStatus.allowed,
        workoutRoutes: HealthDataAccessStatus.allowed,
        heartRate: HealthDataAccessStatus.allowed,
        distance: HealthDataAccessStatus.allowed,
        calories: HealthDataAccessStatus.allowed,
        steps: HealthDataAccessStatus.allowed,
        writeWorkouts: HealthDataAccessStatus.allowed,
        writeWorkoutRoutes: HealthDataAccessStatus.needsAttention,
      );

      expect(missingWriteWorkouts.hasItemsNeedingAttention, isTrue);
      expect(missingWriteRoutes.hasItemsNeedingAttention, isTrue);
    });
  });
}
