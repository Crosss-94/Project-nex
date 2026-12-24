#!/usr/bin/env python3
"""
NEX — Isla A1 Exact Topography & Cartography Extractor (SA-07)

Extracts exact 5:6 (6.25 km x 7.50 km) elevation heightmap, biome splatmap,
inland river channel mask, waterfall cliff points, and canonical landmark data
from the Isla A1 Elevation Map & Satellite Map using pure Python 3 stdlib + ImageMagick.

Outputs:
  - assets/world_a1/a1_heightmap.png      (250x300 8-bit grayscale, lossless)
  - assets/world_a1/a1_biome_splatmap.png (250x300 8-bit RGBA: R=rock/cliff, G=grass, B=sand, A=road)
  - assets/world_a1/a1_rivers_mask.png    (250x300 8-bit grayscale river channels)
  - data/world_a1/a1_landmarks.json       (Canonical landmark table + crop/road/waterfall metadata)
"""

from __future__ import annotations

import argparse
import colorsys
import json
import math
import os
import struct
import subprocess
import sys
import zlib
from collections import deque
from typing import Dict, List, Optional, Sequence, Tuple

# ---------------------------------------------------------------------------
# Canonical Isla A1 Physical & Cartographic Constants (ISLA_A1_ARCHITECTURE.md)
# ---------------------------------------------------------------------------
ISLA_WIDTH_KM = 6.25
ISLA_HEIGHT_KM = 7.50
CITY_DIAMETER_KM = 1.25
CITY_RADIUS_KM = 0.625
WORLD_SCALE_FACTOR = 0.16  # 1 km = 160 m -> 1000m x 1200m overworld
OVERWORLD_W_M = ISLA_WIDTH_KM * 1000.0 * WORLD_SCALE_FACTOR   # 1000.0 m
OVERWORLD_H_M = ISLA_HEIGHT_KM * 1000.0 * WORLD_SCALE_FACTOR  # 1200.0 m
CITY_RADIUS_M = CITY_RADIUS_KM * 1000.0 * WORLD_SCALE_FACTOR  # 100.0 m
MAX_REAL_ALTITUDE_M = 1650.0
VISUAL_HEIGHT_SCALE = 0.055  # 1650m real -> 90.75m 3D visual height

# Exact 5:6 crop box inside the 1500x2000 elevation & satellite maps:
# - Strictly right of 7.5 km arrow (x=176), strictly below title (y=270),
#   strictly above legend box (y=1690).
# - Centers El Nucleo (749.1, 1000.9) at u=0.4992, v=0.4977 -> dead-center (0.50, 0.50).
# - Exact 5:6 ratio: 1140 / 1368 = 5 / 6 = 0.833333...
SRC_W = 1500
SRC_H = 2000
CROP_X0 = 180
CROP_Y0 = 320
CROP_W = 1140
CROP_H = 1368

WORK_W = 500
WORK_H = 600
OUT_W = 250
OUT_H = 300

# Piecewise-linear mapping between heightmap byte [0..255] and real altitude (meters)
# Must stay 100% identical to IslaA1Terrain.byte_to_real_altitude_m().
HEIGHT_BANDS: List[Tuple[float, float]] = [
    (0.0, -120.0),
    (28.0, -2.0),
    (32.0, 0.0),
    (72.0, 100.0),
    (108.0, 250.0),
    (146.0, 500.0),
    (192.0, 1000.0),
    (232.0, 1500.0),
    (255.0, 1650.0),
]

CITY_PLATEAU_ALT_M = 65.0  # Byte ~58.0


def byte_to_altitude_m(b: float) -> float:
    b = max(0.0, min(255.0, b))
    for i in range(len(HEIGHT_BANDS) - 1):
        b0, a0 = HEIGHT_BANDS[i]
        b1, a1 = HEIGHT_BANDS[i + 1]
        if b <= b1:
            t = (b - b0) / max(b1 - b0, 1e-6)
            return a0 + (a1 - a0) * t
    return HEIGHT_BANDS[-1][1]


def altitude_m_to_byte(alt_m: float) -> float:
    if alt_m <= HEIGHT_BANDS[0][1]:
        return HEIGHT_BANDS[0][0]
    for i in range(len(HEIGHT_BANDS) - 1):
        b0, a0 = HEIGHT_BANDS[i]
        b1, a1 = HEIGHT_BANDS[i + 1]
        if alt_m <= a1:
            t = (alt_m - a0) / max(a1 - a0, 1e-6)
            return b0 + (b1 - b0) * t
    return HEIGHT_BANDS[-1][0]


