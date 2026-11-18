# Térkép redesign – elemzés (Fázis 6)

**Dátum:** 2026-11-17  
**Scope:** jelenlegi Map tab funkcióinventarizálás + illesztési pontok + preserve checklist  
**Nem scope:** grafikai specifikáció, új rétegek/stílusok implementációja, offline tile csomag

Kapcsolódó: [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md) Fázis 6 · [`ACTIVITY_STATE_MANAGER.md`](./ACTIVITY_STATE_MANAGER.md) · [`BLE_FIX.md`](./BLE_FIX.md) · [`ELEVATION.md`](./ELEVATION.md) · [`WEBVIEW_HOME.md`](./WEBVIEW_HOME.md)

---

## 1. Összefoglaló

A Map tab egyszerre **élő térkép** és **aktivitás-felvételi felület**. A canvas `flutter_map` + OSM (vagy szerver tile URL); a felvétel app-lifetime `ActivityRecordingController`-en megy, nem a map megnyitásához kötve. Redesignnál a vizuál szabadon cserélhető, a recording / GPS / BLE szerződések nem.

---

## 2. Fájltérkép

### 2.1 `lib/features/map/`

| Fájl | Szerep |
|------|--------|
| `screens/map_screen.dart` | Egyetlen élő map UI: `FlutterMap`, polyline, location marker, lock FAB, recording overlay, sensor pills |
| `controllers/map_state_controller.dart` | Helyszín stream, heading, location lock, tile URL; recording alatt stream leáll (`setRecordingActive`) |
| `controllers/map_sensor_controller.dart` | Idle HR/power/cadence pill driver; `autoConnectRemembered` |
| `controllers/map_display_settings_controller.dart` | „HR chip recording alatt” (`showHeartRateDuringRecording`) |
| `repositories/map_settings_repository.dart` | Tile URL (guest / origin), host allowlist, szerver sync |
| `repositories/map_display_settings_repository.dart` | Pref: `map_show_heart_rate_during_recording` |

### 2.2 Konstansok és GPS

| Fájl | Szerep |
|------|--------|
| `lib/core/constants/map_constants.dart` | Zoom, Budapest fallback, OSM default, user agent, marker/route konstansok |
| `lib/core/services/location_service.dart` | Geolocator wrapper; map stream `distanceFilter: 5` m |
| `lib/core/services/location_settings_builder.dart` | Recording background (Android FGS, iOS background) |

### 2.3 Activity overlay (nem `map/` alatt)

| Fájl | Szerep |
|------|--------|
| `features/activity/widgets/activity_recording_controls.dart` | Start/pause/resume/stop, type picker, stats, upload, hibák |
| `features/activity/widgets/activity_stats_display.dart` | Élő duration / distance / pace / HR / power / cadence |
| `features/activity/widgets/activity_type_picker.dart` | 47-típus katalógus |
| `features/activity/widgets/activity_route_map.dart` | **Nem** a Map tab — history/detail GPX preview |

### 2.4 Központi recording + BLE

| Fájl | Szerep |
|------|--------|
| `activity_recording_controller.dart` | App-lifetime UI API: `openActiveOrStart`, pause/resume/stop, upload |
| `activity_recording_service.dart` | Point batch, sensor merge, auto-pause, diagnostics |
| `activity_module.dart` | `usesNativeHeartRateHandoff() => false` — recording alatt is Dart BLE |
| `features/sensors/services/sensor_service.dart` | App-lifetime HR/power/cadence (`universal_ble`) |

### 2.5 Navigáció

| Fájl | Szerep |
|------|--------|
| `shared/widgets/app_bottom_nav.dart` | Strivara \| **Map** \| Settings |
| `shared/adaptive/adaptive_bottom_navigation.dart` | Material: `IndexedStack`; iOS: `CupertinoTabScaffold` |

---

## 3. Jelenlegi funkcióinventarizálás

### 3.1 Rétegek / tiles

