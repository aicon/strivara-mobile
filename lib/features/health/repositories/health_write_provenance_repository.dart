import 'package:strivara/core/services/app_preferences_store.dart';

/// Remembers which local recordings were already written to the health
/// platform so a repeated stop / recovery finalize does not insert duplicates.
class HealthWriteProvenanceRepository {
  const HealthWriteProvenanceRepository({required AppPreferencesStore preferences})
    : _preferences = preferences;

  static const String _keyPrefix = 'health_write_uuid_';
  static const String _uuidKeyPrefix = 'health_write_platform_uuid_';
  static const String _legacyBackfillDoneKey =
      'health_write_platform_uuid_backfill_v1';

  final AppPreferencesStore _preferences;

  Future<String?> platformUuidFor(String localActivityId) {
    return _preferences.read(key: _key(localActivityId));
  }

  Future<bool> isWrittenPlatformUuid(String platformUuid) async {
    final normalized = platformUuid.trim();
    if (normalized.isEmpty) return false;
    final localActivityId = await _preferences.read(
      key: _uuidKey(normalized),
    );
    if (localActivityId != null && localActivityId.isNotEmpty) {
      return true;
    }
    return _findAndBackfillLegacyPlatformUuid(normalized);
  }

  Future<bool> _findAndBackfillLegacyPlatformUuid(String platformUuid) async {
    final normalized = platformUuid.trim();
    if (normalized.isEmpty) return false;
    if (await _preferences.read(key: _legacyBackfillDoneKey) == 'true') {
      return false;
    }
    final legacyKeys = await _preferences.keysWithPrefix(_keyPrefix);
    if (legacyKeys == null) {
      return false;
    }
    var matched = false;
    for (final key in legacyKeys) {
      final storedUuid = (await _preferences.read(key: key))?.trim();
      final localActivityId = key.substring(_keyPrefix.length);
      if (storedUuid == null ||
          storedUuid.isEmpty ||
          localActivityId.isEmpty) {
        continue;
      }
      await _preferences.write(
        key: _uuidKey(storedUuid),
        value: localActivityId,
      );
      if (storedUuid == normalized) {
        matched = true;
      }
    }
    await _preferences.write(key: _legacyBackfillDoneKey, value: 'true');
    return matched;
  }

  Future<void> markWritten({
    required String localActivityId,
    required String platformUuid,
  }) async {
    final normalized = platformUuid.trim();
    await _preferences.write(
      key: _key(localActivityId),
      value: normalized,
    );
    if (normalized.isNotEmpty) {
      await _preferences.write(
        key: _uuidKey(normalized),
        value: localActivityId,
      );
    }
  }

  Future<void> clear(String localActivityId) async {
    final existingUuid = (await platformUuidFor(localActivityId))?.trim();
    await _preferences.delete(key: _key(localActivityId));
    if (existingUuid != null && existingUuid.isNotEmpty) {
      await _preferences.delete(key: _uuidKey(existingUuid));
    }
  }

  String _key(String localActivityId) => '$_keyPrefix$localActivityId';

  String _uuidKey(String platformUuid) => '$_uuidKeyPrefix$platformUuid';
}
