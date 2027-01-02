import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strivara/features/health/services/health_settings_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(HealthSettingsClient.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('HealthSettingsClient.getGrantedPermissions', () {
    test('returns null on iOS without invoking the native channel', () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            invoked = true;
            return <String>['android.permission.health.READ_EXERCISE'];
          });

      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.iOS,
      );

      expect(await client.getGrantedPermissions(), isNull);
      expect(invoked, isFalse);
    });

    test('returns granted permissions set on Android', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, HealthSettingsClient.getGrantedPermissionsMethod);
            return <Object?>[
              'android.permission.health.READ_EXERCISE',
              'android.permission.health.WRITE_EXERCISE',
              42,
              null,
            ];
          });

      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(
        await client.getGrantedPermissions(),
        equals({
          'android.permission.health.READ_EXERCISE',
          'android.permission.health.WRITE_EXERCISE',
        }),
      );
    });

    test('returns empty set when Android reports zero granted permissions', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => <String>[]);

      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(await client.getGrantedPermissions(), equals(<String>{}));
    });

    test('returns null when native channel returns null', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => null);

      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(await client.getGrantedPermissions(), isNull);
    });

    test('returns null on MissingPluginException', () async {
      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(await client.getGrantedPermissions(), isNull);
    });

    test('returns null on PlatformException', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            throw PlatformException(code: 'ERR', message: 'boom');
          });

      final client = HealthSettingsClient(
        methodChannel: channel,
        targetPlatform: () => TargetPlatform.android,
      );

      expect(await client.getGrantedPermissions(), isNull);
    });
  });
}
