import 'dart:ui';

import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_title_formatter.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final formatter = const ActivityTitleFormatter();
  final l10n = lookupAppLocalizations(const Locale('en'));

  group('ActivityTitleFormatter.bandForHour', () {
    test('matches Google Fit journal bands', () {
      expect(
        ActivityTitleFormatter.bandForHour(4),
        ActivityTimeOfDayBand.earlyMorning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(6),
        ActivityTimeOfDayBand.earlyMorning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(7),
        ActivityTimeOfDayBand.morning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(8),
        ActivityTimeOfDayBand.morning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(9),
        ActivityTimeOfDayBand.lateMorning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(11),
        ActivityTimeOfDayBand.lateMorning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(12),
        ActivityTimeOfDayBand.afternoon,
      );
      expect(
        ActivityTitleFormatter.bandForHour(17),
        ActivityTimeOfDayBand.afternoon,
      );
      expect(
        ActivityTitleFormatter.bandForHour(18),
        ActivityTimeOfDayBand.evening,
      );
      expect(
        ActivityTitleFormatter.bandForHour(21),
        ActivityTimeOfDayBand.evening,
      );
      expect(
        ActivityTitleFormatter.bandForHour(22),
        ActivityTimeOfDayBand.night,
      );
      expect(
        ActivityTitleFormatter.bandForHour(3),
        ActivityTimeOfDayBand.night,
      );
    });
  });

  group('ActivityTitleFormatter.format', () {
    test('builds period + localized type in English', () {
      final started = DateTime(2026, 11, 17, 14, 30);
      final title = formatter.format(
        l10n: l10n,
        type: ActivityType.walk,
        startedAt: started,
      );
      expect(title, 'Afternoon Walk');
    });

    test('builds Hungarian title with app locale', () {
      final hu = lookupAppLocalizations(const Locale('hu'));
      final started = DateTime(2026, 11, 17, 14, 30);
      final title = formatter.format(
        l10n: hu,
        type: ActivityType.walk,
        startedAt: started,
      );
      expect(title, 'Délutáni Séta');
    });

    test('uses early-morning and late-morning Hungarian prefixes', () {
      final hu = lookupAppLocalizations(const Locale('hu'));
      expect(
        formatter.format(
          l10n: hu,
          type: ActivityType.walk,
          startedAt: DateTime(2026, 11, 17, 6, 30),
        ),
        'Kora reggeli Séta',
      );
      expect(
        formatter.format(
          l10n: hu,
          type: ActivityType.walk,
          startedAt: DateTime(2026, 11, 17, 10, 0),
        ),
        'Délelőtti Séta',
      );
    });

    test('prefers custom title when provided', () {
      final title = formatter.format(
        l10n: l10n,
        type: ActivityType.walk,
        startedAt: DateTime(2026, 11, 17, 14, 30),
        customTitle: '  Saját edzés  ',
      );
      expect(title, 'Saját edzés');
    });
  });
}
