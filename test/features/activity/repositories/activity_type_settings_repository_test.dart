import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:strivara/features/activity/repositories/activity_type_settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_preferences_store.dart';

void main() {
  group('ActivityTypeSettingsRepository', () {
    late ActivityTypeSettingsRepository repository;

    setUp(() {
      repository = ActivityTypeSettingsRepository(
        preferences: FakePreferencesStore(),
      );
    });

    test('defaults to legacy core types in bike-first order', () async {
      final enabled = await repository.enabledOrderedTypes();
      expect(enabled, ActivityType.defaultEnabledTypes);
      expect(enabled.first, ActivityType.ride);
      expect(enabled, isNot(contains(ActivityType.yoga)));
    });

    test('disabling a type removes it from the picker list', () async {
      await repository.setEnabled(ActivityType.run, false);
      final enabled = await repository.enabledOrderedTypes();
      expect(enabled, isNot(contains(ActivityType.run)));
      expect(enabled, contains(ActivityType.ride));
    });

    test('notifies listeners when enablement changes', () async {
      var notified = 0;
      repository.addListener(() => notified++);
      await repository.setEnabled(ActivityType.hike, false);
      expect(notified, greaterThan(0));
    });

    test('persists last selected activity type across reads', () async {
      expect(await repository.lastSelectedType(), isNull);
      await repository.setLastSelectedType(ActivityType.walk);
      expect(await repository.lastSelectedType(), ActivityType.walk);
    });

    test('reorder persists and appends missing catalog ids', () async {
      await repository.setOrder([
        ActivityType.hike,
        ActivityType.run,
        ActivityType.ride,
      ]);
      final order = await repository.orderedTypes();
      expect(order.take(3), [
        ActivityType.hike,
        ActivityType.run,
        ActivityType.ride,
      ]);
      expect(order, hasLength(47));
    });
  });
}
