#!/usr/bin/env python3
"""Downsample SRTM1 (3601) .hgt tiles to SRTM3 (1201) for APK assets."""

from __future__ import annotations

import argparse
import struct
import sys
from pathlib import Path

SRTM1 = 3601
SRTM3 = 1201


def downsample(src: Path, dest: Path) -> None:
    raw = src.read_bytes()
    expected1 = SRTM1 * SRTM1 * 2
    expected3 = SRTM3 * SRTM3 * 2
    if len(raw) == expected3:
        dest.write_bytes(raw)
        return
    if len(raw) != expected1:
        raise ValueError(f"{src.name}: unexpected size {len(raw)}")

    out = bytearray(expected3)
    # Keep edges: indices 0,3,...,3600 → 1201 samples.
    for row_out, row_in in enumerate(range(0, SRTM1, 3)):
        for col_out, col_in in enumerate(range(0, SRTM1, 3)):
            src_i = (row_in * SRTM1 + col_in) * 2
            dest_i = (row_out * SRTM3 + col_out) * 2
            out[dest_i : dest_i + 2] = raw[src_i : src_i + 2]
    dest.write_bytes(out)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--src", type=Path, required=True)
    p.add_argument("--dest", type=Path, required=True)
    args = p.parse_args(argv)
    args.dest.mkdir(parents=True, exist_ok=True)
    files = sorted(args.src.glob("*.hgt"))
    if not files:
        print(f"no .hgt in {args.src}", file=sys.stderr)
        return 1
    for f in files:
        out = args.dest / f.name
        downsample(f, out)
        print(f"ok {f.name} -> {out.stat().st_size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
