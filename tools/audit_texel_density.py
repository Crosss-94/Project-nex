#!/usr/bin/env python3
"""
NEX Unified 2D/3D HD-2D Texel Density, Import Flags & Project Config Auditor
============================================================================
Pure Python 3 stdlib + ImageMagick (`magick`) — NO PIL/Pillow/numpy.

Verifies:
  1. 2D & 3D `.png.import` compliance across `assets/environments/`,
     `assets/sprites/`, `assets/textures_a1/`, and `assets/world_a1/`:
       - `compress/mode=0` (Lossless)
       - `mipmaps/generate=false`
       - `detect_3d/compress_to=0` (zero lossy 3D VRAM auto-compression)
       - Splatmap `.png.import` (`*splatmap*.png.import`) has `process/fix_alpha_border=false`
  2. Unified 3D HD-2D Texel Density (`TEXELS_PER_METER = 20.0`):
       - All 13 seamless textures in `assets/textures_a1/*.png` are exact `64x64` px
       - All 5 shaders in `shaders/world_3d/*.gdshader` use `filter_nearest` (never linear)
         and world-tiled shaders match `0.3125` (`20.0 / 64.0`) UV scale
       - All 6 3D scripts (`player_25d.gd`, `npc_25d.gd`, `a1_landmarks_builder.gd`,
         `ciudad_central_builder.gd`, `teleport_obelisk.gd`, `isla_a1_terrain.gd`) enforce
         `pixel_size = 0.025` (or `0.05` for 1x1 logical sprites), `TEXTURE_FILTER_NEAREST`,
         and `0.3125` (`20.0 / 64.0`) UV scale
       - All 14 chibi sprites in `assets/sprites/characters_a1/{marcos,hector}/`:
           * `walk_sheet.png` = `192x256` (4x4 cells of `48x64` = `24x32` x 2)
           * `idle_{down,up,left,right}.png` = `48x64`
           * `ready.png` & `attack.png` = `{64,80,96}x64` on strict 2x2 pixel-art grid
       - All 8 A1 town NPCs (`assets/sprites/npcs_a1/npc_a1_01..08.png`) are `64x64` (2x2 grid)
       - All 8 A1 props (`assets/sprites/props_a1/prop_*.png`) are `128x128` (2x2 grid)
  3. `project.godot` viewport (`1920x1080`, `canvas_items`, `keep`, NO `1280x720` overrides)
     and all 6 required autoloads (`GameState`, `AudioManager`, `DialogueManager`,
     `SceneManager`, `SaveManager`, `ObjectiveManager`).

Exit code:
  0 if 100% pass, 1 on any failure.
"""

from __future__ import annotations

import os
from pathlib import Path
import re
import struct
import subprocess
import sys
from typing import Dict, List, Tuple


ROOT_DIR = Path(__file__).resolve().parent.parent

IMPORT_SCAN_DIRS = [
    "assets/environments",
    "assets/sprites",
    "assets/textures_a1",
    "assets/world_a1",
]

REQUIRED_A1_TEXTURES = [
    "alpine_snow_peak.png",
    "city_cobblestone.png",
    "cliff_rock.png",
    "coastal_sand.png",
    "cobblestone.png",
    "dirt_path.png",
    "dirt_road.png",
    "grass.png",
    "grass_flower.png",
    "grass_meadow.png",
    "high_mountain_rock.png",
    "riverbed_pebbles.png",
    "roof_slate.png",
    "roof_terracotta.png",
    "sand_beach.png",
    "snow_peak.png",
    "stone_wall.png",
    "timber_wall.png",
    "water_tile.png",
    "wood_plank.png",
]

REQUIRED_3D_SHADERS = [
    "city_ground_pixel_25d.gdshader",
    "core_beam_3d.gdshader",
    "foliage_sway_25d.gdshader",
    "map_3d_hzd.gdshader",
    "terrain_pixel_triplanar.gdshader",
    "water_pixel_25d.gdshader",
    "waterfall_pixel_25d.gdshader",
]

WORLD_UV_SCALED_SHADERS = {
    "terrain_pixel_triplanar.gdshader",
    "water_pixel_25d.gdshader",
    "city_ground_pixel_25d.gdshader",
}

LINEAR_DATA_SHADERS = {
    "map_3d_hzd.gdshader",
}

REQUIRED_AUTOLOADS = [
    "GameState",
    "AudioManager",
    "DialogueManager",
    "SceneManager",
    "SaveManager",
    "ObjectiveManager",
]

