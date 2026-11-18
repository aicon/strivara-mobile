# Strivara – Projektállapot-felmérés

**Dátum:** 2026-11-17 (frissítve: döntések rögzítve)  
**Forrás:** `strivara-project/strivara-flutter` (`main` @ `346e13e`, v0.10.2+19)  
**Célalkalmazás:** Strivara (`com.aicon.strivara`)  
**Státusz:** Állapotfelmérés lezárva; döntések elfogadva. Nagyobb kódmódosítás a megvalósítási terv jóváhagyása után indul.  
**Kapcsolódó terv:** [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md)

---

## 0. Elfogadott termékdöntések (2026-11-17)

| # | Terület | Döntés |
|---|---|---|
| 1 | Fork | Privát GitHub repo; `upstream` megmarad; **AGPL-3.0** kötelezettségek dokumentálva és betartva |
| 2 | BLE | Meglévő Dart → natív FGS **handoff javítása** (nem csere); race-mentes átadás; **élő HR a Flutter UI-ra** recording alatt; **egyetlen GATT** szenzoronként; kiemelt teszt: **Polar A370** |
| 3 | Health Connect | **GPS nélküli beltéri** import is; HR + forrásban meglévő adatok megőrzése; **nincs mesterséges GPS**; memória-OOM **valódi javítás**, nem kizárással |
| 4 | Aktivitástípusok | Szerver **47 numerikus** katalógus elsődleges; 5 mobilos típus **migrációja**; enable/disable, drag-and-drop sorrend, stabil ID, egységes ikon (előtte ikonkonvenció vizsgálat) |
| 5 | WebView | Elsődleges vizsgálandó / használandó: **`flutter_inappwebview`** (ha a környezet támogatja); FitBridge `ServerWebView` minta; URL a meglévő konfigból; file up/down; indításkor + tab visszatéréskor **friss főoldal**, cookie/session megtartva |
| 6 | Identitás | **0. fázisban** `com.aicon.strivara`; saját build/verzió előkészítés; eredeti LICENSE / copyright megtartása |
| 7 | Widget | **Most nem**; későbbi fázis; központi aktivitáskezelő legyen widget-kész |
| 8 | Térkép | Külön elemzés + áttervezési terv; meglévő funkciók maradnak; grafika később |

---

## 1. Architektúra áttekintés

### 1.1. Rétegek

| Réteg | Szerep | Főbb belépési pontok |
|---|---|---|
| Composition root | App-lifetime szolgáltatások | `lib/main.dart`, `lib/core/services/app_services.dart` |
| Modulok | Feature wiring | `auth_module`, `activity_module`, `sensors_module`, `health_module` |
| Feature UI | Képernyők / controllerek | `lib/features/*` |
| Shared UI | Adaptive Material/Cupertino | `lib/shared/adaptive/*` |
| Android natív | FGS rögzítés + GATT | `android/.../activity/*` |
| iOS natív | Background recorder | `ios/` (ezen a fázison másodlagos) |

A függőségi irány szándékosan egyirányú: `SensorsModule` nem ismeri az activityt; a handoff-gátat callbackkel (`canAutoReconnect`) kapja.

### 1.2. Navigáció (jelenlegi → cél)

- Top-level: `go_router` (`loading` → `login` / `home`), session-driven redirect.
- Home jelenleg: `AppBottomNav` – **2 fül** (Térkép, Beállítások).
- **Cél:** 3 fül – **Strivara (WebView)** | **Térkép** | **Beállítások**; default = WebView.
- Androidon `IndexedStack` tartja életben a füleket → WebView tab-fókusznál explicit root reload szükséges.
- Az aktivitásrögzítés UI-ja a térképen él; a `ActivityRecordingController` app-lifetime (widget-késznek kell maradnia).

### 1.3. Hitelesítés és szerverkapcsolat

- Szerver URL + tokenek: `SecureStorageService` + nem-titkos URL tükör prefs-ben.
- PKCE, SSO, MFA; `ApiClient` connection profile-lal.
- WebView URL forrása: ugyanez a szerver origin – **nincs hardcode**.

### 1.4. Beállítások tárolása

| Adat | Tároló |
|---|---|
| Server URL, username, tokenek, session | Secure storage (+ URL prefs tükör) |
| Nyelv, mértékegység, tile, audio, auto-pause, retention, sensor, health flags, crash opt-in | `shared_preferences` |
| *(új)* Aktivitástípus enable + sorrend | prefs, stabil numerikus ID-kkal |
| Lokális aktivitás meta | SQLite |
| GPX | app private storage |
| Aktív rögzítés | natív/file active activity store |

---

## 2. Fontosabb modulok és kapcsolatok

