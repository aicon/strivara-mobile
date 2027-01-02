import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/health/services/health_connect_write_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(HealthConnectWriteClient.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('HealthConnectWriteClient.writeExerciseSessionDetailed', () {
    test('serializes all arguments and returns sessionUuid on success', () async {
      MethodCall? capturedCall;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            capturedCall = call;
            return 'hc-uuid-123';
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final start = DateTime.utc(2026, 7, 1, 8, 0);
      final end = DateTime.utc(2026, 7, 1, 9, 0);
      final routePoints = <Map<String, Object?>>[
        {
          'timeMs': start.millisecondsSinceEpoch + 1000,
          'latitude': 47.4979,
          'longitude': 19.0402,
          'altitudeMeters': 102.5,
        },
      ];
      final hrSamples = <Map<String, Object?>>[
        {'timeMs': start.millisecondsSinceEpoch + 1000, 'beatsPerMinute': 142},
      ];
      final speedSamples = <Map<String, Object?>>[
        {'timeMs': start.millisecondsSinceEpoch + 1000, 'metersPerSecond': 3.5},
      ];

      final result = await client.writeExerciseSessionDetailed(
        exerciseType: 'RUNNING',
        start: start,
        end: end,
        title: 'Morning Run',
        clientRecordId: 'local-42',
        clientRecordVersion: 3,
        totalDistanceMeters: 5123.45,
        totalEnergyKilocalories: 410.2,
        activeEnergyKilocalories: 345.8,
        stepsCount: 6200,
        startZoneOffsetSeconds: 7200,
        endZoneOffsetSeconds: 7200,
        routePoints: routePoints,
        heartRateSamples: hrSamples,
        speedSamples: speedSamples,
        activelyRecorded: true,
      );

      expect(result.isSuccess, isTrue);
      expect(result.sessionUuid, 'hc-uuid-123');
      expect(result.errorCode, isNull);

      expect(capturedCall?.method, HealthConnectWriteClient.writeExerciseSessionMethod);
      final args = Map<String, Object?>.from(capturedCall!.arguments as Map);
      expect(args['exerciseType'], 'RUNNING');
      expect(args['startTimeMs'], start.millisecondsSinceEpoch);
      expect(args['endTimeMs'], end.millisecondsSinceEpoch);
      expect(args['title'], 'Morning Run');
      expect(args['clientRecordId'], 'local-42');
      expect(args['clientRecordVersion'], 3);
      expect(args['totalDistanceMeters'], 5123.45);
      expect(args['totalEnergyKilocalories'], 410.2);
      expect(args['activeEnergyKilocalories'], 345.8);
      expect(args['stepsCount'], 6200);
      expect(args['startZoneOffsetSeconds'], 7200);
      expect(args['endZoneOffsetSeconds'], 7200);
      expect(args['activelyRecorded'], true);
      expect(args['routePoints'], routePoints);
      expect(args['heartRateSamples'], hrSamples);
      expect(args['speedSamples'], speedSamples);
    });

    test('omits empty sample lists from payload', () async {
      Map<String, Object?>? capturedArgs;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            capturedArgs = Map<String, Object?>.from(call.arguments as Map);
            return 'hc-uuid-empty-lists';
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final result = await client.writeExerciseSessionDetailed(
        exerciseType: 'WALKING',
        start: DateTime.utc(2026, 7, 1, 8, 0),
        end: DateTime.utc(2026, 7, 1, 8, 30),
      );

      expect(result.isSuccess, isTrue);
      expect(capturedArgs!.containsKey('routePoints'), isFalse);
      expect(capturedArgs!.containsKey('heartRateSamples'), isFalse);
      expect(capturedArgs!.containsKey('speedSamples'), isFalse);
    });

    test('maps PlatformException to structured errorCode and errorMessage', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(
              code: 'PERMISSION_DENIED',
              message: 'Missing WRITE_EXERCISE',
            );
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final result = await client.writeExerciseSessionDetailed(
        exerciseType: 'RUNNING',
        start: DateTime.utc(2026, 7, 1, 8, 0),
        end: DateTime.utc(2026, 7, 1, 9, 0),
      );

      expect(result.isSuccess, isFalse);
      expect(result.sessionUuid, isNull);
      expect(result.errorCode, 'PERMISSION_DENIED');
      expect(result.errorMessage, 'Missing WRITE_EXERCISE');
    });

    test('maps MissingPluginException and empty string response to error codes', () async {
      // No handler registered -> MissingPluginException
      final client = HealthConnectWriteClient(methodChannel: channel);
      final missing = await client.writeExerciseSessionDetailed(
        exerciseType: 'RUNNING',
        start: DateTime.utc(2026, 7, 1, 8, 0),
        end: DateTime.utc(2026, 7, 1, 9, 0),
      );
      expect(missing.isSuccess, isFalse);
      expect(missing.errorCode, HealthConnectWriteClient.missingPluginErrorCode);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => '');
      final empty = await client.writeExerciseSessionDetailed(
        exerciseType: 'RUNNING',
        start: DateTime.utc(2026, 7, 1, 8, 0),
        end: DateTime.utc(2026, 7, 1, 9, 0),
      );
      expect(empty.isSuccess, isFalse);
      expect(empty.errorCode, HealthConnectWriteClient.emptyResultErrorCode);
    });
  });

  group('HealthConnectWriteClient.writeExerciseSession (backwards compatible)', () {
    test('accepts int distance/calories and returns uuid on success', () async {
      Map<String, Object?>? capturedArgs;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            capturedArgs = Map<String, Object?>.from(call.arguments as Map);
            return 'legacy-uuid';
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final uuid = await client.writeExerciseSession(
        exerciseType: 'BIKING',
        start: DateTime.utc(2026, 7, 1, 10, 0),
        end: DateTime.utc(2026, 7, 1, 11, 0),
        title: 'Ride',
        clientRecordId: 'ride-1',
        totalDistanceMeters: 15000,
        totalEnergyKilocalories: 500,
      );

      expect(uuid, 'legacy-uuid');
      expect(capturedArgs!['totalDistanceMeters'], 15000.0);
      expect(capturedArgs!['totalEnergyKilocalories'], 500.0);
    });

    test('soft-fails and returns null on PlatformException', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'HC_UNAVAILABLE', message: 'No HC');
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final uuid = await client.writeExerciseSession(
        exerciseType: 'RUNNING',
        start: DateTime.utc(2026, 7, 1, 10, 0),
        end: DateTime.utc(2026, 7, 1, 11, 0),
      );

      expect(uuid, isNull);
    });
  });

  group('HealthConnectWriteClient.readOwnSessionProvenance', () {
    test('returns provenance map on success and null on PlatformException', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            return <Object?, Object?>{
              'packageName': 'com.aicon.strivara',
              'recordingMethod': 1,
              'hasRoute': true,
            };
          });

      final client = HealthConnectWriteClient(methodChannel: channel);
      final provenance = await client.readOwnSessionProvenance(lookbackHours: 12);
      expect(provenance, {
        'packageName': 'com.aicon.strivara',
        'recordingMethod': 1,
        'hasRoute': true,
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'HC_UNAVAILABLE');
          });
      expect(await client.readOwnSessionProvenance(), isNull);
    });
  });
}
