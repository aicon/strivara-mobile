# Strivara – Megvalósítási terv

**Dátum:** 2026-11-18  
**Alap:** [`PROJECT_ANALYSIS.md`](./PROJECT_ANALYSIS.md) + elfogadott termékdöntések  
**Státusz:** Fázis **1–5** és **7 (Android widget)** kész. **Fázis 2** Health Connect kétirányú (olvasás + írás, kalória/lépés, memória) — kész (`docs/HEALTH_CONNECT_FIX.md`, 0.10.2+26). **Fázis 6** elemzés kész; grafikai redesign később. **Következő:** stabil **release APK**, majd szerver **2B** (`activities:read` API-key a `/summaries` endpointra).

**Alkalmazás:** Strivara  
**Package ID:** `com.aicon.strivara`  
**Upstream:** `strivara-project/strivara-flutter`  
**Origin:** privát `aicon` repository (létrehozandó / bekötendő)

---

## 1. Cél és nem-célok

### Cél
Saját, hosszú távú Strivara Android kliens, amely:
- kompatibilis marad az eredeti Strivara szerverrel;
- AGPL-3.0 és copyright megőrzésével forkolható;
- javítja a BLE handoffot és a Health Connect stabilitást;
- WebView kezdőfelülettel és testreszabható aktivitástípusokkal bővül;
- későbbi launcher widgethez kész központi aktivitáskezelővel rendelkezik.

### Most nem készül
- Térkép grafikai redesign (csak elemzés + terv)
- Upstream PR-ek (saját fork irány)
- iOS WidgetKit (Android home widget: Fázis 7)

---

## 2. Függőségi sorrend (kritikus út)

```
0. Fork + Identitás + AGPL + (WebView spike)
        │
        ├──────────────────┐
        ▼                  ▼
1. BLE handoff + élő HR    2. Health Connect (2 irány + kalória/lépés + memória)
        │                  │
        └────────┬─────────┘
                 ▼
3. Központi aktivitásállapot (starting, recovery, widget-kész API)
                 │
                 ▼
4. Aktivitástípus-katalógus (47 + migráció + settings UI)
                 │
                 ▼
5. WebView alsó navigáció (függ: szerver URL + nav shell)
                 │
                 ▼
6. Térkép elemzés (MAP_REDESIGN_ANALYSIS) → grafika később
                 │
                 ▼
7. Widget (külön fázis, később)
```

**Miért ez a sorrend**

| Fázis | Függőség |
|---|---|
| 0 | Minden további build a saját package-re megy; remote/licenc alap |
| 1 | Független a Health-től; recording pipeline magja |
| 2 | Független a BLE-től; párhuzamosítható 1-gyel jóváhagyás után |
| 3 | Épít a stabil recording/BLE pipeline-ra; típuskatalógus előtt legyen a state API |
| 4 | Picker/UI a state + map indítóra épül; 47 típus a health mapot is érinti |
| 5 | Alsó nav shell + server URL; WebView spike eredménye a 0-ból |
| 6 | Nav struktúra után értelmes; nem blokkolja 1–5-öt |
| 7 | Csak a 3-as API stabilitása után |

**Párhuzamosítás (jóváhagyás után):** fázis 1 és 2 külön feature branchen futhat párhuzamosan; merge a 3 elé.

---

## 3. Fázisok részletesen

### Fázis 0 – Fork, identitás, licenc, spike

**Cél:** saját app-identitás és git alap; build elkülönül az eredetitől.

**Feladatok**
1. Privát GitHub repo `aicon` alatt; local: `origin` = saját, `upstream` = eredeti.
2. `main` = saját stabil ág; feature branchek a fázisoknak.
3. Package / namespace: `com.aicon.strivara` (Kotlin package áthelyezés).
4. Display name: **Strivara** (`AndroidManifest` label, iOS display ha érintett).
5. `pubspec` version / name előkészítés (saját verziószám-politika dokumentálva).
6. Signing: release keystore a `D:\AI-projektek\sig` útvonalról (titkok **nem** a repóba, **nem** a chatbe).
7. `LICENSE`, copyright headerek, `TRADEMARK.md` megtartása; rövid AGPL kötelezettség-blokk a docs-ban (már a PROJECT_ANALYSIS §10).
8. **Spike:** `flutter_inappwebview` feloldás a jelenlegi Flutter SDK / Android Gradle környezetben (file chooser, download, cookie) – eredmény rögzítése a tervbe / `WEBVIEW_HOME` előjegyzésbe. Ha nem felel meg: dokumentált alternatíva jóváhagyásra.

