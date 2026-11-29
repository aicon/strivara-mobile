import 'package:strivara/core/models/app_exception.dart';
import 'package:strivara/core/services/app_preferences_store.dart';
import 'package:strivara/core/services/session_backup_cipher.dart';
import 'package:strivara/core/utils/json_parsing.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  SecureStorageService({
    FlutterSecureStorage? storage,
    AppPreferencesStore? preferences,
    SessionBackupCipher? sessionBackupCipher,
  }) : _storage = storage ?? _defaultStorage(),
       _preferences = preferences ?? AppPreferencesStore(),
       _sessionBackupCipher =
           sessionBackupCipher ?? AndroidKeystoreSessionBackupCipher();

  final FlutterSecureStorage _storage;

  /// Durable prefs: server URL, session-presence hint, and a **session backup**.
  ///
  /// Tokens live primarily in Keystore. Xiaomi (and similar) process killers
  /// leave app data intact but Keystore reads often return empty/throw right
  /// after cold start — that looked like "logged out" and blocked uploads.
  /// The prefs backup is the recovery copy, sealed with a separate Android
  /// Keystore AES-GCM key. A transient cipher failure is retried and does not
  /// delete the ciphertext. A pre-seal JSON backup is still accepted and
  /// rewritten once encryption succeeds. The presence flag still only means
  /// "worth re-reading", never "logged in" by itself. `server_url` stays
  /// readable.
  final AppPreferencesStore _preferences;
  final SessionBackupCipher _sessionBackupCipher;

  /// Builds the production [FlutterSecureStorage] with hardened platform
  /// options rather than relying on package defaults (which can shift between
  /// versions):
  ///
  /// - **Android:** values are stored via Android Keystore-backed AES ciphers
  ///   (the flutter_secure_storage default since v10; the former
  ///   `encryptedSharedPreferences` flag was deprecated in v10 and migrated
  ///   automatically).
  /// - **Apple (iOS/macOS):** `first_unlock_this_device` keychain
  ///   accessibility so tokens are unreadable before the first device unlock
  ///   after boot and never sync to iCloud Keychain or device backups.
  ///
  /// `resetOnError` is disabled on Android. Its default (`true`) makes the
  /// plugin delete stored values whenever a native read or write throws (for
  /// example a transient Keystore failure), which silently wiped the server
  /// configuration and session. A storage failure now surfaces as an
  /// [AppException] instead of erasing data.
  static FlutterSecureStorage _defaultStorage() {
    return const FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
      mOptions: MacOsOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    );
  }

  // Keys for stored values
  static const _serverUrlKey = 'server_url';
  /// Prefs-only hint: Keystore may still hold `auth_session_v2`. Not auth proof.
  static const _authSessionPresentKey = 'auth_session_present';
  /// Prefs backup of the session JSON — survives flaky Keystore after process death.
  static const _authSessionBackupKey = 'auth_session_v2_backup';
  static const _usernameKey = 'username';
  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _sessionIdKey = 'session_id';
  static const _accessTokenExpiresAtKey = 'access_token_expires_at';
  static const _authSessionKey = 'auth_session_v2';

  /// Keystore cold-start retries after MIUI OneKeyClean / process death.
  static const _keystoreReadAttempts = 3;
  static const _keystoreRetryBaseMs = 150;

  // Read a value. Returns null when the key is absent.
  // Throws [AppException] with [AppErrorCode.secureStorageReadFailed] when the
  // platform storage itself is unavailable (e.g. keychain locked, hardware
  // failure) — a distinct condition from a missing key.
  Future<String?> read({required String key}) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      throw AppException(AppErrorCode.secureStorageReadFailed, cause: e);
    }
  }

  // Write a value
  //
  // A first write attempt can fail on Apple platforms when a keychain item for
  // [key] already exists with a different accessibility class than the one
  // configured in [_defaultStorage] (e.g. an item persisted by an older build
  // before `first_unlock_this_device` hardening was adopted). In that case the
  // platform may surface an `errSecDuplicateItem`-style failure because the
  // stale item cannot be updated in place. We self-heal by deleting the
  // existing key and retrying once so upgrading users are not locked out, while
  // still keeping the hardened accessibility for the rewritten value.
  Future<void> write({required String key, required String value}) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (error) {
      if (!_isDuplicateKeychainItem(error)) {
        throw AppException(AppErrorCode.secureStorageWriteFailed, cause: error);
      }
      try {
        await _storage.delete(key: key);
        await _storage.write(key: key, value: value);
      } catch (e) {
        throw AppException(AppErrorCode.secureStorageWriteFailed, cause: e);
      }
    }
  }

  bool _isDuplicateKeychainItem(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('errsecduplicateitem') ||
        message.contains('duplicate item') ||
        message.contains('-25299');
  }

  // Delete a value
  Future<void> delete({required String key}) async {
    try {
      await _storage.delete(key: key);
    } catch (e) {
      throw AppException(AppErrorCode.secureStorageDeleteFailed, cause: e);
    }
  }

  // Server URL: durable SharedPreferences first (not a secret). Keystore is a
  // secondary copy for older readers; cold start must not depend on Keystore.
  Future<String?> getServerUrl() async {
    try {
      final mirrored = await _preferences.read(key: _serverUrlKey);
      if (mirrored != null && mirrored.isNotEmpty) {
        return mirrored;
      }
    } catch (_) {
      // Fall through to Keystore.
    }

    String? secureValue;
    Object? secureError;
    try {
      secureValue = await read(key: _serverUrlKey);
    } catch (e) {
      secureError = e;
    }
    if (secureValue != null && secureValue.isNotEmpty) {
      // Heal prefs so the next cold start does not need Keystore.
      try {
        await _preferences.write(key: _serverUrlKey, value: secureValue);
      } catch (_) {}
      return secureValue;
    }
    if (secureError != null) {
      throw secureError;
    }
    return secureValue;
  }

  Future<void> setServerUrl(String url) async {
    Object? prefsError;
    try {
      await _preferences.write(key: _serverUrlKey, value: url);
    } catch (e) {
      prefsError = e;
    }
    try {
      await write(key: _serverUrlKey, value: url);
    } catch (e) {
      if (prefsError != null) {
        throw AppException(AppErrorCode.secureStorageWriteFailed, cause: e);
      }
      // Prefs already holds the durable copy; Keystore failure is non-fatal.
    }
    if (prefsError != null) {
      // Secure write succeeded — still surfaced prefs failure only if secure
      // also failed (handled above). Prefs heal on next successful set.
    }
  }

  /// Non-secret hint that Keystore may hold a session. Never treat as logged-in.
  Future<bool> hasAuthSessionPresenceHint() async {
    try {
      final value = await _preferences.read(key: _authSessionPresentKey);
      return value == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> setAuthSessionPresenceHint(bool present) async {
    try {
      if (present) {
        await _preferences.write(key: _authSessionPresentKey, value: '1');
      } else {
        await _preferences.delete(key: _authSessionPresentKey);
      }
    } catch (_) {
      // Hint is best-effort; Keystore session remains authoritative.
    }
  }

  Future<String?> getUsername() => read(key: _usernameKey);
  Future<void> setUsername(String username) =>
      write(key: _usernameKey, value: username);

  // Token-specific methods
  Future<String?> getAccessToken() => read(key: _accessTokenKey);
  Future<void> setAccessToken(String token) =>
      write(key: _accessTokenKey, value: token);
  Future<void> deleteAccessToken() => delete(key: _accessTokenKey);

  Future<String?> getRefreshToken() => read(key: _refreshTokenKey);
  Future<void> setRefreshToken(String token) =>
      write(key: _refreshTokenKey, value: token);
  Future<void> deleteRefreshToken() => delete(key: _refreshTokenKey);

  Future<String?> getSessionId() => read(key: _sessionIdKey);
  Future<void> setSessionId(String sessionId) =>
      write(key: _sessionIdKey, value: sessionId);
  Future<void> deleteSessionId() => delete(key: _sessionIdKey);

  Future<DateTime?> getAccessTokenExpiresAt() async {
    final value = await read(key: _accessTokenExpiresAtKey);
    if (value == null || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  Future<void> setAccessTokenExpiresAt(DateTime expiresAt) =>
      write(key: _accessTokenExpiresAtKey, value: expiresAt.toUtcIso8601());

  Future<void> deleteAccessTokenExpiresAt() =>
      delete(key: _accessTokenExpiresAtKey);

  /// Reads the session blob: Keystore first (with short retries), then prefs backup.
  Future<String?> getAuthSession() async {
    Object? lastError;
    for (var attempt = 0; attempt < _keystoreReadAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(
          Duration(milliseconds: _keystoreRetryBaseMs * attempt),
        );
      }
      try {
        final value = await read(key: _authSessionKey);
        if (value != null && value.isNotEmpty) {
          // Best-effort heal — prefs may be unavailable in tests/hosts.
          try {
            await _writeSessionBackup(value);
          } catch (_) {}
          return value;
        }
      } catch (e) {
        lastError = e;
      }
      // Empty/failed read: only keep retrying when something says a session
      // should exist (hint or backup). Otherwise a genuine guest stays fast.
      final shouldRetry =
          attempt < _keystoreReadAttempts - 1 &&
          (await hasAuthSessionPresenceHint() || await _hasSessionBackup());
      if (!shouldRetry) {
        break;
      }
    }

    final backup = await _readSessionBackup();
    if (backup != null && backup.isNotEmpty) {
      // Heal Keystore so the next cold start prefers the primary store again.
      try {
        await write(key: _authSessionKey, value: backup);
      } catch (_) {}
      return backup;
    }
    if (lastError != null) {
      throw lastError;
    }
    return null;
  }

  Future<void> setAuthSession(String session) async {
    Object? keystoreError;
    try {
      await write(key: _authSessionKey, value: session);
    } catch (e) {
      keystoreError = e;
    }
    var backupOk = false;
    try {
      final sealed = await _sessionBackupCipher.encrypt(session);
      await _preferences.write(key: _authSessionBackupKey, value: sealed);
      // Verify round-trip — a no-op prefs backend must not count as durable.
      backupOk = await _preferences.read(key: _authSessionBackupKey) == sealed;
    } catch (_) {
      // Prefs channel missing, or the Keystore seal is briefly unavailable.
      // Leave any previous backup in place.
    }
    if (keystoreError != null && !backupOk) {
      // Neither store accepted the session — let AuthSessionStore reset Keystore.
      throw AppException(
        AppErrorCode.secureStorageWriteFailed,
        cause: keystoreError,
      );
    }
  }

  Future<void> deleteAuthSession() async {
    Object? keystoreError;
    try {
      await delete(key: _authSessionKey);
    } catch (e) {
      keystoreError = e;
    }
    try {
      await _preferences.delete(key: _authSessionBackupKey);
    } catch (_) {}
    if (keystoreError != null) {
      throw keystoreError;
    }
  }

  Future<bool> _hasSessionBackup() async {
    try {
      final raw = await _preferences.read(key: _authSessionBackupKey);
      return raw != null && raw.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Opens the prefs backup. A sealed value is decrypted with Keystore retries.
  /// A legacy plaintext JSON value is returned as-is and resealed when the
  /// cipher is available. Decrypt failure throws and leaves the stored value
  /// untouched.
  Future<String?> _readSessionBackup() async {
    final String? raw;
    try {
      raw = await _preferences.read(key: _authSessionBackupKey);
    } catch (_) {
      return null;
    }
    if (raw == null || raw.isEmpty) return null;
    if (isLegacyPlainSessionBackup(raw)) {
      try {
        await _writeSessionBackup(raw);
      } catch (_) {
        // Keep the plaintext copy until a later read can seal it.
      }
      return raw;
    }

    Object? lastError;
    for (var attempt = 0; attempt < _keystoreReadAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(
          Duration(milliseconds: _keystoreRetryBaseMs * attempt),
        );
      }
      try {
        return await _sessionBackupCipher.decrypt(raw);
      } catch (error) {
        lastError = error;
      }
    }
    throw lastError ??
        SessionBackupCipherException('Session backup could not be opened');
  }

  Future<void> _writeSessionBackup(String session) async {
    final sealed = await _sessionBackupCipher.encrypt(session);
    await _preferences.write(key: _authSessionBackupKey, value: sealed);
  }

  /// Purges the individual credential keys written by app versions before the
  /// single `auth_session_v2` blob. Called on every canonical session write so
  /// stale pre-v2 keys never linger in the keychain.
  Future<void> clearLegacyAuthTokens() async {
    await deleteAccessToken();
    await deleteRefreshToken();
    await deleteSessionId();
    await deleteAccessTokenExpiresAt();
  }

  /// Deletes every value in secure storage (Keystore/keychain only).
  ///
  /// Does **not** clear SharedPreferences server URL, session-presence hint, or
  /// the session backup — those survive Keystore recovery so a flaky Android
  /// Keystore rewrite does not strand the user as logged out. Call only from
  /// an explicit sign-in recovery path.
  Future<void> resetAll() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      throw AppException(AppErrorCode.secureStorageDeleteFailed, cause: e);
    }
  }

  // Clear auth tokens from Keystore + prefs backup and drop the presence hint.
  // Keeps server URL.
  Future<void> clearAuthTokens() async {
    await deleteAuthSession();
    await clearLegacyAuthTokens();
    await setAuthSessionPresenceHint(false);
  }
}