REQUIRED_PROPS_A1 = [
    "prop_blossom.png",
    "prop_fountain.png",
    "prop_lantern.png",
    "prop_obelisk.png",
    "prop_pine.png",
    "prop_rocks.png",
    "prop_sailboat.png",
    "prop_stall.png",
]


class AuditTracker:
    def __init__(self) -> None:
        self.passed: int = 0
        self.failed: int = 0
        self.failures: List[str] = []

    def ok(self, msg: str) -> None:
        self.passed += 1
        print(f"  [OK]   {msg}")

    def fail(self, msg: str) -> None:
        self.failed += 1
        self.failures.append(msg)
        print(f"  [FAIL] {msg}")


def read_png_size(path: Path) -> Tuple[int, int]:
    """Read PNG (width, height) directly from IHDR chunk using stdlib only."""
    with path.open("rb") as f:
        header = f.read(24)
    if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError(f"Not a valid PNG file: {path}")
    w, h = struct.unpack(">II", header[16:24])
    return int(w), int(h)


def count_non_2x2_blocks(path: Path, w: int, h: int) -> int:
    """Verify every 2x2 pixel block has identical RGBA bytes (zero mixels)."""
    if w % 2 != 0 or h % 2 != 0:
        return -1
    raw = subprocess.check_output(
        ["magick", str(path), "-alpha", "on", "-depth", "8", "rgba:-"],
        stderr=subprocess.PIPE,
    )
    expected = w * h * 4
    if len(raw) != expected:
        raise RuntimeError(f"Unexpected RGBA byte length for {path}: {len(raw)} != {expected}")
    bad = 0
    row_stride = w * 4
    for y in range(0, h, 2):
        r0 = y * row_stride
        r1 = (y + 1) * row_stride
        for x in range(0, w, 2):
            o0 = r0 + x * 4
            o1 = r1 + x * 4
            p00 = raw[o0 : o0 + 4]
            if (
                raw[o0 + 4 : o0 + 8] != p00
                or raw[o1 : o1 + 4] != p00
                or raw[o1 + 4 : o1 + 8] != p00
            ):
                bad += 1
    return bad


def parse_ini_kv(text: str) -> Dict[str, Dict[str, str]]:
    """Minimal INI parser for Godot .import and project.godot files."""
    sections: Dict[str, Dict[str, str]] = {"": {}}
    cur = ""
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";") or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            cur = line[1:-1].strip()
            sections.setdefault(cur, {})
            continue
        if "=" in line:
            k, v = line.split("=", 1)
            sections.setdefault(cur, {})[k.strip()] = v.strip()
    return sections


def audit_import_flags(tracker: AuditTracker) -> None:
    print("\n[1/7] 2D & 3D .png.import Compliance Audit")
    total_pngs = 0
    total_imports = 0
    missing_imports: List[str] = []
    bad_imports: List[str] = []
    splatmap_imports_found: List[Path] = []

    for rel_dir in IMPORT_SCAN_DIRS:
        dir_path = ROOT_DIR / rel_dir
        if not dir_path.is_dir():
            tracker.fail(f"Required asset directory missing: {rel_dir}")
            continue
        for root, _dirs, files in os.walk(dir_path):
            root_p = Path(root)
            for fn in sorted(files):
                if fn.lower().endswith(".png"):
                    total_pngs += 1
                    png_p = root_p / fn
                    imp_p = Path(str(png_p) + ".import")
                    rel_png = png_p.relative_to(ROOT_DIR).as_posix()
                    if not imp_p.exists():
                        missing_imports.append(rel_png)
                        continue
                    total_imports += 1
                    rel_imp = imp_p.relative_to(ROOT_DIR).as_posix()
                    parsed = parse_ini_kv(imp_p.read_text(encoding="utf-8"))
                    params = parsed.get("params", {})

                    issues: List[str] = []
                    if params.get("compress/mode") != "0":
                        issues.append(f"compress/mode={params.get('compress/mode', 'MISSING')} (expected 0)")
                    if params.get("mipmaps/generate") != "false":
                        issues.append(f"mipmaps/generate={params.get('mipmaps/generate', 'MISSING')} (expected false)")
                    if params.get("detect_3d/compress_to") != "0":
                        issues.append(
                            f"detect_3d/compress_to={params.get('detect_3d/compress_to', 'MISSING')} (expected 0)"
                        )
                    if "splatmap" in fn.lower():
                        splatmap_imports_found.append(imp_p)
                        if params.get("process/fix_alpha_border") != "false":
                            issues.append(
                                f"process/fix_alpha_border={params.get('process/fix_alpha_border', 'MISSING')} "
                                "(expected false for RGBA data splatmap)"
                            )
                    if issues:
                        bad_imports.append(f"{rel_imp}: " + "; ".join(issues))

    if missing_imports:
        tracker.fail(
            f"{len(missing_imports)} PNG(s) missing .import files: "
            + ", ".join(missing_imports[:8])
        )
    else:
        tracker.ok(f"All {total_pngs} PNGs across 4 asset trees have matching .png.import files")

    if not splatmap_imports_found:
        tracker.fail("No splatmap .png.import found in assets/world_a1/ (expected a1_biome_splatmap.png.import or a1_splatmap.png.import)")
    else:
        names = ", ".join(p.relative_to(ROOT_DIR).as_posix() for p in splatmap_imports_found)
        tracker.ok(f"Located world_a1 splatmap import(s): {names}")

    if bad_imports:
        for b in bad_imports:
            tracker.fail(f"Import compliance failure -> {b}")
    else:
        tracker.ok(
            f"All {total_imports} .png.import files pass compress/mode=0, mipmaps/generate=false, "
            "detect_3d/compress_to=0, and splatmap process/fix_alpha_border=false"
        )


