import 'package:strivara/features/sensors/services/universal_ble_sensor_connection_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const hr = ['180D'];

  test('keeps Polar-style named advertisers without 180D in ADV', () {
    expect(
      UniversalBleSensorConnectionAdapter.isScanCandidate(
        advertisedServices: const [],
        name: 'Polar A370 1A1C0B2D',
        profileServiceUuids: hr,
      ),
      isTrue,
    );
  });

  test('keeps unnamed advertisers that include the profile service', () {
    expect(
      UniversalBleSensorConnectionAdapter.isScanCandidate(
        advertisedServices: const [
          '0000180d-0000-1000-8000-00805f9b34fb',
        ],
        name: null,
        profileServiceUuids: hr,
      ),
      isTrue,
    );
  });

  test('drops unnamed advertisers without a matching service', () {
    expect(
      UniversalBleSensorConnectionAdapter.isScanCandidate(
        advertisedServices: const [],
        name: '   ',
        profileServiceUuids: hr,
      ),
      isFalse,
    );
  });
}
