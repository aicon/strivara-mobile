import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/widgets/activity_type_label.dart';
import 'package:strivara/l10n/app_localizations.dart';

/// Time-of-day bands for activity titles (FitBridge / Dreeve parity).
///
/// Local hour: morning 5–11, afternoon 12–16, evening 17–20, else night.
enum ActivityTimeOfDayBand { morning, afternoon, evening, night }

/// Builds Strivara activity display titles: `{period} {localizedType}`.
///
/// Same structure as the Google Health bridge (`Afternoon Walk`), but the
/// period and type words come from the app UI language.
class ActivityTitleFormatter {
  const ActivityTitleFormatter();

  /// Resolves the band for a **local** clock hour (0–23).
  static ActivityTimeOfDayBand bandForHour(int hour) {
    if (hour >= 5 && hour < 12) {
      return ActivityTimeOfDayBand.morning;
    }
    if (hour >= 12 && hour < 17) {
      return ActivityTimeOfDayBand.afternoon;
    }
    if (hour >= 17 && hour < 21) {
      return ActivityTimeOfDayBand.evening;
    }
    return ActivityTimeOfDayBand.night;
  }

  /// Formats a title using [startedAt] in the device local timezone.
  String format({
    required AppLocalizations l10n,
    required ActivityType type,
    required DateTime startedAt,
  }) {
    final local = startedAt.toLocal();
    final period = _periodLabel(l10n, bandForHour(local.hour));
    final sport = type.localizedLabel(l10n);
    return '$period $sport';
  }

  String _periodLabel(AppLocalizations l10n, ActivityTimeOfDayBand band) {
    return switch (band) {
      ActivityTimeOfDayBand.morning => l10n.activityTitlePeriodMorning,
      ActivityTimeOfDayBand.afternoon => l10n.activityTitlePeriodAfternoon,
      ActivityTimeOfDayBand.evening => l10n.activityTitlePeriodEvening,
      ActivityTimeOfDayBand.night => l10n.activityTitlePeriodNight,
    };
  }
}
