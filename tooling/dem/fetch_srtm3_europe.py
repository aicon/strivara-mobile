#!/usr/bin/env python3
"""Download SRTM3 .hgt tiles once into Strivara/dem/hgt (offline app pack).

The iGO file Strivara/dem/Full_Europe_CGIAR_Premium_*.dem is NOT used at
runtime (proprietary DEMP). This script pulls the same CGIAR/SRTM lineage as
standard 1° Skadi/HGT tiles from the public AWS elevation-tiles bucket.

Examples:
  python fetch_srtm3_europe.py --bbox 45 49 16 23          # Hungary-ish
  python fetch_srtm3_europe.py --bbox 35 72 -10 40         # full Europe intent
  python fetch_srtm3_europe.py --dry-run --bbox 46 48 17 19

Tiles land next to the iGO dem folder:
  D:/AI-projektek/FitBridge/Strivara/dem/hgt/N47E017.hgt

Push to a phone (external app files, easier than internal):
  adb push dem/hgt/. \\
    /sdcard/Android/data/com.aicon.strivara/files/dem/hgt/
"""

from __future__ import annotations

import argparse
import gzip
import math
import sys
import urllib.error
import urllib.request
from pathlib import Path

# Mapzen/Tilezen Skadi mirror of SRTM3 (int16 BE .hgt.gz).
SKADI_BASE = "https://s3.amazonaws.com/elevation-tiles-prod/skadi"


def tile_name(lat_floor: int, lon_floor: int) -> str:
    lat_prefix = "N" if lat_floor >= 0 else "S"
    lon_prefix = "E" if lon_floor >= 0 else "W"
    return f"{lat_prefix}{abs(lat_floor):02d}{lon_prefix}{abs(lon_floor):03d}.hgt"


def skadi_url(lat_floor: int, lon_floor: int) -> str:
    name = tile_name(lat_floor, lon_floor)
    folder = name[:3]  # e.g. N47
    return f"{SKADI_BASE}/{folder}/{name}.gz"


def iter_tiles(south: float, north: float, west: float, east: float):
    lat0 = math.floor(south)
    lat1 = math.floor(north)
    lon0 = math.floor(west)
    lon1 = math.floor(east)
    # Include the north/east edge tile when the bound sits on an integer.
    if north == lat1:
        lat1 -= 1
    if east == lon1:
        lon1 -= 1
    for lat in range(lat0, lat1 + 1):
        for lon in range(lon0, lon1 + 1):
            yield lat, lon


def download_tile(lat: int, lon: int, dest: Path, dry_run: bool) -> str:
    name = tile_name(lat, lon)
    out = dest / name
    if out.is_file() and out.stat().st_size >= 1201 * 1201 * 2:
        return f"skip {name}"
    url = skadi_url(lat, lon)
    if dry_run:
        return f"dry-run {name} <- {url}"
    try:
        with urllib.request.urlopen(url, timeout=120) as resp:
            raw = gzip.decompress(resp.read())
    except urllib.error.HTTPError as exc:
        return f"missing {name} ({exc.code})"
    except Exception as exc:  # noqa: BLE001 — report and continue the pack
        return f"error {name}: {exc}"
    if len(raw) < 1201 * 1201 * 2:
        return f"error {name}: short payload ({len(raw)} bytes)"
    out.write_bytes(raw)
    return f"ok {name} ({len(raw)} bytes)"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--bbox",
        nargs=4,
        type=float,
        metavar=("SOUTH", "NORTH", "WEST", "EAST"),
        required=True,
        help="Geographic bounds in degrees",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output directory (default: ../../dem/hgt from this script)",
    )
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args(argv)

    south, north, west, east = args.bbox
    if not (south < north and west < east):
        print("bbox requires south<north and west<east", file=sys.stderr)
        return 2

    script_dir = Path(__file__).resolve().parent
    # Strivara/tooling/dem → parents[2] = Strivara → dem/hgt
    out = args.out or (script_dir.parents[2] / "dem" / "hgt")

    out.mkdir(parents=True, exist_ok=True)
    tiles = list(iter_tiles(south, north, west, east))
    print(f"tiles={len(tiles)} out={out}")
    for lat, lon in tiles:
        print(download_tile(lat, lon, out, args.dry_run))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
