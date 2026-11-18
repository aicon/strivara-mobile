import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:strivara/core/services/app_preferences_store.dart';
import 'package:strivara/features/activity/models/activity_type.dart';

/// Persists which activity types appear in the picker and in which order.
///
/// Defaults (no prefs yet): only [ActivityType.defaultEnabledTypes] are on,
/// ordered bike → walk → hike → run → other, then the rest of the catalog
/// (disabled) for the settings screen.
///
/// Unknown catalog IDs after an upgrade (not present in stored enabled **or**
/// order lists) default to **enabled** and append at the end of the order.
///
/// Extends [ChangeNotifier] so the map picker can refresh live when settings
/// change (no app restart).
class ActivityTypeSettingsRepository extends ChangeNotifier {
  ActivityTypeSettingsRepository({required this.preferences});

  /// v2: legacy-only defaults (v1 treated null as “all 47 enabled”).
  static const String enabledIdsKey = 'activity_type_enabled_ids_v2';
  static const String orderIdsKey = 'activity_type_order_ids_v2';
  static const String lastSelectedIdKey = 'activity_type_last_selected_id_v1';

  final AppPreferencesStore preferences;

  /// Last type chosen in the recording picker (survives app restarts).
  Future<ActivityType?> lastSelectedType() async {
    final raw = await preferences.read(key: lastSelectedIdKey);
    if (raw == null || raw.isEmpty) return null;
    final id = int.tryParse(raw);
    if (id == null) return null;
    return ActivityType.fromId(id);
  }

  Future<void> setLastSelectedType(ActivityType type) {
    return preferences.write(key: lastSelectedIdKey, value: '${type.id}');
  }

  /// Enabled types in the user's preferred order (picker source of truth).
  Future<List<ActivityType>> enabledOrderedTypes() async {
    final order = await orderedTypes();
    final enabled = await enabledIdSet();
    return [
      for (final type in order)
        if (enabled.contains(type.id)) type,
    ];
  }

  /// Full catalog order after merging stored order with any new types.
  Future<List<ActivityType>> orderedTypes() async {
    final stored = await _readIdList(orderIdsKey);
    return _mergeOrder(stored);
  }

  Future<Set<int>> enabledIdSet() async {
    final storedEnabled = await _readIdList(enabledIdsKey);
    if (storedEnabled == null) {
      return {for (final type in ActivityType.defaultEnabledTypes) type.id};
    }
    final enabled = storedEnabled.toSet();
    final storedOrder = await _readIdList(orderIdsKey);
    final seen = <int>{
      ...storedEnabled,
      ...?storedOrder,
    };
    // Only resurrect IDs the user has never persisted (new catalog entries).
    for (final type in ActivityType.values) {
      if (!seen.contains(type.id)) {
        enabled.add(type.id);
      }
    }
    return enabled;
  }

  Future<bool> isEnabled(ActivityType type) async {
    final enabled = await enabledIdSet();
    return enabled.contains(type.id);
  }

  Future<void> setEnabled(ActivityType type, bool enabled) async {
    final current = await enabledIdSet();
    if (enabled) {
      current.add(type.id);
    } else {
      current.remove(type.id);
    }
    final sorted = current.toList()..sort();
    await preferences.write(key: enabledIdsKey, value: jsonEncode(sorted));
    // Seed a full order snapshot so later catalog IDs can be detected as "new"
    // rather than "disabled".
    if (await _readIdList(orderIdsKey) == null) {
      await setOrder(ActivityType.defaultOrder);
      return;
    }
    notifyListeners();
  }

  Future<void> setOrder(List<ActivityType> order) async {
    final ids = <int>[for (final type in order) type.id];
    for (final type in ActivityType.values) {
      if (!ids.contains(type.id)) {
        ids.add(type.id);
      }
    }
    await preferences.write(key: orderIdsKey, value: jsonEncode(ids));
    notifyListeners();
  }

  Future<List<int>?> _readIdList(String key) async {
    final raw = await preferences.read(key: key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      return [
        for (final entry in decoded)
          if (entry is int)
            entry
          else if (entry is num)
            entry.toInt()
          else if (entry is String)
            int.tryParse(entry),
      ].whereType<int>().toList();
    } catch (_) {
      return null;
    }
  }

  List<ActivityType> _mergeOrder(List<int>? stored) {
    if (stored == null || stored.isEmpty) {
      return ActivityType.defaultOrder;
    }
    final seen = <int>{};
    final result = <ActivityType>[];
    for (final id in stored) {
      final type = ActivityType.fromId(id);
      if (type != null && seen.add(id)) {
        result.add(type);
      }
    }
    for (final type in ActivityType.values) {
      if (seen.add(type.id)) {
        result.add(type);
      }
    }
    return result;
  }
}
