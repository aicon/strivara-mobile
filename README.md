<div align="center">
  <img src="assets/logo/brand_logo_light_theme.png" width="96" height="96" alt="Strivara">

  # Strivara

  Android companion for a self-hosted Strivara server. Heavily rewritten and bug-fixed fork of the Endurain mobile app. Not an official Endurain product.

  [![License: AGPL-3.0](https://img.shields.io/badge/license-AGPL--3.0-blue)](LICENSE)
  [![Ko-fi](https://img.shields.io/badge/Ko--fi-Support-ff5e5b?logo=ko-fi)](https://ko-fi.com/aiconwg)
</div>

Strivara records on the phone, syncs Health Connect, and opens your own server in the app. Package: `com.aicon.strivara`. AGPL-3.0. Endurain® is a trademark of João Vitória Silva; see [TRADEMARK.md](TRADEMARK.md).

## Screenshots

<p>
  <img src="demo_img/2026-11-28 15.13.31.jpg" width="180" alt="Server home in the app, light">
  <img src="demo_img/2026-11-28 15.14.20.jpg" width="180" alt="Server home in the app, dark">
  <img src="demo_img/2026-11-28 15.18.17.jpg" width="180" alt="Map with live heart rate before a ride">
  <img src="demo_img/widget-demo-1.png" width="180" alt="Home widget weekly distance">
  <img src="demo_img/widget-demo-2.png" width="180" alt="Home widget while recording">
</p>

## What it does

- Native GPS recording for run, ride, walk, hike, and other sports, with pause, GPX, and upload to your server
- Bluetooth heart-rate strap and on-device spoken progress
- Home-screen widget: weekly distance, or the live recording
- Health Connect import and write-back of the session you just recorded
- Server WebView for the Strivara site, plus sign-in, MFA, and SSO
- Light and dark UI

## Health Connect and privacy

Strivara reads and writes health data only for the signed-in user, and sends it only to the Strivara server that user configured. No ads and no third-party sharing.

Read: exercise, distance, active calories, total calories, steps, heart rate, exercise routes, and history beyond 30 days.

Write: exercise, distance, active calories, total calories, steps, heart rate, speed, and exercise route.

- App: [fitbridge.776515.xyz/strivara.html](https://fitbridge.776515.xyz/strivara.html)
- Privacy policy: [fitbridge.776515.xyz/strivara_privacy.html](https://fitbridge.776515.xyz/strivara_privacy.html)

The Health Connect permission screen opens the privacy policy.

## Installation

GitHub Releases ship a signed `.apk`. Obtainium can track that release. Google Play is the next step; it is not in the store yet.

Build from source with Flutter 3.47 or newer: `flutter pub get`, then `flutter build apk --release` with your own upload key. Do not commit `key.properties` or a keystore.

## Support

Strivara is a free, non-profit hobby project. If you enjoy it, you can help cover the one-time $25 Google Play Developer fee.

[![Support on Ko-fi](https://img.shields.io/badge/Ko--fi-Support-ff5e5b?style=for-the-badge&logo=ko-fi)](https://ko-fi.com/aiconwg)

## License

[GNU AGPL-3.0](LICENSE). Keep the license and the [trademark notice](TRADEMARK.md) when you share a modified copy.
