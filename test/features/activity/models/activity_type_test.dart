import 'package:strivara/features/activity/models/activity_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivityType', () {
    test('catalog has ids 1 through 47', () {
      expect(ActivityType.values, hasLength(47));
      expect(
        {for (final type in ActivityType.values) type.id},
        {for (var id = 1; id <= 47; id++) id},
      );
    });

    test('legacy api strings still parse', () {
      expect(ActivityType.fromApiValue('run'), ActivityType.run);
      expect(ActivityType.fromApiValue('ride'), ActivityType.ride);
      expect(ActivityType.fromApiValue('walk'), ActivityType.walk);
      expect(ActivityType.fromApiValue('hike'), ActivityType.hike);
      expect(ActivityType.fromApiValue('other'), ActivityType.other);
    });

    test('numeric storage values parse', () {
      expect(ActivityType.fromApiValue('1'), ActivityType.run);
      expect(ActivityType.fromApiValue('4'), ActivityType.ride);
      expect(ActivityType.fromApiValue('10'), ActivityType.other);
      expect(ActivityType.fromApiValue('47'), ActivityType.jumpRope);
    });

    test('legacy core ids match server mapping', () {
      expect(ActivityType.run.id, 1);
      expect(ActivityType.ride.id, 4);
      expect(ActivityType.walk.id, 11);
      expect(ActivityType.hike.id, 12);
      expect(ActivityType.other.id, 10);
    });
  });
}