**Módosítandó / érintett fájlok**
- `android/app/build.gradle.kts` (`applicationId`, `namespace`)
- `android/app/src/main/AndroidManifest.xml` (label)
- `android/app/src/main/kotlin/com/strivara/strivara/**` → `com/aicon/strivara/**`
- `android/app/src/test/kotlin/**` (package)
- `pubspec.yaml` (name/description/version policy)
- `ios/Runner.xcodeproj` / `Info.plist` (bundle id / display – ha iOS build is cél)
- `docs/PROJECT_ANALYSIS.md` (státusz)
- git remotes (nem fájl)

**Kilépési kritérium**
- Debug APK települ `com.aicon.strivara` alatt az eredeti mellé.
- `upstream` fetch működik; `origin` privát.
- WebView spike jegyzőkönyv (pass/fail + döntés).

**Doc kimenet:** rövid bejegyzés CHANGELOG-ban / IMPLEMENTATION_PLAN státusz frissítés.

---

### Fázis 1 – BLE handoff javítás

**Cél:** Polar A370 (és standard HR strap) kapcsolatban marad recording alatt; élő BPM a Flutter UI-n; egy GATT.

**Feladatok**
1. Handoff szekvencia audit: `prepareNativeSource` → disconnect complete → FGS start → `HeartRateGattClient.start`.
2. Race kiküszöbölés: ne induljon Dart reconnect; ne legyen második GATT; disconnect await.
3. Native client: autoConnect stratégia felülvizsgálat, timeout/retry, CCCD write confirm, státusz callback.
4. Élő HR: MethodChannel/EventChannel (vagy meglévő recorder event) → `ActivityRecordingState.currentHeartRateBpm` (+ power/cadence ha ugyanaz a minta).
5. Map / stats UI a recording state élő HR-jét használja recording alatt (ne a Dart `SensorService`-t).
6. Diagnosztikai breadcrumb (státusz, attempt count – **nem** nyers MAC/token).
7. Unit tesztek Kotlin parser/handoff ahol lehetséges; Flutter service tesztek mockkal.

**Módosítandó fájlok (várható)**
- `lib/core/services/modules/sensors_module.dart`
- `lib/core/services/modules/activity_module.dart`
- `lib/features/sensors/services/sensor_service.dart`
- `lib/features/sensors/services/universal_ble_sensor_connection_adapter.dart`
- `lib/features/activity/services/activity_recording_service.dart`
- `lib/features/activity/services/native_activity_recorder_channel.dart`
- `lib/features/activity/models/activity_recording_state.dart`
- `lib/features/map/controllers/map_sensor_controller.dart`
- `lib/features/map/screens/map_screen.dart` (élő HR forrás recording alatt)
- `android/.../HeartRateGattClient.kt` (+ power/cadence kliensek konzisztencia)
- `android/.../ActivityRecorderService.kt`
- `android/.../ActivityRecorderChannel.kt` / Coordinator
- `android/.../ActivityRecorderServiceTest.kt`, `HeartRateGattClientTest.kt`
- `test/**` kapcsolódó Dart tesztek

**Kilépési kritérium**
- Polar A370: csatlakozás → start → ≥10–15 perc → background → képernyő off → HR folyamatos / újracsatlakozás; aktivitás nem áll le disconnectre.
- UI mutat élő BPM-et recording alatt.
- Doc: `docs/BLE_FIX.md`.

---

### Fázis 2 – Health Connect (javítás + bővítés) — **kész (0.10.2+26)**

**Cél:** stabil, **kétirányú** Health Connect; kalória + lépés eljut a szerverre; nincs OOM; beltéri no-route; nincs fake GPS.

