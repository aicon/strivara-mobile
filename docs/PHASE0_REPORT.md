# 0. fázis zárójelentés

**Dátum:** 2026-11-17  
**Státusz:** 0. fázis lezárva (identitás + debug APK + szerver login igazolt).  
**WebView spike:** [`WEBVIEW_SPIKE.md`](./WEBVIEW_SPIKE.md)

### Eszközön igazolt (2026-11-17)
- Debug APK települt az eredeti mellé (`com.aicon.strivara`).
- Strivara szerver belépés OK.
- Login URL hint javítva: protocol nélküli minta (pl. `pelda.com`), mert a mező `http(s)://` nélkül várja a hostot.
- Aktivitás kártyán a Pulzus sor már létezik; élő BPM recording alatt a **1. fázis (BLE handoff)** feladata.

---

## 1. Elvégzett feladatok

| Feladat | Eredmény |
|---|---|
| Privát fork | `https://github.com/aicon/strivara-mobile` (private) |
| Remotes | `origin` → aicon/strivara-mobile; `upstream` → strivara-project/strivara-flutter |
| Package ID | `com.aicon.strivara` (applicationId + namespace + Kotlin package) |
| Display name | **Strivara** |
| SSO deep link | `strivara-mobile://auth/sso/callback` (párhuzamos telepítéshez) |
| Firebase | **Nincs** a projektben (`google-services.json` hiányzik) – nincs teendő |
| LICENSE / AGPL | Megtartva |
| Debug APK | Sikeres build (Flutter **3.47.7**) |
| WebView spike | Resolve OK; integráció nélkül; doc kész |

---

## 2. Módosított / új fájlok

### Konfig / identitás
- `android/app/build.gradle.kts` — `applicationId` / `namespace`
- `android/app/src/main/AndroidManifest.xml` — label, service FQCN, SSO scheme
- `android/gradle.properties` — `kotlin.incremental=false` (Windows build stabilitás)
- `pubspec.yaml` — description (Dart package name továbbra is `strivara`, importok miatt)
- `ios/Runner/Info.plist` — display name, URL scheme
- `ios/Runner.xcodeproj/project.pbxproj` — `PRODUCT_BUNDLE_IDENTIFIER` → `com.aicon.strivara`

### Kotlin áthelyezés
- **Új:** `android/app/src/main/kotlin/com/aicon/strivara/**`
- **Új:** `android/app/src/test/kotlin/com/aicon/strivara/**`
- **Törölve:** `android/app/src/.../com/strivara/strivara/**`

### Dart
- `lib/core/services/sso_service.dart` — callback URL
- `lib/core/constants/map_constants.dart` — userAgent
- `test/features/auth/controllers/login_controller_test.dart` — callback URL

### Docs
- `docs/PROJECT_ANALYSIS.md`, `docs/IMPLEMENTATION_PLAN.md` (korábbi)
- `docs/WEBVIEW_SPIKE.md` (új)
- `docs/PHASE0_REPORT.md` (ez a fájl)

### Build artifact (lokális, ne commitolandó)
- `build-artifacts/StrivaraMobile-debug-com.aicon.strivara.apk` (~178 MB)

---

## 3. Ellenőrzések eredménye

| Ellenőrzés | Eredmény |
|---|---|
| APK `package` | `com.aicon.strivara` |
| `versionName` / `versionCode` | `0.10.2` / `19` |
| `application-label` | Strivara |
| minSdk / targetSdk | 26 / 36 |
| Firebase config | nincs a repóban |
| Deep link scheme | `strivara-mobile` (Manifest + iOS + Dart) |
| Jogosultságok | változatlanul a Manifestben (location, BLE, Health Connect, FGS, …) – package-függetlenek |
| LICENSE | AGPL-3.0 szöveg megvan |
| `flutter_inappwebview` 6.1.5 resolve | OK, majd eltávolítva |
| Csatlakoztatott Android eszköz | **nincs** → élő login a saját Strivara szerverre **nem** futtatható innen |
| Hálózat | `docs.strivara.com` HTTP 200 (általános reachability) |

---

## 4. Telepíthető build

```
build-artifacts/StrivaraMobile-debug-com.aicon.strivara.apk
```

- Típus: **debug** APK  
- Flutter: 3.47.7  
- Megjegyzés: az első sikeres build a szóköz nélküli junction útvonalról (`...\StrivaraMobile`) + `kotlin.incremental=false` után jött össze. A szóközös mappaútvonal Kotlin incremental cache hibát okozott.

Telepítés (eszköz csatlakoztatva):

```bat
adb install -r "D:\AI-projektek\FitBridge\Strivara\Strivara\build-artifacts\StrivaraMobile-debug-com.aicon.strivara.apk"
```

Ezután az appban add meg a meglévő Strivara szerver URL-t és jelentkezz be (username/password).  
**SSO:** az IdP / Strivara oldalon a redirect URI-t frissíteni kell `strivara-mobile://auth/sso/callback` értékre.

---

## 5. Nyitott kérdések / problémák

1. **Commit + `git push -u origin main`** még nem történt – jóváhagyásodra vár.
2. **Élő szerverkapcsolat** eszközön: nincs adb device; kérlek telepítsd az APK-t és igazold a logint.
3. **SSO redirect** a szerveren / IdP-n külön konfigurációt igényel az új scheme miatt.
4. **Release signing** (`key.properties` / CI secrets) még nincs bekötve ehhez a forhoz – debug build van.
5. **Mappa név szóközzel** (`Strivara`) Windows Gradle/Kotlin alatt problémás lehet; junction workaround: `StrivaraMobile`. Érdemes később átnevezni.
6. `health` plugin KGP figyelmeztetés (upstream) – nem blokkol most.
7. 1–7. fázis (BLE, Health, …) **nem** indult – szándék szerint.

---

## 6. Következő lépés (áttekintés után)

1. Te: APK telepítés + login a saját Strivara szerverre.  
2. Közösen: commit/push a privát `origin`-re.  
3. Jóváhagyás után: **1. fázis (BLE)** feature branch.
