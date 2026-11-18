import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:strivara/features/home_widget/home_widget_snapshot.dart';

/// Platform bridge for Android home-screen widgets.
abstract class HomeWidgetPlatform {
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot);

  /// Per-widget configured activity type ids (`appWidgetId` → type id).
  Future<Map<int, int>> readConfiguredTypes();

  Future<void> writeConfiguredType({
    required int widgetId,
    required int activityTypeId,
  });

  /// Syncs the enabled-type catalog JSON for the configure activity.
  Future<void> syncEnabledTypesCatalog(List<Map<String, Object?>> types);

  Stream<Uri> get actionStream;
}

class MethodChannelHomeWidgetPlatform implements HomeWidgetPlatform {
  MethodChannelHomeWidgetPlatform({
    MethodChannel? channel,
    EventChannel? eventChannel,
  }) : _channel = channel ?? const MethodChannel(_channelName),
       _events = eventChannel ?? const EventChannel(_eventName);

  static const String _channelName = 'com.aicon.strivara/home_widget';
  static const String _eventName = 'com.aicon.strivara/home_widget_actions';

  final MethodChannel _channel;
  final EventChannel _events;

  @override
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('updateSnapshot', snapshot.toJson());
  }

  @override
  Future<Map<int, int>> readConfiguredTypes() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const {};
    }
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
      'readConfiguredTypes',
    );
    if (raw == null) return const {};
    return {
      for (final entry in raw.entries)
        if (entry.key != null && entry.value != null)
          int.parse(entry.key.toString()): int.parse(entry.value.toString()),
    };
  }

  @override
  Future<void> writeConfiguredType({
    required int widgetId,
    required int activityTypeId,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('writeConfiguredType', {
      'widgetId': widgetId,
      'activityTypeId': activityTypeId,
    });
  }

  @override
  Future<void> syncEnabledTypesCatalog(List<Map<String, Object?>> types) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('syncEnabledTypesCatalog', {
      'types': types,
    });
  }

  @override
  Stream<Uri> get actionStream {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const Stream<Uri>.empty();
    }
    return _events
        .receiveBroadcastStream()
        .where((event) => event is String)
        .cast<String>()
        .map(Uri.parse);
  }
}

/// No-op implementation for tests / non-Android.
class NoopHomeWidgetPlatform implements HomeWidgetPlatform {
  HomeWidgetSnapshot? lastSnapshot;
  final Map<int, int> configured = {};
  List<Map<String, Object?>> catalog = const [];

  @override
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot) async {
    lastSnapshot = snapshot;
  }

  @override
  Future<Map<int, int>> readConfiguredTypes() async => Map.of(configured);

  @override
  Future<void> writeConfiguredType({
    required int widgetId,
    required int activityTypeId,
  }) async {
    configured[widgetId] = activityTypeId;
  }

  @override
  Future<void> syncEnabledTypesCatalog(List<Map<String, Object?>> types) async {
    catalog = types;
  }

  @override
  Stream<Uri> get actionStream => const Stream<Uri>.empty();
}
