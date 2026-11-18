import 'package:strivara/core/constants/map_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default map center is Budapest 0 km stone', () {
    expect(MapConstants.defaultLatitude, closeTo(47.4979, 0.0001));
    expect(MapConstants.defaultLongitude, closeTo(19.0402, 0.0001));
  });
}
