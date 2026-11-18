# Health Connect → Google Fit Journal attribution — SUSPENDED

**Date:** 2026-11-18  
**Status:** Paused for Fit Napló cosmetics. **HC list A/B (2026-11-18):** Strivara sessions show source **Strivara**, clean title (`Esti Séta`), and route thumb — write `dataOrigin` OK. Missing Fit Napló `— Strivara` is Fit-side, not more Metadata work.

Polar / Google Fit Sessions API is **out of scope**.

## Official HC facts (do not re-litigate)

From Google Metadata requirements / workout + route docs + Data display and attribution:

1. There is **no** writable “app name” / “app icon” field on records.
2. Readers resolve name+icon from `metadata.dataOrigin.packageName` via `PackageManager` (`android:label` / `android:icon`).
3. Writers must set factory Metadata, e.g. live GPS:
   `Metadata.activelyRecorded(device = Device(TYPE_PHONE), clientRecordId = "…")`.
4. Fit Journal cosmetics are **not** controlled by extra HC fields once dataOrigin + Metadata are correct.

## A/B test (only decisive check)

Phone: **Settings → Health Connect → Data and access → Activity → Exercise → All entries** (HU: Adatok és hozzáférés → … → Edzés) → open a Strivara session (e.g. 18:43).

| Case | What you see in HC | Meaning |
|------|--------------------|---------|
| **A** | Strivara name + icon, recording = Aktív / actively recorded, device = phone | Write path OK. Missing Fit Napló `— Strivara` is **Fit reader / visibility / merge** — cannot fix with more HC Metadata. |
| **B** | Missing source, or Kézi / Ismeretlen, or no device | Write path still wrong / incomplete vs official factory Metadata. |

Do **not** use Fit Napló alone to judge write correctness.

## What we already ship vs official sample

| Official expectation | Strivara now |
|----------------------|--------------|
| Native HC client (not only Flutter plugin session write) | Yes — `HealthConnectWriteChannel` |
| `Metadata.activelyRecorded(Device.TYPE_PHONE)` | Yes on session (+ distance/calories in same insert) |
| `clientRecordId` on activelyRecorded | Done — local activity id on session; `_distance` / `_calories` suffixes on related records |
| Non-null `startZoneOffset` / `endZoneOffset` | Optional — null is allowed; not the cause of missing Fit name/icon |
| `exerciseRoute` on same `ExerciseSessionRecord` insert | OK if UUID-linked later; same-insert is nicer, not required for attribution |
| Ancillary HR/speed/steps | Still partly via Flutter `health` plugin; **HC write no longer echoes phone HC aggregates** |
| Readback includes `deviceType` | Done — `readOwnSessionProvenance` |
| Titles / exerciseType / WRITE_ROUTE+SPEED / no `(no-baro)` GPX | Done |

Fit Napló package-catalog / merge stay **hypotheses**; they do not justify more HC Metadata churn.

## A/B result (2026-11-18)

HC **Edzés** list: Strivara rows show app source **Strivara** (same pattern as Fitbit / Polar Flow / Health), title `Séta • Esti Séta`, route thumb on at least one entry. Older row still has legacy title `Strivara · walk`.

→ **Case A (list-level):** writer provenance is correct. Do **not** resume Fit Napló name/icon experiments.

**Legutóbbi hozzáférés** (same day): Strivara 18:06 wrote Activities + Vital signs (and read Activities). Around that window **Fitnesz** and **Fitbit** repeatedly **read + write** Activities (e.g. Fit 18:05 / 18:07 / 18:15). User confirmed **no** second Fitnesz exercise row for the same Strivara window — so Fit is not cloning the session into a duplicate HC exercise; Napló cosmetics remain Fit-reader behavior.

Vital signs write = intentional route **HEART_RATE** samples (plus session metrics); not a bug.

Optional detail tap (Aktív + phone device) / `readOwnSessionProvenance()` still useful for recordingMethod + `deviceType`, not for Fit branding.

## Resume checklist

1. ~~User confirms A or B~~ — **A** from HC list screenshot.
2. If ever **B** on a new build: close Metadata gaps only.
3. **A**: stop HC Metadata experiments for Fit cosmetics; optional Play-published package / Google Health UI later.

Optional code check: `HealthConnectWriteClient.readOwnSessionProvenance()`.
