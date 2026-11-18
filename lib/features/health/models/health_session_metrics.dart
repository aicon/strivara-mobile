/// Aggregated calories / steps for a time window from the health platform
/// (phone pedometer + active/total energy — FitBridge-style sums).
class HealthSessionMetrics {
  const HealthSessionMetrics({
    this.energyKilocalories,
    this.stepsCount,
  });

  static const empty = HealthSessionMetrics();

  /// Active energy preferred, else total, in kilocalories.
  final double? energyKilocalories;

  /// Sum of STEPS samples in the window (phone step counter via HC / HealthKit).
  final int? stepsCount;

  bool get hasEnergy =>
      energyKilocalories != null && energyKilocalories! > 0;

  bool get hasSteps => stepsCount != null && stepsCount! > 0;
}