- Egy `TileLayer`: `MapStateController.tileServerUrl` (pref / szerver / default OSM).
- User agent: `MapConstants.userAgent` (`com.aicon.strivara`).
- Zoom: default 13, első fix után 15; min 3 / max 18.
- **Nincs:** satellit, vector style váltó, külön attribution widget, offline/MBTiles, DEM/heatmap.

### 3.2 Marker, polyline, follow

| Elem | Viselkedés |
|------|------------|
| Polyline | `ActivityRecordingState.segments` — pause után új szegmens, **nincs** híd |
| Location marker | Kék pont + iránykúp; recording: utolsó track pont; idle: Geolocator |
| Location lock | Default **ON**; pan/zoom unlock; FAB re-center + rotation 0 (észak) |
| Fallback center | Budapest, ha nincs fix és nincs track |

### 3.3 Vezérlők

| UI | Hely | Művelet |
|----|------|---------|
| Lock FAB | Jobb alsó | `toggleLocationLock` |
| `ActivityRecordingControls` | Alul, SafeArea + 16 px | Teljes recording állapotgép |
| Sensor pills | Felül, SafeArea | HR / power / cadence |
| Loading | Közép | Első helyfix betöltés |

Keskeny layout (`maxWidth < 480`): overlay `trailingReservedWidth`, hogy ne fedje a FAB-ot.

### 3.4 Activity flow a térképről

1. Start → background permission ellenőrzés → `configureAudioAnnouncements` → **`openActiveOrStart(type)`** (recovery-first).
2. Pause / Resume → controller API.
3. Stop → confirm (stop vs discard).
4. Completed → summary + upload panel; history push; delete / retry.

**Recovery** app root lifecycle-ből (`App` + `recoverActiveRecording`), **nem** map `initState`-ből.

### 3.5 GPS források

| Kontextus | Forrás |
|-----------|--------|
| Idle map | `MapStateController` → Geolocator stream (5 m) |
| Recording | Native `ActivityRecorder` (vagy Geolocator fallback); map stream **leáll** |
| Marker recording alatt | `ActivityRecordingState.points` |

### 3.6 Élő HR / BLE

| Állapot | Top pills | Stats kártya |
|---------|-----------|--------------|
| Idle | `MapSensorController` ← `SensorService` | — |
| Recording | `ActivityRecordingState.current*` (HR pill Settings alapján, alapból off) | Élő BPM / power / cadence |

Map megnyitáskor: sensor `initialize` + app resume: `reconnectRememberedSensors`.

### 3.7 SafeArea / edge-to-edge

- `AdaptiveScaffold(safeArea: false)` — canvas full-bleed.
- SafeArea csak a top pills és az alsó overlay körül.
- FAB és overlay bottom edge egyezése tesztekkel védett.

### 3.8 Offline / elevation / diagnostics

- Tile: csak hálózat — nincs app-oldali tile cache policy.
- Elevation: **nincs** a map UI-n; track ponton GPS altitude → GPX (`ELEVATION.md`).
- Map screen: nincs közvetlen diagnostics hívás; recording pipeline breadcrumbs igen.

---

## 4. Adatforrások (összefoglaló)

```
NativeActivityRecorderChannel / GeolocatorActivityLocationRecorder
  → pointBatchAvailable
  → ActivityRecordingService
  → ActivityRecordingState.points / segments / current*
  → MapScreen (PolylineLayer + marker + pills/stats)

SensorService (Dart BLE)
  → idle: MapSensorController pills
  → recording: merge → state.current* (+ pont stamp)
```

Tile URL a recording state-től független (`MapSettingsRepository`).

---

## 5. Illesztés a 3-fülű navhoz és élő HR-hez