**Döntés (2026-11-17):** a híd kalóriát a Google/eszköz TCX-éből veszi (nem számol). A mobilnál a forrás: **Health Connect olvasás** (és írás a saját felvételekre). Lépés + kalória kötelező cél; kadencia továbbra is BLE/GPX pontonként, ha van jel.

**FitBridge referencia (2026-11-17 audit):** a FitBridge app **nem ír HC-be** (nincs `insertRecords` / `WRITE_*`). A „jó mentés” = HC **olvasás → `SessionSnapshot` → `TcxWriter`**: session, route, HR, distance, **ActiveCalories** (fallback TotalCalories). **Lépés nincs** (se permission, se mező). Strivara Phase 2 lesz az első író ebben a stackben; mezőkontraktus = FitBridge read set + steps csak ha a recorder tényleg számolt.

**Feladatok**

*A – Stabilitás (eredeti)*
1. Memóriaprofil: hol tartjuk a teljes ablak HR/route listát.
2. Chunked / workout-scoped HR és route olvasás; listák korai felszabadítása.
3. Importálhatóság: `hasRoute` nem kötelező; no-route workout selectable.
4. GPX builder: route nélküli / HR time-series; **mesterséges lat/lon tilos**.
5. Szerver: route nélküli GPX / meta ellenőrzés.
6. Progress UI, hibás rekord skip, serial queue, ismételt sync.

*B – Olvasás: kalória + lépés*
7. Health Connect: `TOTAL_CALORIES_BURNED` / workout energy és `STEPS` (workout ablak) tényleges beolvasása a `HealthWorkout` modellbe (ma: permission van, uploadban eldobva).
8. GPX feltöltés: híd mintájára `gpxtpx:TrackStatsExtension` / `Calories` (+ steps, ha a szerver/GPX út engedi); ne maradjon UI-only.
9. Health → Strivara sync: ezek a mezők menjenek a feltöltött GPX-be.

*C – Írás (2. irány)*
10. Jogosultság: WRITE workout / distance / calories / steps / HR (ahol a `health` package + HC engedi).
11. Mobil felvétel stop után (vagy feltöltéskor): aktivitás **írása Health Connectbe** (session + elérhető metrikák), hogy más appok / a híd-szerű kör is lássa.
12. Idempotencia / duplikátum-védelem (ne írjon kétszer ugyanarra a local id-re).

*D – Kapcsolódó feltöltés-polírozás (ugyanebben a fázisban)*
13. Aktivitásnév: híd formula (`{Napszak} {Típus}`), de **az app UI nyelvére lokalizálva** a GPX `<name>`-ben; `<type>` maradjon szerver-kompatibilis token.
14. Bringás kadencia: ha van BLE forrás, ellenőrizni hogy a GPX `gpxtpx:cad` és a szerver avg/max cad megjelenik.

**Módosítandó fájlok (várható)**
- `lib/features/health/services/health_package_platform_adapter.dart`
- `lib/features/health/services/health_sync_service.dart`
- `lib/features/health/services/health_workout_gpx_builder.dart`
- `lib/features/health/models/health_workout.dart`
- `lib/features/health/controllers/health_sync_controller.dart`
- `lib/features/health/widgets/health_sync_available_view.dart`
- `lib/features/health/models/health_sync_state.dart`
- `android/.../AndroidManifest.xml` (HC write permission-ök)
- `lib/features/activity/services/activity_gpx_builder.dart` / `gpx_document_builder.dart` (Calories extension, lokalizált név)
- `lib/features/activity/controllers/activity_recording_controller.dart` (HC write trigger)
- `lib/l10n/*.arb` (napszakos cím + no-route szövegek)
- `test/features/health/**`, `test/features/activity/**`

**Kilépési kritérium**
- Nagy history sync nem omlik; beltéri workout importálható HR-rel; nincs generált GPS.
- HC **olvasás**: kalória (és lépés, ha van) megjelenik az Strivara aktivitáson (hid-szerűen).
- HC **írás**: mobil felvétel megjelenik Health Connectben; ismételt stop nem duplikál.
- Doc: `docs/HEALTH_CONNECT_FIX.md` (memória + 2 irány + kalória/lépés).

