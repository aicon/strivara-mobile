import 'package:strivara/features/activity/models/activity_recording_state.dart';
import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_stats_calculator.dart';
import 'package:strivara/features/activity/services/activity_stats_formatter.dart';
import 'package:strivara/features/activity/services/activity_stats_formatter_scope.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class ActivityStatsDisplay extends StatelessWidget {
  ActivityStatsDisplay({
    super.key,
    required this.state,
    ActivityStatsCalculator? calculator,
    this.formatter,
    DateTime Function()? now,
  }) : calculator = calculator ?? ActivityStatsCalculator(),
       _now = now ?? DateTime.now;

  /// Wall-clock GPS dropout threshold matching `HomeWidgetController` and
  /// `RecordingCueEngine.freshness`. Live speed only zeros once a known
  /// heartbeat is at least this old, leaving minor GNSS clock skew untouched.
  static const Duration gpsDropoutAfter = Duration(seconds: 15);

  final ActivityRecordingState state;
  final ActivityStatsCalculator calculator;
  final DateTime Function() _now;

  /// Optional override (tests). When null the formatter is resolved from the
  /// active locale and unit preference.
  final ActivityStatsFormatter? formatter;

  @override
  Widget build(BuildContext context) {
    if (!_shouldShowStats) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final formatter = this.formatter ?? context.statsFormatter;
    final isRecording = state.status == ActivityRecordingStatus.recording;
    final isPaused = state.status == ActivityRecordingStatus.paused;
    final stats = calculator.calculate(
      state.segments,
      activityType: state.activityType,
      asOf: isRecording ? state.lastLocationFixAt : null,
    );
    final awaitingFirstSegmentPoint =
        isRecording &&
        state.segments.isNotEmpty &&
        state.segments.last.points.isEmpty;
    final isGpsDropped =
        isRecording &&
        state.lastLocationFixAt != null &&
        _now().difference(state.lastLocationFixAt!) >= gpsDropoutAfter;
    final double? displayedSpeedMetersPerSecond;
    if (state.points.isEmpty) {
      displayedSpeedMetersPerSecond = null;
    } else if (isPaused || awaitingFirstSegmentPoint || isGpsDropped) {
      displayedSpeedMetersPerSecond = 0.0;
    } else {
      displayedSpeedMetersPerSecond =
          stats.currentSpeedMetersPerSecond ??
          stats.averageSpeedMetersPerSecond;
    }
    final durationSeconds = stats.durationSeconds > state.elapsedDurationSeconds
        ? stats.durationSeconds
        : state.elapsedDurationSeconds;
    // Prefer the live sensor reading so a current bpm shows immediately, even
    // before the next distance-filtered GPS point lands. Fall back to the
    // per-point value (e.g. Android, where the native recorder stamps points).
    final heartRateBpm = state.currentHeartRateBpm ?? stats.currentHeartRateBpm;
    final powerWatts = state.currentPowerWatts ?? stats.currentPowerWatts;
    final cadenceRpm = state.currentCadenceRpm ?? stats.currentCadenceRpm;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        _StatItem(
          label: l10n.activityStatDuration,
          value: formatter.formatDuration(durationSeconds),
        ),
        _StatItem(
          label: l10n.activityStatDistance,
          value: formatter.formatDistance(stats.distanceMeters, locale: locale),
        ),
        _StatItem(
          label: state.activityType == ActivityType.run
              ? l10n.activityStatPace
              : l10n.activityStatSpeed,
          value: state.activityType == ActivityType.run
              ? formatter.formatPace(displayedSpeedMetersPerSecond)
              : formatter.formatSpeed(
                  displayedSpeedMetersPerSecond,
                  locale: locale,
                ),
        ),
        // Always shown (like pace/speed): displays "-" until a reading arrives.
        _StatItem(
          label: l10n.activityStatHeartRate,
          value: formatter.formatHeartRate(heartRateBpm),
        ),
        // Power and cadence are shown only once a reading arrives, so users
        // without those sensors are not shown perpetually empty tiles.
        if (powerWatts != null)
          _StatItem(
            label: l10n.activityStatPower,
            value: formatter.formatPower(powerWatts),
          ),
        if (cadenceRpm != null)
          _StatItem(
            label: l10n.activityStatCadence,
            value: formatter.formatCadence(cadenceRpm),
          ),
      ],
    );
  }

  bool get _shouldShowStats {
    return state.status == ActivityRecordingStatus.recording ||
        state.status == ActivityRecordingStatus.paused ||
        state.status == ActivityRecordingStatus.stopping ||
        state.status == ActivityRecordingStatus.completed;
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 60),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
