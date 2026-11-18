# Activity state manager

**Date:** 2026-11-17  
**Phase:** 3 – central activity recording state (widget-ready API, no widget UI yet)

## Purpose

One app-lifetime recording session. Start is race-safe. Recovery does not depend on opening the map. Future home-screen widgets call the same controller gate as the map.

## Ownership

| Layer | Role |
|-------|------|
| `ActivityRecordingController` | Public API; single-flight `start`; recovery coalesce; upload/finalize |
| `ActivityRecordingService` | Serial command queue; emits ephemeral status; native/geolocator recorder |
| Durable store | `ActiveActivitySession` / `ActiveActivityStatus` — no `idle`, no `starting` |

## Ephemeral status

`ActivityRecordingStatus` in `activity_recording_state.dart`:

- `idle` → `starting` → `recording` ↔ `paused` → `stopping` → `completed` | `failed`
- `starting`: start claimed; recorder not running yet; **not persisted**
- `isActive` = `starting` | `recording` | `paused`

## Public contract (widget-ready)

`ActivityRecordingController` (via `AppServices.activityRecordingController`):

| API | Behavior |
|-----|----------|
| `state` | Latest `ActivityRecordingState` |
| `start(type)` | Single-flight; no-op if active / stopping / completed |
| `openActiveOrStart(type)` | If active → return; else recover; else `start` |
| `pause` / `resume` / `stop` | Forward to service (+ finalize on completed) |
| `recoverActiveRecording()` | Coalesced restore of durable session |
| `discard` / upload helpers | Unchanged |

Permission UX stays in the map (or future UI). The session gate stays free of dialogs.

## Recovery

- Cold start: `App.initState` → `recoverActiveRecording()`
- Resume: `App.didChangeAppLifecycleState(resumed)` → same (coalesced)
- Map `initState` does **not** trigger recovery

## Entry points

- Map start button → permission flow → `openActiveOrStart`
- Pause / resume / stop → controller methods directly
- Do not start a second `ActivityRecordingService` from UI or widgets

## Tests

- Concurrent `start` → one recorder listen
- `start` while recording → no-op
- `openActiveOrStart` attach vs idle start
- Service stream: `starting` then `recording`