```
AppServices
├── AuthModule ──────────────► ApiClient, session, server URL
├── SensorsModule ───────────► SensorService → universal_ble (elő-recording)
├── ActivityModule ──────────► ActivityRecordingController  ← widget később ide
│                              ├── ActivityRecordingService
│                              │     └── NativeActivityRecorderChannel
│                              │           └── ActivityRecorderService (FGS)
│                              │                 └── HeartRateGattClient (+ élő HR event → Flutter)
│                              ├── LocalActivityRepository + UploadQueue
│                              └── prepareNativeSource() ← egyetlen GATT handoff
├── HealthModule ────────────► HealthSyncService (chunked) → GPX (route opcionális) → UploadQueue
└── Map / WebView / Settings ► megfigyelők / belépési pontok (nem párhuzamos state)
```

---

## 3. Aktivitásrögzítés

### 3.1. Állapotgép (jelenlegi → cél)

Jelen: `idle` | `recording` | `paused` | `stopping` | `completed` | `failed`  
Cél: + **`starting`** (atomi foglalás); widget-kész publikus API.

- Parancsok: `SerialTaskQueue`.
- Recovery: app startnál (ne csak map `initState`).
- Widget: **most nem készül**; a controller legyen alkalmas későbbi `start` / `openActive` / `state` hívásokra.

### 3.2. Folyamat (Android, döntés szerinti)

1. Típusválasztás (47-es katalógusból, enable/order szerint).
2. Start → `starting` → Dart BLE **szabályos** release → natív egyetlen GATT → FGS.
3. Élő HR: natív → Flutter UI + GPS pont stamp.
4. Stop → GPX → local → upload.

---

## 4. BLE – elemzés és rögzített irány

### 4.1. Upstream