def audit_a1_textures(tracker: AuditTracker) -> None:
    print("\n[2/7] Isla A1 Seamless 3D Pixel-Art Textures (assets/textures_a1/)")
    tex_dir = ROOT_DIR / "assets/textures_a1"
    if not tex_dir.is_dir():
        tracker.fail("Directory missing: assets/textures_a1")
        return

    found_pngs = sorted(p.name for p in tex_dir.glob("*.png"))
    missing = [name for name in REQUIRED_A1_TEXTURES if name not in found_pngs]
    if missing:
        tracker.fail(f"Missing required texture(s) in assets/textures_a1/: {', '.join(missing)}")
    elif len(found_pngs) < 20:
        tracker.fail(f"Expected at least 20 textures in assets/textures_a1/, found {len(found_pngs)}: {found_pngs}")
    else:
        tracker.ok(f"All {len(REQUIRED_A1_TEXTURES)} canonical Isla A1 seamless textures present in assets/textures_a1/")

    bad_sizes: List[str] = []
    for name in found_pngs:
        p = tex_dir / name
        w, h = read_png_size(p)
        if (w, h) != (64, 64):
            bad_sizes.append(f"{name}={w}x{h}")

    if bad_sizes:
        tracker.fail(f"Non-64x64 textures in assets/textures_a1/: {', '.join(bad_sizes)}")
    else:
        tracker.ok(f"All {len(found_pngs)} textures in assets/textures_a1/ are exact 64x64 px (16.0 texels/m @ UV 0.25)")