def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if edge1 == edge0:
        return 0.0 if x < edge0 else 1.0
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# Pure Python Lossless PNG Writer (8-bit Grayscale or 8-bit RGBA)
# ---------------------------------------------------------------------------
def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def write_png_gray(path: str, w: int, h: int, pixels: Sequence[int]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    for y in range(h):
        raw.append(0)  # Filter type 0 (None)
        row_start = y * w
        raw.extend(pixels[row_start : row_start + w])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 0, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + _png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(data)


def write_png_rgba(path: str, w: int, h: int, rgba_bytes: bytes) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    stride = w * 4
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        start = y * stride
        raw.extend(rgba_bytes[start : start + stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + _png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(data)


def write_png_rgb(path: str, w: int, h: int, rgb_bytes: bytes) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    stride = w * 3
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        start = y * stride
        raw.extend(rgb_bytes[start : start + stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + _png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(data)


# ---------------------------------------------------------------------------
# ImageMagick Loader (crops exact 5:6 box from 1500x2000 or proportional scale)
# ---------------------------------------------------------------------------
def load_cropped_rgb(path: str, target_w: int, target_h: int) -> bytes:
    ident = subprocess.check_output(
        ["magick", "identify", "-format", "%w %h", path], text=True
    ).strip()
    img_w, img_h = map(int, ident.split())
    sx = img_w / float(SRC_W)
    sy = img_h / float(SRC_H)
    cx = int(round(CROP_X0 * sx))
    cy = int(round(CROP_Y0 * sy))
    cw = int(round(CROP_W * sx))
    ch = int(round(CROP_H * sy))
    cmd = [
        "magick",
        path,
        "-crop",
        f"{cw}x{ch}+{cx}+{cy}",
        "+repage",
        "-filter",
        "Triangle",
        "-resize",
        f"{target_w}x{target_h}!",
        "-depth",
        "8",
        "RGB:-",
    ]
    raw = subprocess.check_output(cmd)
    expected = target_w * target_h * 3
    if len(raw) != expected:
        raise RuntimeError(f"Expected {expected} RGB bytes from {path}, got {len(raw)}")
    return raw


# ---------------------------------------------------------------------------
# Morphology & Flood-Fill Utilities (Pure Python, Fast)
# ---------------------------------------------------------------------------
def dilate_mask(mask: bytearray, w: int, h: int, radius: int) -> bytearray:
    out = bytearray(mask)
    for _ in range(radius):
        nxt = bytearray(out)
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if out[idx]:
                    continue
                if (
                    (x > 0 and out[idx - 1])
                    or (x + 1 < w and out[idx + 1])
                    or (y > 0 and out[idx - w])
                    or (y + 1 < h and out[idx + w])
                ):
                    nxt[idx] = 1
        out = nxt
    return out


def erode_mask(mask: bytearray, w: int, h: int, radius: int, border_val: int = 0) -> bytearray:
    out = bytearray(mask)
    for _ in range(radius):
        nxt = bytearray(out)
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if not out[idx]:
                    continue
                l_ok = out[idx - 1] if x > 0 else border_val
                r_ok = out[idx + 1] if x + 1 < w else border_val
                u_ok = out[idx - w] if y > 0 else border_val
                d_ok = out[idx + w] if y + 1 < h else border_val
                if not (l_ok and r_ok and u_ok and d_ok):
                    nxt[idx] = 0
        out = nxt
    return out


def edge_flood_fill(mask: bytearray, w: int, h: int) -> bytearray:
    """Edge-connected flood fill (zero interior holes!)."""
    visited = bytearray(w * h)
    q: deque[int] = deque()
    for x in range(w):
        if mask[x] and not visited[x]:
            visited[x] = 1
            q.append(x)
        b_idx = (h - 1) * w + x
        if mask[b_idx] and not visited[b_idx]:
            visited[b_idx] = 1
            q.append(b_idx)
    for y in range(1, h - 1):
        l_idx = y * w
        if mask[l_idx] and not visited[l_idx]:
            visited[l_idx] = 1
            q.append(l_idx)
        r_idx = y * w + (w - 1)
        if mask[r_idx] and not visited[r_idx]:
            visited[r_idx] = 1
            q.append(r_idx)

    while q:
        idx = q.popleft()
        x = idx % w
        y = idx // w
        if x > 0:
            n = idx - 1
            if mask[n] and not visited[n]:
                visited[n] = 1
                q.append(n)
        if x + 1 < w:
            n = idx + 1
            if mask[n] and not visited[n]:
                visited[n] = 1
                q.append(n)
        if y > 0:
            n = idx - w
            if mask[n] and not visited[n]:
                visited[n] = 1
                q.append(n)
        if y + 1 < h:
            n = idx + w
            if mask[n] and not visited[n]:
                visited[n] = 1
                q.append(n)
    return visited


def remove_small_components(mask: bytearray, w: int, h: int, min_size: int) -> bytearray:
    visited = bytearray(w * h)
    out = bytearray(w * h)
    for idx in range(w * h):
        if not mask[idx] or visited[idx]:
            continue
        comp: List[int] = []
        q: deque[int] = deque([idx])
        visited[idx] = 1
        while q:
            cur = q.popleft()
            comp.append(cur)
            x = cur % w
            y = cur // w
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    n = ny * w + nx
                    if mask[n] and not visited[n]:
                        visited[n] = 1
                        q.append(n)
        if len(comp) >= min_size:
            for c in comp:
                out[c] = 1
    return out


def distance_from_mask(seed_mask: bytearray, w: int, h: int, max_dist: int = 120) -> List[int]:
    dist = [max_dist] * (w * h)
    q: deque[int] = deque()
    for i, val in enumerate(seed_mask):
        if val:
            dist[i] = 0
            q.append(i)
    while q:
        idx = q.popleft()
        nd = dist[idx] + 1
        if nd >= max_dist:
            continue
        x = idx % w
        y = idx // w
        if x > 0 and dist[idx - 1] > nd:
            dist[idx - 1] = nd
            q.append(idx - 1)
        if x + 1 < w and dist[idx + 1] > nd:
            dist[idx + 1] = nd
            q.append(idx + 1)
        if y > 0 and dist[idx - w] > nd:
            dist[idx - w] = nd
            q.append(idx - w)
        if y + 1 < h and dist[idx + w] > nd:
            dist[idx + w] = nd
            q.append(idx + w)
    return dist


# ---------------------------------------------------------------------------
# Canonical Landmarks & Road Network (Exact UV in [0..1] on 1140x1368 crop)
# ---------------------------------------------------------------------------
# Every landmark (u, v) measured directly on the cropped 5:6 map!
LANDMARK_DEFS: List[Dict[str, object]] = [
    {
        "id": "ciudad_central",
        "name": "A1 · Ciudad Central",
        "type": "city",
        "u": 0.500,
        "v": 0.500,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "discovered_by_default": True,
        "radius_m": CITY_RADIUS_M,
    },
    {
        "id": "tp_central",
        "name": "El Núcleo (Teletransporte Central)",
        "type": "teleport",
        "u": 0.500,
        "v": 0.500,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "discovered_by_default": True,
    },
    {
        "id": "arrival_clearing",
        "name": "Claro de Llegada",
        "type": "spawn",
        "u": 0.500,
        "v": (148.0 + OVERWORLD_H_M * 0.5) / OVERWORLD_H_M,  # world_z = +148.0
        "discovered_by_default": True,
    },
    {
        "id": "gate_north",
        "name": "Puerta Norte de Ciudad Central",
        "type": "gate",
        "u": 0.500,
        "v": (-104.0 + OVERWORLD_H_M * 0.5) / OVERWORLD_H_M,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "target_spawn": "from_overworld_north",
    },
    {
        "id": "gate_south",
        "name": "Puerta Sur de Ciudad Central",
        "type": "gate",
        "u": 0.500,
        "v": (104.0 + OVERWORLD_H_M * 0.5) / OVERWORLD_H_M,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "target_spawn": "from_overworld_south",
    },
    {
        "id": "gate_east",
        "name": "Puerta Este de Ciudad Central",
        "type": "gate",
        "u": (104.0 + OVERWORLD_W_M * 0.5) / OVERWORLD_W_M,
        "v": 0.500,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "target_spawn": "from_overworld_east",
    },
    {
        "id": "gate_west",
        "name": "Puerta Oeste de Ciudad Central",
        "type": "gate",
        "u": (-104.0 + OVERWORLD_W_M * 0.5) / OVERWORLD_W_M,
        "v": 0.500,
        "target_scene": "res://scenes/world_a1/ciudad_central_a1.tscn",
        "target_spawn": "from_overworld_west",
    },
    {
        "id": "puerto_noroeste",
        "name": "Puerto Noroeste",
        "type": "port",
        "u": 0.232,
        "v": 0.192,
        "facing_deg": -90.0,
        "discovered_by_default": False,
    },
    {
        "id": "civ_noroeste",
        "name": "Asentamiento Noroeste",
        "type": "civilization",
        "u": 0.318,
        "v": 0.200,
        "discovered_by_default": False,
    },
    {
        "id": "tp_noroeste",
        "name": "Obelisco del Noroeste",
        "type": "teleport",
        "u": 0.342,
        "v": 0.158,
        "target_scene": "res://scenes/world_a1/isla_a1_overworld.tscn",
        "discovered_by_default": False,
    },
    {
        "id": "casa_ser_misterioso",
        "name": "Casa del Ser Misterioso",
        "type": "mystery",
        "u": 0.608,
        "v": 0.152,
        "discovered_by_default": False,
    },
    {
        "id": "puerto_este",
        "name": "Puerto Este",
        "type": "port",
        "u": 0.888,
        "v": 0.440,
        "facing_deg": 90.0,
        "discovered_by_default": False,
    },
    {
        "id": "civ_este",
        "name": "Asentamiento del Este",
        "type": "civilization",
        "u": 0.854,
        "v": 0.412,
        "discovered_by_default": False,
    },
    {
        "id": "tp_este",
        "name": "Obelisco del Este",
        "type": "teleport",
        "u": 0.822,
        "v": 0.438,
        "target_scene": "res://scenes/world_a1/isla_a1_overworld.tscn",
        "discovered_by_default": False,
    },
    {
        "id": "puerto_sur",
        "name": "Puerto Sur",
        "type": "port",
        "u": 0.335,
        "v": 0.940,
        "facing_deg": 180.0,
        "discovered_by_default": False,
    },
    {
        "id": "civ_sur",
        "name": "Asentamiento del Sur",
        "type": "civilization",
        "u": 0.312,
        "v": 0.880,
        "discovered_by_default": False,
    },
    {
        "id": "tp_sur",
        "name": "Obelisco del Sur",
        "type": "teleport",
        "u": 0.418,
        "v": 0.922,
        "target_scene": "res://scenes/world_a1/isla_a1_overworld.tscn",
        "discovered_by_default": False,
    },
    {
        "id": "cordillera_norte",
        "name": "Cordillera Norte",
        "type": "mountain_range",
        "u": 0.435,
        "v": 0.255,
        "ridge_points": [
            [0.240, 0.285],
            [0.355, 0.275],
            [0.445, 0.250],
            [0.525, 0.215],
        ],
    },
    {
        "id": "cordillera_oriental",
        "name": "Cordillera Oriental",
        "type": "mountain_range",
        "u": 0.725,
        "v": 0.675,
        "ridge_points": [
            [0.740, 0.460],
            [0.760, 0.560],
            [0.745, 0.675],
            [0.695, 0.745],
            [0.675, 0.825],
        ],
    },
]

# Continuous walkable road network connecting Ciudad Central to ALL 3 ports,
# ALL 3 civilizations, ALL 3 outer teleports, and Casa del Ser Misterioso
# through natural passes in Cordillera Norte & Cordillera Oriental!
ROAD_POLYLINES: Dict[str, List[Tuple[float, float]]] = {
    # North Gate -> Central-North Valley -> Cordillera Norte natural pass -> Civ NW -> Puerto NW
    "road_north_to_nw": [
        (0.500, 0.412),
        (0.495, 0.365),
        (0.460, 0.325),
        (0.405, 0.295),
        (0.362, 0.268),  # Natural saddle pass through Cordillera Norte
        (0.335, 0.232),
        (0.318, 0.200),  # civ_noroeste
        (0.278, 0.195),
        (0.232, 0.192),  # puerto_noroeste
    ],
    # Civ NW -> TP Noroeste
    "road_nw_to_tp": [
        (0.318, 0.200),
        (0.332, 0.180),
        (0.342, 0.158),  # tp_noroeste
    ],
    # Central-North Valley -> East shoulder of Cordillera Norte (100% dry land ridge!) -> Casa del Ser Misterioso
    "road_north_to_mysterious_house": [
        (0.495, 0.365),
        (0.488, 0.318),
        (0.498, 0.268),
        (0.520, 0.215),
        (0.558, 0.176),
        (0.608, 0.152),  # casa_ser_misterioso
    ],
    # East Gate -> Northern saddle of Cordillera Oriental -> TP Este -> Civ Este -> Puerto Este
    "road_east_to_port": [
        (0.604, 0.500),
        (0.652, 0.482),
        (0.704, 0.448),  # Natural pass north of Cordillera Oriental
        (0.765, 0.436),
        (0.822, 0.438),  # tp_este
        (0.854, 0.412),  # civ_este
        (0.876, 0.426),
        (0.888, 0.440),  # puerto_este
    ],
    # South Gate -> Arrival Clearing -> Southern Plains -> Civ Sur -> Puerto Sur
    "road_south_to_port": [
        (0.500, 0.588),
        (0.500, 0.623),  # arrival_clearing (0, h, 148)
        (0.488, 0.680),
        (0.460, 0.742),
        (0.428, 0.805),
        (0.398, 0.855),
        (0.352, 0.872),
        (0.312, 0.880),  # civ_sur
        (0.324, 0.912),
        (0.335, 0.940),  # puerto_sur
    ],
    # Southern Fork -> TP Sur -> Coastal loop to Puerto Sur
    "road_south_to_tp": [
        (0.398, 0.855),
        (0.412, 0.890),
        (0.418, 0.922),  # tp_sur
        (0.376, 0.935),
        (0.335, 0.940),  # puerto_sur
    ],
    # West Gate -> Scenic Western Valley Road (follows natural valley on map) -> Civ Sur
    "road_west_to_south": [
        (0.396, 0.500),
        (0.365, 0.558),
        (0.345, 0.635),
        (0.340, 0.720),
        (0.332, 0.805),
        (0.312, 0.880),  # civ_sur
    ],
    # West Gate -> Scenic NW Valley connecting to Cordillera Norte pass
    "road_west_to_nw": [
        (0.396, 0.500),
        (0.362, 0.442),
        (0.338, 0.375),
        (0.346, 0.315),
        (0.362, 0.268),  # joins Cordillera Norte pass
    ],
}

# Known overlay text / icon rectangles (normalized u0, v0, u1, v1 in 1140x1368 crop)
# Used ONLY to assist the color-based overlay detector so text labels & drop shadows
# never create false terrain spikes or ditches.
TEXT_ASSIST_BOXES: List[Tuple[float, float, float, float]] = [
    (0.00, 0.00, 1.00, 0.090),  # Top ocean + "6,25 km" label & horizontal arrow
    (0.32, 0.33, 0.68, 0.405),  # "A1 • CIUDAD CENTRAL (Muro circular: Ø = 1,25 km)"
    (0.25, 0.23, 0.51, 0.345),  # "CORDILLERA NORTE" angled label
    (0.66, 0.49, 0.81, 0.700),  # "CORDILLERA ORIENTAL" angled label
    (0.25, 0.165, 0.43, 0.225), # "CIVILIZACIÓN (POR DETERMINAR)" NW
    (0.36, 0.135, 0.52, 0.185), # "PUNTO DE TELETRANSPORTE" NW
    (0.77, 0.380, 0.94, 0.435), # "CIVILIZACIÓN (POR DETERMINAR)" E
    (0.73, 0.455, 0.90, 0.505), # "PUNTO DE TELETRANSPORTE" E
    (0.24, 0.840, 0.40, 0.895), # "CIVILIZACIÓN (POR DETERMINAR)" S
    (0.43, 0.900, 0.60, 0.948), # "PUNTO DE TELETRANSPORTE" S
    (0.59, 0.095, 0.90, 0.150), # "CASA DEL SER MISTERIOSO" icon + label
    (0.07, 0.135, 0.23, 0.215), # "PUERTO NOROESTE" icon + label
    (0.92, 0.430, 1.00, 0.505), # "PUERTO ESTE" icon + label
]


# ---------------------------------------------------------------------------
# Color Analysis & Height Classification
# ---------------------------------------------------------------------------
def is_water_color(r: int, g: int, b: int) -> bool:
    """Detect deep ocean, coastal turquoise shallows, and blue inland rivers."""
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h_deg = h * 360.0
    # Deep dark navy ocean
    if b > r + 14 and b > 48 and h_deg >= 175.0 and h_deg <= 245.0:
        return True
    # Coastal teal-turquoise water & bright river blue
    if 158.0 <= h_deg <= 232.0 and s >= 0.22 and b >= r + 8 and b >= 58:
        return True
    # Pale sea-foam turquoise along shoreline
    if 152.0 <= h_deg <= 215.0 and s >= 0.16 and b > r + 6 and g > r + 10 and v < 0.82:
        return True
    return False


def is_overlay_artifact(
    r: int, g: int, b: int, u: float, v: float, in_text_box: bool
) -> bool:
    """Detect non-terrain cartographic overlays (pink TP, neon green civ ring,
    white text + black outline, blue house icon, purple arrows, circular city)."""
    # Inside Ciudad Central drawn illustration (will be replaced by clean plateau)
    dx_km = (u - 0.50) * ISLA_WIDTH_KM
    dz_km = (v - 0.50) * ISLA_HEIGHT_KM
    if math.hypot(dx_km, dz_km) <= 0.72:
        return True

    h, s, val = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h_deg = h * 360.0

    # Pure white / bright text & arrows
    if min(r, g, b) > 205:
        return True
    if val > 0.82 and s < 0.15:
        return True

    # Pink / magenta / violet teleport markers & purple port arrows
    if (h_deg >= 255.0 or h_deg <= 8.0) and s >= 0.28 and val >= 0.30:
        return True
    if r > 150 and b > 140 and g < min(r, b) - 25:
        return True

    # Bright neon-green civ outline ring & center dot
    if 95.0 <= h_deg <= 140.0 and s >= 0.48 and g >= 135 and (g - r) >= 42 and (g - b) >= 40:
        return True

    # Bright cyan-blue Casa del Ser Misterioso house icon
    if 190.0 <= h_deg <= 235.0 and s >= 0.45 and b >= 145 and v < 0.18:
        return True

    # Inside known text label boxes, aggressively catch text light pixels & dark halos
    if in_text_box:
        if val > 0.72 and s < 0.24:
            return True
        if val < 0.24:
            return True
        if 195.0 <= h_deg <= 265.0 and s > 0.30 and val > 0.40:
            return True

    return False


def classify_land_pixel(r: int, g: int, b: int) -> Tuple[float, bool]:
    """
    Map a land RGB pixel from the Isla A1 Elevation Map to its raw elevation byte [32..255].
    Returns (height_byte, is_low_sat_grey_candidate).
    Low-saturation grey candidates are resolved in pass 2 using local mountain context:
      - In high mountains -> pale grey-white / basalt peak (>1500m -> 232..255)
      - In lowlands/hills -> contour line or map grid artifact -> inpaint from neighbors.
    """
    h, s, val = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h_deg = h * 360.0

    # Very dark shadow/contour/grid pixel or pale grey alpine rock
    if s < 0.20:
        # Distinguish pale rock peak (>1500m) from dark shadowed alpine face
        peak_b = 232.0 + clamp((val - 0.30) / 0.45, 0.0, 1.0) * 23.0
        return (peak_b, True)

    # 0 - 100 m: Green plains & coastal lowlands (H ~ 82..155 deg) -> [32..72]
    if 82.0 <= h_deg <= 165.0:
        # Deeper lush green (125..150 deg) -> lower coastal plains (34..46)
        # Warmer yellow-green (82..105 deg) -> upper plains (54..72)
        t = clamp((132.0 - h_deg) / (132.0 - 82.0), 0.0, 1.0)
        return (33.0 + t * 39.0, False)

    # 100 - 250 m: Yellow-green valleys & plateaus (H ~ 54..82 deg) -> [72..108]
    if 54.0 <= h_deg < 82.0:
        t = clamp((82.0 - h_deg) / (82.0 - 54.0), 0.0, 1.0)
        return (72.0 + t * 36.0, False)

    # 250 - 500 m: Tan / ochre hills & foothills (H ~ 39..54 deg) -> [108..146]
    if 39.0 <= h_deg < 54.0:
        t = clamp((54.0 - h_deg) / (54.0 - 39.0), 0.0, 1.0)
        # Brighter pale tan hills lean slightly higher within the band
        shade_adj = (val - 0.60) * 8.0
        return (clamp(108.0 + t * 38.0 + shade_adj, 108.0, 146.0), False)

    # 500 - 1000 m: Warm brown mountains (H ~ 26..39 deg) -> [146..192]
    if 26.0 <= h_deg < 39.0:
        t = clamp((39.0 - h_deg) / (39.0 - 26.0), 0.0, 1.0)
        # Darker brown hillshade slopes in mountains stay solid in mountain range
        dark_boost = clamp((0.55 - val) * 28.0, 0.0, 14.0)
        return (clamp(146.0 + t * 46.0 + dark_boost, 146.0, 192.0), False)

    # 1000 - 1500 m: Dark rust / reddish-brown high mountains (H ~ 6..26 deg) -> [192..232]
    if h_deg < 26.0 or h_deg > 345.0:
        h_eff = h_deg if h_deg < 26.0 else 0.0
        t = clamp((26.0 - h_eff) / 20.0, 0.0, 1.0)
        return (clamp(192.0 + t * 40.0, 192.0, 232.0), False)

    # Fallback: treat as unknown artifact to inpaint
    return (-1.0, False)


def inpaint_masked_float(
    grid: List[float], invalid: bytearray, ocean: bytearray, w: int, h: int, max_iters: int = 60
) -> None:
    """Iterative harmonic/median-like diffusion strictly across land pixels."""
    remaining = [i for i in range(w * h) if invalid[i] and not ocean[i]]
    if not remaining:
        return

    valid = bytearray(w * h)
    for i in range(w * h):
        if not invalid[i] and not ocean[i]:
            valid[i] = 1

    # Stage 1: Flood-fill boundary propagation (guarantees every hole fills cleanly)
    pending = set(remaining)
    for _ in range(max_iters):
        if not pending:
            break
        updates: List[Tuple[int, float]] = []
        for idx in pending:
            x = idx % w
            y = idx // w
            vals: List[float] = []
            for dx, dy in (
                (-1, 0), (1, 0), (0, -1), (0, 1),
                (-1, -1), (1, -1), (-1, 1), (1, 1),
            ):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    n = ny * w + nx
                    if valid[n]:
                        vals.append(grid[n])
            if vals:
                vals.sort()
                # Local median resists stray outlier pixels near text edges!
                med = vals[len(vals) // 2]
                updates.append((idx, med))
        if not updates:
            break
        for idx, val in updates:
            grid[idx] = val
            valid[idx] = 1
            pending.remove(idx)

    # Fallback for any isolated pixel completely surrounded by ocean
    for idx in pending:
        grid[idx] = 44.0

    # Stage 2: 6 smooth Laplace relaxation passes ONLY over originally masked cells
    for _ in range(6):
        nxt_vals: List[Tuple[int, float]] = []
        for idx in remaining:
            x = idx % w
            y = idx // w
            total = 0.0
            cnt = 0
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    n = ny * w + nx
                    if not ocean[n]:
                        total += grid[n]
                        cnt += 1
            if cnt > 0:
                nxt_vals.append((idx, total / cnt))
        for idx, v in nxt_vals:
            grid[idx] = v


def smooth_land_grid(
    grid: List[float], ocean: bytearray, w: int, h: int, passes: int = 2
) -> List[float]:
    """Separable 5-tap Gaussian blur strictly within land (never bleeds ocean onto coast)."""
    weights = (0.12, 0.22, 0.32, 0.22, 0.12)
    cur = list(grid)
    for _ in range(passes):
        tmp = list(cur)
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if ocean[idx]:
                    continue
                acc = 0.0
                wsum = 0.0
                for k, dx in enumerate((-2, -1, 0, 1, 2)):
                    nx = x + dx
                    if 0 <= nx < w:
                        n = row + nx
                        if not ocean[n]:
                            wt = weights[k]
                            acc += cur[n] * wt
                            wsum += wt
                if wsum > 0.0:
                    tmp[idx] = acc / wsum
        nxt = list(tmp)
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                if ocean[idx]:
                    continue
                acc = 0.0
                wsum = 0.0
                for k, dy in enumerate((-2, -1, 0, 1, 2)):
                    ny = y + dy
                    if 0 <= ny < h:
                        n = ny * w + x
                        if not ocean[n]:
                            wt = weights[k]
                            acc += tmp[n] * wt
                            wsum += wt
                if wsum > 0.0:
                    nxt[idx] = acc / wsum
        cur = nxt
    return cur


# ---------------------------------------------------------------------------
# Road Network Rasterization & Slope-Limited Pass Grading
# ---------------------------------------------------------------------------
def sample_grid_bilinear(grid: List[float], w: int, h: int, u: float, v: float) -> float:
    fx = clamp(u * (w - 1), 0.0, float(w - 1))
    fy = clamp(v * (h - 1), 0.0, float(h - 1))
    x0 = int(math.floor(fx))
    y0 = int(math.floor(fy))
    x1 = min(x0 + 1, w - 1)
    y1 = min(y0 + 1, h - 1)
    tx = fx - x0
    ty = fy - y0
    v00 = grid[y0 * w + x0]
    v10 = grid[y0 * w + x1]
    v01 = grid[y1 * w + x0]
    v11 = grid[y1 * w + x1]
    return (v00 * (1.0 - tx) + v10 * tx) * (1.0 - ty) + (v01 * (1.0 - tx) + v11 * tx) * ty


def densify_polyline(pts: List[Tuple[float, float]], step_m: float = 10.0) -> List[Tuple[float, float]]:
    dense: List[Tuple[float, float]] = []
    for i in range(len(pts) - 1):
        u0, v0 = pts[i]
        u1, v1 = pts[i + 1]
        dist_m = math.hypot((u1 - u0) * OVERWORLD_W_M, (v1 - v0) * OVERWORLD_H_M)
        steps = max(2, int(math.ceil(dist_m / step_m)))
        for s in range(steps):
            t = s / float(steps)
            dense.append((u0 + (u1 - u0) * t, v0 + (v1 - v0) * t))
    dense.append(pts[-1])
    return dense


def apply_roads_and_passes(
    height_b: List[float], ocean: bytearray, w: int, h: int
) -> List[float]:
    """
    Grades continuous walkable roads & natural mountain passes through Cordillera Norte
    and Cordillera Oriental, capping road slope <= ~16 degrees so Player25D can walk
    uninterrupted from Ciudad Central to every port, civilization, teleport, and
    Casa del Ser Misterioso. Returns road_mask [0.0..1.0] per pixel.
    """
    road_mask = [0.0] * (w * h)
    road_target_alt = [0.0] * (w * h)
    road_grade_weight = [0.0] * (w * h)

    # Max visual height delta per 10m horizontal overworld step:
    # 10m * tan(15 deg) = 2.68 m visual -> 2.68 / 0.055 = 48.7 m real per 10 m overworld step.
    # Use 36 m real per 10 m (~11 deg visual slope) so passes look crisp & organic while 100% walkable!
    MAX_ALT_DELTA_PER_10M = 36.0
    CORRIDOR_HALF_W_M = 9.5   # Crisp JRPG road corridor (~13m total width)
    GRADE_HALF_W_M = 20.0     # Tight natural mountain pass grading shoulder

    # 1. Clean circular promenade road right outside Ciudad Central wall (r=101..111m)
    for y in range(h):
        v = (y + 0.5) / h
        wz = (v - 0.5) * OVERWORLD_H_M
        for x in range(w):
            u = (x + 0.5) / w
            wx = (u - 0.5) * OVERWORLD_W_M
            r_m = math.hypot(wx, wz)
            if 100.0 <= r_m <= 111.0:
                t = 1.0 - abs(r_m - 105.5) / 5.5
                road_mask[y * w + x] = max(road_mask[y * w + x], clamp(t * 1.4, 0.0, 1.0))

    # 2. Grade each road polyline
    for road_name, poly in ROAD_POLYLINES.items():
        dense = densify_polyline(poly, step_m=10.0)
        alts: List[float] = []
        for idx_p, (u, v) in enumerate(dense):
            b = sample_grid_bilinear(height_b, w, h, u, v)
            alt = byte_to_altitude_m(b)
            # Keep every road point cleanly dry above sea level; ports stay gentle coastal elevation
            if idx_p == len(dense) - 1 and ("port" in road_name or "north_to_nw" in road_name):
                alt = clamp(alt, 8.0, 22.0)
            else:
                alt = clamp(alt, 14.0, 340.0)  # Mountain passes stay scenic & clearly carved below peaks!
            alts.append(alt)

        # Pin start/end heights cleanly for city gates (exact plateau 65m)
        u0, v0 = dense[0]
        if math.hypot((u0 - 0.5) * OVERWORLD_W_M, (v0 - 0.5) * OVERWORLD_H_M) <= 112.0:
            alts[0] = CITY_PLATEAU_ALT_M

        # Iterative 1D smoothing + strict slope clamping along the entire polyline
        for _ in range(28):
            smoothed = list(alts)
            for i in range(1, len(alts) - 1):
                smoothed[i] = alts[i - 1] * 0.20 + alts[i] * 0.60 + alts[i + 1] * 0.20
            alts = smoothed
            for i in range(1, len(alts)):
                diff = alts[i] - alts[i - 1]
                if diff > MAX_ALT_DELTA_PER_10M:
                    alts[i] = alts[i - 1] + MAX_ALT_DELTA_PER_10M
                elif diff < -MAX_ALT_DELTA_PER_10M:
                    alts[i] = alts[i - 1] - MAX_ALT_DELTA_PER_10M
            for i in range(len(alts) - 2, -1, -1):
                diff = alts[i] - alts[i + 1]
                if diff > MAX_ALT_DELTA_PER_10M:
                    alts[i] = alts[i + 1] + MAX_ALT_DELTA_PER_10M
                elif diff < -MAX_ALT_DELTA_PER_10M:
                    alts[i] = alts[i + 1] - MAX_ALT_DELTA_PER_10M

        # Stamp road mask and graded elevation onto the 250x300 grid
        for i in range(len(dense) - 1):
            u_a, v_a = dense[i]
            u_b, v_b = dense[i + 1]
            alt_a, alt_b = alts[i], alts[i + 1]
            wx_a, wz_a = (u_a - 0.5) * OVERWORLD_W_M, (v_a - 0.5) * OVERWORLD_H_M
            wx_b, wz_b = (u_b - 0.5) * OVERWORLD_W_M, (v_b - 0.5) * OVERWORLD_H_M
            abx, abz = wx_b - wx_a, wz_b - wz_a
            ab_len2 = max(abx * abx + abz * abz, 1e-6)

            pad_u = GRADE_HALF_W_M / OVERWORLD_W_M
            pad_v = GRADE_HALF_W_M / OVERWORLD_H_M
            x_min = max(0, int(math.floor((min(u_a, u_b) - pad_u) * w)))
            x_max = min(w - 1, int(math.ceil((max(u_a, u_b) + pad_u) * w)))
            y_min = max(0, int(math.floor((min(v_a, v_b) - pad_v) * h)))
            y_max = min(h - 1, int(math.ceil((max(v_a, v_b) + pad_v) * h)))

            for gy in range(y_min, y_max + 1):
                gv = (gy + 0.5) / h
                gwz = (gv - 0.5) * OVERWORLD_H_M
                row = gy * w
                for gx in range(x_min, x_max + 1):
                    gu = (gx + 0.5) / w
                    gwx = (gu - 0.5) * OVERWORLD_W_M
                    t = clamp(((gwx - wx_a) * abx + (gwz - wz_a) * abz) / ab_len2, 0.0, 1.0)
                    px_m = wx_a + abx * t
                    pz_m = wz_a + abz * t
                    d_m = math.hypot(gwx - px_m, gwz - pz_m)
                    if d_m > GRADE_HALF_W_M:
                        continue
                    idx = row + gx
                    if ocean[idx] and d_m > 7.5:
                        continue
                    seg_alt = alt_a + (alt_b - alt_a) * t
                    gw = 1.0 - smoothstep(5.5, GRADE_HALF_W_M, d_m)
                    if gw > road_grade_weight[idx]:
                        road_grade_weight[idx] = gw
                        road_target_alt[idx] = seg_alt
                    if d_m <= CORRIDOR_HALF_W_M:
                        rw = 1.0 - smoothstep(3.5, CORRIDOR_HALF_W_M, d_m)
                        if rw > road_mask[idx]:
                            road_mask[idx] = rw

    # Apply graded road heights smoothly into height_b
    for idx in range(w * h):
        gw = road_grade_weight[idx]
        if gw > 0.001:
            cur_alt = byte_to_altitude_m(height_b[idx])
            if ocean[idx] and gw < 0.65:
                continue
            new_alt = cur_alt * (1.0 - gw) + road_target_alt[idx] * gw
            height_b[idx] = altitude_m_to_byte(new_alt)
            if new_alt > 2.0:
                ocean[idx] = 0

    return road_mask


def flatten_landmark_pads(height_b: List[float], ocean: bytearray, w: int, h: int) -> None:
    """
    Ensures Ciudad Central has an exact flat circular plateau (r = 100m, ~65m real)
    and that every port, civilization, teleport obelisk, arrival clearing, and
    Casa del Ser Misterioso sits on a clean, walkable level terrace above sea level.
    """
    city_b = altitude_m_to_byte(CITY_PLATEAU_ALT_M)

    # 1. Exact Ciudad Central circular plateau (r = 100m + 14m outer gate promenade -> blend to 155m)
    for y in range(h):
        v = (y + 0.5) / h
        wz = (v - 0.5) * OVERWORLD_H_M
        row = y * w
        for x in range(w):
            u = (x + 0.5) / w
            wx = (u - 0.5) * OVERWORLD_W_M
            r_m = math.hypot(wx, wz)
            if r_m <= 114.0:
                height_b[row + x] = city_b
                ocean[row + x] = 0
            elif r_m < 155.0:
                t = smoothstep(114.0, 155.0, r_m)
                height_b[row + x] = city_b * (1.0 - t) + height_b[row + x] * t
                if height_b[row + x] >= 33.0:
                    ocean[row + x] = 0

    # 2. Clean buildable pads for settlements, ports, teleports, arrival clearing, and Casa
    pad_specs: Dict[str, Tuple[float, float, float, float]] = {
        # type -> (inner_flat_r_m, outer_blend_r_m, min_alt_m, max_alt_m)
        "civilization": (24.0, 42.0, 16.0, 68.0),
        "port": (14.0, 26.0, 6.0, 18.0),
        "teleport": (10.0, 22.0, 14.0, 88.0),
        "mystery": (13.0, 26.0, 24.0, 85.0),
        "spawn": (12.0, 24.0, 45.0, 72.0),
    }
    for lm in LANDMARK_DEFS:
        ltype = str(lm["type"])
        if ltype not in pad_specs or lm["id"] == "tp_central":
            continue
        inner_r, outer_r, min_alt, max_alt = pad_specs[ltype]
        u = float(lm["u"])
        v = float(lm["v"])
        cx_m = (u - 0.5) * OVERWORLD_W_M
        cz_m = (v - 0.5) * OVERWORLD_H_M
        raw_alt = byte_to_altitude_m(sample_grid_bilinear(height_b, w, h, u, v))
        target_alt = clamp(raw_alt, min_alt, max_alt)
        target_b = altitude_m_to_byte(target_alt)

        pad_u = outer_r / OVERWORLD_W_M
        pad_v = outer_r / OVERWORLD_H_M
        x0 = max(0, int(math.floor((u - pad_u) * w)))
        x1 = min(w - 1, int(math.ceil((u + pad_u) * w)))
        y0 = max(0, int(math.floor((v - pad_v) * h)))
        y1 = min(h - 1, int(math.ceil((v + pad_v) * h)))

        for gy in range(y0, y1 + 1):
            gwz = ((gy + 0.5) / h - 0.5) * OVERWORLD_H_M
            row = gy * w
            for gx in range(x0, x1 + 1):
                gwx = ((gx + 0.5) / w - 0.5) * OVERWORLD_W_M
                d_m = math.hypot(gwx - cx_m, gwz - cz_m)
                if d_m > outer_r:
                    continue
                idx = row + gx
                # For ports, preserve the ocean side of the pier!
                if ltype == "port" and ocean[idx] and d_m > 6.5:
                    continue
                t = smoothstep(inner_r, outer_r, d_m)
                height_b[idx] = target_b * (1.0 - t) + height_b[idx] * t
                if t < 0.55 and height_b[idx] >= 33.0:
                    ocean[idx] = 0


# ---------------------------------------------------------------------------
# Waterfall Detection (Highland Rivers Descending Steep Cliffs)
# ---------------------------------------------------------------------------
def detect_waterfalls(
    height_b: List[float],
    rivers: List[float],
    ocean: bytearray,
    w: int,
    h: int,
) -> List[Dict[str, object]]:
    """
    Finds steep vertical drop points along rivers & coastal cliffs so IslaA1Terrain
    can spawn dramatic animated HD-2D pixel-art waterfalls with mist & foam!
    """
    candidates: List[Tuple[float, int, int, float, float, float, float]] = []
    dx_m = OVERWORLD_W_M / w  # 4.0 m
    dz_m = OVERWORLD_H_M / h  # 4.0 m

    for y in range(2, h - 2):
        for x in range(2, w - 2):
            idx = y * w + x
            if rivers[idx] < 0.35 or ocean[idx]:
                continue
            alt_c = byte_to_altitude_m(height_b[idx])
            if alt_c < 22.0:
                continue
            # Check gradient toward lower neighbor (downhill flow direction)
            gx = (byte_to_altitude_m(height_b[idx + 1]) - byte_to_altitude_m(height_b[idx - 1])) / (2.0 * dx_m)
            gz = (byte_to_altitude_m(height_b[idx + w]) - byte_to_altitude_m(height_b[idx - w])) / (2.0 * dz_m)
            slope_real = math.hypot(gx, gz)  # real m drop per horizontal overworld m
            visual_slope = slope_real * VISUAL_HEIGHT_SCALE
            if visual_slope >= 0.42:
                # Find drop height over ~3 pixels downhill
                dir_x = -gx / max(slope_real, 1e-6)
                dir_z = -gz / max(slope_real, 1e-6)
                lx = int(clamp(round(x + dir_x * 3.0), 0, w - 1))
                lz = int(clamp(round(y + dir_z * 3.0), 0, h - 1))
                low_alt = byte_to_altitude_m(height_b[lz * w + lx])
                drop_visual = (alt_c - max(low_alt, 0.0)) * VISUAL_HEIGHT_SCALE
                if drop_visual >= 3.2:
                    candidates.append((drop_visual, x, y, dir_x, dir_z, alt_c, max(low_alt, 0.0)))

    # Non-maximum suppression (keep waterfalls spaced >= 55m apart)
    candidates.sort(key=lambda c: c[0], reverse=True)
    picked: List[Dict[str, object]] = []
    for drop_v, x, y, dir_x, dir_z, top_alt, bot_alt in candidates:
        u = (x + 0.5) / w
        v = (y + 0.5) / h
        wx = (u - 0.5) * OVERWORLD_W_M
        wz = (v - 0.5) * OVERWORLD_H_M
        too_close = False
        for existing in picked:
            ex = float(existing["world_x"])
            ez = float(existing["world_z"])
            if math.hypot(wx - ex, wz - ez) < 58.0:
                too_close = True
                break
        if too_close:
            continue
        yaw_deg = math.degrees(math.atan2(dir_x, dir_z))
        picked.append(
            {
                "id": f"waterfall_{len(picked) + 1:02d}",
                "u": round(u, 4),
                "v": round(v, 4),
                "world_x": round(wx, 2),
                "world_z": round(wz, 2),
                "top_y": round(top_alt * VISUAL_HEIGHT_SCALE, 2),
                "bottom_y": round(bot_alt * VISUAL_HEIGHT_SCALE, 2),
                "drop_height_m": round(drop_v, 2),
                "facing_yaw_deg": round(yaw_deg, 1),
            }
        )
        if len(picked) >= 10:
            break

    # Guarantee at least 4 scenic waterfalls on iconic river cliff cascades if river pixels were gentle
    fallback_spots = [
        (0.775, 0.725, 95.0),   # Cordillera Oriental SE cliff cascade
        (0.585, 0.855, 165.0),  # Southern river cliff cascade
        (0.210, 0.515, -90.0),  # West river coastal cliff
        (0.568, 0.285, 35.0),   # Cordillera Norte NE cascade
    ]
    for fu, fv, fyaw in fallback_spots:
        if len(picked) >= 6:
            break
        wx = (fu - 0.5) * OVERWORLD_W_M
        wz = (fv - 0.5) * OVERWORLD_H_M
        if any(math.hypot(wx - float(p["world_x"]), wz - float(p["world_z"])) < 65.0 for p in picked):
            continue
        top_alt = max(byte_to_altitude_m(sample_grid_bilinear(height_b, w, h, fu, fv)), 95.0)
        bot_alt = max(top_alt - 130.0, 2.0)
        picked.append(
            {
                "id": f"waterfall_{len(picked) + 1:02d}",
                "u": round(fu, 4),
                "v": round(fv, 4),
                "world_x": round(wx, 2),
                "world_z": round(wz, 2),
                "top_y": round(top_alt * VISUAL_HEIGHT_SCALE, 2),
                "bottom_y": round(bot_alt * VISUAL_HEIGHT_SCALE, 2),
                "drop_height_m": round((top_alt - bot_alt) * VISUAL_HEIGHT_SCALE, 2),
                "facing_yaw_deg": fyaw,
            }
        )

    return picked


# ---------------------------------------------------------------------------
# Main Extraction Pipeline
# ---------------------------------------------------------------------------
def resolve_input_path(explicit: Optional[str], candidates: List[str], label: str) -> str:
    if explicit:
        if os.path.isfile(explicit):
            return explicit
        raise FileNotFoundError(f"Explicit {label} not found: {explicit}")
    for c in candidates:
        if os.path.isfile(c):
            return c
    raise FileNotFoundError(f"Could not find {label} in any of: {candidates}")


def run_extraction(
    elev_path: str,
    sat_path: Optional[str],
    project_root: str,
    debug_preview: Optional[str] = None,
) -> None:
    print(f"[SA-07] Loading Elevation Map: {elev_path}")
    elev_work = load_cropped_rgb(elev_path, WORK_W, WORK_H)
    sat_out: Optional[bytes] = None
    if sat_path and os.path.isfile(sat_path):
        print(f"[SA-07] Loading Satellite Map: {sat_path}")
        sat_out = load_cropped_rgb(sat_path, OUT_W, OUT_H)

    n_work = WORK_W * WORK_H
    raw_water = bytearray(n_work)
    overlay_mask = bytearray(n_work)

    # Precompute text-assist mask at 500x600
    text_assist = bytearray(n_work)
    for u0, v0, u1, v1 in TEXT_ASSIST_BOXES:
        x0 = max(0, int(u0 * WORK_W))
        x1 = min(WORK_W, int(math.ceil(u1 * WORK_W)))
        y0 = max(0, int(v0 * WORK_H))
        y1 = min(WORK_H, int(math.ceil(v1 * WORK_H)))
        for y in range(y0, y1):
            row = y * WORK_W
            for x in range(x0, x1):
                text_assist[row + x] = 1

    # Step 1: Detect water & cartographic overlays at 500x600
    for y in range(WORK_H):
        v = (y + 0.5) / WORK_H
        row = y * WORK_W
        for x in range(WORK_W):
            u = (x + 0.5) / WORK_W
            idx = row + x
            o = idx * 3
            r, g, b = elev_work[o], elev_work[o + 1], elev_work[o + 2]

            # Strict top ocean band (above island north cape y_src=445 -> v < 0.090)
            if v < 0.088:
                raw_water[idx] = 1
                continue

            if is_overlay_artifact(r, g, b, u, v, bool(text_assist[idx])):
                overlay_mask[idx] = 1
                continue

            if is_water_color(r, g, b):
                raw_water[idx] = 1

    # Dilate text/icon overlay mask slightly (2px) so dark drop shadows vanish cleanly
    overlay_dilated = dilate_mask(overlay_mask, WORK_W, WORK_H, 2)

    # Step 2: Edge-connected Ocean vs. Inland Rivers separation
    # Morphological opening (erode 3px -> border flood fill -> dilate 3px clipped to raw_water)
    # pinches off thin rivers at their mouths so ocean NEVER floods inland along rivers!
    water_core = erode_mask(raw_water, WORK_W, WORK_H, 3, border_val=1)
    ocean_core = edge_flood_fill(water_core, WORK_W, WORK_H)
    ocean_expanded = dilate_mask(ocean_core, WORK_W, WORK_H, 4)

    ocean_work = bytearray(n_work)
    river_work = bytearray(n_work)
    for i in range(n_work):
        if ocean_core[i] or (ocean_expanded[i] and raw_water[i]):
            ocean_work[i] = 1
        elif raw_water[i]:
            river_work[i] = 1

    # Clean up tiny isolated 1-14 px water specks on land; keep real rivers
    river_work = remove_small_components(river_work, WORK_W, WORK_H, min_size=14)
    # Keep ONLY the single main Isla A1 landmass (eliminates ALL floating text/icon/foam blobs over the ocean!)
    land_work = bytearray(1 - o for o in ocean_work)
    land_work = remove_small_components(land_work, WORK_W, WORK_H, min_size=12000)
    ocean_work = bytearray(1 - l for l in land_work)

    # Remove any false river detections right inside Ciudad Central or text boxes over ocean
    for y in range(WORK_H):
        v = (y + 0.5) / WORK_H
        row = y * WORK_W
        for x in range(WORK_W):
            u = (x + 0.5) / WORK_W
            idx = row + x
            if ocean_work[idx]:
                river_work[idx] = 0
                continue
            dx_km = (u - 0.50) * ISLA_WIDTH_KM
            dz_km = (v - 0.50) * ISLA_HEIGHT_KM
            if math.hypot(dx_km, dz_km) <= 0.72:
                river_work[idx] = 0
            # Do not mistake blue house icon near NE tip for a river
            if u > 0.58 and v < 0.16:
                river_work[idx] = 0

    # Step 3: Classify land elevation bytes at 500x600
    raw_height_work = [0.0] * n_work
    invalid_work = bytearray(n_work)
    grey_candidates: List[Tuple[int, float]] = []

    for i in range(n_work):
        if ocean_work[i]:
            raw_height_work[i] = 10.0
            continue
        if overlay_dilated[i] or river_work[i]:
            invalid_work[i] = 1
            continue
        o = i * 3
        hb, is_grey = classify_land_pixel(elev_work[o], elev_work[o + 1], elev_work[o + 2])
        if hb < 0.0:
            invalid_work[i] = 1
        elif is_grey:
            # Resolve in pass 2 using local mountain context!
            invalid_work[i] = 1
            grey_candidates.append((i, hb))
        else:
            raw_height_work[i] = hb

    # Pass 2: Resolve low-saturation grey pixels!
    # Check 15x15 neighborhood (step 3) of valid colored terrain: if median >= 158 (high mountain),
    # this grey pixel is a genuine >1500m pale grey-white / basalt peak! Otherwise it's a contour/grid line.
    for idx, peak_b in grey_candidates:
        x = idx % WORK_W
        y = idx // WORK_W
        nbrs: List[float] = []
        for dy in range(-12, 13, 3):
            ny = y + dy
            if ny < 0 or ny >= WORK_H:
                continue
            nrow = ny * WORK_W
            for dx in range(-12, 13, 3):
                nx = x + dx
                if 0 <= nx < WORK_W:
                    n = nrow + nx
                    if not invalid_work[n] and not ocean_work[n]:
                        nbrs.append(raw_height_work[n])
        if nbrs:
            nbrs.sort()
            # Use 75th percentile of neighborhood to confirm we sit on a high alpine ridge
            p75 = nbrs[int(len(nbrs) * 0.75)]
            if p75 >= 162.0:
                raw_height_work[idx] = peak_b
                invalid_work[idx] = 0

    # Step 4: Inpaint all masked overlays, text, icons, gridlines & riverbeds from surrounding terrain!
    print("[SA-07] Inpainting overlays, labels, icons & riverbeds...")
    inpaint_masked_float(raw_height_work, invalid_work, ocean_work, WORK_W, WORK_H)

    # Step 5: Downsample cleanly 2x2 from 500x600 -> exact 250x300
    n_out = OUT_W * OUT_H
    ocean_out = bytearray(n_out)
    rivers_out = [0.0] * n_out
    height_out = [0.0] * n_out

    for y in range(OUT_H):
        wy = y * 2
        for x in range(OUT_W):
            wx = x * 2
            idx_out = y * OUT_W + x
            o_cnt = 0
            r_cnt = 0
            land_vals: List[float] = []
            for dy in (0, 1):
                wrow = (wy + dy) * WORK_W
                for dx in (0, 1):
                    wi = wrow + wx + dx
                    if ocean_work[wi]:
                        o_cnt += 1
                    else:
                        land_vals.append(raw_height_work[wi])
                    if river_work[wi]:
                        r_cnt += 1
            if o_cnt >= 3:
                ocean_out[idx_out] = 1
                height_out[idx_out] = 10.0
            else:
                ocean_out[idx_out] = 0
                height_out[idx_out] = sum(land_vals) / max(len(land_vals), 1)
            rivers_out[idx_out] = min(1.0, r_cnt / 2.0)

    # Compute distance from coastline for smooth ocean depth shelf [0..28]
    land_seed = bytearray(1 - o for o in ocean_out)
    dist_to_land = distance_from_mask(land_seed, OUT_W, OUT_H, max_dist=36)
    ocean_seed = bytearray(ocean_out)
    dist_to_ocean = distance_from_mask(ocean_seed, OUT_W, OUT_H, max_dist=36)

    for i in range(n_out):
        if ocean_out[i]:
            d = dist_to_land[i]
            # Coastal shelf: d=1 -> 28, d=2 -> 25, smooth decay down to 2 in deep ocean
            shelf = 28.0 * math.exp(-max(d - 1, 0) * 0.14)
            height_out[i] = clamp(shelf, 2.0, 28.0)

    # Step 6: Smooth land heights (eliminates hillshade/contour noise while keeping ridges crisp!)
    height_out = smooth_land_grid(height_out, ocean_out, OUT_W, OUT_H, passes=2)

    # Boost alpine peaks on Cordillera Norte & Cordillera Oriental gently so real >1500m summits pop!
    for y in range(OUT_H):
        row = y * OUT_W
        for x in range(OUT_W):
            idx = row + x
            if ocean_out[idx]:
                continue
            hb = height_out[idx]
            if hb > 180.0:
                # Subtle alpine ridge sharpening for dramatic >1500m summits
                extra = smoothstep(180.0, 232.0, hb) * 14.0
                height_out[idx] = clamp(hb + extra, 32.0, 255.0)
            # Gentle coastal slope right along beach edge (d_ocean == 1)
            if dist_to_ocean[idx] == 1 and hb > 52.0:
                height_out[idx] = 36.0 + (hb - 36.0) * 0.65

    # Step 7: Flatten Ciudad Central plateau (r=100m, ~65m) + level pads for all landmarks
    flatten_landmark_pads(height_out, ocean_out, OUT_W, OUT_H)

    # Step 8: Grade continuous walkable roads & mountain passes!
    print("[SA-07] Grading walkable road network & mountain passes...")
    road_mask = apply_roads_and_passes(height_out, ocean_out, OUT_W, OUT_H)

    # Re-pin landmark pads gently so settlements, ports, teleports & arrival clearing are level!
    flatten_landmark_pads(height_out, ocean_out, OUT_W, OUT_H)

    # Re-pin Ciudad Central interior plateau after road blending so city floor stays 100% flat!
    city_b = altitude_m_to_byte(CITY_PLATEAU_ALT_M)
    for y in range(OUT_H):
        wz = ((y + 0.5) / OUT_H - 0.5) * OVERWORLD_H_M
        row = y * OUT_W
        for x in range(OUT_W):
            wx = ((x + 0.5) / OUT_W - 0.5) * OVERWORLD_W_M
            if math.hypot(wx, wz) <= 108.0:
                height_out[row + x] = city_b
                ocean_out[row + x] = 0
                rivers_out[row + x] = 0.0

    # Step 9: Carve gentle river troughs into heightmap (avoiding roads -> natural bridges/fords)
    for i in range(n_out):
        rv = rivers_out[i]
        if rv > 0.15 and not ocean_out[i]:
            # Bridges/fords stay dry when crossing roads
            carve_scale = 1.0 - smoothstep(0.25, 0.70, road_mask[i])
            if carve_scale > 0.05:
                alt = byte_to_altitude_m(height_out[i])
                carved = max(alt - 16.0 * rv * carve_scale, 4.0)
                height_out[i] = altitude_m_to_byte(carved)

    # Refresh coastal ocean distance after road/pad refinements
    ocean_seed = bytearray(ocean_out)
    dist_to_ocean = distance_from_mask(ocean_seed, OUT_W, OUT_H, max_dist=36)

    # Step 10: Build Biome Splatmap (250x300 RGBA: R=rock/cliff, G=grass/plains, B=sand/beach, A=road)
    print("[SA-07] Generating biome splatmap & river mask...")
    splat_rgba = bytearray(n_out * 4)
    dx_m = OVERWORLD_W_M / OUT_W  # 4.0 m
    dz_m = OVERWORLD_H_M / OUT_H  # 4.0 m

    for y in range(OUT_H):
        row = y * OUT_W
        for x in range(OUT_W):
            idx = row + x
            alt = byte_to_altitude_m(height_out[idx])
            road = clamp(road_mask[idx], 0.0, 1.0)

            if ocean_out[idx]:
                # Seafloor is sandy near shore, rocky deeper down
                r_w, g_w, b_w = 0.15, 0.0, 0.85
                road = 0.0
            else:
                # Compute local visual slope
                xl = max(0, x - 1)
                xr = min(OUT_W - 1, x + 1)
                yu = max(0, y - 1)
                yd = min(OUT_H - 1, y + 1)
                gx = (byte_to_altitude_m(height_out[row + xr]) - byte_to_altitude_m(height_out[row + xl])) / (2.0 * dx_m)
                gz = (byte_to_altitude_m(height_out[yd * OUT_W + x]) - byte_to_altitude_m(height_out[yu * OUT_W + x])) / (2.0 * dz_m)
                vis_slope = math.hypot(gx, gz) * VISUAL_HEIGHT_SCALE

                # Check satellite map for warm sandy beaches along coast
                sat_sand_bonus = 0.0
                if sat_out is not None:
                    so = idx * 3
                    sr, sg, sb = sat_out[so], sat_out[so + 1], sat_out[so + 2]
                    if sr > 135 and sg > 120 and sb < sr - 10 and (sr - sb) < 55:
                        sat_sand_bonus = 0.35

                # Sand/beach weight: crisp golden coastal beaches + riverbanks (like HD-2D Ref #2!)
                coast_prox = 1.0 - smoothstep(0.8, 6.2, float(dist_to_ocean[idx]))
                low_alt_mask = 1.0 - smoothstep(28.0, 95.0, alt)
                gentle_beach = 1.0 - smoothstep(0.32, 0.70, vis_slope)
                b_w = clamp(
                    coast_prox * low_alt_mask * (0.45 + 0.55 * gentle_beach) * (1.05 + sat_sand_bonus)
                    + rivers_out[idx] * 0.35,
                    0.0,
                    1.0,
                )

                # Rock/cliff weight: steep slopes + high mountain altitudes (>350m)
                slope_rock = smoothstep(0.28, 0.68, vis_slope)
                alt_rock = smoothstep(300.0, 880.0, alt)
                r_w = clamp(max(slope_rock, alt_rock * 0.94), 0.0, 1.0)

                # Grass/plains weight: fills remaining lush lowland/valley/hill greenery
                g_w = clamp(1.0 - max(r_w * 0.92, b_w * 0.92), 0.0, 1.0)
                if alt > 1150.0:
                    g_w *= 1.0 - smoothstep(1150.0, 1450.0, alt)

                # Normalize R+G+B = 1.0 (keep RGB clean even where A=road=0!)
                s_rgb = r_w + g_w + b_w
                if s_rgb < 1e-4:
                    r_w, g_w, b_w = 0.0, 1.0, 0.0
                else:
                    r_w /= s_rgb
                    g_w /= s_rgb
                    b_w /= s_rgb

            o4 = idx * 4
            splat_rgba[o4] = int(round(clamp(r_w, 0.0, 1.0) * 255.0))
            splat_rgba[o4 + 1] = int(round(clamp(g_w, 0.0, 1.0) * 255.0))
            splat_rgba[o4 + 2] = int(round(clamp(b_w, 0.0, 1.0) * 255.0))
            splat_rgba[o4 + 3] = int(round(clamp(road, 0.0, 1.0) * 255.0))

    # Step 11: Detect waterfalls & compile canonical a1_landmarks.json
    waterfalls = detect_waterfalls(height_out, rivers_out, ocean_out, OUT_W, OUT_H)

    landmarks_out: Dict[str, Dict[str, object]] = {}
    for lm in LANDMARK_DEFS:
        lid = str(lm["id"])
        u = float(lm["u"])
        v = float(lm["v"])
        x_km = u * ISLA_WIDTH_KM
        z_km = v * ISLA_HEIGHT_KM
        world_x = (u - 0.5) * OVERWORLD_W_M
        world_z = (v - 0.5) * OVERWORLD_H_M
        hb = sample_grid_bilinear(height_out, OUT_W, OUT_H, u, v)
        alt_m = byte_to_altitude_m(hb)
        world_y = max(alt_m, 0.0) * VISUAL_HEIGHT_SCALE

        entry: Dict[str, object] = {
            "id": lid,
            "name": lm["name"],
            "type": lm["type"],
            "u": round(u, 4),
            "v": round(v, 4),
            "x_km": round(x_km, 3),
            "z_km": round(z_km, 3),
            "world_x": round(world_x, 2),
            "world_z": round(world_z, 2),
            "altitude_m": round(alt_m, 1),
            "world_y": round(world_y, 2),
        }
        for opt_k in ("target_scene", "target_spawn", "discovered_by_default", "radius_m", "facing_deg"):
            if opt_k in lm:
                entry[opt_k] = lm[opt_k]
        if "ridge_points" in lm:
            rpts = []
            for ru, rv in lm["ridge_points"]:  # type: ignore[union-attr]
                rhb = sample_grid_bilinear(height_out, OUT_W, OUT_H, ru, rv)
                ralt = byte_to_altitude_m(rhb)
                rpts.append(
                    {
                        "u": round(ru, 4),
                        "v": round(rv, 4),
                        "x_km": round(ru * ISLA_WIDTH_KM, 3),
                        "z_km": round(rv * ISLA_HEIGHT_KM, 3),
                        "world_x": round((ru - 0.5) * OVERWORLD_W_M, 2),
                        "world_z": round((rv - 0.5) * OVERWORLD_H_M, 2),
                        "altitude_m": round(ralt, 1),
                    }
                )
            entry["ridge_points"] = rpts
        landmarks_out[lid] = entry

    roads_json: Dict[str, List[Dict[str, float]]] = {}
    for rname, pts in ROAD_POLYLINES.items():
        roads_json[rname] = [
            {
                "u": round(u, 4),
                "v": round(v, 4),
                "world_x": round((u - 0.5) * OVERWORLD_W_M, 2),
                "world_z": round((v - 0.5) * OVERWORLD_H_M, 2),
            }
            for u, v in pts
        ]

    payload = {
        "meta": {
            "width_km": ISLA_WIDTH_KM,
            "height_km": ISLA_HEIGHT_KM,
            "city_diameter_km": CITY_DIAMETER_KM,
            "city_radius_km": CITY_RADIUS_KM,
            "world_scale_factor": WORLD_SCALE_FACTOR,
            "overworld_width_m": OVERWORLD_W_M,
            "overworld_height_m": OVERWORLD_H_M,
            "city_wall_radius_m": CITY_RADIUS_M,
            "max_real_altitude_m": MAX_REAL_ALTITUDE_M,
            "visual_height_scale": VISUAL_HEIGHT_SCALE,
            "heightmap_size": [OUT_W, OUT_H],
            "height_bands": [{"byte": b, "altitude_m": a} for b, a in HEIGHT_BANDS],
            "source_crop_1500x2000": [CROP_X0, CROP_Y0, CROP_X0 + CROP_W, CROP_Y0 + CROP_H],
            "source_crop_norm": {
                "u0": round(CROP_X0 / SRC_W, 5),
                "v0": round(CROP_Y0 / SRC_H, 5),
                "u1": round((CROP_X0 + CROP_W) / SRC_W, 5),
                "v1": round((CROP_Y0 + CROP_H) / SRC_H, 5),
            },
        },
        "landmarks": landmarks_out,
        "waterfalls": waterfalls,
        "roads": roads_json,
    }

    # Step 12: Write output files!
    out_hm = os.path.join(project_root, "assets", "world_a1", "a1_heightmap.png")
    out_sp = os.path.join(project_root, "assets", "world_a1", "a1_biome_splatmap.png")
    out_rv = os.path.join(project_root, "assets", "world_a1", "a1_rivers_mask.png")
    out_lm = os.path.join(project_root, "data", "world_a1", "a1_landmarks.json")

    hm_bytes = [int(round(clamp(v, 0.0, 255.0))) for v in height_out]
    rv_bytes = [int(round(clamp(v, 0.0, 1.0) * 255.0)) for v in rivers_out]

    write_png_gray(out_hm, OUT_W, OUT_H, hm_bytes)
    write_png_rgba(out_sp, OUT_W, OUT_H, bytes(splat_rgba))
    write_png_gray(out_rv, OUT_W, OUT_H, rv_bytes)

    os.makedirs(os.path.dirname(out_lm), exist_ok=True)
    with open(out_lm, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2, ensure_ascii=False)
        f.write("\n")

    # Summary stats
    land_alts = [byte_to_altitude_m(height_out[i]) for i in range(n_out) if not ocean_out[i]]
    river_px = sum(1 for v in rv_bytes if v >= 96)
    road_px = sum(1 for v in road_mask if v >= 0.35)
    print(f"[SA-07] Wrote {out_hm} ({OUT_W}x{OUT_H})")
    print(f"[SA-07] Wrote {out_sp} ({OUT_W}x{OUT_H} RGBA)")
    print(f"[SA-07] Wrote {out_rv} ({OUT_W}x{OUT_H}, river_px={river_px})")
    print(f"[SA-07] Wrote {out_lm} ({len(landmarks_out)} landmarks, {len(waterfalls)} waterfalls)")
    print(
        f"[SA-07] Land coverage: {len(land_alts)*100.0/n_out:.1f}% | "
        f"Min/Mean/Max land alt: {min(land_alts):.1f}m / {sum(land_alts)/len(land_alts):.1f}m / {max(land_alts):.1f}m | "
        f"Road px: {road_px}"
    )
    for lid in (
        "ciudad_central", "arrival_clearing", "puerto_noroeste", "civ_noroeste",
        "tp_noroeste", "casa_ser_misterioso", "puerto_este", "civ_este",
        "tp_este", "puerto_sur", "civ_sur", "tp_sur", "cordillera_norte", "cordillera_oriental",
    ):
        d = landmarks_out[lid]
        print(
            f"  - {lid:20s}: uv=({d['u']:.3f},{d['v']:.3f}) "
            f"km=({d['x_km']:.2f},{d['z_km']:.2f}) "
            f"world=({d['world_x']:+6.1f},{d['world_z']:+6.1f}) alt={d['altitude_m']:6.1f}m"
        )

    # Optional visual diagnostic strip (source | heightmap | splatmap+roads | rivers+landmarks)
    if debug_preview:
        _write_debug_strip(debug_preview, elev_path, hm_bytes, splat_rgba, rv_bytes, road_mask, landmarks_out, waterfalls)


def _write_debug_strip(
    preview_path: str,
    elev_path: str,
    hm_bytes: List[int],
    splat_rgba: bytearray,
    rv_bytes: List[int],
    road_mask: List[float],
    landmarks_out: Dict[str, Dict[str, object]],
    waterfalls: List[Dict[str, object]],
) -> None:
    src_small = load_cropped_rgb(elev_path, OUT_W, OUT_H)
    panel_w = OUT_W
    total_w = panel_w * 4
    strip = bytearray(total_w * OUT_H * 3)

    def put_px(panel: int, x: int, y: int, r: int, g: int, b: int) -> None:
        if 0 <= x < panel_w and 0 <= y < OUT_H:
            o = (y * total_w + panel * panel_w + x) * 3
            strip[o] = r
            strip[o + 1] = g
            strip[o + 2] = b

    for y in range(OUT_H):
        for x in range(OUT_W):
            idx = y * OUT_W + x
            # Panel 0: cropped elevation map
            so = idx * 3
            put_px(0, x, y, src_small[so], src_small[so + 1], src_small[so + 2])
            # Panel 1: heightmap grayscale (with cyan sea level highlight)
            hv = hm_bytes[idx]
            if hv <= 30:
                put_px(1, x, y, 0, int(hv * 2.5), int(55 + hv * 3.5))
            else:
                put_px(1, x, y, hv, hv, hv)
            # Panel 2: biome splatmap (R=rock, G=grass, B=sand) + yellow roads overlay
            o4 = idx * 4
            rm = road_mask[idx]
            pr = int(clamp(splat_rgba[o4] * (1.0 - rm) + 245 * rm, 0, 255))
            pg = int(clamp(splat_rgba[o4 + 1] * (1.0 - rm) + 225 * rm, 0, 255))
            pb = int(clamp(splat_rgba[o4 + 2] * (1.0 - rm) + 120 * rm, 0, 255))
            put_px(2, x, y, pr, pg, pb)
            # Panel 3: shaded relief + blue rivers + yellow roads + landmark pins
            base = hv if hv > 30 else 28
            rv = rv_bytes[idx] / 255.0
            r3 = int(clamp(base * (1.0 - rv) * (1.0 - rm * 0.6) + 240 * rm * 0.6, 0, 255))
            g3 = int(clamp(base * (1.0 - rv) + 165 * rv + 200 * rm * 0.4, 0, 255))
            b3 = int(clamp(base * (1.0 - rv) + 255 * rv, 0, 255))
            put_px(3, x, y, r3, g3, b3)

    # Plot landmarks on panel 3
    for lid, d in landmarks_out.items():
        lx = int(round(float(d["u"]) * (OUT_W - 1)))
        ly = int(round(float(d["v"]) * (OUT_H - 1)))
        col = (255, 60, 60)
        if d["type"] == "teleport":
            col = (255, 80, 255)
        elif d["type"] == "port":
            col = (80, 240, 255)
        elif d["type"] == "civilization":
            col = (80, 255, 110)
        elif d["type"] == "city":
            col = (255, 220, 40)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if dx * dx + dy * dy <= 5:
                    put_px(3, lx + dx, ly + dy, *col)

    # Plot waterfalls as bright white-cyan crosses on panel 3
    for wf in waterfalls:
        wx = int(round(float(wf["u"]) * (OUT_W - 1)))
        wy = int(round(float(wf["v"]) * (OUT_H - 1)))
        for d in range(-2, 3):
            put_px(3, wx + d, wy, 255, 255, 255)
            put_px(3, wx, wy + d, 255, 255, 255)

    write_png_rgb(preview_path, total_w, OUT_H, bytes(strip))
    print(f"[SA-07] Wrote diagnostic preview: {preview_path}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Extract Isla A1 heightmap, biome splatmap, rivers & landmarks.")
    parser.add_argument("--elevation", default=None, help="Path to 1500x2000 Isla A1 Elevation Map")
    parser.add_argument("--satellite", default=None, help="Path to 1500x2000 Isla A1 Satellite Map")
    parser.add_argument("--project-root", default=os.getcwd(), help="NEX Godot project root")
    parser.add_argument("--debug-preview", default=None, help="Optional path to save a 4-panel visual diagnostic PNG")
    args = parser.parse_args()

    root = os.path.abspath(args.project_root)
    elev_path = resolve_input_path(
        args.elevation,
        [
            os.path.join(root, ".tmp_refs", "a1_elevation_map.jpg"),
            "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded/media_1798121810032_0b081e99.jpg",
        ],
        "Isla A1 Elevation Map",
    )
    sat_candidates = [
        os.path.join(root, ".tmp_refs", "a1_satellite_map.jpg"),
        os.path.join(root, "assets", "world_a1", "isla_a1_map_ui.png"),
        "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded/media_1798121810048_4a50645d.jpg",
    ]
    sat_path: Optional[str] = None
    if args.satellite and os.path.isfile(args.satellite):
        sat_path = args.satellite
    else:
        for sc in sat_candidates:
            if os.path.isfile(sc):
                sat_path = sc
                break

    run_extraction(elev_path, sat_path, root, args.debug_preview)
    return 0


if __name__ == "__main__":
    sys.exit(main())
