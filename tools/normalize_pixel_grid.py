#!/usr/bin/env python3
"""
NEX — Canonical Pixel Grid Normalizer & Godot Import Enforcer
=============================================================
Guarantees uniform texel density (ZERO mixels) across all Nano Banana 3 assets
(route environments, NPCs, props, and character sheets) without external Python
dependencies (uses stdlib + ImageMagick `magick`).

Canonical NEX Pixel Grid (measured against 5.Edificio exterior.jpg & bedroom_bg.png):
  - CANONICAL_EXTERIOR_TEXEL = 2  (1 logical HD pixel-art texel = 2x2 px in 2400x1344 / 2400x1800 exterior maps,
                                   matching 5.Edificio exterior.jpg's crisp 2px dominant pixel density!)
  - CANONICAL_PROP_TEXEL     = 4  (interior props placed at scale 1.0 inside 1920x1440 rooms)
  - CANONICAL_SPRITE_TEXEL   = 2  (128x160 character/NPC cells = 64x80 logical texels x 2;
                                   matches 4x4 indoors at scale ~2.0 and 2x2 outdoors at scale ~0.88-1.0)

Usage examples:
  python3 tools/normalize_pixel_grid.py --input raw.jpg --output out.png --texel-size 2 --target-size 2400x1344
  python3 tools/normalize_pixel_grid.py --input raw_prop.png --output prop.png --texel-size 4 --hard-alpha
  python3 tools/normalize_pixel_grid.py --batch-props
  python3 tools/normalize_pixel_grid.py --fix-imports
"""

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

CANONICAL_EXTERIOR_TEXEL: int = 2
CANONICAL_ENV_TEXEL: int = 2
CANONICAL_PROP_TEXEL: int = 4
CANONICAL_SPRITE_TEXEL: int = 2

PROJECT_ROOT = Path(__file__).resolve().parent.parent


def run_magick(args: list[str]) -> str:
    res = subprocess.run(["magick", *args], capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"magick failed ({res.returncode}): {res.stderr.strip()}")
    return res.stdout.strip()


def get_dimensions(path: Path) -> tuple[int, int]:
    out = run_magick(["identify", "-format", "%w %h", str(path)])
    w_str, h_str = out.split()[:2]
    return int(w_str), int(h_str)


def snap_multiple(value: int, step: int) -> int:
    return max(step, int(round(value / float(step))) * step)