---

### Fázis 3 – Központi aktivitásállapot

**Cél:** egyetlen recording; race-mentes start; recovery; widget-kész API **widget nélkül**.

**Feladatok**
1. `ActivityRecordingStatus.starting` bevezetése.
2. Controller: atomi start foglalás (`_startInFlight` / status gate).
3. `recoverActiveRecording` app lifecycle / composition root szinten.
4. Publikus szerződés: `start`, `pause`, `resume`, `stop`, `state`, `openActiveOrStart` (vagy ekvivalens) – dokumentálva widgethez.
5. Map / későbbi belépők csak ezen a kapun keresztül.
6. Unit tesztek: párhuzamos start, már futó tiltás, recovery.

**Módosítandó fájlok (várható)**
- `lib/features/activity/models/activity_recording_state.dart`
- `lib/features/activity/controllers/activity_recording_controller.dart`
- `lib/features/activity/services/activity_recording_service.dart`
- `lib/core/services/modules/activity_module.dart`
- `lib/app.dart` / `main.dart` (recovery trigger)
- `lib/features/map/screens/map_screen.dart` (ne saját recovery-only út)
- `test/features/activity/**`

**Kilépési kritérium**
- Tesztek zöldek a race/recovery forgatókönyvekre.
- Doc: `docs/ACTIVITY_STATE_MANAGER.md`.

---

### Fázis 4 – Aktivitástípusok (47)

**Cél:** szerverkatalógus, migráció, enable/order, ikonok.

**Feladatok**
1. Ikonkonvenció vizsgálat: mobil Material/Cupertino vs szerver Lucide csoportok → mapping tábla.
2. Numerikus katalógus modell (1–47) + lokalizált címkék.
3. Migráció: régi `run/ride/walk/hike/other` → numeric ID; meglévő SQLite rekordok olvasása backward-compat.
4. Prefs: enabled set + ordered id list; ismeretlen új típus default enabled (dokumentálva).
5. Settings UI: kapcsolók + drag-and-drop reorder.
6. Activity picker csak enabled + order szerint.
7. Health type map bővítése a gazdagabb katalógus felé (ahol egyértelmű).

**Módosítandó fájlok (várható)**
- `lib/features/activity/models/activity_type.dart` (vagy új `activity_type_catalog.dart`)
- `lib/features/activity/widgets/activity_type_picker.dart`
- `lib/features/activity/widgets/activity_type_label.dart`
- új: `.../repositories/activity_type_settings_repository.dart`
- új: settings screen / controller
- `lib/features/settings/screens/settings_screen.dart`
- `lib/features/health/models/health_workout_type.dart`
- `lib/l10n/*.arb`
- assets vagy IconData mapping modul
- `test/**`

**Kilépési kritérium**
- 47 típus listázható; enable/order tartós; régi aktivitások olvashatók.
- Doc: `docs/ACTIVITY_TYPES_SETTINGS.md`.

---

### Fázis 5 – WebView alsó navigáció

**Cél:** 3 fül; WebView home; file up/down; friss főoldal; session keep.

**Előfeltétel:** Fázis 0 WebView spike = pass (vagy jóváhagyott fallback).

**Feladatok**
1. `flutter_inappwebview` dependency (ha spike OK).
2. Új feature: WebView screen; URL a `SecureStorageService` / session originből.
3. `AppBottomNav`: Strivara | Térkép | Beállítások; default index 0.
4. Tab visibility: WebView tabre lépés / hideg start → `loadUrl(root)`; cookie megmarad.
5. Back: WebView history, majd app.
6. File chooser + download (FitBridge `ServerWebView` / `ServerFileTransfer` mintára).
7. Domain policy: csak konfigurált origin belsőként; külső: rendszerböngésző / tiltás (dokumentált).
8. Nincs indokolatlan JS bridge érzékeny adatokhoz.