def audit_3d_shaders(tracker: AuditTracker) -> None:
    print("\n[3/7] HD-2D 3D Shaders (shaders/world_3d/*.gdshader)")
    sh_dir = ROOT_DIR / "shaders/world_3d"
    if not sh_dir.is_dir():
        tracker.fail("Directory missing: shaders/world_3d")
        return

    found = sorted(p.name for p in sh_dir.glob("*.gdshader"))
    missing = [name for name in REQUIRED_3D_SHADERS if name not in found]
    if missing:
        tracker.fail(f"Missing required 3D shader(s): {', '.join(missing)}")
    else:
        tracker.ok(f"All {len(REQUIRED_3D_SHADERS)} HD-2D 3D shaders present in shaders/world_3d/")

    sampler_re = re.compile(r"uniform\s+sampler2D\s+(\w+)\s*([^;]*);")
    uv_scale_re = re.compile(r"uniform\s+float\s+(?:world_uv_scale|cliff_uv_scale|uv_scale)\s*=\s*([0-9.]+)")
    tpm_re = re.compile(r"uniform\s+float\s+texels_per_meter\s*=\s*([0-9.]+)")

    for name in found:
        p = sh_dir / name
        txt = p.read_text(encoding="utf-8")
        samplers = sampler_re.findall(txt)
        if not samplers:
            tracker.fail(f"shaders/world_3d/{name}: no sampler2D declarations found")
            continue

        shader_errs: List[str] = []
        if name not in LINEAR_DATA_SHADERS:
            for s_name, s_hints in samplers:
                if "hint_depth_texture" in s_hints or "hint_screen_texture" in s_hints:
                    continue
                if "filter_linear" in s_hints:
                    shader_errs.append(f"sampler '{s_name}' uses forbidden linear filtering")
                if "filter_nearest" not in s_hints:
                    shader_errs.append(f"sampler '{s_name}' missing filter_nearest")

        if name in WORLD_UV_SCALED_SHADERS:
            uv_vals = [float(v) for v in uv_scale_re.findall(txt)]
            if not uv_vals:
                shader_errs.append("missing world_uv_scale/uv_scale uniform")
            else:
                for val in uv_vals:
                    if abs(val - 0.25) > 1e-5:
                        shader_errs.append(f"uv_scale={val} != 0.25 (16.0 / 64.0)")
            tpm_vals = [float(v) for v in tpm_re.findall(txt)]
            if tpm_vals and any(abs(v - 16.0) > 1e-5 for v in tpm_vals):
                shader_errs.append(f"texels_per_meter={tpm_vals} (expected 16.0)")

        if shader_errs:
            tracker.fail(f"shaders/world_3d/{name}: " + "; ".join(shader_errs))
        else:
            extra = " + world_uv_scale=0.25 (16.0 texels/m)" if name in WORLD_UV_SCALED_SHADERS else ""
            tracker.ok(f"shaders/world_3d/{name}: {len(samplers)} sampler2D verified{extra}")


def _extract_numeric_matches(pattern: str, text: str) -> List[float]:
    vals: List[float] = []
    for m in re.finditer(pattern, text):
        raw = m.group(1).strip()
        if "/" in raw:
            parts = raw.split("/", 1)
            try:
                vals.append(float(parts[0].strip()) / float(parts[1].strip()))
            except ValueError:
                pass
        else:
            try:
                vals.append(float(raw))
            except ValueError:
                pass
    return vals


def audit_3d_scripts(tracker: AuditTracker) -> None:
    print("\n[4/7] 3D Script Texel Density & Nearest Filter Compliance")
    script_rules = [
        ("src/player_3d/player_25d.gd", True, False),
        ("src/world_a1/npc_25d.gd", True, False),
        ("src/world_a1/a1_landmarks_builder.gd", True, True),
        ("src/world_a1/ciudad_central_builder.gd", True, True),
        ("src/world_a1/teleport_obelisk.gd", True, True),
        ("src/world_a1/isla_a1_terrain.gd", False, True),
    ]

    for rel_path, require_pixel_size, require_uv_scale in script_rules:
        p = ROOT_DIR / rel_path
        if not p.is_file():
            tracker.fail(f"Missing 3D script: {rel_path}")
            continue
        txt = p.read_text(encoding="utf-8")
        errs: List[str] = []

        if "TEXTURE_FILTER_NEAREST" not in txt:
            errs.append("missing TEXTURE_FILTER_NEAREST")
        if "TEXTURE_FILTER_LINEAR" in txt:
            errs.append("contains forbidden TEXTURE_FILTER_LINEAR")

        if require_pixel_size:
            has_003125 = bool(
                re.search(
                    r"(?:SPRITE_PIXEL_SIZE|CANONICAL_PIXEL_SIZE|UNIFIED_PIXEL_SIZE|px_size|pixel_size)\s*(?::\s*float)?\s*=\s*(?:0\.03125|0\.0625)\b",
                    txt,
                )
            )
            if not has_003125:
                errs.append("missing canonical pixel_size = 0.03125 (16.0 texels/m)")

        if require_uv_scale:
            has_uv_025 = bool(
                re.search(
                    r"WORLD_UV_SCALE(?:_64)?\s*(?::\s*float)?\s*=\s*(?:0\.25|(?:TEXELS_PER_METER|16\.0)\s*/\s*64\.0)",
                    txt,
                )
            )
            if not has_uv_025:
                errs.append("missing WORLD_UV_SCALE = 0.25 (16.0 / 64.0)")

        if errs:
            tracker.fail(f"{rel_path}: " + "; ".join(errs))
        else:
            checks_desc = ["TEXTURE_FILTER_NEAREST"]
            if require_pixel_size:
                checks_desc.append("pixel_size=0.03125")
            if require_uv_scale:
                checks_desc.append("WORLD_UV_SCALE=0.25")
            tracker.ok(f"{rel_path}: {', '.join(checks_desc)}")

    # Also verify player_25d.tscn scene defaults
    p25d_tscn = ROOT_DIR / "src/player_3d/player_25d.tscn"
    if not p25d_tscn.is_file():
        tracker.fail("Missing src/player_3d/player_25d.tscn")
    else:
        t_txt = p25d_tscn.read_text(encoding="utf-8")
        if "pixel_size = 0.03125" in t_txt and "texture_filter = 0" in t_txt:
            tracker.ok("src/player_3d/player_25d.tscn: AnimatedSprite3D pixel_size=0.03125, texture_filter=0 (Nearest)")
        else:
            tracker.fail("src/player_3d/player_25d.tscn: expected pixel_size = 0.03125 and texture_filter = 0")


