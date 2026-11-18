import 'dart:ui';

import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/services/activity_title_formatter.dart';
import 'package:strivara/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final formatter = const ActivityTitleFormatter();
  final l10n = lookupAppLocalizations(const Locale('en'));

  group('ActivityTitleFormatter.bandForHour', () {
    test('matches FitBridge / Dreeve bands', () {
      expect(
        ActivityTitleFormatter.bandForHour(5),
        ActivityTimeOfDayBand.morning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(11),
        ActivityTimeOfDayBand.morning,
      );
      expect(
        ActivityTitleFormatter.bandForHour(12),
        ActivityTimeOfDayBand.afternoon,
      );
      expect(
        ActivityTitleFormatter.bandForHour(16),
        ActivityTimeOfDayBand.afternoon,
      );
      expect(
        ActivityTitleFormatter.bandForHour(17),
        ActivityTimeOfDayBand.evening,
      );
      expect(
        ActivityTitleFormatter.bandForHour(20),
        ActivityTimeOfDayBand.evening,
      );
      expect(
        ActivityTitleFormatter.bandForHour(21),
        ActivityTimeOfDayBand.night,
      );
      expect(
        ActivityTitleFormatter.bandForHour(4),
        ActivityTimeOfDayBand.night,
      );
    });
  });

  group('ActivityTitleFormatter.format', () {
    test('builds period + localized type in English', () {
      // 14:00 UTC — afternoon in most positive/zero offsets; pin via local
      // by using a DateTime already in local terms through DateTime construction.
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
  });
}