**Módosítandó fájlok (várható)**
- `pubspec.yaml`
- `lib/shared/widgets/app_bottom_nav.dart`
- `lib/shared/adaptive/adaptive_bottom_navigation.dart` (tab focus callback)
- `lib/core/navigation/app_routes.dart`
- új: `lib/features/webview/**`
- Android manifest (ha kell cleartext/network – meglévő policy szerint)
- `lib/l10n/*.arb`
- referencia (csak olvasás): FitBridge `ServerWebView.kt`, `ServerFileTransfer.kt`

**Kilépési kritérium**
- Login megmarad root reload után; tab váltás főoldalt tölt; file up/down működik.
- Doc: `docs/WEBVIEW_HOME.md`.

---

### Fázis 6 – Térkép elemzés (implementáció később) ✅ elemzés

**Cél:** `docs/MAP_REDESIGN_ANALYSIS.md` – funkciólista, adatforrás, GPS, aktív aktivitás kapcsolat, rétegek, vezérlők, korlátok, szükséges módosítások; **grafika nem találódik ki**.

**Kész (2026-11-17)**
1. Jelenlegi map screen teljes funkcióinventarizálás.
2. Illesztési pontok az új 3-fülű navhoz és élő HR forráshoz.
3. Javaslatok a későbbi grafikai spechez (nem implementáció).
4. Preserve checklist (18 pont).

**Módosított fájlok**
- `docs/MAP_REDESIGN_ANALYSIS.md` (új)
- kód: nincs (szándékos)

**Kilépési kritérium**
- [x] Elemző doc megírva
- [ ] Grafikai spec / ticket (külön, később)

---

### Fázis 7 – Widget (Android) — **kész (mobil 1A+2A)**

Lásd [`docs/HOME_WIDGET.md`](./HOME_WIDGET.md).

- Idle: heti táv **minden típusra** (JWT `GET /activities/summaries?period=week`, offline local fallback) + Start Recording a konfigurált típusra
- Aktív: idő / táv / sebesség, BT+GPS ikon ha élő; **Stop=pause**, **Finish=stop/save**
- Configure: enabled aktivitástípusokból választás widget-példányonként
- Bridge: MethodChannel + `strivara-mobile://widget` deep link → `ActivityRecordingController`
- Frissítés: app resume + recording változás + upload queue drain + login/auth mode (nem AlarmManager)
- **Később (2B, szerver):** API-key `activities:read` ugyanarra a `/summaries` endpointra (Dreeve / külső) — release APK után

---

## 4. Összesített fájllista (magas szint)

| Terület | Új | Módosuló |
|---|---|---|
| Identitás / Android | – | `build.gradle.kts`, Manifest, Kotlin package tree, tesztek |
| BLE / natív | esetleg event DTO | GattClientek, RecorderService, Channel, Dart modules/services, map sensor UI |
| Health | – | adapter, sync service, GPX builder, UI, l10n, tesztek |
| Activity state | – | state/controller/service, app lifecycle, tesztek |
| Activity types | catalog, settings repo/UI, icon map | picker, labels, health map, l10n |
| WebView | teljes `features/webview` | bottom nav, adaptive tabs, pubspec, l10n |
| Docs | fázisonkénti `docs/*` | ANALYSIS, PLAN, TESTING |
| Map redesign | `MAP_REDESIGN_ANALYSIS.md` | (kód később) |

---

## 5. Tesztelési terv

Részletes eredmények később `docs/TESTING.md`-ben; itt a kötelező mátrix.

### 5.1. Fázis 0
- [ ] `com.aicon.strivara` települ az eredeti mellé
- [ ] Alkalmazásnév: Strivara
- [ ] `upstream` / `origin` remote OK
- [ ] WebView spike: cookie, file chooser, download próba (minimális sample vagy jegyzőkönyv)

### 5.2. BLE (Polar A370 kiemelt)
- [ ] Csatlakozás aktivitás előtt (élő HR)
- [ ] Start után kapcsolat megmarad
- [ ] Élő BPM a recording UI-n (nem csak GPS pontra várva)
- [ ] 10–15 perc folyamatos rögzítés
- [ ] Képernyőváltás / minimalizálás / képernyő off
- [ ] Átmeneti BT veszteség → újracsatlakozás; aktivitás nem áll le
- [ ] Stop után szabályos handoff vissza Dart oldalra
- [ ] Regresszió: BLE mellkaspánt