| Téma | Illesztés |
|------|-----------|
| Tab sorrend | 0 Strivara (WebView) · 1 Map · 2 Settings |
| Keep-alive (Android) | `IndexedStack` — Map mounted marad; recording és map GPS (idle) tovább él |
| Tab váltás | Nem szakítja a sessiont; WebView tab nem hív map reloadot |
| Élő HR | Idle: BLE pills; recording: state live mezők + settings HR chip |
| Settings HR switch | `MapDisplaySettingsController` app-lifetime — azonnal hat, ha Map mounted |
| Tile URL Settings-ből | Csak `MapStateController.initialize()`-kor töltődik — **hot-reload hiány** (lásd §6) |

---

## 6. Korlátok / technikai adósság

| Téma | Részlet |
|------|---------|
| Tile URL hot-reload | Server settings mentés nem értesíti a map controllert IndexedStack alatt |
| Két GPS owner | Idle Geolocator vs recording native — szándékos; redesignnál dokumentálandó |
| BLE komment drift | Pills komment natív handoffot említ; `usesNativeHeartRateHandoff == false` |
| HR duplikáció UI | Alapból HR a stats-ban; top chip opt-in |
| Nincs map diagnostics | UX hibák nehezebben korrelálhatók |
| Egyszerű tile modell | Egy URL string; nincs style layer / offline |

---

## 7. Preserve checklist (kötelező redesign után is)

1. Tabváltás nem szakíthatja meg a felvételt; csak `ActivityRecordingController` API.
2. Recovery app root lifecycle-ből, nem map megnyitástól.
3. `openActiveOrStart` + background permission flow start előtt.
4. Pause → külön polyline szegmens, nincs híd.
5. Location lock: default ON; gesture unlock; FAB re-center + rotation 0.
6. Marker forrás: recording = utolsó track pont; idle = Geolocator.
7. Recording alatt map ne tartson párhuzamos Geolocator streamet (`setRecordingActive`).
8. Recording sensor UI → `ActivityRecordingState`, ne idle `MapSensorController` érték.
9. Idle auto-reconnect map megnyitáskor + app resume.
10. Stop confirmation: stop vs discard.
11. Completed: local save, upload retry, history, delete; Health write hook megmarad.
12. Activity type picker: enabled/order + last selection.
13. Audio announcements konfig start előtt.
14. Overlay–FAB clearance keskeny layouton + SafeArea bottom egyezés.
15. Full-bleed map canvas; SafeArea csak interaktív overlayeken.
16. Tile user agent + URL validáció.
17. Settings HR chip toggle hatása.
18. `test/features/map/screens/map_screen_test.dart` (és kapcsolódó controller tesztek) zöld.

---

## 8. Javaslatok későbbi grafikai spechez (nem implementáció)

### Alacsony kockázat

- Marker / cone / polyline szín-vastagság, pill és overlay vizuál, tipográfia, loading state.
- FAB pozíció, ha a lock funkció és az overlay clearance megmarad.
- Attribution pozíció (OSM policy).

### Óvatosan

- `Stack` sorrend: map canvas vs overlay; kerülni a `FlutterMap` felesleges rebuildjét.
- Pan/zoom vs lock (`onPositionChanged` + `hasGesture`).
- Full-bleed kontraszt status bar alatt.
- Dupla HR megjelenítés: design + Settings default + stats kártya egyeztetése.

### Product / külön fázis

- Recording-first layout (CTA + stats olvashatóság mozgás közben).
- Permission / error vizuál állapotok.
- Post-complete upload sáv ne takarja a track végét.
- Tile style váltó / offline → külön fázis (jelen architektúra egy URL-re épül).
- Elevation a map UI-n → külön adatbinding spec (most nincs).

**Ne keverendő:** `ActivityRouteMap` (history preview) ≠ élő Map tab.

---

## 9. Kilépés

- [x] Funkciólista, adatforrás, GPS, aktív aktivitás, rétegek, vezérlők, korlátok dokumentálva
- [x] 3-fülű nav + élő HR illesztési pontok
- [x] Preserve checklist
- [x] Grafikai hook javaslatok (spec nélkül)
- [ ] Grafikai redesign ticket / spec (külön, később)
- [ ] Kódváltozás ehhez a fázishoz: **nincs** (szándékos)
