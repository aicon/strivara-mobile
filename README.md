<div align="center">
  <img src="assets/logo/brand_logo_light_theme.png" width="96" height="96" alt="Strivara">

  # Strivara Mobile

  [![License: AGPL-3.0](https://img.shields.io/badge/license-AGPL--3.0-blue)](LICENSE)
  [![Documentation](https://img.shields.io/badge/docs-strivara--docs-brightgreen.svg)](https://aicon.github.io/strivara-docs/)
  [![Ko-fi](https://img.shields.io/badge/Ko--fi-Support-ff5e5b?logo=ko-fi)](https://ko-fi.com/aiconwg)

  **Android companion app for a self-hosted Strivara Server**
</div>

## Screenshots

<p align="center">
  <img src="demo_img/01.jpg" width="180" alt="Strivara Mobile screenshot 01">
  <img src="demo_img/02.jpg" width="180" alt="Strivara Mobile screenshot 02">
  <img src="demo_img/03.jpg" width="180" alt="Strivara Mobile screenshot 03">
  <img src="demo_img/04.jpg" width="180" alt="Strivara Mobile screenshot 04">
  <img src="demo_img/05.jpg" width="180" alt="Strivara Mobile screenshot 05">
  <img src="demo_img/06.jpg" width="180" alt="Strivara Mobile screenshot 06">
  <img src="demo_img/07.jpg" width="180" alt="Strivara Mobile screenshot 07">
  <img src="demo_img/08.jpg" width="180" alt="Strivara Mobile screenshot 08">
  <img src="demo_img/09.jpg" width="180" alt="Strivara Mobile screenshot 09">
  <img src="demo_img/10.jpg" width="180" alt="Strivara Mobile screenshot 10">
  <img src="demo_img/11.jpg" width="180" alt="Strivara Mobile screenshot 11">
  <img src="demo_img/12.jpg" width="180" alt="Strivara Mobile screenshot 12">
</p>

**Documentation:** [aicon.github.io/strivara-docs](https://aicon.github.io/strivara-docs/)

---

**Strivara Mobile** is the Android companion app for your self-hosted [**Strivara Server**](https://github.com/aicon/strivara) (`com.aicon.strivara`). Built as a heavily rewritten and expanded fork of [Endurain Mobile](https://github.com/endurain-project/endurain-flutter), it records GPS and sensor workouts directly on your phone, integrates two-way with Health Connect, puts live progress on your home screen, and gives you seamless access to your Strivara Server dashboard inside the app.

> **Not an official Endurain product.** Endurain® is a trademark of João Vitória Silva; see [TRADEMARK.md](TRADEMARK.md).

---

## Key Enhancements Over Endurain

Compared to upstream `endurain-flutter` (evaluated against commit `50702497`), Strivara Mobile turns a basic GPS recorder into a complete, reliable companion for Strivara Server:

- **Embedded Strivara Server WebView & Single Sign-On:** Adds a dedicated **Strivara** home tab that renders your full Strivara Server web UI inside the app *(upstream only provides Map and Settings)*. Native sign-in, MFA, and OIDC/SSO hand the WebView its own session with a one-time ticket, with pull-to-refresh, a full-screen offline notice and retry, external link handling, and direct file downloads into the phone Downloads folder.
- **Android Home-Screen Widget:** Shows this week's total distance and a seven-day distance chart on the Android launcher (from the server when signed in, or from local recordings in guest/offline mode). During a workout it switches to live elapsed time, distance, speed, and GPS/heart-rate state, with one-tap start, pause, resume, and finish.
- **Two-Way Health Connect Sync (Import & Write-Back):** While upstream Endurain Mobile only reads workouts *from* Health Connect, Strivara Mobile also writes a finished phone recording back—GPS route, duration, distance, one gross calorie total stored as both `TotalCaloriesBurnedRecord` and `ACTIVE_ENERGY_BURNED`, cadence or distance-based steps, heart-rate samples, and speed. Each write carries the local activity id as `clientRecordId`, and the same recording is not written twice. Import deduplicates Health Connect workout ids; it does not hide Strivara-written sessions by that id. Phone Health Connect step and calorie totals are used for the server GPX, not copied back into Health Connect. When an imported workout has overlapping sources, a dedicated watch or band source is preferred over a phone aggregate.
- **47 Customizable Sport Types:** Expands upstream's 5 basic workout types to all **47 Strivara Server activity types** (running, cycling, swimming, skiing, strength, racket, water, and team sports), with customizable visibility, ordering, and localized activity titles.
- **Offline DEM & Barometer Elevation Fusion:** When local SRTM `.hgt` tiles are on the device, elevation uses those tiles and, if the phone has one, the barometer. The tiles are not packaged in the APK. With no tile it falls back to the barometer or raw GPS altitude. No network is required.
- **Expanded Audio Coach, Max-HR Alerts & Connection Cues:** Configurable maximum heart-rate alerts (BPM threshold, default 120; hold from 5 to 300 seconds, default 20), separate spoken cues for GPS lost/found and heart-rate strap lost/found, audio ducking, and spoken auto-pause/resume. Interval announcements say distance, time, lap, and overall pace or speed. Heart rate is not part of that sentence. Interval customization in Settings covers the original five sport types; the other types use the default interval.
- **Refined Calorie & Speed Calculations:** Gross calories add Mifflin–St Jeor resting energy from weight, height, age, and sex (70 kg, 170 cm, and 35 years when the profile is missing). GPS speed spikes are removed with a per-sport speed cap; gaps shorter than one second are treated as one second, and duplicate timestamps do not create a speed.
- **Hardened BLE, Recovery & Battery Survival:** Recording runs in a foreground service with type `location|connectedDevice` while a sensor is in use. A separate foreground notification marks connected sensors; GATT stays in the Dart app process, with automatic reconnect. The BLE Diagnostics screen can scan, connect, and show live readings and logs. An in-progress recording is restored after a crash or restart. After an aggressive process kill (such as Xiaomi HyperOS/MIUI), auth storage retries the Keystore and keeps a local session backup. There is no battery-optimization exemption. Local and LAN server addresses are supported.
- **UI, Localization & Diagnostics Polish:** Strivara light/dark branding, an optional heart-rate pill on the map, and the app version in Settings (`Strivara • 1.0.2 (commit)` when the build passes `GIT_COMMIT_HASH`, otherwise the build number). Translations cover 30 languages.

---

## Features

### Native Workout Recording & Maps
- Record outdoor and indoor activities across 47 sport types, with a live GPS route on the map.
- Start, pause, resume, finish, or discard sessions. Auto-pause uses GPS speed and accuracy thresholds. Finish and discard ask for confirmation first.
- Works fully offline or in **Guest Mode** without a server connection; completed GPX recordings are stored locally and queued with automatic, idempotent retry when connectivity returns.
- Crash-resilient recording persistence attempts to recover interrupted workouts after app restarts.

### Bluetooth LE Sensors & Diagnostics
- Supports Bluetooth LE heart-rate straps, cycling cadence (CSC), running cadence (RSC), and cycling power meters. Wheel-speed and running-speed fields on those sensors are not used; workout speed comes from GPS.
- Automatic background reconnection when a sensor temporarily drops.
- Dedicated **BLE Diagnostics** screen for scanning nearby devices, monitoring live sensor streams, and troubleshooting connection logs.

### Audio Coach & Safety Alerts
- Spoken interval cues (distance, time, lap, and overall pace or speed) with audio ducking over background music or podcasts. Heart rate is not part of that sentence. Per-sport interval settings cover the original five types; the others use the default interval.
- Configurable **Max Heart Rate Alert**: BPM threshold (default 120) and a hold from 5 to 300 seconds (default 20).
- Independent spoken alert toggles for GPS signal loss/recovery and heart-rate monitor disconnect/reconnect.

### Integrated Strivara WebView & Server Sync
- Three-tab navigation (**Strivara**, **Map**, **Settings**) keeping your native recorder and full server analytics together in one app.
- Automatic session handoff between native authentication and the embedded web UI—no duplicate login prompts. The WebView gets its own session from a one-time ticket.
- Direct GPX and archive downloads from the server interface into the device Downloads folder, and a full-screen offline notice with one-tap reload.

### Local History & Preferences
- Browse local recordings, inspect route summaries, share/export GPX files, retry failed uploads, and configure whether local GPX files are retained after successful server upload.
- Customize server URL (public domain or local LAN IP/hostname), language (30 languages), metric/imperial units, visible sport types, and optional user-approved crash/diagnostics reporting.

---

## Health Connect and Privacy

Strivara imports Health Connect workouts for the signed-in user, and can write a finished phone recording back to Health Connect on the device (including in Guest Mode). Health data is sent only to the Strivara Server that user configured. There are no ads, and health data is not shared with third parties.

- **Read permissions:** exercise, distance, active calories, total calories, steps, heart rate, exercise routes, and history beyond 30 days.
- **Write permissions:** exercise, distance, active calories, total calories, steps, heart rate, speed, and exercise route.

The in-app Health Access screen lists the data categories Strivara asks for. Android's permission-rationale screen opens the privacy policy:
- **App page:** [fitbridge.776515.xyz/strivara.html](https://fitbridge.776515.xyz/strivara.html)
- **Privacy policy:** [fitbridge.776515.xyz/strivara_privacy.html](https://fitbridge.776515.xyz/strivara_privacy.html)

---

## Installation

Requires a running [Strivara Server](https://github.com/aicon/strivara) instance for sync and dashboard features.

### Prebuilt APK
- Download the signed `.apk` from [GitHub Releases](https://github.com/aicon/strivara-mobile/releases).
- Track and install those releases with [Obtainium](https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https%3A%2F%2Fgithub.com%2Faicon%2Fstrivara-mobile). Obtainium itself is available from [obtainium.imranr.dev](https://obtainium.imranr.dev/).
- Google Play is the next distribution step. From January 2027, Google tightens installation on certified Android devices: the straightforward path is the Play Store, and installing an APK another way becomes a much harder, limited flow. That is why Strivara is raising the one-time $25 Play Developer fee and looking for Play closed-test volunteers now.
- Sponsors can help on [Ko-fi](https://ko-fi.com/aiconwg). Testers can say they are available by opening an issue on [aicon/strivara-mobile](https://github.com/aicon/strivara-mobile/issues).

### Building from Source
Requires **Flutter 3.47** or newer:

```bash
flutter pub get
flutter build apk --release
```

Sign the release build with your own upload keystore. **Do not commit `key.properties` or any keystore files.**

---

> [!NOTE]
> Strivara is a personal hobby project developed in my spare time, primarily for my own use. I am glad to share it with others who may find it useful, but I cannot provide customer support, guarantee individual assistance, or take on custom feature requests. Contributions are entirely voluntary and do not imply support, priority, or influence over the direction of the project.

---

## Support

Strivara is a free, non-profit hobby project. If you enjoy using it, you can help cover the one-time $25 Google Play Developer registration fee to bring Strivara Mobile to the Play Store!

[![Support on Ko-fi](https://img.shields.io/badge/Ko--fi-Support-ff5e5b?style=for-the-badge&logo=ko-fi)](https://ko-fi.com/aiconwg)

---

## License & AGPL Compliance

Strivara Mobile is licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE). Keep the license and the [trademark notice](TRADEMARK.md) intact when sharing or distributing modified copies.