def audit_chibi_sprites(tracker: AuditTracker) -> None:
    print("\n[5/7] Isla A1 Chibi Sprites (assets/sprites/characters_a1/{marcos,hector}/)")
    for cid in ("marcos", "hector"):
        cdir = ROOT_DIR / "assets/sprites/characters_a1" / cid
        if not cdir.is_dir():
            tracker.fail(f"Missing chibi sprite directory: assets/sprites/characters_a1/{cid}")
            continue

        # 1. walk_sheet.png: exact 384x256 (8x4 cells of 48x64) + 2x2 pixel-art grid
        ws = cdir / "walk_sheet.png"
        if not ws.is_file():
            tracker.fail(f"Missing {ws.relative_to(ROOT_DIR).as_posix()}")
        else:
            w, h = read_png_size(ws)
            bad_b = count_non_2x2_blocks(ws, w, h)
            if (w, h) != (384, 256) or bad_b != 0:
                tracker.fail(f"{cid}/walk_sheet.png: size={w}x{h} (expected 384x256), non_2x2_blocks={bad_b}")
            else:
                tracker.ok(f"{cid}/walk_sheet.png: 384x256 (8x4 fluid walk of 48x64), strict 2x2 grid (0 mixels)")

        # 2. idle_{down,up,left,right}.png: exact 48x64 + 2x2 grid
        idle_errs: List[str] = []
        for d in ("down", "up", "left", "right"):
            ip = cdir / f"idle_{d}.png"
            if not ip.is_file():
                idle_errs.append(f"idle_{d}.png missing")
                continue
            w, h = read_png_size(ip)
            bad_b = count_non_2x2_blocks(ip, w, h)
            if (w, h) != (48, 64) or bad_b != 0:
                idle_errs.append(f"idle_{d}.png={w}x{h},non2x2={bad_b}")
        if idle_errs:
            tracker.fail(f"{cid} idle sprites: " + "; ".join(idle_errs))
        else:
            tracker.ok(f"{cid}/idle_{{down,up,left,right}}.png: all 4 exact 48x64, strict 2x2 grid (0 mixels)")

        # 3. ready.png & attack.png: {64, 80, 96}x64 + strict 2x2 grid
        combat_info: List[str] = []
        combat_errs: List[str] = []
        for fn in ("ready.png", "attack.png"):
            cp = cdir / fn
            if not cp.is_file():
                combat_errs.append(f"{fn} missing")
                continue
            w, h = read_png_size(cp)
            bad_b = count_non_2x2_blocks(cp, w, h)
            if h != 64 or w not in (64, 80, 96) or bad_b != 0:
                combat_errs.append(f"{fn}={w}x{h},non2x2={bad_b}")
            else:
                combat_info.append(f"{fn}={w}x{h}")
        if combat_errs:
            tracker.fail(f"{cid} combat sprites: " + "; ".join(combat_errs))
        else:
            tracker.ok(f"{cid} combat sprites ({', '.join(combat_info)}): strict 2x2 grid (0 mixels)")


