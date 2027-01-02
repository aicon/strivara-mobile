# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.7] - 2027-01-02

### Added

- **Native Android Health Connect Atomic Writer & Integration (Phase 3A & 3B):**
  - Consolidated `HealthConnectWriteChannel` into atomic `insertRecords` batches writing `ExerciseSessionRecord` (with embedded, strictly increasing, clamped, max-3600-point `ExerciseRoute`), chunked 500-sample `HeartRateRecord` and `SpeedRecord` series, `DistanceRecord` with `Double` precision, `TotalCaloriesBurnedRecord`, `ActiveCaloriesBurnedRecord` (computed via `ActivityRecordingMetrics.activeCaloriesFromTotal`), and `StepsRecord`.
  - Added idempotent `clientRecordId` suffixes across all record types, `ZoneOffset` preservation, full 47+ `ActivityType` / `HealthWorkoutActivityType` coverage, pre-flight write-permission filtering so denied optional permissions never fail the session write, structured error codes (`PERMISSION_DENIED`, `HC_UNAVAILABLE`, etc.), lifecycle-safe coroutine scope handling, and IEEE 754 `-0.0` normalization.
  - Wired the Android 0-plugin native workout write path while keeping the iOS HealthKit write pipeline unchanged, backed by comprehensive Kotlin and Dart unit tests.
- **Time-Overlap Deduplication, Write Toggle & Native Permissions (Phase 2):**
  - Added local and multi-origin Health Connect time-overlap filtering (`>= 60%` overlap with matching activity type) that excludes duplicates from `autoSyncOnResume`, `importWorkouts`, `importAll`, and `selectAll`, with dimmed UI rows and "Already recorded" badges.
  - Added a per-profile `writeWorkoutsToHealth` toggle (default `true`, soft-fail gated) and native Android `HealthSettingsChannel.getGrantedPermissions` permission inspection surfaced in `HealthAccessScreen` with read and write status details, plus localization updates across all 30 languages.

### Changed

- Version name is `1.0.7`. The Android version code is `10017` (`v1.0.7+10017`), so this signed APK installs over the published `1.0.6` (`10016`).
- **Echo Protection & Sync Stability (Phase 1):**
  - Added a reverse platform UUID provenance index with lazy backfill for legacy records to prevent echoing Strivara-written workouts back on import.
  - Enforced strict GPS route validation (`>= 2` valid, strictly increasing points and a no-GPS guard), full `HealthWorkoutType` platform normalization, Health Connect BMR double-counting fix, an isolated `autoSyncOnResume` cursor with a 60 s post-success cooldown, 30-minute cached body metrics (`HealthBodyMetricsCache`, without caching empty responses), and `SqfliteHealthImportStore.close()` cleanup.

## [1.0.6] - 2026-12-27

### Changed

- Version name is `1.0.6`. The Android version code is `10016` (`v1.0.6+10016`), so this signed APK installs over the published `1.0.5` (`10015`).
- Tightened GPS tracking filters: lowered native trackpoint accuracy threshold from `100 m` to `30 m`, excluded `NETWORK_PROVIDER` fixes while `GPS_PROVIDER` is active, rejected stale (`> 15 s`) and non-monotonic fixes, fixed iOS `horizontalAccuracy < 0` validation, added displacement-speed (`<= 50 m/s`) multipath filtering, and suppressed stationary jitter (`<= 5 m`).
- Eliminated false GPS disconnect cues when Auto-Pause is off by keeping `distanceFilter = 0`, separating `0–80 m` GPS heartbeats from `<= 30 m` trackpoints, tolerating small negative GNSS clock skew (`-5 s`) in `RecordingCueMonitor`, and aligning `HomeWidgetController` with `lastLocationFixAt`.
- Preserved start distance on Auto-Pause resume via a 2-sample candidate buffer with `<= 50 m/s` displacement protection and empty-buffer jump validation, kept GPX export timestamps monotonic with BLE heart rate, and zeroed stale live speed (`>= 5 s` stationary, manual pause, or `>= 15 s` GPS dropout) in the live stats display and home widget.
- Improved UI/map rendering stability on 1 Hz timer/BLE updates and optimized Android session/points persistence with in-memory session caching, crash-safe newline handling, `fd.sync()` at boundaries, and millisecond precision in `IsoTime.toEpochMillis`.

