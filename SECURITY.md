# Security Policy

## Supported versions

Security fixes are published for the current GitHub release of Strivara Mobile.
This is a hobby project. Older tags are not patched in place.

## Local data storage

Activity tracks recorded by the app are stored as GPX files in app-private
storage on the device (Android: `filesDir`, iOS: the app's Application
Support directory). These files are not separately encrypted at rest
beyond any full-disk encryption the OS or device provides.

Auth tokens are not stored in those GPX files.

- The access token, refresh token, and session id live in the platform
  keystore (Android Keystore via `flutter_secure_storage`, iOS Keychain).
- Android also keeps a recovery copy so a transient Keystore read after a
  MIUI/HyperOS process kill does not look like a logout. That copy is the
  session JSON sealed with a separate Android Keystore AES-GCM key
  (`enc1:`). A backup written by an older build as plaintext JSON is still
  accepted once and then resealed. If the Keystore cannot open the seal,
  the ciphertext stays put and the read is retried.
- The configured server URL is stored in app preferences in the clear. It
  is not a credential.
- Android cloud backup and device transfer exclude the preferences file
  that holds this recovery copy, the Flutter secure-storage files, and the
  local activity and Health Connect databases.

**Practical expectations:**

- A device with full-disk encryption (enabled by default on modern Android and
  iOS) protects the files while the device is locked.
- Root access, or a backup taken before these exclusions, can still expose
  local tracks.

If you require stronger at-rest protection for recorded tracks, export and
delete them from the device promptly after each session.

## Reporting a vulnerability

Please report security issues privately. Do not open a public GitHub issue
for a vulnerability.

1. Use [GitHub Private Vulnerability Reporting](https://github.com/aicon/strivara-mobile/security/advisories/new) on this repository.
2. If that form is unavailable, email aicon@776515.xyz.
3. Include steps to reproduce, the impact, and any suggested fix.

This is a hobby project. An acknowledgment and a fix may take time.

Thank you for helping keep this project secure.
