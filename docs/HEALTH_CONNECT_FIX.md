# Health Connect — Phase 2 fix notes

## Directions

- **Read → Strivara:** workouts, routes, HR, distance. Calories/steps are
  filled FitBridge-style from **window aggregates** (ActiveCalories → Total,
  STEPS, Distance) when the exercise session summary is empty — modern phones
  already publish the pedometer into Health Connect. Upload GPX gets
  `TrackStatsExtension` / `Calories` + `Steps` plus a localized bridge-style
  `<name>`.
- **Write ← recording stop:** session + distance + route + point HR. Before
  GPX/HC write the app calls `readSessionMetrics` for the recording window
  (phone STEPS + active/total kcal). Preference: HC → foot **cadence** steps →
  distance/duration estimate; calories: HC → Keytel(HR) / distance / MET so
  short walks never upload blank Kalória/Lépések. Idempotency: local activity
  id (`HealthWriteProvenanceRepository`). Server maps GPX `Steps` →
  `total_cycles` and the activity UI shows a Lépések tile for walk/run.

FitBridge remains read-only into HC; Strivara is the first writer in
this stack.

## Importability (no fake GPS)

| Condition | Selectable |
| --- | --- |
| Has route points | yes |
| No route, but calories / distance / steps > 0 | yes (empty `<trkseg>`) |
| Empty no-route | no |

## Memory

`HealthPackagePlatformAdapter.readWorkouts` loads workout metadata for the
page window, then fetches **route + HR per workout** (padded ±1 minute) so a
large history page does not keep every sample for the whole window in memory
at once. Diagnostics breadcrumb `health.read_workouts` includes
`scoped_reads: true`.

## Permissions (Android)

Read: exercise, routes, HR, distance, active/total calories, steps, history.  
Write: exercise, exercise route, HR, distance, active/total calories, steps.

Connect authorization requests read+write; Android grant check still requires
the read set so a partial write denial does not block import.

## Soft-fail write

HC write runs after durable local save (`ActivityRecordingController`). Errors
become breadcrumbs (`health.write_workout*`) and never block Strivara upload.
