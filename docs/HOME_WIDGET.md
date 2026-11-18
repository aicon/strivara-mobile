# Android home widget

**Date:** 2026-11-18  
**Phase:** 7 – launcher recording widget (Android only)

## Purpose

Strava-style home-screen widget: weekly progress when idle, live metrics while
recording. Each widget instance is bound to one enabled activity type chosen at
configure time (Start button only). Actions go through
`ActivityRecordingController`.

## Button contract (Strava labels → controller)

| Widget UI | Meaning | Controller |
|-----------|---------|------------|
| Start Recording | start / attach | `openActiveOrStart(type)` |
| Stop | pause | `pause()` |
| Resume | continue | `resume()` |
| Finish | save / finalize | `stop()` |

Map overlay keeps its own Pause / Stop(=save) labels. Widget l10n uses
`widgetStartRecording`, `widgetStop`, `widgetResume`, `widgetFinish`,
`widgetTime`, `widgetPaused`.

## Layouts

- Idle: brand, activity type under brand, weekly distance (all types), “Weekly
  progress”, 7-day bars, Start
- Active: brand, elapsed + Time/Paused, distance | speed, BT/GPS when live,
  Stop+Finish
- Paused: Resume+Finish

## Weekly data (1A + 2A)

- **All activity types** for the current week (configured type is Start-only).
- **Online + signed in:** `GET /api/v1/activities/summaries?period=week&date=…`
  via JWT (`ActivitySummariesService`).
- **Offline / guest / error:** local `LocalActivityRepository` all-types
  aggregator (`WeeklyProgress.fromRecords`).
- Week start follows the server breakdown’s first `day_of_week` when available;
  local fallback defaults to Monday.

## Refresh triggers (direct RemoteViews push)

Not relying on Android `updatePeriodMillis`. Flutter rebuilds a snapshot and
calls MethodChannel `updateSnapshot`:

1. App start / `HomeWidgetController.start`
2. `AppLifecycleState.resumed`
3. Recording state changes (and 2s tick while active)
4. `ActivityUploadQueue.onDrainCompleted` after uploads

## Bridge

- Flutter writes JSON via MethodChannel `com.aicon.strivara/home_widget`
- Kotlin `StrivaraRecordingWidgetProvider` renders RemoteViews
- Clicks: EventChannel URI or `strivara-mobile://widget?action=…` deep link

## Later (not in this round)

- API-key `activities:read` on the same `/summaries` endpoint for Dreeve /
  external apps (2B)
