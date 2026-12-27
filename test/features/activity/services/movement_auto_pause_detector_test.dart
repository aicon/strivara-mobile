import 'dart:convert';
import 'dart:io';

import 'package:strivara/features/activity/models/recorded_activity_point.dart';
import 'package:strivara/features/activity/services/movement_auto_pause_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MovementAutoPauseDetector', () {
    final base = DateTime.utc(2026, 6, 3, 9);

    RecordedActivityPoint point({
      double latitude = 38.7,
      double longitude = -9.1,
      int second = 0,
      double? speed,
      double? accuracy = 5,
    }) {
      return RecordedActivityPoint(
        timestamp: base.add(Duration(seconds: second)),
        latitude: latitude,
        longitude: longitude,
        segmentIndex: 0,
        speedMetersPerSecond: speed,
        horizontalAccuracyMeters: accuracy,
      );
    }

    group('onActivePoint (auto-pause)', () {
      test('disabled config never auto-pauses', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: false,
            pauseDelay: Duration(seconds: 1),
          ),
        )..reset(movementAt: base);

        for (var second = 0; second <= 10; second++) {
          final transition = detector.onActivePoint(
            point(second: second, speed: 0),
          );
          expect(transition, MovementAutoPauseTransition.none);
        }
      });

      test('auto-pauses once stillness persists for the configured delay', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
          ),
        )..reset(movementAt: base);

        expect(
          detector.onActivePoint(point(second: 1, speed: 0)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onActivePoint(point(second: 4, speed: 0)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onActivePoint(point(second: 5, speed: 0)),
          MovementAutoPauseTransition.autoPause,
        );
      });

      test('reported speed above the threshold resets the stillness timer', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
          ),
        )..reset(movementAt: base);

        detector.onActivePoint(point(second: 3, speed: 0));
        detector.onActivePoint(point(second: 4, speed: 2));
        expect(
          detector.onActivePoint(point(second: 8, speed: 0)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onActivePoint(point(second: 9, speed: 0)),
          MovementAutoPauseTransition.autoPause,
        );
      });

      test('unreliable accuracy is never counted as movement', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
            maxAccuracyMeters: 30,
          ),
        )..reset(movementAt: base);

        // A fast-looking but inaccurate fix must not reset the stillness timer.
        detector.onActivePoint(point(second: 1, speed: 10, accuracy: 500));
        expect(
          detector.onActivePoint(point(second: 5, speed: 0)),
          MovementAutoPauseTransition.autoPause,
        );
      });

      test('sustained moderate-poor accuracy does not falsely auto-pause', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
            maxAccuracyMeters: 30,
          ),
        )..reset(movementAt: base);

        expect(
          detector.onActivePoint(point(second: 6, speed: 0, accuracy: 45)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onActivePoint(point(second: 10, speed: 2.5, accuracy: 45)),
          MovementAutoPauseTransition.none,
        );
      });

      test('negative accuracy is rejected as unreliable', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
            maxAccuracyMeters: 30,
            consecutiveMovingSamplesToResume: 1,
          ),
        )..reset(movementAt: base);

        expect(
          detector.onActivePoint(point(second: 6, speed: 0, accuracy: -1)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onAutoPausedPoint(point(second: 7, speed: 5, accuracy: -1)),
          MovementAutoPauseTransition.none,
        );
      });

      test(
        'displacement-derived speed is used when reported speed is absent',
        () {
          final detector = MovementAutoPauseDetector(
            config: const MovementAutoPauseConfig(
              enabled: true,
              pauseDelay: Duration(seconds: 5),
              movingSpeedThresholdMetersPerSecond: 0.6,
            ),
          )..reset(movementAt: base);

          // ~0.0002 degrees of latitude is roughly 22 meters; moving that far
          // in one second is above the 0.6 m/s threshold and combined 10 m
          // uncertainty while staying under the 50 m/s cap, so the timer
          // resets.
          detector.onActivePoint(point(second: 0, latitude: 38.7));
          expect(
            detector.onActivePoint(point(second: 1, latitude: 38.7002)),
            MovementAutoPauseTransition.none,
          );
          // Stationary (displacement ~0) fixes after that must wait until
          // t=6 to reach the 5-second delay.
          detector.onActivePoint(point(second: 2, latitude: 38.7002));
          expect(
            detector.onActivePoint(point(second: 5, latitude: 38.7002)),
            MovementAutoPauseTransition.none,
          );
          expect(
            detector.onActivePoint(point(second: 6, latitude: 38.7002)),
            MovementAutoPauseTransition.autoPause,
          );
        },
      );

      test('speedless jumps above 50 m/s do not reset the stillness timer', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
          ),
        )..reset(movementAt: base);

        // ~0.001 degrees of latitude is ~111 m in 1 s (~111 m/s > 50 m/s).
        detector.onActivePoint(point(second: 0, latitude: 38.7));
        expect(
          detector.onActivePoint(point(second: 1, latitude: 38.701)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onActivePoint(point(second: 5, latitude: 38.701)),
          MovementAutoPauseTransition.autoPause,
        );
      });

      test('speedless jitter within the accuracy radius is not movement', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            pauseDelay: Duration(seconds: 5),
          ),
        )..reset(movementAt: base);

        // ~0.00003 degrees of latitude is ~3 meters: a derived ~3 m/s, but well
        // inside the combined 5 m + 5 m accuracy radius, so it is GPS jitter.
        detector.onActivePoint(point(second: 0, latitude: 38.7));
        detector.onActivePoint(point(second: 1, latitude: 38.70003));
        detector.onActivePoint(point(second: 2, latitude: 38.7));
        expect(
          detector.onActivePoint(point(second: 5, latitude: 38.70003)),
          MovementAutoPauseTransition.autoPause,
        );
      });
    });

    group('onAutoPausedPoint (auto-resume)', () {
      test('auto-resumes only after enough consecutive moving samples', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            consecutiveMovingSamplesToResume: 3,
          ),
        )..reset(movementAt: base);

        expect(
          detector.onAutoPausedPoint(point(second: 1, speed: 2)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onAutoPausedPoint(point(second: 2, speed: 2)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onAutoPausedPoint(point(second: 3, speed: 2)),
          MovementAutoPauseTransition.autoResume,
        );
      });

      test('a single still sample resets the consecutive-moving counter', () {
        final detector = MovementAutoPauseDetector(
          config: const MovementAutoPauseConfig(
            enabled: true,
            consecutiveMovingSamplesToResume: 3,
          ),
        )..reset(movementAt: base);

        detector.onAutoPausedPoint(point(second: 1, speed: 2));
        detector.onAutoPausedPoint(point(second: 2, speed: 2));
        // Movement noise briefly drops out; hysteresis must not resume yet.
        detector.onAutoPausedPoint(point(second: 3, speed: 0));
        expect(
          detector.onAutoPausedPoint(point(second: 4, speed: 2)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onAutoPausedPoint(point(second: 5, speed: 2)),
          MovementAutoPauseTransition.none,
        );
        expect(
          detector.onAutoPausedPoint(point(second: 6, speed: 2)),
          MovementAutoPauseTransition.autoResume,
        );
      });

      test(
        'consecutive speedless multipath jumps above 50 m/s never auto-resume',
        () {
          final detector = MovementAutoPauseDetector(
            config: const MovementAutoPauseConfig(
              enabled: true,
              consecutiveMovingSamplesToResume: 3,
            ),
          )..reset(movementAt: base);

          for (var step = 0; step <= 3; step++) {
            expect(
              detector.onAutoPausedPoint(
                point(second: step, latitude: 38.7 + step * 0.01),
              ),
              MovementAutoPauseTransition.none,
            );
          }
          expect(detector.consecutiveMovingSamples, 0);
        },
      );
    });

    test('reset clears stillness and consecutive-movement history', () {
      final detector = MovementAutoPauseDetector(
        config: const MovementAutoPauseConfig(
          enabled: true,
          pauseDelay: Duration(seconds: 1),
        ),
      )..reset(movementAt: base);
      detector.onActivePoint(point(second: 5, speed: 0));

      // A manual pause/resume resets tracking; the next active point must not
      // immediately auto-pause using stale history.
      detector.reset(movementAt: base.add(const Duration(seconds: 100)));
      expect(
        detector.onActivePoint(point(second: 100, speed: 0)),
        MovementAutoPauseTransition.none,
      );
    });

    // The same vectors run against the Kotlin and Swift detectors, keeping the
    // three implementations in sync.
    group('shared vectors', () {
      final file = File('test/fixtures/movement_auto_pause_vectors.json');
      final json = jsonDecode(file.readAsStringSync());
      final cases = (json as Map<String, dynamic>)['cases'] as List<dynamic>;
      const resumeKey = 'consecutiveMovingSamplesToResume';
      for (final testCase in cases) {
        final spec = testCase as Map<String, dynamic>;
        test(spec['name'] as String, () {
          final config = spec['config'] as Map<String, dynamic>;
          final delay = config['pauseDelaySeconds'] as int;
          final resumeAfter = (config[resumeKey] as int?) ?? 3;
          final detector = MovementAutoPauseDetector(
            config: MovementAutoPauseConfig(
              enabled: config['enabled'] as bool,
              pauseDelay: Duration(seconds: delay),
              consecutiveMovingSamplesToResume: resumeAfter,
            ),
          )..reset(movementAt: base);
          for (final raw in spec['steps'] as List<dynamic>) {
            final step = raw as Map<String, dynamic>;
            final sample = RecordedActivityPoint(
              timestamp: base.add(Duration(seconds: step['t'] as int)),
              latitude: (step['lat'] as num?)?.toDouble() ?? 38.7,
              longitude: (step['lon'] as num?)?.toDouble() ?? -9.1,
              segmentIndex: 0,
              speedMetersPerSecond: (step['speed'] as num?)?.toDouble(),
              horizontalAccuracyMeters:
                  (step['accuracy'] as num?)?.toDouble() ?? 5,
            );
            final actual = step['mode'] == 'paused'
                ? detector.onAutoPausedPoint(sample)
                : detector.onActivePoint(sample);
            expect(actual.name, step['expect'], reason: 't=${step['t']}');
          }
        });
      }
    });
  });
}
