import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/core/models/auth_session.dart';
import 'package:strivara/features/activity/services/activity_recording_metrics.dart';
import 'package:strivara/features/health/services/health_body_metrics_cache.dart';

void main() {
  const profileA = ConnectionProfile(
    id: 'profile-a',
    origin: 'https://a.example.test',
    kind: ConnectionKind.selfHosted,
  );
  const profileB = ConnectionProfile(
    id: 'profile-b',
    origin: 'https://b.example.test',
    kind: ConnectionKind.managed,
  );

  group('HealthBodyMetricsCache', () {
    test('returns cached metrics within TTL without re-invoking loader', () async {
      var now = DateTime.utc(2026, 7, 1, 9, 0);
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        now: () => now,
        ttl: const Duration(minutes: 30),
        loader: (profile) async {
          loadCount++;
          return const ActivityBodyMetrics(
            weightKg: 74,
            ageYears: 34,
            heightCm: 180,
            gender: 'male',
          );
        },
      );

      final first = await cache.resolve(profileA);
      now = now.add(const Duration(minutes: 15));
      final second = await cache.resolve(profileA);

      expect(loadCount, 1);
      expect(first.weightKg, 74);
      expect(second.weightKg, 74);
    });

    test('reloads metrics after TTL expires', () async {
      var now = DateTime.utc(2026, 7, 1, 9, 0);
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        now: () => now,
        ttl: const Duration(minutes: 30),
        loader: (profile) async {
          loadCount++;
          return ActivityBodyMetrics(weightKg: 70.0 + loadCount);
        },
      );

      final first = await cache.resolve(profileA);
      now = now.add(const Duration(minutes: 30));
      final second = await cache.resolve(profileA);

      expect(loadCount, 2);
      expect(first.weightKg, 71);
      expect(second.weightKg, 72);
    });

    test('isolates cached metrics across profile switches', () async {
      final now = DateTime.utc(2026, 7, 1, 9, 0);
      final loadsByProfile = <String, int>{};
      final cache = HealthBodyMetricsCache(
        now: () => now,
        ttl: const Duration(minutes: 30),
        loader: (profile) async {
          loadsByProfile[profile.id] = (loadsByProfile[profile.id] ?? 0) + 1;
          return profile.id == profileA.id
              ? const ActivityBodyMetrics(weightKg: 78, gender: 'male')
              : const ActivityBodyMetrics(weightKg: 59, gender: 'female');
        },
      );

      final a1 = await cache.resolve(profileA);
      final b1 = await cache.resolve(profileB);
      final a2 = await cache.resolve(profileA);
      final b2 = await cache.resolve(profileB);

      expect(loadsByProfile, {profileA.id: 1, profileB.id: 1});
      expect(a1.weightKg, 78);
      expect(a2.weightKg, 78);
      expect(b1.weightKg, 59);
      expect(b2.weightKg, 59);
    });

    test('returns empty metrics without calling loader when profile is null', () async {
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        loader: (_) async {
          loadCount++;
          return const ActivityBodyMetrics(weightKg: 80);
        },
      );

      final result = await cache.resolve(null);

      expect(loadCount, 0);
      expect(result.weightKg, isNull);
    });

    test('deduplicates concurrent in-flight loads for the same profile', () async {
      final completer = Completer<ActivityBodyMetrics>();
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        loader: (_) {
          loadCount++;
          return completer.future;
        },
      );

      final first = cache.resolve(profileA);
      final second = cache.resolve(profileA);
      completer.complete(const ActivityBodyMetrics(weightKg: 72));
      final results = await Future.wait([first, second]);

      expect(loadCount, 1);
      expect(results[0].weightKg, 72);
      expect(results[1].weightKg, 72);
    });

    test('clears in-flight entry after loader error so next call retries', () async {
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        loader: (_) async {
          loadCount++;
          if (loadCount == 1) {
            throw StateError('transient failure');
          }
          return const ActivityBodyMetrics(weightKg: 76);
        },
      );

      await expectLater(cache.resolve(profileA), throwsStateError);
      final recovered = await cache.resolve(profileA);

      expect(loadCount, 2);
      expect(recovered.weightKg, 76);
    });

    test('does not cache completely empty ActivityBodyMetrics for TTL', () async {
      var now = DateTime.utc(2026, 7, 1, 9, 0);
      var loadCount = 0;
      final cache = HealthBodyMetricsCache(
        now: () => now,
        ttl: const Duration(minutes: 30),
        loader: (_) async {
          loadCount++;
          if (loadCount == 1) {
            return const ActivityBodyMetrics();
          }
          return const ActivityBodyMetrics(weightKg: 73);
        },
      );

      final first = await cache.resolve(profileA);
      now = now.add(const Duration(seconds: 5));
      final second = await cache.resolve(profileA);

      expect(first.weightKg, isNull);
      expect(loadCount, 2);
      expect(second.weightKg, 73);
    });
  });
}
