import 'package:flutter/services.dart';

/// Thrown when the Android Keystore cannot seal or open the session backup.
///
/// The ciphertext in preferences is left in place. A later retry can still
/// recover the session after a transient Keystore failure.
class SessionBackupCipherException implements Exception {
  SessionBackupCipherException(this.message);

  final String message;

  @override
  String toString() => 'SessionBackupCipherException: $message';
}

/// Seals the prefs copy of the auth session.
///
/// Android uses a Keystore AES-GCM key. Hosts without that channel (unit
/// tests, iOS) keep the previous plaintext backup so a missing plugin does
/// not strand sign-in. MainActivity registers the channel before Dart runs,
/// so a production phone does not take the plaintext path.
abstract class SessionBackupCipher {
  Future<String> encrypt(String plaintext);

  Future<String> decrypt(String payload);
}

class AndroidKeystoreSessionBackupCipher implements SessionBackupCipher {
  AndroidKeystoreSessionBackupCipher({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'strivara/session_backup_cipher';
  static const prefix = 'enc1:';

  final MethodChannel _channel;

  @override
  Future<String> encrypt(String plaintext) async {
    try {
      final sealed = await _channel.invokeMethod<String>('encrypt', {
        'plaintext': plaintext,
      });
      if (sealed == null || !sealed.startsWith(prefix)) {
        throw SessionBackupCipherException(
          'Android Keystore returned an empty session backup seal',
        );
      }
      return sealed;
    } on MissingPluginException {
      return plaintext;
    } on PlatformException catch (error) {
      throw SessionBackupCipherException(error.message ?? error.code);
    }
  }

  @override
  Future<String> decrypt(String payload) async {
    if (!payload.startsWith(prefix)) {
      throw SessionBackupCipherException('Session backup is not sealed');
    }
    try {
      final plain = await _channel.invokeMethod<String>('decrypt', {
        'payload': payload,
      });
      if (plain == null) {
        throw SessionBackupCipherException(
          'Android Keystore returned an empty session backup',
        );
      }
      return plain;
    } on MissingPluginException {
      throw SessionBackupCipherException(
        'Android Keystore session backup cipher is unavailable',
      );
    } on PlatformException catch (error) {
      throw SessionBackupCipherException(error.message ?? error.code);
    }
  }
}

/// A backup written before the Keystore seal: a JSON object, not `enc1:`.
bool isLegacyPlainSessionBackup(String value) {
  return value.trimLeft().startsWith('{');
}
