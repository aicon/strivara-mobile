import 'package:strivara/core/services/app_preferences_store.dart';

/// Remembers which local recordings were already written to the health
/// platform so a repeated stop / recovery finalize does not insert duplicates.
class HealthWriteProvenanceRepository {
  const HealthWriteProvenanceRepository({required AppPreferencesStore preferences})
    : _preferences = preferences;

  static const String _keyPrefix = 'health_write_uuid_';

  final AppPreferencesStore _preferences;

  Future<String?> platformUuidFor(String localActivityId) {
    return _preferences.read(key: _key(localActivityId));
  }

  Future<void> markWritten({
    required String localActivityId,
    required String platformUuid,
  }) {
    return _preferences.write(
      key: _key(localActivityId),
      value: platformUuid,
    );
  }

  Future<void> clear(String localActivityId) {
    return _preferences.delete(key: _key(localActivityId));
  }

  String _key(String localActivityId) => '$_keyPrefix$localActivityId';
}
