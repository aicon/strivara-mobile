/// Channel names shared with Android [SensorBleChannel] (presence FGS).
class NativeSensorChannelContract {
  const NativeSensorChannelContract._();

  static const String methodChannelName = 'strivara/sensor_ble/methods';
  static const String eventChannelName = 'strivara/sensor_ble/events';

  static const String showPresence = 'showPresence';
  static const String updateValue = 'updateValue';
  static const String hidePresence = 'hidePresence';
  static const String hideAll = 'hideAll';
  static const String getFresh = 'getFresh';
}
