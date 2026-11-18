# Elevation (barometer + local DEM)

## Why GPS altitude is wrong

Phone GPS `Location.altitude` is noisy (often 5–30+ m). Xiaomi and many
Android stacks expose WGS84 ellipsoid height without a usable barometer fuse.
The app therefore does **not** trust raw GPS for track `<ele>` when better
sources exist.

## Server: elevation spike filter (done)

On GPX import, `detect_elevation_noise` / `prepare_elevation_stream` in
`activities/computation.py` flag streams with ≥3 intervals at ≥5 m/s vertical
speed (and ≥2% of intervals). Noisy phone GPS streams have spikes **held to
the previous sample** before gain/loss and chart smoothing. Watch barometer
files rarely trip this. Mobile GPX `creator` is
`Strivara mobile app (no-baro)` for later DEM trust rules.

Full SRTM1 DEM replacement on the server is the next step; this filter is the
heuristic gate.

## Mobile runtime (optional / no APK DEM pack)

If local `.hgt` tiles or a barometer exist:

1. Local HGT + barometer delta  
2. DEM alone / GPS + barometer / raw GPS

Xiaomi 14T has no barometer and ships **no** bundled DEM — server cleanup is
the source of truth.

## Your iGO `.dem` file

`Strivara/dem/Full_Europe_CGIAR_Premium_2006.06_160208.dem` is an **iGO DEMP**
pack (CGIAR SRTM Europe). It is useful as coverage intent only. The app **does
not** read DEMP at runtime.

## Build the offline HGT pack (once, on a PC)

```bash
cd "Strivara/tooling/dem"
python fetch_srtm3_europe.py --bbox 45 49 16 23          # Hungary + border
# or Europe-wide intent (many tiles, large disk):
# python fetch_srtm3_europe.py --bbox 35 72 -10 40
```

Tiles write to `Strivara/dem/hgt/N47E017.hgt` etc. (SRTM3, ~2.8 MB each).

## Not bundled in the APK

DEM correction belongs on the **server** (SRTM1, worldwide, keep watch
barometer GPX untouched). The mobile APK does **not** ship HGT tiles — size
and foreign coverage both argue against it.

Xiaomi 14T has no barometer: phone GPX may still carry noisy GPS `<ele>`;
the server will replace those on import. Optional local tiles (dev only) can
still be dropped under `filesDir/dem/hgt/` for offline experiments.
