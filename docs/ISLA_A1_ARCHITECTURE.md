# NEX — Isla A1 (2.5D HD-2D) & Great Update Technical Architecture Contract

> **Phase 0 Master Specification** — Shared contract across all 12 parallel subagents (`SA-01` through `SA-12`). Every script, scene, shader, JSON, and tool MUST conform strictly to these constants, interfaces, and exclusive file-ownership boundaries.

---

## 1. Engine, Display & Pixel-Art Standards

* **Engine:** Godot `4.7.2.stable` (Forward+, **strictly typed GDScript only**, ZERO C#/.NET/Mono).
* **Viewport:** `1920 × 1080` native (`stretch/mode = "canvas_items"`, `stretch/aspect = "keep"`, ZERO `window_width_override`/`height_override`).
* **2D Pixel Art:** `default_texture_filter = 0` (`Nearest`), `.import` enforced to `compress/mode=0` (`Lossless`) & `mipmaps/generate=false`.
* **3D / 2.5D Unified Texel Density (ZERO Mixels):**
  * **`TEXELS_PER_METER = 20.0`** logical pixel-art texels per 1.0 Godot 3D meter.
  * **Chibi Character Sprites (Isla A1 ONLY):** Stored as `48 × 64 px` frames (`24 × 32` logical 16-bit texels × `2×2` px block). On `AnimatedSprite3D`, **`pixel_size = 0.025`** (`48 × 0.025 = 1.20 m` wide, `64 × 0.025 = 1.60 m` cell height → `20.0 logical texels/m`), `texture_filter = TEXTURE_FILTER_NEAREST`, `billboard = BILLBOARD_FIXED_Y`, `alpha_cut = ALPHA_CUT_DISCARD`, `shaded = true`.
  * **3D World Seamless Pixel-Art Textures (`assets/textures_a1/`):** Stored as `64 × 64 px` logical pixel-art tiles (`Filter = Nearest`, `Lossless`, no mipmaps). In `shaders/world_3d/terrain_pixel_triplanar.gdshader` and building shaders, **`WORLD_UV_SCALE = 20.0 / 64.0 = 0.3125`** (1 tile = `3.2 m × 3.2 m` = **exact `20.0` texels/m** matching chibi sprites 1:1!).
  * **2.5D Props & NPCs Billboards:** `pixel_size = 0.025` for `2×2`-block sprites (or `0.05` for `1×1`-logical sprites) so every tree, lamp, fountain, stall, and NPC shares **`20.0` logical texels/m**.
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
| `WORLD_SCALE_FACTOR` | `0.16` | `1.0 real km = 160.0 Godot 3D meters` (configurable `@export`) |
| `OVERWORLD_SIZE_M` | `1000.0 × 1200.0 m` | `x ∈ [-500.0, +500.0]` (W→E), `z ∈ [-600.0, +600.0]` (N→S) |
| `CITY_WALL_RADIUS_OVERWORLD_M` | `100.0 m` | Exact `Ø = 200.0 m` in overworld (`1000:1200:200 = 5:6:1`) |
| `CHUNK_GRID` | `5 × 6` (`30` chunks) | Each terrain chunk = `200.0 × 200.0 m` |
| `MAX_REAL_ALTITUDE_M` | `1650.0 m` | Peaks `>1500 m` (`Cordillera Norte` & `Cordillera Oriental`) |
| `VISUAL_HEIGHT_SCALE` | `0.055` | `1650 m real → ~90.75 m` dramatic stepped HD-2D vertical relief |

### Canonical Coordinate Conversion Formulas
```gdscript
# World 3D (x, z) <-> Normalized Map UV (u, v in [0, 1]) <-> Real Kilometers
u = (world_x + 500.0) / 1000.0       # 0 = West (0.00 km), 1 = East (6.25 km)
v = (world_z + 600.0) / 1200.0       # 0 = North (0.00 km), 1 = South (7.50 km)
x_km = u * 6.25
z_km = v * 7.50
real_altitude_m = height_norm * 1650.0  # (<0m ocean -> negative)
```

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