**[#36](https://github.com/aicon/strivara-mobile/issues/36)** – Bluetooth HR disconnect on activity start (Android).  
(#37 = Health Connect no-route – külön, de beltéri import most scope-ban.)

### 4.2. Jelenlegi handoff

Dart disconnect → `HeartRateGattClient` `autoConnect=true` → élő BPM **nem** megy Flutter UI-ra → recording stats gyakran `'-'`.

### 4.3. Elfogadott megoldási irány

- **Handoff megtartása és javítása** (nem teljes Dart-only csere).
- Race-mentes átadás: disconnect complete → native connect; `canAutoReconnect` gate; soha két GATT ugyanarra a szenzorra.
- Native: megbízhatóbb connect/retry/CCCD confirm; diagnosztika PII nélkül.
- **Élő HR event channel** natív → Flutter recording alatt.
- Kiemelt eszközteszt: **Polar A370** (+ mellkaspánt regresszió).

Részletek: megvalósításkor `docs/BLE_FIX.md`.

---

## 5. Health Connect – elemzés és rögzített irány

### 5.1. Jelenlegi kockázat

Phase 2: workout-scoped HR/route read; import `isImportable` (route|cal|distance|steps); HC write on stop. See `docs/HEALTH_CONNECT_FIX.md`.

### 5.2. Elfogadott megoldási irány

- **Chunked / lapozott** feldolgozás; peak memória csökkentése – **nem** az aktivitások kizárásával.
- **Beltéri (no-route) import engedélyezése:** idő, távolság, kalória, HR stb. a forrásból; GPX route nélkül vagy route nélküli / HR-extension-only állomány – **szerver import kompatibilitás ellenőrzendő**; **mesterséges GPS tilos**.
- Progress, hibás rekord skip, ismételt sync biztonság.

Részletek: `docs/HEALTH_CONNECT_FIX.md` (megvalósításkor).

---

## 6. Központi aktivitásállapot

Meglévő controller erősítése; nincs második state machine.  
Widget: későbbi fázis; API-készség kötelező.  
Doc: `docs/ACTIVITY_STATE_MANAGER.md`.

---

## 7. WebView – rögzített irány

- Csomag: **`flutter_inappwebview`** elsődleges vizsgálat; ha a jelenlegi Flutter/Android stack támogatja a szükséges funkciókat → használat; ellenkező esetben dokumentált fallback a tervben.
- FitBridge: `ServerWebView.kt`, `ServerFileTransfer.kt`.
- URL: meglévő server config.
- File upload (SAF / chooser) + download.
- Hideg indítás + WebView tab visszatérés → **friss főoldal**; cookie/session **nem** törlődik.
- Domain allowlist a konfigurált szerverre; külső linkek kezelt megnyitása.

Doc: `docs/WEBVIEW_HOME.md`.

---

## 8. Aktivitástípusok – rögzített irány

- Elsődleges katalógus: szerver **47 numerikus** ID (`Strivara Server` `activityType.ts`).
- Migráció: `run/ride/walk/hike/other` → megfelelő numerikus ID-k.
- Prefs: enabled + order; stabil ID (nem lokalizált név).
- Ikon: előbb szerver Lucide / mobil Material-Cupertino konvenció vizsgálat; egységes mapping, nincs önkényes új brand ikon.
- Doc: `docs/ACTIVITY_TYPES_SETTINGS.md`.

---

## 9. Térkép

Jelen: `flutter_map`, OSM, recording UI, poliline, lock, sensor pills.  
**Most:** külön `docs/MAP_REDESIGN_ANALYSIS.md` (elemzés + javaslat).  
**Grafikai áttervezés:** későbbi pontosítás; funkciók nem távolíthatók el.

---

## 10. Fork, licenc, identitás

### 10.1. AGPL-3.0 kötelezettségek (összefoglaló)

| Kötelezettség | Gyakorlat a forkban |
|---|---|
| Licenc szöveg megtartása | `LICENSE` marad a repóban |
| Módosítások jelzése | CHANGELOG / commit history; ne távolítsunk el copyright headereket |
| Forráskód elérhetősége | Privát repo jelenleg OK a saját használatra; **ha** a módosított appot harmadik félnek terjesztjük / hálózati szolgáltatás részeként kínáljuk, az AGPL szerinti forrásközlés kötelező |
| Ugyanazon licenc | Származékos mű AGPL-3.0 alatt |
| Trademark ≠ licenc | `TRADEMARK.md` – Endurain® kereskedelmi használata külön szabály; „Strivara” + saját csomagnév/arculat, hivatalos endorsement nélkül |

### 10.2. Identitás (0. fázis)

| Tétel | Cél |
|---|---|
| `applicationId` / namespace | `com.aicon.strivara` |
| Display name | Strivara |
| Git | `origin` = privát aicon repo; `upstream` = `strivara-project/strivara-flutter` |
| Aláírás | `D:\AI-projektek\sig` (repo-n kívül) |
| Verzió | saját build-name/number előkészítés (`pubspec` + CI később) |

---

## 11. Érintett fájlok (előzetes)

Lásd a részletes listát: [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md) § fájllisták fázisonként.

---

## 12. Kockázatok (döntések után)

| Kockázat | Mitigáció |
|---|---|
| Polar handoff race | Szekvenciális handoff + retry; A370 eszközteszt |
| Élő HR bridge késés | Event channel + UI a recording state `currentHeartRateBpm`-re |
| Health OOM | Chunked read; memória mérés; no-route ≠ kizárás |
| No-route GPX / szerver | Import formátum validálás Strivara server ellen |
| 47 típus migráció | Explicit map a régi 5 string → numeric |
| `flutter_inappwebview` compat | Előzetes spike a 0/5. fázisban; dokumentált döntés |
| IndexedStack + WebView | Tab focus → root loadUrl, cookie keep |
| AGPL terjesztés | Privát fejlesztés OK; publikus/terjesztett buildnél forrásközlés |

---

## 13. Megvalósítási sorrend (rögzített)

0. Fork + AGPL doc + **identitás** (`com.aicon.strivara`) + verzióváz + (opcionális) WebView csomag-spike  
1. BLE handoff javítás + élő HR UI + Polar A370  
2. Health Connect memória + no-route import  
3. Központi aktivitásállapot (`starting`, recovery, widget-kész API)  
4. Aktivitástípusok (47, migráció, enable/order, ikon)  
5. WebView alsó nav (`flutter_inappwebview` + FitBridge minta)  
6. Térkép: `MAP_REDESIGN_ANALYSIS.md` (implementáció a grafikai spec után)  
7. Widget – **későbbi fázis**

Részletes terv: [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md).

---

## 14. Dokumentációs kimenetek

| Fájl | Mikor |
|---|---|
| `PROJECT_ANALYSIS.md` | Kész (ez a fájl) |
| `IMPLEMENTATION_PLAN.md` | Kész – jóváhagyásra vár |
| `BLE_FIX.md` | BLE fázis után |
| `HEALTH_CONNECT_FIX.md` | Health fázis után |
| `ACTIVITY_STATE_MANAGER.md` | State fázis után |
| `ACTIVITY_TYPES_SETTINGS.md` | Types fázis után |
| `WEBVIEW_HOME.md` | WebView fázis után |
| `MAP_REDESIGN_ANALYSIS.md` | Térkép fázis (elemzés) |
| `TESTING.md` | Folyamatosan frissül / terv része az IMPLEMENTATION_PLAN-ben |

---

*Nagyobb kódmódosítás csak a megvalósítási terv felhasználói jóváhagyása után.*
