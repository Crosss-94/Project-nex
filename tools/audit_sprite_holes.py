#!/usr/bin/env python3
"""
NEX Sprite Transparency & Interior-Hole Auditor
===============================================
Pure Python 3 stdlib + ImageMagick (`magick`) — NO PIL/Pillow/numpy.

Scans every frame of every sprite sheet in:
  - assets/sprites/characters/hector/
  - assets/sprites/characters/marcos/
  - assets/sprites/npcs/
  - assets/sprites/characters_a1/ (when present)

Detects per frame:
  1. Interior holes: transparent/non-opaque pixels (alpha < 255) NOT reachable
     via 4-neighbor flood fill from the 4 outer borders of the cell.
  2. Semi-transparent pixels: any pixel with 0 < alpha < 255.
  3. Silhouette notches / chewed trenches (diagnostic): exterior transparent
     pixels tightly pinched between opaque pixels on >= 3 cardinal sides
     (or opposing sides within 3 logical texels) — catches edge-connected
     bites eaten into shoulders, sleeves, or sneakers by aggressive bg keying.

Exit code:
  0 if zero interior holes and zero semi-transparent pixels across all scanned files
    (and zero pinched notches if --fail-on-notches is passed).
  1 otherwise.
"""

from __future__ import annotations

import argparse
from collections import deque
import os
from pathlib import Path
import subprocess
import sys
from typing import Dict, List, Tuple


ROOT_DIR = Path(__file__).resolve().parent.parent

DEFAULT_SCAN_DIRS = [
    "assets/sprites/characters/hector",
    "assets/sprites/characters/marcos",
    "assets/sprites/npcs",
    "assets/sprites/characters_a1",
]


def identify_image(path: Path) -> Tuple[int, int]:
    out = subprocess.check_output(
        ["magick", "identify", "-format", "%w %h", str(path)],
        stderr=subprocess.PIPE,
        text=True,
    ).strip()
    w_s, h_s = out.split()
    return int(w_s), int(h_s)


def load_rgba_bytes(path: Path) -> Tuple[int, int, bytes]:
    w, h = identify_image(path)
    raw = subprocess.check_output(
        ["magick", str(path), "-alpha", "on", "-depth", "8", "rgba:-"],
        stderr=subprocess.PIPE,
    )
    expected = w * h * 4
    if len(raw) != expected:
        raise RuntimeError(
            f"Unexpected RGBA byte size for {path}: got {len(raw)}, expected {expected}"
        )
    return w, h, raw