## [1.0.5] - 2026-12-01

### Changed

- Version name is `1.0.5`. The Android version code is `10015` (`v1.0.5+10015`), so this signed APK installs over the published `1.0.4` (`10012`) and the local `1.0.4.02` sideload (`10014`).
- The activity type selected for a recording is the type that is saved. A stored preference no longer replaces a chosen walk with ride.
- The map card shows the live activity type between heart rate and the pause button.
- Finishing from the home-screen widget saves immediately and returns to the map, so the next activity can start while the upload continues. Stopping on the map still leaves the summary until it is dismissed.

## [1.0.4] - 2026-11-29

### Changed

- Version name is `1.0.4`. The Android version code is `10012` (`v1.0.4+10012`), so this signed APK installs over the published `1.0.3` (`10011`).
- A heart-rate alert speaks once when the rate stays back at or below the limit for the same hold, and it can then arm again.
- A connected strap with no positive reading is not a disconnect. The first missing reading waits 10 seconds. A later dropout waits 3 seconds, then speaks once. A reading above zero drops that phrase if it has not started yet.
- Android keeps the voice chosen for the first phrase, so a short cue and a longer one use the same voice.

## [1.0.3] - 2026-11-29

### Changed

- Version name is `1.0.3`. The Android version code is `10011` (`v1.0.3+10011`), so this signed APK installs over the published `1.0.2` (`10009`) and the local `1.0.2.01` sideload (`10010`).
- The Android session recovery copy is sealed with a Keystore AES-GCM key. A plaintext copy from an older install is read once and then resealed. The server address stays readable. Cloud backup and device transfer exclude the preferences file that holds the copy.
- The home WebView blocks `data:` pages. A webview ticket is not issued for a `data:` URL, and `about:blank` is trusted only before the first committed page.
- File downloads from the WebView start only for the configured server origin.
- Widget buttons and the widget background use an explicit pending intent to a component that other apps cannot start. Tapping the widget background still opens the Map tab. The browsable `strivara-mobile://widget` link is removed.
- Vulnerability reports go through GitHub private vulnerability reporting. The code of conduct and the bug-report template use aicon@776515.xyz.
- There is no separate contributor license agreement. Contributions stay under AGPL-3.0.

### Added

- Weekly Dependabot updates for Dart, Gradle, and GitHub Actions.
- A gitleaks scan on pushes to `main` and `dev`, and on pull requests.

## [1.0.2] - 2026-11-28

### Changed

- Version name is `1.0.2`. The Android version code is `10009` (`v1.0.2+10009`), so this signed APK installs over the published `1.0.1` (`10006`) and the local `1.0.1.02` sideload (`10008`).
- Settings no longer offers an in-app donation or Ko-fi link. Support stays in the README and in GitHub's funding file.
- The Android Health Connect permission rationale opens `https://fitbridge.776515.xyz/strivara_privacy.html`.
- The README now matches the app: weekly-distance widget, Health Connect permissions, local `.hgt` elevation, audio cues, and the January 2027 Play install note. Screenshots are `demo_img/01.jpg` through `demo_img/12.jpg`.

## [1.0.1] - 2026-11-25

### Changed

- Version name is `1.0.1`. The Android version code is `10006` (`v1.0.1+10006`), so this signed APK installs over the `1.0.0.005` sideload, whose version code is `10005`.
- Automatic pause keeps the selected heart-rate strap connected. Samples recorded during that pause stay in the GPX as their own span, and they do not add moving time or distance. A manual pause still drops samples taken while paused.
- The home-screen widget shows the strap's real connection, places heart rate on the distance and speed row, and keeps the server weekly distance when a later refresh cannot reach the server.
- Recorded steps prefer the Health Connect total when it is present and at least as large as the cadence integral. Workout energy is a gross total: phone active energy plus resting energy for the moving time, or the phone's own gross total when that is what Health Connect stored.
- An imported Android workout reads native Health Connect aggregates. When several apps wrote the same window, those samples are not added together.
- Settings shows the installed version. A build that was given a commit id shows that id as well; otherwise it shows the version code.

### Added

- Connection sounds, off by default: GPS lost, GPS restored, heart-rate strap lost, heart-rate strap connected. They play only during a live recording or an automatic pause, after the state has held for 3 seconds.
- Heart-rate alert, off by default. It speaks once when heart rate stays strictly above the limit for the configured time, and it arms again only after heart rate stays at or below the limit for the same time.

