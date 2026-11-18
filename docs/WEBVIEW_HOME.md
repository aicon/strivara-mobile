# WebView home (Phase 5)

**Date:** 2026-11-17  
**Version:** 0.10.2+24  
**Dependency:** `flutter_inappwebview` 6.2.0-beta.3 (AGP 9 needs the beta Android
plugin; stable 6.1.5 / `flutter_inappwebview_android` 1.1.3 fails on
`proguard-android.txt`)

## Navigation

Bottom tabs: **Strivara** | **Map** | **Settings** (default = Strivara).

- `AppRoutes.strivara` — WebView home tab  
- Tab focus / cold return to the Strivara tab → `loadUrl(serverRoot)`  
- Cookies and DOM storage are kept across root reloads (login session survives)

## Server URL

Resolved from `SecureStorageService.getServerUrl()` → origin root (`scheme://host[:port]/`).

Guest / missing URL → empty state (`webViewServerRequired`) with optional Sign in.

## Domain policy

[`WebViewOriginPolicy`](../lib/features/webview/webview_origin_policy.dart):

| Request | Action |
|---------|--------|
| Same origin as configured server | Stay in WebView |
| Other `http`/`https` | System browser (`UrlLauncherService`) |
| `about:` / `data:` | Allow in WebView |
| Other schemes (`mailto`, …) | System handler / external |

No sensitive JS bridges beyond the download handler.

## File transfer

| Flow | Implementation |
|------|----------------|
| Upload (`<input type="file">`) | Plugin Android file chooser (SAF) |
| HTTP download | `onDownloadStartRequest` → `strivara/webview_downloads` `enqueueHttp` (DownloadManager + cookies) |
| Blob / `<a download>` | Injected script → JS handler `StrivaraDownload` → `saveBytes` (MediaStore Downloads) |

Native channel: [`WebViewDownloadChannel.kt`](../android/app/src/main/kotlin/com/aicon/strivara/webview/WebViewDownloadChannel.kt).

## Back

WebView history first (`PopScope` / `canGoBack`); then app / tab.

## Key files

- `lib/features/webview/strivara_home_screen.dart`
- `lib/features/webview/strivara_webview.dart`
- `lib/shared/widgets/app_bottom_nav.dart`
- `lib/shared/adaptive/adaptive_bottom_navigation.dart` (`onTabChanged`, `initialIndex`)

## Reference

FitBridge `ServerWebView.kt` / `ServerFileTransfer.kt`; spike notes in `docs/WEBVIEW_SPIKE.md`.