def normalize_image(
    input_path: Path,
    output_path: Path,
    texel_size: int = CANONICAL_ENV_TEXEL,
    target_size: tuple[int, int] | None = None,
    hard_alpha: bool = False,
    chroma_key: str | None = None,
    chroma_fuzz: int = 18,
    max_colors: int = 0,
) -> tuple[int, int]:
    """Quantizes an image onto an exact `texel_size x texel_size` nearest-neighbor pixel grid."""
    if not input_path.exists():
        raise FileNotFoundError(f"Input image not found: {input_path}")

    src_w, src_h = get_dimensions(input_path)
    if target_size is not None:
        out_w = snap_multiple(target_size[0], texel_size)
        out_h = snap_multiple(target_size[1], texel_size)
    else:
        out_w = snap_multiple(src_w, texel_size)
        out_h = snap_multiple(src_h, texel_size)

    logical_w = max(1, out_w // texel_size)
    logical_h = max(1, out_h // texel_size)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    cmd: list[str] = [str(input_path), "-alpha", "set"]

    # Optional clean chroma-key (e.g. #FF00FF magenta background for sprites/props)
    if chroma_key:
        cmd += ["-fuzz", f"{chroma_fuzz}%", "-transparent", chroma_key]

    # Downsample to exact logical pixel-art grid using Box/Point, then crisp Point upscale!
    # Using Box downscale avoids aliasing shimmering on Nano Banana renders, followed by
    # Point upscale to lock every texel strictly to `texel_size x texel_size` uniform blocks.
    cmd += [
        "-filter", "Box",
        "-resize", f"{logical_w}x{logical_h}!",
    ]

    if hard_alpha:
        # Remove semi-transparent outline halos (strictly alpha 0 or 255)
        cmd += [
            "-channel", "A",
            "-threshold", "50%",
            "+channel",
        ]

    if max_colors > 0:
        cmd += ["+dither", "-colors", str(max_colors)]

    cmd += [
        "-filter", "Point",
        "-resize", f"{out_w}x{out_h}!",
        "-define", "png:color-type=6",
        f"PNG32:{output_path}",
    ]

    run_magick(cmd)
    return out_w, out_h


def batch_normalize_props() -> None:
    """Normalizes existing interior props to canonical 4x4 texel grid with clean hard alpha."""
    props_dir = PROJECT_ROOT / "assets" / "sprites" / "props"
    targets = [
        ("alarm_clock.png", (88, 72), CANONICAL_PROP_TEXEL, True),
        ("backpack_prop.png", (104, 132), CANONICAL_PROP_TEXEL, True),
        ("bullet_hole_door.png", (64, 64), CANONICAL_PROP_TEXEL, False),
    ]
    for filename, size, texel, hard_a in targets:
        p = props_dir / filename
        if not p.exists():
            print(f"  [SKIP] Missing prop: {p}")
            continue
        w, h = normalize_image(p, p, texel_size=texel, target_size=size, hard_alpha=hard_a)
        print(f"  [OK] Normalized prop {filename} -> {w}x{h} (texel={texel}px, logical={w//texel}x{h//texel})")


def fix_godot_imports() -> int:
    """Enforces Lossless, No-Mipmaps, and detect_3d/compress_to=0 on all 2D & 3D pixel-art .import files."""
    roots = [
        PROJECT_ROOT / "assets" / "environments",
        PROJECT_ROOT / "assets" / "sprites",
        PROJECT_ROOT / "assets" / "textures_a1",
        PROJECT_ROOT / "assets" / "world_a1",
    ]
    updated = 0
    for root in roots:
        if not root.exists():
            continue
        for imp in root.rglob("*.png.import"):
            text = imp.read_text(encoding="utf-8")
            new_text = re.sub(r"(?m)^compress/mode=\d+$", "compress/mode=0", text)
            new_text = re.sub(r"(?m)^mipmaps/generate=\w+$", "mipmaps/generate=false", new_text)
            new_text = re.sub(r"(?m)^detect_3d/compress_to=\d+$", "detect_3d/compress_to=0", new_text)
            if imp.name in ("a1_splatmap.png.import", "a1_biome_splatmap.png.import"):
                new_text = re.sub(r"(?m)^process/fix_alpha_border=\w+$", "process/fix_alpha_border=false", new_text)
            if new_text != text:
                imp.write_text(new_text, encoding="utf-8")
                updated += 1
    print(f"  [OK] Enforced Lossless + No-Mipmaps + detect_3d=0 across 2D/3D pixel-art .import files ({updated} updated)")
    return updated


def parse_size(s: str | None) -> tuple[int, int] | None:
    if not s:
        return None
    parts = s.lower().split("x")
    if len(parts) != 2:
        raise argparse.ArgumentTypeError("Expected WxH (e.g. 2400x1344)")
    return int(parts[0]), int(parts[1])


def main() -> int:
    parser = argparse.ArgumentParser(description="NEX Canonical Pixel Grid Normalizer")
    parser.add_argument("--input", type=Path, help="Source PNG/JPG path")
    parser.add_argument("--output", type=Path, help="Output PNG path")
    parser.add_argument("--texel-size", type=int, default=CANONICAL_ENV_TEXEL, help="Canonical texel block size (4 for env/props, 2 for 128x160 sprites)")
    parser.add_argument("--target-size", type=str, default=None, help="Target WxH (snapped to multiple of texel-size)")
    parser.add_argument("--hard-alpha", action="store_true", help="Snap alpha channel strictly to 0 or 255 (no halos)")
    parser.add_argument("--chroma-key", type=str, default=None, help="Optional solid background color to remove (e.g. #FF00FF)")
    parser.add_argument("--chroma-fuzz", type=int, default=18, help="Chroma key fuzz percent")
    parser.add_argument("--colors", type=int, default=0, help="Optional color quantization count (0 = disabled)")
    parser.add_argument("--batch-props", action="store_true", help="Normalize existing game props to canonical 4px grid")
    parser.add_argument("--fix-imports", action="store_true", help="Enforce Lossless & no mipmaps in Godot .import files")
    args = parser.parse_args()

    if args.batch_props:
        batch_normalize_props()

    if args.input and args.output:
        w, h = normalize_image(
            args.input,
            args.output,
            texel_size=args.texel_size,
            target_size=parse_size(args.target_size),
            hard_alpha=args.hard_alpha,
            chroma_key=args.chroma_key,
            chroma_fuzz=args.chroma_fuzz,
            max_colors=args.colors,
        )
        print(f"  [OK] {args.input.name} -> {args.output} ({w}x{h}, texel={args.texel_size}px)")

    if args.fix_imports:
        fix_godot_imports()

    return 0


if __name__ == "__main__":
    sys.exit(main())