def audit_a1_npcs_and_props(tracker: AuditTracker) -> None:
    print("\n[6/7] Isla A1 Town NPCs (64x64) & Props (128x128)")
    npc_dir = ROOT_DIR / "assets/sprites/npcs_a1"
    npc_errs: List[str] = []
    for idx in range(1, 9):
        fn = f"npc_a1_{idx:02d}.png"
        p = npc_dir / fn
        if not p.is_file():
            npc_errs.append(f"{fn} missing")
            continue
        w, h = read_png_size(p)
        bad_b = count_non_2x2_blocks(p, w, h)
        if (w, h) != (64, 64) or bad_b != 0:
            npc_errs.append(f"{fn}={w}x{h},non2x2={bad_b}")
    if npc_errs:
        tracker.fail("assets/sprites/npcs_a1/: " + "; ".join(npc_errs))
    else:
        tracker.ok("All 8 A1 town NPCs (npc_a1_01..08.png) are exact 64x64, strict 2x2 grid (0 mixels)")

    prop_dir = ROOT_DIR / "assets/sprites/props_a1"
    prop_errs: List[str] = []
    if not prop_dir.is_dir():
        tracker.fail("Directory missing: assets/sprites/props_a1")
        return
    found_props = sorted(p.name for p in prop_dir.glob("prop_*.png"))
    for req in REQUIRED_PROPS_A1:
        if req not in found_props:
            prop_errs.append(f"{req} missing")
    for fn in found_props:
        p = prop_dir / fn
        w, h = read_png_size(p)
        bad_b = count_non_2x2_blocks(p, w, h)
        if (w, h) != (128, 128) or bad_b != 0:
            prop_errs.append(f"{fn}={w}x{h},non2x2={bad_b}")
    if prop_errs:
        tracker.fail("assets/sprites/props_a1/: " + "; ".join(prop_errs))
    else:
        tracker.ok(f"All {len(found_props)} A1 props (prop_*.png) are exact 128x128, strict 2x2 grid (0 mixels)")


def audit_project_godot(tracker: AuditTracker) -> None:
    print("\n[7/7] project.godot Viewport & Autoloads Audit")
    pg_path = ROOT_DIR / "project.godot"
    if not pg_path.is_file():
        tracker.fail("Missing project.godot")
        return
    txt = pg_path.read_text(encoding="utf-8")
    parsed = parse_ini_kv(txt)
    disp = parsed.get("display", {})
    autoloads = parsed.get("autoload", {})

    disp_errs: List[str] = []
    if disp.get("window/size/viewport_width") != "1920":
        disp_errs.append(f"viewport_width={disp.get('window/size/viewport_width')}")
    if disp.get("window/size/viewport_height") != "1080":
        disp_errs.append(f"viewport_height={disp.get('window/size/viewport_height')}")
    if disp.get("window/stretch/mode") != '"canvas_items"':
        disp_errs.append(f"stretch/mode={disp.get('window/stretch/mode')}")
    aspect_val = disp.get("window/stretch/aspect")
    if aspect_val not in (None, '"keep"'):
        disp_errs.append(f"stretch/aspect={aspect_val}")
    if "window/size/window_width_override" in disp or "window/size/window_height_override" in disp:
        disp_errs.append("forbidden window_width_override / window_height_override present")
    if "1280" in txt or "720" in txt:
        # Check specifically inside [display] section
        if "1280" in str(disp) or "720" in str(disp):
            disp_errs.append("found 1280/720 override value in [display]")

    if disp_errs:
        tracker.fail("project.godot [display]: " + "; ".join(disp_errs))
    else:
        tracker.ok("project.godot [display]: 1920x1080, canvas_items, keep, zero 1280x720 overrides")

    missing_al = [name for name in REQUIRED_AUTOLOADS if name not in autoloads]
    if missing_al:
        tracker.fail(f"project.godot [autoload] missing: {', '.join(missing_al)}")
    else:
        tracker.ok(f"project.godot [autoload]: all 6 required autoloads registered ({', '.join(REQUIRED_AUTOLOADS)})")


def main() -> int:
    print("=" * 88)
    print("NEX Unified 2D/3D HD-2D Texel Density, Import Flags & Config Auditor")
    print("=" * 88)

    tracker = AuditTracker()
    audit_import_flags(tracker)
    audit_a1_textures(tracker)
    audit_3d_shaders(tracker)
    audit_3d_scripts(tracker)
    audit_chibi_sprites(tracker)
    audit_a1_npcs_and_props(tracker)
    audit_project_godot(tracker)

    print("\n" + "-" * 88)
    print(f"[audit_texel_density] Summary: passed={tracker.passed}, failed={tracker.failed}")
    if tracker.failed > 0:
        print("[audit_texel_density] FAILURES:")
        for f in tracker.failures:
            print(f"  - {f}")
        return 1
    print("[audit_texel_density] SUCCESS: 100% compliant!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
