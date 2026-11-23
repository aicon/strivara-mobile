/// Health-platform calories / steps resolved for one workout time window.
class HealthSessionMetrics {
  const HealthSessionMetrics({
    this.energyKilocalories,
    this.stepsCount,
    this.energyIsTotal = false,
    this.energySource,
    this.stepsSource,
    this.dataOrigins = const [],
  });

  static const empty = HealthSessionMetrics();

  /// Active energy preferred, else total, in kilocalories.
  final double? energyKilocalories;

  /// Aggregated step count in the window (native HC aggregate on Android).
  final int? stepsCount;

  /// True when [energyKilocalories] includes resting energy and needs netting.
  final bool energyIsTotal;
  final String? energySource;
  final String? stepsSource;
  final List<String> dataOrigins;

  bool get hasEnergy =>
      energyKilocalories != null && energyKilocalories! > 0;

  bool get hasSteps => stepsCount != null && stepsCount! > 0;
}
