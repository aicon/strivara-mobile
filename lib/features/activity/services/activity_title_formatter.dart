import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/widgets/activity_type_label.dart';
import 'package:strivara/l10n/app_localizations.dart';

/// Time-of-day bands for activity titles (Google Fit journal style).
///
/// Local hour bands:
/// - early morning 04–07, morning 07–09, late morning 09–12,
/// - afternoon 12–18, evening 18–22, night 22–04.
enum ActivityTimeOfDayBand {
  earlyMorning,
  morning,
  lateMorning,
  afternoon,
  evening,
  night,
}

/// Builds Strivara activity display titles: `{period} {localizedType}`.
///
/// Same structure as Google Fit's own journal names (e.g. "Délutáni séta" /
/// "Afternoon Walk"). The period and type words follow the app UI language.
class ActivityTitleFormatter {
  const ActivityTitleFormatter();

  /// Resolves the band for a **local** clock hour (0–23).
  static ActivityTimeOfDayBand bandForHour(int hour) {
    if (hour >= 4 && hour < 7) {
      return ActivityTimeOfDayBand.earlyMorning;
    }
    if (hour >= 7 && hour < 9) {
      return ActivityTimeOfDayBand.morning;
    }
    if (hour >= 9 && hour < 12) {
      return ActivityTimeOfDayBand.lateMorning;
    }
    if (hour >= 12 && hour < 18) {
      return ActivityTimeOfDayBand.afternoon;
    }
    if (hour >= 18 && hour < 22) {
      return ActivityTimeOfDayBand.evening;
    }
    return ActivityTimeOfDayBand.night;
  }

  /// Formats a title using [startedAt] in the device local timezone.
  ///
  /// When [customTitle] is non-empty after trim, that value is returned as-is
  /// (user-provided workout name).
  String format({
    required AppLocalizations l10n,
    required ActivityType type,
    required DateTime startedAt,
    String? customTitle,
  }) {
    final override = customTitle?.trim();
    if (override != null && override.isNotEmpty) {
      return override;
    }
    final local = startedAt.toLocal();
    final period = _periodLabel(l10n, bandForHour(local.hour));
    final sport = type.localizedLabel(l10n);
    return '$period $sport';
  }

  String _periodLabel(AppLocalizations l10n, ActivityTimeOfDayBand band) {
    return switch (band) {
      ActivityTimeOfDayBand.earlyMorning =>
        l10n.activityTitlePeriodEarlyMorning,
      ActivityTimeOfDayBand.morning => l10n.activityTitlePeriodMorning,
      ActivityTimeOfDayBand.lateMorning => l10n.activityTitlePeriodLateMorning,
      ActivityTimeOfDayBand.afternoon => l10n.activityTitlePeriodAfternoon,
      ActivityTimeOfDayBand.evening => l10n.activityTitlePeriodEvening,
      ActivityTimeOfDayBand.night => l10n.activityTitlePeriodNight,
    };
  }
}
