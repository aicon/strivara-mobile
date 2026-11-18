# Activity types settings

**Date:** 2026-11-17  
**Phase:** 4 – 47-type catalog, enable/order, picker, health mapping

## Catalog

Server source of truth: `ACTIVITY_ID_TO_NAME` (IDs **1–47**).

Mobile: [`lib/features/activity/models/activity_type.dart`](../lib/features/activity/models/activity_type.dart).

Legacy string → ID:

| Legacy | ID | Enum |
|--------|----|------|
| `run` | 1 | `run` |
| `ride` | 4 | `ride` |
| `walk` | 11 | `walk` |
| `hike` | 12 | `hike` |
| `other` | 10 | `other` (server “Workout”) |

New durable writes use `storageValue` (`"$id"`). Reads accept numeric ids, legacy strings, and server display names via `fromApiValue`.

## Icons

Lucide groups from the server frontend → Material/Cupertino pairs in
`activity_type_icon.dart` (`ActivityTypeIconGroup`).

## Preferences

[`ActivityTypeSettingsRepository`](../lib/features/activity/repositories/activity_type_settings_repository.dart)
(`ChangeNotifier` so the map picker refreshes live):

- `activity_type_enabled_ids_v2` — JSON int array  
  - **null ⇒ only `defaultEnabledTypes`** (ride, walk, hike, run, other)  
  - v1 keys discarded (fresh defaults after the “all 47 on” mistake)
- `activity_type_order_ids_v2` — JSON int array  
  - **null ⇒ `defaultOrder`** (bike → walk → hike → run → other → rest)
- Unknown new IDs after upgrade: **default enabled**, appended to order

## UI

- Settings → **Activity types**: toggles + drag reorder (live notify → map picker)
- Recording picker: `enabledOrderedTypes()` only; never re-injects a disabled
  selection (falls back to first enabled, controller default = `ride`)
- Audio announcement interval cards: still **legacy five** (`legacyCoreTypes`)

## Health

`HealthWorkoutType.fromPlatformValue` maps clear platform strings (swim, yoga, ski, …) into expanded enum values → `ActivityType`.