## [1.0.0] - 2026-11-21

### Changed

- Version name is `1.0.0`, aligned with the Strivara server. There is no `+BUILD` suffix in the version name, tag, or release title.
- Android `versionCode` is derived from the version name (`major * 10000 + minor * 100 + patch`). `1.0.0` is version code `10000`, which still installs over the earlier sideload builds.
- The native three-item bar uses its own fill (`#F2F2FB` light, `#18181A` dark) and its own dividers (`#C7E3EE` light, `#214E63` dark). The WebView menu is unchanged.
- The Android 3-button bar is painted with that same fill. The system contrast scrim is off, and the button icons follow the theme (dark icons in light mode, light icons in dark mode).

### Added

- Native login opens the Strivara WebView with a one-time ticket instead of a shared refresh cookie.
- A native overlay covers a failed WebView load when the device is offline or the server is unavailable, with a retry.

### Fixed

- Includes the unpublished 0.11.7 session backup: login survives Xiaomi process death, and a cold start no longer drops a stored session into guest mode.

## [v0.11.7+41] - 2026-11-20

### Fixed

- Login survives Xiaomi OneKeyClean / process death: the session blob is dual-written to a prefs backup and Keystore reads retry briefly before falling back. Manual upload no longer shows “not logged in” when the account is still stored on disk.
- Cold-start Keystore empty replies no longer strand the app in guest mode while a valid session backup exists.

## [v0.11.6+40] - 2026-11-19

### Fixed

- Map GPS starts the position stream as soon as location is allowed. The first fix is no longer a gate, so a fresh install does not wait on a one-shot request until the process is killed.
- Granting location after the map is open, or returning from the background, retries that single stream. A stream error clears the subscription first. GPS off or a denied permission stops the center spinner.
- No location time limit. A timeout cancels the Android fused one-shot.

### Changed

- Android startup asks only for while-in-use location. The recording foreground service covers background tracking.
- Release APKs are arm64-v8a only.
- Settings → Diagnostics is the Bluetooth pairing report for nearby sensors.
- The support line is “Hívj meg egy kávéra”. English stays “Buy me a coffee”.

### Notes

- Published release after 0.11.3+37. Install the arm64 APK on a clean install, grant while-in-use, wait for the first fix, then leave the app and return.

## [v0.11.5+39] - 2026-11-19

### Fixed

- Map GPS no longer cancels the Android location request. The 8s `timeLimit` aborted a cold fix and the process then produced no positions until it was force-stopped. The pill stays on the first fix (standing still does not turn it back into a spinner), and resume only reattaches the position stream.

### Notes

- Local signed arm64 APK only. Replaces 0.11.4+38.

## [v0.11.4+38] - 2026-11-19

### Fixed

- GPS fixes are processed off the main thread, and the map no longer rebuilds on every point or blocks the screen while waiting for a fix.
- Android no longer asks for "Always" location at startup. While-in-use plus the recording foreground service is enough, matching the original permission model.
- Release APKs are arm64-v8a only. armeabi-v7a is not built locally or published on GitHub.
- Hungarian UI copy uses informal address throughout; leftover English strings in other locales are translated.

### Notes

- Local signed build only. Tag: not published.

## [v0.11.3+37] - 2026-11-18

### Fixed

- Health Access / Device Access card no longer flips to “not connected” after a transient HC read failure; Android status reconciles from WORKOUT grant; open-HC refreshes status without auto-import.
- Map GPS recovers after startup permission dialogs (`refreshLocation` on resume) and shows a GPS pill (fixed / acquiring).
- Map completion overlay syncs from SQLite after background upload drain (no sticky “ready to upload” when the server already has the activity).
- Cold-start session bootstrap imports WebView refresh cookie and heals prefs URL before the first revalidate; 401 refresh attempts one cookie salvage before clearing login.

### Notes

- Release tag must match pubspec: `v0.11.3+37`.
- Install over 0.11.2; re-check login, Device Access HC card, map GPS pill, and a short recording upload.

## [v0.11.2+36] - 2026-11-18

### Fixed