### 5.3. Health Connect
- [ ] Kis adatmennyiség
- [ ] Nagy ablak / sok HR minta – **nincs crash**; memória jegyzőkönyv
- [ ] GPS-es outdoor import
- [ ] GPS nélküli beltéri import (HR + meglévő mezők)
- [ ] Nincs mesterséges útvonal a GPX-ben
- [ ] Hiányos rekord skip
- [ ] Ismételt sync; sync közben minimalizálás / navigáció
- [ ] Újrapróbálás hiba után
- [ ] Kalória beolvasás HC-ből → GPX / szerver megjelenés
- [ ] Lépés beolvasás HC-ből → GPX / szerver (ahol támogatott)
- [ ] Mobil felvétel **írása** HC-be (workout + metrikák)
- [ ] Duplikátum-mentes újrastop / újrasync
- [ ] Lokalizált aktivitásnév a GPX `<name>`-ben (hid formula, app nyelv)

### 5.4. Aktivitásállapot
- [ ] Egy start OK
- [ ] Dupla tap / párhuzamos start → egy session
- [ ] Futó mellett második start tiltva; aktív megnyitható
- [ ] Típus nem cserélhető futás közben
- [ ] Process kill → recovery
- [ ] Stop → completed / idle helyes

### 5.5. Aktivitástípusok
- [ ] 47 megjelenik a settingsben
- [ ] Disable → nincs a pickerben; régi aktivitás megmarad
- [ ] Reorder tartós újraindítás után
- [ ] Régi 5-ös string rekordok migráció / olvasás
- [ ] Új / ismeretlen ID biztonságos kezelése
- [ ] Ikonok konzisztensek a mappinggel

### 5.6. WebView
- [ ] Hideg start → webes főoldal
- [ ] Login + session megmarad root reload után
- [ ] Belső navigáció + vissza
- [ ] Térkép/Beállítások → vissza WebView = friss főoldal
- [ ] Fájlfeltöltés (SAF)
- [ ] Fájlletöltés + visszajelzés
- [ ] Elérhetetlen szerver hibakezelés
- [ ] Külső domain viselkedés a policy szerint
- [ ] Recording nem szakad tab váltáskor

### 5.7. Térkép (elemzés utáni regresszió)
- [ ] Meglévő recording / poliline / lock / stats továbbra is működik
- [ ] Élő HR forrás recording alatt helyes

### 5.8. Általános
- [ ] Nincs token/jelszó a logokban
- [ ] AGPL / copyright fájlok megvannak
- [ ] Upstream sync konfliktus-ellenőrzés feature merge előtt

---

## 6. Dokumentációs kötelezettségek fázisonként

Minden fázis végén: módosított fájlok, döntések, teszteredmények, fennmaradó kockázatok a megfelelő `docs/*` fájlban.  
Sikert **ne** jelentsünk csak compile alapján – BLE és Health eszközön igazolt legyen.

---

## 7. Jóváhagyási checklist (felhasználó)

Kérjük a következőkre a zöld utat a kód indítása előtt:

- [ ] Fázisok sorrendje és párhuzamosítási szabály (1‖2) elfogadva
- [ ] BLE: handoff javítás + élő HR (nem full rewrite) elfogadva
- [ ] Health: no-route + memóriajavítás, nincs fake GPS elfogadva
- [ ] Típusok: 47 + migráció elfogadva
- [ ] WebView: `flutter_inappwebview` elsődleges + FitBridge minta elfogadva
- [ ] Identitás 0. fázisban: `com.aicon.strivara` / Strivara elfogadva
- [ ] Widget out of scope; state widget-kész elfogadva
- [ ] Térkép: csak elemzés most elfogadva
- [ ] Privát fork létrehozása / bekötése mehet a 0. fázisban

**Következő konkrét lépés:** stabil signed **release APK** (tag + workflow), majd szerver **2B** summaries API-key.

---

*Fázis 1–5 + 7 mobil kész; Fázis 6 grafika és 2B szerver várakozik.*
