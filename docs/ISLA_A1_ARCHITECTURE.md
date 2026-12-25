# NEX — Isla A1 (2.5D HD-2D) & Great Update Technical Architecture Contract

> **Phase 0 Master Specification** — Shared contract across all 12 parallel subagents (`SA-01` through `SA-12`). Every script, scene, shader, JSON, and tool MUST conform strictly to these constants, interfaces, and exclusive file-ownership boundaries.

---

## 1. Engine, Display & Pixel-Art Standards

* **Engine:** Godot `4.7.2.stable` (Forward+, **strictly typed GDScript only**, ZERO C#/.NET/Mono).
* **Viewport:** `1920 × 1080` native (`stretch/mode = "canvas_items"`, `stretch/aspect = "keep"`, ZERO `window_width_override`/`height_override`).
* **2D Pixel Art:** `default_texture_filter = 0` (`Nearest`), `.import` enforced to `compress/mode=0` (`Lossless`) & `mipmaps/generate=false`.
* **3D / 2.5D Unified Texel Density (ZERO Mixels — Overhaul Standard):**
  * **`TEXELS_PER_METER = 16.0`** logical pixel-art texels per 1.0 Godot 3D meter (exact power-of-two binary grid!).
  * **Chibi Character Sprites (Isla A1 ONLY):** Stored as `48 × 64 px` frames (`24 × 32` logical 16-bit texels × `2×2` px block), with **8-frame fluid walk cycles** (`walk_sheet.png` = `384 × 256 px`). On `AnimatedSprite3D`, **`pixel_size = 0.03125`** (`56 px` body = exact **`1.75 m`** physical hero height, `64 × 0.03125 = 2.00 m` cell height → **`16.0 logical texels/m`**), `texture_filter = TEXTURE_FILTER_NEAREST`, `billboard = BILLBOARD_FIXED_Y`, `alpha_cut = ALPHA_CUT_DISCARD`, `shaded = true`.
  * **3D World Seamless Pixel-Art Textures (`assets/textures_a1/`):** 20 seamless `64 × 64 px` pixel-art tiles (`Filter = Nearest`, `Lossless`, no mipmaps, `detect_3d/compress_to = 0`) including organic jagged rock strata (`cliff_rock.png`, `high_mountain_rock.png`, ZERO bricks) and `riverbed_pebbles.png`. In `terrain_pixel_triplanar.gdshader`, `water_pixel_25d.gdshader`, `city_ground_pixel_25d.gdshader`, and building materials, **`WORLD_UV_SCALE = 16.0 / 64.0 = 0.25`** (1 tile = `4.0 m × 4.0 m` = exact **`16.0` texels/m**).
  * **2.5D Props & NPCs Billboards:** `pixel_size = 0.03125` for `2×2`-block sprites (or `0.0625` for `1×1`-logical sprites) so every tree, lamp, fountain, stall, obelisk, and NPC shares **`16.0` logical texels/m**.
* **Strict Separation Rule (Móstoles vs. Isla A1):**
  * **Móstoles (`scenes/prologue/*.tscn`):** Keeps `Player` (`CharacterBody2D`) with original `assets/sprites/characters/marcos/` and `hector/` (fixing ONLY transparent interior holes in Héctor).
  * **Isla A1 (`scenes/world_a1/*.tscn`):** Uses `Player25D` (`CharacterBody3D` + `AnimatedSprite3D`) with chibi sprites in `assets/sprites/characters_a1/marcos/` and `hector/`.

---

## 2. Isla A1 Exact Coordinates, Proportions & Elevation Model

Exact source maps:
- Elevation map: `/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded/media_1798121810032_0b081e99.jpg` (`1500×2000`)
- Satellite map: `/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded/media_1798121810048_4a50645d.jpg` (`1500×2000`)

| Constant | Value | Meaning |
| :--- | :--- | :--- |
| `ISLA_A1_WIDTH_KM` | `6.25` | Exact real-world E–W width (km) |
| `ISLA_A1_HEIGHT_KM` | `7.50` | Exact real-world N–S height (km) (ratio `5 : 6`) |
| `CIUDAD_CENTRAL_DIAMETER_KM` | `1.25` | Exact circular city wall diameter (`1/5` width, `1/6` height) |
| `CIUDAD_CENTRAL_RADIUS_KM` | `0.625` | Exact circular city wall radius |
| `WORLD_SCALE_FACTOR` | `1.0` | **Real 1:1 Scale**: `1.0 real km = 1000.0 Godot 3D meters` |
| `OVERWORLD_SIZE_M` | `6250.0 × 7500.0 m` | `x ∈ [-3125.0, +3125.0]` (W→E), `z ∈ [-3750.0, +3750.0]` (N→S) |
| `CITY_WALL_RADIUS_OVERWORLD_M` | `625.0 m` | Exact **`Ø = 1250.0 m`** (`1,25 km`) in BOTH Overworld & `Ciudad Central` |
| `CHUNK_GRID` | `10 × 12` (`120` chunks) | Dual LOD per chunk (`subdiv = 18` up to `1850 m`, `7` for `1700–7400 m`) |
| `MAX_REAL_ALTITUDE_M` | `1650.0 m` | Peaks `>1500 m` (`Cordillera Norte` & `Cordillera Oriental`) |
| `VISUAL_HEIGHT_SCALE` | `0.38` (+ `0.90` soft knee `>600 m`) | `1650 m real → ~587.1 m` balanced alpine relief with carved rivers (`-3.4 m` bed / `-0.9 m` surface) |
| `PLAYER_SPEED_M_S` | `2.6` walk / `6.4` sprint | Realistic 1:1 traversal speed (`~10–15 min` full E–W island sprint); Debug Menu `[O]` supports `0.5×..15×` + Fly/NoClip |
| `FEET_ALIGNMENT` | `IDLE_OFFSET_Y = 28.5`, `WALK_OFFSET_Y = 30.5` | Opaque shoe soles flush at `+1.56 cm` above `y = 0.0` cobbles; non-negative stride bob; `ContactShadow` at `y = +0.008 m` |
| `HORIZON_FOG_DOF` | `DoF = 0` (`Desactivada` default), `FOG_MODE_DEPTH` | Razor-sharp near/mid ground, Minecraft-style crisp distance fade (`begin = 380 m`, `end = 3600 m` overworld; `260–2100 m` city) |
| `MAP_3D_SHADER` | `unshaded` pixel-art (`250×300` nearest) | World-space 4-band hillshade, exact splat RGBA (`R=rock, G=grass, B=sand, A=road`), `glow_enabled = false`, 4 golden gate markers (`N/S/E/O`) |

### Canonical Coordinate Conversion Formulas
```gdscript
# World 3D (x, z) <-> Normalized Map UV (u, v in [0, 1]) <-> Real Kilometers
u = (world_x + 3125.0) / 6250.0      # 0 = West (0.00 km), 1 = East (6.25 km)
v = (world_z + 3750.0) / 7500.0      # 0 = North (0.00 km), 1 = South (7.50 km)
x_km = u * 6.25
z_km = v * 7.50
real_altitude_m = height_norm * 1650.0  # (<0m ocean -> negative)
```

---

## 2.5. Permanent Unified UI Design Contract (`NexPanel` & `nex_ui_theme.tres`)

> **MANDATORY PERMANENT RULE:** Every HUD, menu, modal, banner, prompt, and overlay in `NEX` MUST inherit the visual language of `ObjectiveCard` and `IslaA1Minimap` via `res://src/ui/nex_panel.gd` (`NexPanel`) and `res://src/ui/nex_ui_theme.tres`.

* **Palette:** Slate-navy body (`#131c28`–`#1b2736`), dark obsidian outer line (`#090c12`), double steel bevel (`#2e4054`), riveted copper/bronze L-brackets (`#6b3e1a` / `#c2813d` / `#f4c66e`), pulsing top-right cyan gem (`#64e6ff`), gold titles (`#f2c95e`), crisp white text (`#f1f5fa`).
* **Borders:** Strictly **straight pixel-art edges (`corner_radius = 0`)** via 9-patch textures (`nex_panel_frame.png` `96×96` full; `nex_panel_compact.png` `48×48` micro-HUDs; `nex_button_{normal,hover,pressed,disabled}.png`). **NEVER** use translucent rounded cyan glass `StyleBoxFlat` panels!
* **Non-Overlap 1920×1080 Safe Zones (guaranteed `>= 48 px` clearance):**
  * Top-Left `ObjectiveCard`: `x ∈ [28..648], y ∈ [24..176]` (`BASE_ANCHOR_POS = (28, 24)`, never shifts negative X).
  * Top-Center `ZoneBanner` / `WaypointCompassBadge`: `x ∈ [740..1180], y ∈ [20..168]` (`92 px` left gap, `526 px` right gap).
  * Top-Right `FpsOverlay`: `x ∈ [1706..1900], y ∈ [20..60]`.
  * Bottom-Left Telemetry: `x ∈ [24..390]`; Bottom-Center Controls Bar: `x ∈ [580..1340]`; Bottom-Right `IslaA1Minimap`: `x ∈ [1660..1896]` (toggled live via `SaveManager` `show_minimap`).

### Canonical Landmarks (`data/world_a1/a1_landmarks.json`)
All normalized `(u, v)` coordinates measured directly on the `6.25 × 7.50 km` island bounding box:
* `ciudad_central` / `tp_central` (`El Núcleo`): `u = 0.500, v = 0.500` (`3.12 km, 3.75 km`, `world = (0, 0)`)
* `puerto_noroeste`: `u = 0.225, v = 0.145` (`1.41 km, 1.09 km`)
* `civ_noroeste`: `u = 0.315, v = 0.135` (`1.97 km, 1.01 km`)
* `tp_noroeste`: `u = 0.345, v = 0.105` (`2.16 km, 0.79 km`)
* `casa_ser_misterioso`: `u = 0.620, v = 0.085` (`3.88 km, 0.64 km`)
* `puerto_este`: `u = 0.880, v = 0.435` (`5.50 km, 3.26 km`)
* `civ_este`: `u = 0.815, v = 0.390` (`5.09 km, 2.93 km`)
* `tp_este`: `u = 0.805, v = 0.425` (`5.03 km, 3.19 km`)
* `puerto_sur`: `u = 0.320, v = 0.945` (`2.00 km, 7.09 km`)
* `civ_sur`: `u = 0.310, v = 0.875` (`1.94 km, 6.56 km`)
* `tp_sur`: `u = 0.425, v = 0.910` (`2.66 km, 6.83 km`)
* `cordillera_norte`: ridge arc from `(0.22, 0.25)` through `(0.44, 0.20)` to `(0.56, 0.15)`
* `cordillera_oriental`: N–S mountain chain from `(0.74, 0.46)` through `(0.73, 0.68)` to `(0.65, 0.84)`

---

## 3. Public Autoload & Scene Interfaces

### 3.1. `SaveManager` (`res://src/autoload/save_manager.gd`)
* Slot path: `const SAVE_SLOT_PATH: String = "user://save_slot_0.json"`
* Settings path: `const SETTINGS_PATH: String = "user://settings.cfg"`
* Public API:
  * `has_save() -> bool`
  * `save_game(extra_meta: Dictionary = {}) -> bool`
  * `load_game() -> Dictionary` (populates `GameState` + `ObjectiveManager` and returns payload with `scene_path`, `spawn_id`, `player_pos_2d`, `player_pos_3d`)
  * `delete_save() -> void`
  * `save_settings(cfg: Dictionary) -> void`
  * `load_settings() -> Dictionary` (keys: `master_volume`, `sfx_volume`, `music_volume`, `fullscreen`, `dof_mode` [`0=Desactivada, 1=Sutil, 2=Activada`], `volumetric_fog`, `text_speed` [`"normal"|"fast"`], `show_fps`)
  * `apply_settings(cfg: Dictionary) -> void`
  * Signal: `settings_changed(cfg: Dictionary)`

### 3.2. `ObjectiveManager` (`res://src/autoload/objective_manager.gd`)
* Data file: `res://data/quests/objectives.json`
* Public API:
  * Signal: `objective_changed(data: Dictionary)`
  * `get_active_objective() -> Dictionary`: returns `{ "id": String, "title": String, "task": String, "current": int, "total": int, "completed": bool }` (if `total <= 0`, counter `[X/Y]` is hidden; supports `{course}` & `{player_name}` formatting).
  * `sync_from_game_state() -> void`
  * `advance_subtask(objective_id: String, step_key: String) -> void`
  * `is_step_done(step_key: String) -> bool`
  * `serialize() -> Dictionary` / `deserialize(data: Dictionary) -> void`
  * `reset() -> void`

### 3.3. `SceneManager` (`res://src/autoload/scene_manager.gd`)
* Adds `TransitionStyle.TELEPORT_CYAN` (radial electric cyan warp).
* Supports 2D ↔ 3D scene transitions seamlessly:
  * `var pending_position_3d: Vector3 = Vector3.ZERO`
  * `var use_pending_position_3d: bool = false`
  * `change_scene_3d(scene_path: String, spawn_id: String = "default", pos_3d: Vector3 = Vector3.ZERO, use_pos: bool = false, style: int = TransitionStyle.FADE, facing: String = "down") -> void`

### 3.4. `Player25D` (`res://src/player_3d/player_25d.gd` & `.tscn`)
* `class_name Player25D extends CharacterBody3D`
* Group `"player_25d"`, collision layer 2, mask 1 (world).
* Public API: `controls_locked: bool`, `set_facing_direction(dir: String)`, `refresh_character()`, `trigger_attack()`, `get_current_surface() -> String`, `set_camera_cinematic(active: bool)`.
* Emits: `interactable_changed(target: Node)`, `attack_performed(weapon_type: String)`.

### 3.5. `Interactable3D` (`res://src/world_a1/interactable_3d.gd`)
* `class_name Interactable3D extends Area3D` (layer 4, detected by `Player25D`).
* `@export var prompt_label: String = "Hablar"`
* `@export var enabled: bool = true`
* Signal: `interacted(player: Node)`

### 3.6. Reference Image Path Map (13 Uploaded Images)
| # | File Path (`/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded/...`) | Purpose |
| :---: | :--- | :--- |
| 1 | `media_1798121810059_d11a24e1.jpg` | New Title Screen (`NEX` golden + blue gem + cliff + circular city + menu) |
| 2 | `media_1798121809929_ffbe9fcb.jpg` | New `ObjectiveCard` (`✦ OBJETIVO ✦`, copper corners, cyan gem, `[1/3]`) |
| 3 | `media_1798121810088_a2740b37.jpg` | Window Lookout View (2 cranes construction site + soccer pitch) |
| 4 | `media_1798121809975_ccc7ea19.jpg` | Chibi `Héctor` 4×4 walk sheet (`24×32`) |
| 5 | `media_1798121809951_14f35b42.jpg` | Chibi `Héctor` design sheet (bat + cyan arc attack, idle/ready) |
| 6 | `media_1798121809985_23f1f222.jpg` | Chibi `Marcos` 4×4 walk sheet (`24×32`, back sword + cyan chest gem) |
| 7 | `media_1798121809963_37538488.jpg` | Chibi `Marcos` design sheet (sword + cyan arc attack, idle/ready) |
| 8 | `media_1798121809712_0456e240.webp` | 2.5D Ref #1 (angled 3D floor + standing pixel-art sprites/shadows) |
| 9 | `media_1798121809754_3339fa4a.jpg` | 2.5D Ref #2 (stepped cliffs, waterfalls, foam, vibrant flora) |
| 10 | `media_1798121809908_2c827c41.jpg` | 2.5D Ref #3 (HD-2D directional sun shadows, motes, grass, DoF) |
| 11 | `media_1798121810014_35814a6b.jpg` | Ciudad Central initial concept (to be vastly improved without 3 redundant inns) |
| 12 | `media_1798121810032_0b081e99.jpg` | Isla A1 Elevation Map (`6,25 × 7,5 km`, `Ø 1,25 km`) |
| 13 | `media_1798121810048_4a50645d.jpg` | Isla A1 Conceptual Satellite Map (`6,25 × 7,5 km`) |

---

## 4. Exclusive File Ownership Matrix (Zero Merge Conflicts)

* **Lead Orchestrator (Phase 2 Integration):** `project.godot`, `src/autoload/game_state.gd`, `src/autoload/scene_manager.gd`, `src/autoload/dialogue_manager.gd`, `src/autoload/audio_manager.gd`, `src/core/prologue_room.gd`, `docs/MASTER CONTEXT.md`, `docs/nano_banana_prompts.md`.
* **SA-01 (Title & Menu):** `scenes/title/*`, `src/autoload/save_manager.gd`, `src/ui/options_menu.*`, `src/ui/credits_panel.*`, `src/ui/fps_overlay.*`.
* **SA-02 (ObjectiveCard & Window Lookout):** `src/autoload/objective_manager.gd`, `data/quests/objectives.json`, `src/ui/objective_card.*`, `scenes/prologue/window_lookout.*`.
* **SA-03 (Prologue Bugfixes — Héctor Holes & Store/Prologue Collisions):** `tools/audit_sprite_holes.py`, `tools/fix_hector_holes.gd`, `scenes/prologue/game_store_interior.tscn`, collision/Y-sort tweaks in `scenes/prologue/*.tscn`.
* **SA-04 (Narrative & Dialogue Polish):** `data/dialogue/prologue.json`, `data/dialogue/spectral_creation.json`, `data/dialogue/classroom.json`, `data/dialogue/route_npcs.json`, `data/dialogue/alley_npcs.json`, `data/dialogue/game_store.json`, `data/dialogue/isla_a1_story.json`, `data/dialogue/isla_a1_npcs.json`.
* **SA-05 (Cutscenes ×100 & A1 Arrival):** `src/cutscenes/nex_absorption_cutscene.gd`, `src/cutscenes/isla_a1_arrival_cutscene.gd`, `scenes/prologue/building_exterior.gd`, `scenes/prologue/bedroom.gd`.
* **SA-06 (Chibi Sprites & `Player25D`):** `tools/extract_chibi_a1.gd`, `assets/sprites/characters_a1/*`, `src/player_3d/*`.
* **SA-07 (Isla A1 Topography & 3D Terrain):** `tools/extract_a1_heightmap.py`, `data/world_a1/*`, `assets/world_a1/*`, `src/world_a1/isla_a1_terrain.gd`, `src/world_a1/isla_a1_overworld.gd`, `scenes/world_a1/isla_a1_overworld.tscn`.
* **SA-08 (Ciudad Central Urban Redesign):** `docs/ciudad_central_plan.md`, `src/world_a1/ciudad_central_builder.gd`, `src/world_a1/ciudad_central_a1.gd`, `scenes/world_a1/ciudad_central_a1.tscn`.
* **SA-09 (HD-2D Shaders & Pixel-Art 3D Textures):** `tools/generate_a1_textures.gd`, `assets/textures_a1/*`, `shaders/world_3d/*`, `src/world_a1/hd2d_environment.gd`.
* **SA-10 (Ports, Civilizations, Teleports & Mysterious House):** `src/world_a1/interactable_3d.gd`, `src/world_a1/teleport_obelisk.gd`, `src/world_a1/a1_landmarks_builder.gd`.
* **SA-11 (A1 NPCs, Map/Minimap & Audio Helpers):** `tools/extract_a1_npcs_props.gd`, `assets/sprites/npcs_a1/*`, `assets/sprites/props_a1/*`, `src/world_a1/npc_25d.gd`, `src/ui/isla_a1_map.*`, `src/ui/isla_a1_minimap.*`.
* **SA-12 (Automated QA & Verification):** `tools/audit_texel_density.py`, `tools/verify_project.gd`.
