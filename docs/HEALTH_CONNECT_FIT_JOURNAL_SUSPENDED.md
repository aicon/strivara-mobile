# Health Connect → Google Fit Journal attribution — SUSPENDED

**Date:** 2026-11-18  
**Status:** Paused until an authoritative write recipe exists. Do not keep guessing Metadata / title / icon tricks for the Fit Napló `time — App` line.

## Goal (open)

Fitbit / Google Health style in Google Fit Journal:

- activity title like `Délutáni Séta` (done)
- source line / provenance visible as for other HC apps (Fitbit path), **not** Polar / legacy Fit Sessions API
- map uses HC heart for HC writers (expected)

Polar / Google Fit Sessions API is **out of scope** (deprecated; new apps cannot enroll).

## Done and shipping

- HC-only write (`ExerciseSessionRecord` + related records)
- Time-of-day localized titles; no `Strivara · walk` in title
- Standard exercise types
- Native `HealthConnectWriteChannel` with `Metadata.activelyRecorded(Device.TYPE_PHONE)` (avoids Flutter `health` 13.3.2 active↔manual switch quirk)
- Route + metrics (distance, calories, steps, HR, speed), soft-fail route
- Permissions including `WRITE_EXERCISE_ROUTE` / `WRITE_SPEED`
- GPX creator: `Strivara mobile app` (no `(no-baro)`)

## Not achieved after many device tests

Fit Journal still omits app name after the timestamp and does not show a Strivara badge on the row. Title / map / metrics can look correct while provenance UI stays blank.

## Resume when

We have a documented / verified description of how Google Fit Journal chooses to show `time — AppName` for third-party Health Connect `ExerciseSessionRecord` writers (or equivalent Google Health UI). Until then: no further experiments on this cosmetic line.

## Ground-truth check (write path, not Fit cosmetics)

Health Connect app → exercise → source `com.aicon.strivara`. Optional: `HealthConnectWriteClient.readOwnSessionProvenance()`.
