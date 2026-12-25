#!/usr/bin/env python3
"""
NEX Chibi Walk Foot-Motion Diff Auditor (Isla A1)
=================================================
Measures real pixel-level foot/leg motion in the lower third (y=44..64 of 48x64 cells)
between every consecutive frame pair across all 4 directions for Marcos and Hector.
Fails if any character has < 8 frames per direction or any consecutive frame pair
has near-identical feet (< MIN_FOOT_DIFF_PIXELS changed pixels).

Pure Python 3 stdlib + ImageMagick (`magick`).
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CELL_W = 48
CELL_H = 64
ROWS = ["down", "up", "right", "left"]
MIN_FRAMES = 8
MIN_FOOT_DIFF_PIXELS = 40  # >= 10 logical 2x2 texels changed in legs/feet per consecutive step!


def audit_sheet(char_id: str) -> bool:
    path = ROOT / "assets" / "sprites" / "characters_a1" / char_id / "walk_sheet.png"
    if not path.exists():
        print(f"  [FAIL] Missing walk sheet: {path}")
        return False

    w, h = map(int, subprocess.check_output(
        ["magick", "identify", "-format", "%w %h", str(path)], text=True
    ).split())
    cols = w // CELL_W
    rows = h // CELL_H
    if cols < MIN_FRAMES or rows != 4 or w % CELL_W != 0 or h % CELL_H != 0:
        print(f"  [FAIL] {char_id}: expected >= {MIN_FRAMES}x4 grid of 48x64, got {w}x{h} ({cols}x{rows})")
        return False

    raw = subprocess.check_output(["magick", str(path), "-alpha", "on", "RGBA:-"])
    ok = True
    print(f"  [INFO] Auditing {char_id} ({w}x{h}, {cols} frames/dir):")
    for r, dir_name in enumerate(ROWS):
        diffs = []
        min_d = 999999
        for c in range(cols):
            c2 = (c + 1) % cols
            changed = 0
            for ly in range(44, CELL_H):
                for lx in range(CELL_W):
                    i1 = ((r * CELL_H + ly) * w + (c * CELL_W + lx)) * 4
                    i2 = ((r * CELL_H + ly) * w + (c2 * CELL_W + lx)) * 4
                    if raw[i1:i1 + 4] != raw[i2:i2 + 4]:
                        changed += 1
            diffs.append(changed)
            if changed < min_d:
                min_d = changed
        status = "OK" if min_d >= MIN_FOOT_DIFF_PIXELS else "FAIL"
        if status == "FAIL":
            ok = False
        print(f"    [{status}] {dir_name:5s}: min_diff={min_d:3d} px | pairs={diffs}")
    return ok


def main() -> int:
    print("[audit_chibi_walk_diff] Checking Isla A1 8-frame chibi walk foot animation...")
    ok_m = audit_sheet("marcos")
    ok_h = audit_sheet("hector")
    if ok_m and ok_h:
        print("[audit_chibi_walk_diff] SUCCESS: All consecutive foot transitions have distinct motion!")
        return 0
    print("[audit_chibi_walk_diff] FAILED: Found rigid/duplicate foot frames!")
    return 1


if __name__ == "__main__":
    sys.exit(main())