- Health Connect write no longer echoes phone HC calories/steps back into HC (local estimates / cadence only; GPX may still use phone aggregates).
- Native exercise Metadata now sets stable `clientRecordId` (session id; `_distance` / `_calories` suffixes on related records) for HC upsert/dedup.

### Changed

- Provenance readback includes `deviceType` + `clientRecordId`.
- Fit Journal app-name/icon attribution remains **suspended**: HC Edzés list confirms Case A (`dataOrigin` = Strivara); missing Fit Napló branding is Fit-side.

### Notes

- Release tag must match pubspec: `v0.11.2+36`.
- Re-test with a **new** recording; older HC rows are not rewritten.

## [v0.11.0+34] - 2026-11-18

First aicon/Strivara Mobile release line after the Endurain rebrand fork workstream (home widget, durable login/URL, CI cleanup).

### Added

- Android home-screen recording widget (Strava-style): idle weekly progress for **all** activity types, live elapsed/distance/speed while recording, Stop = pause and Finish = save, per-instance activity type for Start.
- Weekly distance from JWT `GET /api/v1/activities/summaries?period=week` when signed in; offline/guest falls back to local all-types aggregation.
- Widget refresh on app start, resume, recording changes, upload drain, and after login / session promotion.
- Durable server URL in SharedPreferences (written as soon as the URL step succeeds; prefs-first read so Keystore glitches do not blank the field).
- Non-secret `auth_session_present` prefs hint: means “re-read Keystore”, never “logged in by itself”.
- Login screen prefills the remembered server host after process death.

### Fixed

- Session lost after swipe-kill: SPA/WebView refresh rotated the cookie while native storage lagged; cold-start Bearer refresh then cleared a still-valid peer-rotated session. Cookie is imported to native on pause/inactive and **before** resume revalidate; stale refresh 401 only clears when the presented token is still current.
- Concurrent refresh race no longer wipes a newer session for the same account (revision / refresh-token aware clear).
- Presence hint + unreadable Keystore no longer becomes a silent permanent guest; revalidate retries without deleting the remembered server URL.
- Home widget: a slower outdated refresh cannot overwrite a newer snapshot (generation guard).

### Changed

- GitHub Actions: only the Android release APK workflow remains (32-bit + 64-bit `Strivara-…` artifacts on `v*` tags). Removed inherited GitLab mirror, CLA, conventional-commits, iOS, and full CI image rebuild workflows.
- WebView session cookie max-age fallback aligned with a 30-day refresh lifetime (server `REFRESH_TOKEN_EXPIRE_DAYS` is authoritative).

### Notes

- Release tag must match pubspec: `v0.11.0+34`.
- Signed APKs are produced by CI when secrets are configured (`ANDROID_KEYSTORE_*`).
- Server follow-up (API-key `activities:read` on `/summaries`) is intentionally out of this mobile release.

## [v0.10.2+19] - 2026-10-21

### Fixed

