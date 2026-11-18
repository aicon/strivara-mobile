# WebView spike (0. fázis) – technikai próba

**Dátum:** 2026-11-17  
**Cél:** nem teljes integráció; csak kompatibilitás és megoldási javaslat a 5. fázishoz.  
**Flutter ellenőrzéshez használt SDK:** 3.47.7 (Dart 3.13.5) – a projekt CI-jével egyező.

---

## 1. `flutter_inappwebview` kompatibilitás

| Ellenőrzés | Eredmény |
|---|---|
| Csomag | `flutter_inappwebview` **6.1.5** (stable) |
| Pub resolve a projekt `pubspec` mellett | **Sikeres** (`flutter pub add` / resolve OK) |
| Dart SDK követelmény | `^3.5.0` – a projekt `^3.13.3` megfelel |
| Flutter követelmény | `>=3.24.0` – 3.47.7 megfelel |
| Android minSdk | plugin ≥19; app **minSdk 26** – OK |
| Prerelease `6.2.0-beta` | Flutter ≥3.32 / Dart ≥3.8 – **nem szükséges** most; stable 6.1.5 elegendő |

A függőséget a spike után **eltávolítottuk** a `pubspec.yaml`-ból (nincs teljes integráció a 0. fázisban).

---

## 2. Cookie / bejelentkezési munkamenet

**Plugin API:** `CookieManager` (get/set/delete/flush), JavaScript + DOM storage bekapcsolható az `InAppWebViewSettings`-ben.

**FitBridge minta (`ServerWebView.kt`):**
- `CookieManager.setAcceptCookie(true)` + third-party cookies a WebView-hoz
- `domStorageEnabled` / JS ON
- lifecycle `ON_STOP` → `CookieManager.flush()`
- **root URL újratöltés** cookie törlés nélkül; `isSaveEnabled = false` + history clear az első oldal után

**Javaslat a 5. fázisra:** ugyanez Flutterben: tab/hideg start → `loadUrl(serverRoot)`; cookie-kat **ne** töröljük; opcionális `CookieManager.flush()` backgroundoláskor.

---

## 3. Fájlfeltöltés / -letöltés Androidon

| Funkció | `flutter_inappwebview` 6.1.5 | FitBridge referencia |
|---|---|---|
| Feltöltés | `onShowFileChooser` / file chooser (6.x-ben működik; SAF intent) | `WebChromeClient.onShowFileChooser` + `ActivityResult` |
| Letöltés | `onDownloadStartRequest` / download listener → app vagy `DownloadManager` | `setDownloadListener` + `enqueueHttpDownload` + JS bridge blobokra |

**Korlátozás:** blob / data-URL letöltéseket a natív WebView nem mindig adja át a download listenernek – FitBridge ezért JS bridge-et használ. A 5. fázisban ugyanezt érdemes portolni, ha az Strivara web UI blob letöltést használ.

Teljes tárhely-jogosultság **nem** kell; SAF / file chooser elegendő a feltöltéshez.

---

## 4. Szerver URL a meglévő konfigurációból

A mobil app már tárolja a szerver origin-t (`SecureStorageService.getServerUrl()` / session profile).

**Spike következtetés:** a WebView `initialUrl` / `loadUrl` forrása legyen ez az origin (gyökér `/`), hardcode nélkül. Guest módban (nincs szerver) a WebView tab üres állapot / „állíts be szervert” UX.

Eszközön cookie/login próba a 0. fázisban **nem** futott (nincs csatlakoztatott Android eszköz); a 5. fázisban kötelező.

---

## 5. Korlátozások / kockázatok

1. Stable 6.1.5 ~2 éves – működik, de a 6.2 beta frissebb AGP/Kotlin javításokat hoz; a 5. fázis elején érdemes újra `pub outdated` + smoke build.
2. `IndexedStack` életben tartja a WebView-t → explicit root reload tab-fókusznál kötelező.
3. SSO deep link scheme most `strivara-mobile://` – a WebView session ettől független (cookie-alapú web login).
4. Domain allowlist: csak a konfigurált szerver origin belső navigációként.
5. Érzékeny adatokhoz ne adjunk JS bridge-et (FitBridge download bridge csak letöltésre szűkítve).

---

## 6. Javasolt végleges megoldás (5. fázis)

1. Függőség: `flutter_inappwebview: ^6.1.5` (vagy akkori stable, ha kompatibilis).
2. Feature: `lib/features/webview/` – URL a meglévő server configból.
3. Viselkedés: FitBridge `ServerWebView` + `ServerFileTransfer` mintára (root reload, cookie keep, file chooser, download + blob fallback).
4. Alsó nav: Strivara | Térkép | Beállítások; default = WebView.
5. Doc: `docs/WEBVIEW_HOME.md` a teljes implementáció után.

**Döntés:** a spike alapján a `flutter_inappwebview` **alkalmas** a tervezett funkciókra; fallback (pl. csak `webview_flutter`) **nem indokolt**, hacsak a 5. fázis buildje regressziót nem mutat.

**5. fázis update (2026-11-17):** a projekt AGP 9-cel fut; stable `6.1.5` /
`flutter_inappwebview_android` 1.1.3 buildje elbukik
(`proguard-android.txt` tiltva). Production dependency: **`6.2.0-beta.3`**.