def infer_grid(path: Path, w: int, h: int) -> Tuple[int, int]:
    """Return (cols, rows) for a sprite sheet based on known NEX conventions."""
    rel = path.as_posix()
    name = path.name.lower()

    if "portrait" in name:
        return 1, 1

    # Móstoles characters: 10x4 of 128x160 = 1280x640 (or 6x4 = 768x640)
    if "/characters/hector/" in rel or "/characters/marcos/" in rel:
        if h == 640 and w % 128 == 0:
            return w // 128, 4
        if h % 160 == 0 and w % 128 == 0:
            return w // 128, h // 160

    # Isla A1 chibi sprites: 48x64 frames (e.g., 4x4 = 192x256, or 1x1, or Nx4)
    if "/characters_a1/" in rel:
        if w % 48 == 0 and h % 64 == 0:
            return max(1, w // 48), max(1, h // 64)

    # NPCs: single 128x160 frames (or strips if wider)
    if "/npcs/" in rel:
        if h == 160 and w % 128 == 0:
            return w // 128, 1

    return 1, 1


def audit_cell(
    raw: bytes,
    img_w: int,
    x0: int,
    y0: int,
    cw: int,
    ch: int,
    check_notches: bool = True,
) -> Dict[str, object]:
    """Audit a single (cw x ch) cell at (x0, y0)."""
    # Extract alpha channel for the cell
    alpha = bytearray(cw * ch)
    opaque_count = 0
    semi_pixels: List[Tuple[int, int, int]] = []

    for cy in range(ch):
        row_off = ((y0 + cy) * img_w + x0) * 4
        cell_off = cy * cw
        for cx in range(cw):
            a = raw[row_off + cx * 4 + 3]
            alpha[cell_off + cx] = a
            if a == 255:
                opaque_count += 1
            elif a > 0:
                semi_pixels.append((cx, cy, a))

    if opaque_count == 0:
        return {
            "empty": True,
            "opaque": 0,
            "interior_holes": [],
            "semi_transparent": semi_pixels,
            "notches": [],
        }

    # 4-neighbor BFS from all 4 borders over non-opaque pixels (alpha < 255)
    # Any pixel with alpha < 255 NOT reached from the borders is strictly enclosed!
    outside = bytearray(cw * ch)
    q: deque[int] = deque()

    def try_seed(cx: int, cy: int) -> None:
        idx = cy * cw + cx
        if not outside[idx] and alpha[idx] < 255:
            outside[idx] = 1
            q.append(idx)

    for cx in range(cw):
        try_seed(cx, 0)
        try_seed(cx, ch - 1)
    for cy in range(ch):
        try_seed(0, cy)
        try_seed(cw - 1, cy)

    while q:
        idx = q.popleft()
        cx = idx % cw
        cy = idx // cw
        if cx > 0:
            n = idx - 1
            if not outside[n] and alpha[n] < 255:
                outside[n] = 1
                q.append(n)
        if cx + 1 < cw:
            n = idx + 1
            if not outside[n] and alpha[n] < 255:
                outside[n] = 1
                q.append(n)
        if cy > 0:
            n = idx - cw
            if not outside[n] and alpha[n] < 255:
                outside[n] = 1
                q.append(n)
        if cy + 1 < ch:
            n = idx + cw
            if not outside[n] and alpha[n] < 255:
                outside[n] = 1
                q.append(n)

    interior_holes: List[Tuple[int, int, int]] = []
    for cy in range(ch):
        cell_off = cy * cw
        for cx in range(cw):
            idx = cell_off + cx
            if alpha[idx] < 255 and not outside[idx]:
                interior_holes.append((cx, cy, alpha[idx]))

    # Diagnostic check for edge-connected bites / chewed trenches:
    # A transparent pixel on the 2px texel grid that has opaque pixels on >= 3
    # cardinal directions within a small radius (3..6 px) — typical of a chewed
    # shoulder stripe or bitten shoe midsole!
    notches: List[Tuple[int, int]] = []
    if check_notches and cw >= 64 and ch >= 64:
        # Compute opaque bounding box
        min_x, max_x = cw, -1
        min_y, max_y = ch, -1
        for cy in range(ch):
            row = cy * cw
            for cx in range(cw):
                if alpha[row + cx] == 255:
                    if cx < min_x:
                        min_x = cx
                    if cx > max_x:
                        max_x = cx
                    if cy < min_y:
                        min_y = cy
                    if cy > max_y:
                        max_y = cy

        # Scan inside bounding box for deep narrow pockets (step by 2 for 2x2 texels)
        for cy in range(max(2, min_y + 2), min(ch - 2, max_y - 1), 2):
            for cx in range(max(2, min_x + 2), min(cw - 2, max_x - 1), 2):
                if alpha[cy * cw + cx] != 0:
                    continue
                # Check if enclosed on >= 3 cardinal sides within 6px (3 texels)
                hit_l = any(alpha[cy * cw + (cx - d)] == 255 for d in (2, 4, 6) if cx - d >= 0)
                hit_r = any(alpha[cy * cw + (cx + d)] == 255 for d in (2, 4, 6) if cx + d < cw)
                hit_u = any(alpha[(cy - d) * cw + cx] == 255 for d in (2, 4, 6) if cy - d >= 0)
                hit_d = any(alpha[(cy + d) * cw + cx] == 255 for d in (2, 4, 6) if cy + d < ch)
                hits = int(hit_l) + int(hit_r) + int(hit_u) + int(hit_d)
                if hits >= 3:
                    # Exclude natural crotch/armpit gaps only by keeping count as diagnostic
                    notches.append((cx, cy))

    return {
        "empty": False,
        "opaque": opaque_count,
        "interior_holes": interior_holes,
        "semi_transparent": semi_pixels,
        "notches": notches,
    }


def collect_pngs(paths: List[str]) -> List[Path]:
    files: List[Path] = []
    for p_str in paths:
        p = Path(p_str)
        if not p.is_absolute():
            p = ROOT_DIR / p
        if not p.exists():
            continue
        if p.is_file() and p.suffix.lower() == ".png":
            files.append(p)
        elif p.is_dir():
            for root, _dirs, filenames in os.walk(p):
                for fn in sorted(filenames):
                    if fn.lower().endswith(".png"):
                        files.append(Path(root) / fn)
    return sorted(set(files))


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit NEX sprite sheets for transparent holes.")
    parser.add_argument(
        "paths",
        nargs="*",
        default=DEFAULT_SCAN_DIRS,
        help="Directories or PNG files to scan (default: hector, marcos, npcs, characters_a1).",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="Print per-frame details even for clean frames and show notch coordinates.",
    )
    parser.add_argument(
        "--fail-on-notches",
        action="store_true",
        help="Also return non-zero exit code if deep narrow silhouette pockets are found.",
    )
    args = parser.parse_args()

    pngs = collect_pngs(args.paths)
    if not pngs:
        print("[audit_sprite_holes] No PNG files found.")
        return 1

    total_files = 0
    total_frames = 0
    total_interior_holes = 0
    total_semi_pixels = 0
    total_notches = 0

    print(f"[audit_sprite_holes] Scanning {len(pngs)} PNG files...")
    for path in pngs:
        rel = path.relative_to(ROOT_DIR).as_posix() if path.is_relative_to(ROOT_DIR) else str(path)
        w, h, raw = load_rgba_bytes(path)
        cols, rows = infer_grid(path, w, h)
        cw = w // cols
        ch = h // rows

        file_holes = 0
        file_semi = 0
        file_notches = 0
        bad_cells: List[str] = []

        for r in range(rows):
            for c in range(cols):
                res = audit_cell(raw, w, c * cw, r * ch, cw, ch, check_notches=True)
                total_frames += 1
                if res["empty"]:
                    continue
                nh = len(res["interior_holes"])
                ns = len(res["semi_transparent"])
                nn = len(res["notches"])
                file_holes += nh
                file_semi += ns
                file_notches += nn
                if nh > 0 or ns > 0 or (args.verbose and nn > 0):
                    sample_h = res["interior_holes"][:4]
                    sample_s = res["semi_transparent"][:4]
                    sample_n = res["notches"][:6]
                    bad_cells.append(
                        f"r{r}c{c}(holes={nh},semi={ns},pockets={nn}"
                        + (f",h_ex={sample_h}" if nh else "")
                        + (f",s_ex={sample_s}" if ns else "")
                        + (f",p_ex={sample_n}" if args.verbose and nn else "")
                        + ")"
                    )

        total_files += 1
        total_interior_holes += file_holes
        total_semi_pixels += file_semi
        total_notches += file_notches

        status = "OK" if (file_holes == 0 and file_semi == 0) else "FAIL"
        print(
            f"  [{status}] {rel:58s} {w:4d}x{h:<4d} grid={cols:2d}x{rows:<2d} "
            f"holes={file_holes:4d} semi={file_semi:4d} pockets={file_notches:4d}"
        )
        if bad_cells:
            for chunk_i in range(0, len(bad_cells), 4):
                print("         " + "  ".join(bad_cells[chunk_i : chunk_i + 4]))

    print("-" * 96)
    print(
        f"[audit_sprite_holes] Summary: files={total_files}, frames={total_frames}, "
        f"interior_holes={total_interior_holes}, semi_transparent={total_semi_pixels}, "
        f"pinched_pockets={total_notches}"
    )

    if total_interior_holes > 0 or total_semi_pixels > 0:
        return 1
    if args.fail_on_notches and total_notches > 0:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
