import 'package:strivara/features/health/models/health_workout.dart';

class HealthWorkoutPage {
  const HealthWorkoutPage({
    required this.items,
    required this.hasMore,
    this.overlappingSourceIds = const {},
  });

  final List<HealthWorkout> items;
  final bool hasMore;

  /// Source IDs of workouts in [items] that overlap an existing local
  /// recording or a more complete/longer duplicate in the same batch.
  final Set<String> overlappingSourceIds;
}