- Wrong max speed and pace spikes (#11). GPS fixes that imply a speed the activity cannot reach (for example 80 km/h while running), including a poor first fix after a pause, are now dropped before the GPX is uploaded and before on-device stats are computed. Max speed is also taken from a short median window so a single glitch can no longer set it.
- Android release builds getting stuck on a blank splash screen at launch, and language, units, audio and sensor settings failing to load. R8 minification renamed the Kotlin classes that `shared_preferences_android` 2.5 (introduced with v0.10.0) looks up by name over JNI, so every preferences read failed (flutter/flutter#194649). ProGuard rules now keep those classes (temporary, until `shared_preferences_android` 2.5.2 ships its own), a failing or stalled crash-reporting start can no longer prevent the app from starting, and launch no longer waits on the network to confirm a stored session: the session is restored immediately and verified in the background.
- The app no longer hangs on the splash screen when secure storage cannot be read at launch. It starts in guest mode and restores the signed-in session when the storage becomes readable again. Signing in recovers from an unusable store (for example an invalidated Android Keystore key), logout still clears local data when the stored session cannot be read, and queued activity uploads retry instead of failing (#27).

### Changed

- Stronger elevation smoothing (9-sample median, 21-sample moving average) for the elevation gain shown on the device, matching the updated Strivara server so both report the same value (#17).

## [v0.10.1+18] - 2026-10-20

### Fixed

- Added vertical padding to iOS list tiles with subtitles so wrapped subtitle text no longer touches the top and bottom edges (for example in Audio Announcements settings).

## [v0.10.0+17] - 2026-10-20

### Added

- Auto-pause and auto-resume for recordings. Recording pauses automatically when you stop moving and resumes when you start again, with a configurable delay and optional audio announcements (localized).

### Changed

- Compatibility with Strivara v0.20.0: uploads now wait for the server to finish importing the activity before marking it as uploaded, so failed imports are no longer reported as successful. Import errors are shown as localized messages.
- Updated dependencies, including `sentry` 10.1.0 and `universal_ble` 3.1.0.

## [v0.9.2+16] - 2026-10-07

### Fixed

- Reconnect to active native recordings after reopening the app without pausing them or creating a replacement activity. Restart interrupted collection within the same session and keep explicit pauses unchanged.
- Preserve recordings before their first GPS fix and after recorder failures. Failed recordings require an explicit stop before saving or uploading, and remain available for resume or discard.
- Replay persisted and live GPS points once using session-scoped offsets, retain connection ownership, and support retrying local finalization without replacing the recording.
- Preserve captured iOS heart-rate, power, and cadence readings across recording relaunches using a session-scoped durable sensor log.
- Reject unsuccessful iOS recording-state writes instead of acknowledging failed start, pause, resume, or stop transitions.

### Changed

- Show Resume and Stop controls for recoverable failed recordings, and allow the stop confirmation (save or discard) to open for them.
- Updated `cupertino_icons` to 2.0.0, refreshed locked dependencies, and bumped `actions/upload-artifact` to v7.0.2 in the Android APK workflow.
- Added Robolectric-based Android native recorder tests, expanded iOS recorder tests, and documented the active recording recovery contract and manual relaunch QA in the README.

## [v0.9.1+15] - 2026-09-11

### Fixed

- Corrected distance announcement interval options and snapping so 0.5 is available instead of 0.6.
- Prevented an audio announcement preview crash when no `ScaffoldMessenger` is available.
- Aligned Flutter and Dart versions to Flutter 3.47.3 and Dart 3.13.3 across the app, Docker builder, and CI workflows.

## [v0.9.0+14] - 2026-09-04

### Added

- Added configurable activity auto-pause and auto-resume with movement detection, resume hysteresis, and process-recovery support.
- Added localized, on-device audio announcements for distance or elapsed-time milestones during foreground and background activity recording, including distance, duration, lap plus overall pace or speed, and automatic pause or resume cues.
- Added audio announcement settings with a master switch, per-activity enablement and distance/time intervals, metric/imperial defaults, optional audio ducking, and an audible per-activity preview.
- Added durable milestone tracking and privacy-safe native failure logging so delayed updates and recorder restarts do not replay stale milestones, while speech failures cannot interrupt activity recording.
- Added a contributor license agreement, pull request attestation, and required-status workflow for relicensing rights over accepted external contributions.

## [v0.8.2+13] - 2026-08-30

### Fixed

- Unified the duration shown in completion, history, and activity details, and calculated running pace from total time over distance.
- Kept the HealthKit connection marker device-local so restored preferences cannot be mistaken for authorization on another device.

### Changed

- Moved the "keep uploaded GPX files" and health auto-sync settings out of the platform keychain into the regular preference store. These two preferences reset to their defaults once on upgrade.
- Updated `go_router` to 18.0.0, `material_ui` to 1.1.0, `cupertino_ui` to 1.0.1, and `androidx.core:core-ktx` to 1.19.0.

### Security

- Added build-time managed-cloud HTTPS policy and tile-server host allowlist configuration, with Android and iOS transport-policy parity checks.

## [v0.8.1+12] - 2026-08-26

### Fixed

- Activity metrics calculations, including elevation, speed, and average speed, with expanded test coverage.

### Changed

- Updated `flutter_secure_storage` to 11.0.0 and adjusted Android SDK compile options accordingly.
- Updated the Android Gradle Plugin to 9.1.1 and the Android platform/`compileSdk` version, with related Dockerfile updates for additional platform support.

## [v0.8.0+11] - 2026-08-21

### Changed

- Upgraded to Flutter 3.47.x and migrated the adaptive UI layer to the `material` and `cupertino` design libraries.
- Updated localization delegates and test imports to match the migration.
- Removed the unused `Podfile` and related CocoaPods configuration.
- Cleaned up build configuration, dependencies, and Dockerfile comments/directory naming.

### Fixed

- `flutter_secure_storage_darwin` checksum in `Podfile.lock`.
- Release tagging logic in the CI workflow.

## [v0.7.3+10] - 2026-08-12

### Fixed

- Diagnostics remote-enable subtitle localization consistency across languages.

### Changed

- Added `.dockerignore` and updated the CI workflow to respect it.

## [v0.7.2+9] - 2026-08-12

### Added

- `AdaptiveListTileSubtitle` widget for consistent subtitle styling in adaptive list tiles.
- `DeviceMeasurementSystemChannel` for locale-based measurement system (metric/imperial) resolution.

### Fixed

- Device measurement system service integration with app infrastructure.

## [v0.7.1+8] - 2026-08-11

### Added

- Imperial units support.
- CI workflows for validating Conventional Commits and building the CI Docker image.
- `FUNDING.yml`.
- GitLab mirror workflow for repository synchronization.

### Fixed

- Recording blockers preventing activity recording in certain conditions (#14).
- Missing `ITSAppUsesNonExemptEncryption` key and unclear HealthKit usage description in `Info.plist`.
- GitHub repository/GPX documentation links after migrating the project from Codeberg to GitHub.

### Changed

- Updated Android build configuration and Dockerfile for improved compatibility.
- Migrated project URLs and localization strings from Codeberg to GitHub.

## [v0.7.0+7] - 2026-07-23

### Added

- Remote crash diagnostics with opt-in reporting (#13).

## [v0.6.0+6] - 2026-07-21

### Added

- Recording of power and cadence from external Bluetooth sensors (#12).

## [v0.5.2+5] - 2026-07-20

### Added

- Health Connect permissions and enhanced health data handling.

## [v0.5.1+4] - 2026-07-19

### Added

- Autofill support in the login form.

## [v0.5.0+3] - 2026-07-17

### Added

- Bluetooth heart rate sensor support (#11).

## [v0.4.0+2] - 2026-07-15

### Added

- Richer post-recording activity summary, persisted metrics, and route map (#10).

### Fixed

- `apksigner` path resolution using `ANDROID_SDK_ROOT` in the Android release workflow.

## [v0.3.0+1] - 2026-07-14

### Added

- Health data integration (read/write) with permission handling.
- Regression tests for Android 15 edge-to-edge enforcement in `AdaptiveScaffold`.
- Guest recordings now bind to the active connection on sign-in.

### Changed

- Modernized the Android CI pipeline and enhanced the Android release workflow with version inputs and signing checks (#9).

### Fixed

- CI runner memory tuning for build stability.
- Profile fetch retry after PKCE token exchange.

## [v0.2.0] - 2026-06-29

### Added

- Language selection with locale persistence, including European Portuguese and additional language support.
- Offline guest mode and session management.
- Diagnostics on/off switch with translations.
- Comprehensive tests for map features and settings.

### Changed

- `CupertinoListSection` now uses a transparent background.

## [v0.1.0] - 2026-06-01

### Added

- Core activity recording: GPS tracking, stats calculation, GPX generation, and direct upload to the Strivara server.
- Background location tracking during recording, including low-accuracy fix filtering on Android.
- Local SQLite-backed activity store (`SqfliteActivityStore`) with pagination, migration from the legacy manifest format, and schema versioning.
- Durable upload recovery with retry and idempotency handling, including automatic retries on app resume and network restoration.
- GPX export/share for recorded activities.
- Diagnostics screen with local report sections.
- Adaptive UI components (Material/Cupertino) for cross-platform consistency.
- Managed transport policy: rejects insecure HTTP and validates tile-server/API hosts in managed deployments.
- CI workflows for automated builds, Android APK signing, and a prebuilt Docker builder image.

### Fixed

- Distance creep across paused recording segments in `ActivityStatsCalculator`.
- Various secure storage, refresh-token, and Android provider-disabled recording edge cases.
- iOS share sheet position origin for the GPX share sheet.

### Security

- Bound `ApiResponse.errorDetail` to prevent arbitrary server text from being rendered in the UI.
- Single-flight refresh token mechanism in `AuthService`.

## [v0.0.1] - 2025-12-11

### Added

- Initial Flutter mobile app scaffold for Strivara, including SSO/PKCE authentication, server settings, and README documentation.
