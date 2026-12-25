class_name IslaA1Minimap
extends CanvasLayer

## Compact 1080p bottom-right HD-2D circular/framed minimap for Isla A1.
## Matches ObjectiveCard's slate-blue + copper corners + pulsing cyan gem aesthetic.
## Renders a nearest-neighbor zoomed slice of res://assets/world_a1/isla_a1_map_ui.png
## centered on the player's live 3D position in BOTH Isla A1 Overworld and Ciudad Central,
## with live directional player arrow, nearby teleport/landmark blips, current Spanish zone,
## real altitude in meters, and clickable [M] Mapa pill.

const MAP_UI_TEXTURE_PATH: String = "res://assets/world_a1/isla_a1_map_ui.png"
const LANDMARKS_JSON_PATH: String = "res://data/world_a1/a1_landmarks.json"
const PATH_CYAN_GEM: String = "res://assets/sprites/ui/objective_cyan_gem.png"
const PATH_GEM_GLOW: String = "res://assets/sprites/ui/objective_gem_glow.png"

const ISLA_WIDTH_KM: float = 6.25
const ISLA_HEIGHT_KM: float = 7.50
const OVERWORLD_WIDTH_M: float = 6250.0
const OVERWORLD_HEIGHT_M: float = 7500.0
const CITY_WALL_RADIUS_OVERWORLD_M: float = 625.0
const CITY_INTERIOR_WALL_RADIUS_M: float = 625.0
const CITY_BASE_ALTITUDE_M: float = 65.0
const VISUAL_HEIGHT_SCALE: float = 0.38

const DEFAULT_CROP_U0: float = 0.12
const DEFAULT_CROP_V0: float = 0.16
const DEFAULT_CROP_U1: float = 0.88
const DEFAULT_CROP_V1: float = 0.844

const SAMPLE_PX_OVERWORLD: float = 310.0
const SAMPLE_PX_CITY: float = 224.0
const TELEPORT_IDS: Array[String] = ["tp_central", "tp_noroeste", "tp_este", "tp_sur"]

const DEFAULT_LANDMARKS: Array[Dictionary] = [
	{"id": "ciudad_central", "kind": "city", "u": 0.500, "v": 0.500, "color": Color(0.95, 0.78, 0.34)},
	{"id": "tp_central", "kind": "teleport", "u": 0.500, "v": 0.500, "color": Color(0.28, 0.95, 1.0)},
	{"id": "tp_noroeste", "kind": "teleport", "u": 0.342, "v": 0.158, "color": Color(0.28, 0.95, 1.0)},
	{"id": "tp_este", "kind": "teleport", "u": 0.822, "v": 0.438, "color": Color(0.28, 0.95, 1.0)},
	{"id": "tp_sur", "kind": "teleport", "u": 0.418, "v": 0.922, "color": Color(0.28, 0.95, 1.0)},
	{"id": "puerto_noroeste", "kind": "port", "u": 0.232, "v": 0.192, "color": Color(0.45, 0.78, 1.0)},
	{"id": "puerto_este", "kind": "port", "u": 0.888, "v": 0.440, "color": Color(0.45, 0.78, 1.0)},
	{"id": "puerto_sur", "kind": "port", "u": 0.335, "v": 0.940, "color": Color(0.45, 0.78, 1.0)},
	{"id": "civ_noroeste", "kind": "civ", "u": 0.318, "v": 0.200, "color": Color(0.44, 0.92, 0.52)},
	{"id": "civ_este", "kind": "civ", "u": 0.854, "v": 0.412, "color": Color(0.44, 0.92, 0.52)},
	{"id": "civ_sur", "kind": "civ", "u": 0.312, "v": 0.880, "color": Color(0.44, 0.92, 0.52)},
	{"id": "casa_ser_misterioso", "kind": "mystery", "u": 0.608, "v": 0.152, "color": Color(0.48, 0.88, 1.0)},
]

@export var is_city_interior_override: int = -1  # -1 = auto-detect, 0 = overworld, 1 = ciudad_central

@onready var _dock: Control = $HudRoot/DockContainer
@onready var _frame_panel: PanelContainer = $HudRoot/DockContainer/FramePanel
@onready var _copper_corners: Control = $HudRoot/DockContainer/CopperCornersOverlay
@onready var _map_draw: Control = $HudRoot/DockContainer/FramePanel/Margin/VBox/RadarHolder/RadarBox/CircularClip/MapDraw
@onready var _bezel_overlay: Control = $HudRoot/DockContainer/FramePanel/Margin/VBox/RadarHolder/RadarBox/BezelOverlay
@onready var _radar_click_btn: Button = $HudRoot/DockContainer/FramePanel/Margin/VBox/RadarHolder/RadarBox/MapClickButton
@onready var _zone_label: Label = $HudRoot/DockContainer/FramePanel/Margin/VBox/ZoneLabel
@onready var _altitude_label: Label = $HudRoot/DockContainer/FramePanel/Margin/VBox/TelemetryRow/AltitudeLabel
@onready var _coords_label: Label = $HudRoot/DockContainer/FramePanel/Margin/VBox/TelemetryRow/CoordsLabel
@onready var _gem_glow: TextureRect = $HudRoot/DockContainer/GemGlow
@onready var _corner_gem: TextureRect = $HudRoot/DockContainer/CornerGem
@onready var _hint_pill_btn: Button = $HudRoot/DockContainer/HintPillButton

var _map_texture: Texture2D = null
var _player_ref: Node3D = null
var _landmarks: Array[Dictionary] = []
var _crop_u0: float = DEFAULT_CROP_U0
var _crop_v0: float = DEFAULT_CROP_V0
var _crop_u1: float = DEFAULT_CROP_U1
var _crop_v1: float = DEFAULT_CROP_V1

var _player_u: float = 0.500
var _player_v: float = 0.500
var _smooth_u: float = 0.500
var _smooth_v: float = 0.500
var _has_synced_pos: bool = false
var _player_altitude_m: float = CITY_BASE_ALTITUDE_M
var _zone_name: String = "Isla A1 — Pradera Central"
var _heading_rad: float = -PI * 0.5  # Facing North by default
var _in_city_cached: bool = false

var _hud_visible: bool = true
var _setting_show_minimap: bool = true
var _suppressed_by_modal: bool = false
var _manual_position_override: bool = false
var _anim_time: float = 0.0
var _label_refresh_accum: float = 0.0
var _vis_tween: Tween = null


func _ready() -> void:
	layer = 38
	if not is_in_group("a1_minimap"):
		add_to_group("a1_minimap")

	_load_map_texture()
	_load_landmarks()
	_ensure_ui_textures()
	_setup_typography()

	if _frame_panel != null:
		_frame_panel.resized.connect(_sync_frame_overlays)
	if _copper_corners != null:
		_copper_corners.draw.connect(_on_copper_corners_draw)
	if _map_draw != null:
		_map_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_map_draw.draw.connect(_on_map_draw)
	if _bezel_overlay != null:
		_bezel_overlay.draw.connect(_on_bezel_overlay_draw)
	if _radar_click_btn != null:
		_radar_click_btn.pressed.connect(_on_open_full_map_pressed)
	if _hint_pill_btn != null:
		_hint_pill_btn.pressed.connect(_on_open_full_map_pressed)
	if _gem_glow != null:
		_gem_glow.pivot_offset = _gem_glow.size * 0.5
	if _corner_gem != null:
		_corner_gem.pivot_offset = _corner_gem.size * 0.5

	call_deferred("_sync_frame_overlays")
	_bind_minimap_setting()
	_sample_live_player(true)
	_refresh_labels()
	set_process(true)


func _bind_minimap_setting() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	if sm.has_method("get_settings"):
		var cfg: Variant = sm.call("get_settings")
		if cfg is Dictionary:
			_setting_show_minimap = bool((cfg as Dictionary).get("show_minimap", true))
	if sm.has_signal("settings_changed"):
		var cb: Callable = Callable(self, "_on_settings_changed")
		if not sm.is_connected("settings_changed", cb):
			sm.connect("settings_changed", cb)
	_apply_effective_visibility()


func _on_settings_changed(cfg: Dictionary) -> void:
	_setting_show_minimap = bool(cfg.get("show_minimap", true))
	_apply_effective_visibility()


func _apply_effective_visibility() -> void:
	var eff: bool = _hud_visible and _setting_show_minimap and not _suppressed_by_modal
	visible = eff
	if _dock != null:
		_dock.modulate.a = 1.0 if eff else 0.0


func _sync_frame_overlays() -> void:
	if _frame_panel == null:
		return
	var fsz: Vector2 = _frame_panel.size
	if fsz.x <= 1.0 or fsz.y <= 1.0:
		return
	if _copper_corners != null:
		_copper_corners.size = fsz
		_copper_corners.queue_redraw()
	if _hint_pill_btn != null:
		_hint_pill_btn.position = Vector2((fsz.x - _hint_pill_btn.size.x) * 0.5, fsz.y + 6.0)
	if _corner_gem != null:
		var gem_pos: Vector2 = Vector2(fsz.x - 24.0, -4.0)
		_corner_gem.position = gem_pos
		if _gem_glow != null:
			_gem_glow.position = gem_pos + (_corner_gem.size - _gem_glow.size) * 0.5


func _exit_tree() -> void:
	set_process(false)
	if _vis_tween != null and _vis_tween.is_valid():
		_vis_tween.kill()
	_vis_tween = null


func set_player_node(player: Node3D) -> void:
	_player_ref = player
	_manual_position_override = false
	_sample_live_player(true)
	_refresh_labels()
	_queue_redraw_all()


func set_is_city_interior(inside_city: bool) -> void:
	is_city_interior_override = 1 if inside_city else 0
	if not _manual_position_override:
		_sample_live_player(true)
	_refresh_labels()
	_queue_redraw_all()


func update_player_position(world_pos: Vector3, heading_rad: float = NAN) -> void:
	var in_city: bool = _detect_is_city_interior()
	_in_city_cached = in_city
	_manual_position_override = true
	_apply_world_position(world_pos, in_city, true)
	if not is_nan(heading_rad):
		_heading_rad = heading_rad
	_refresh_labels()
	_queue_redraw_all()


func set_hud_visible(vis: bool, instant: bool = false) -> void:
	_hud_visible = vis
	if _dock == null:
		visible = vis
		return
	if _vis_tween != null and _vis_tween.is_valid():
		_vis_tween.kill()

	var effective_vis: bool = _hud_visible and _setting_show_minimap and not _suppressed_by_modal
	if instant:
		visible = effective_vis
		_dock.modulate.a = 1.0 if effective_vis else 0.0
		return

	if effective_vis:
		visible = true
		_vis_tween = create_tween()
		_vis_tween.tween_property(_dock, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_vis_tween = create_tween()
		_vis_tween.tween_property(_dock, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_vis_tween.tween_callback(func() -> void:
			if not (_hud_visible and _setting_show_minimap and not _suppressed_by_modal):
				visible = false
		)


func is_hud_visible() -> bool:
	return _hud_visible


func get_minimap_state() -> Dictionary:
	return {
		"u": _player_u,
		"v": _player_v,
		"x_km": _player_u * ISLA_WIDTH_KM,
		"z_km": _player_v * ISLA_HEIGHT_KM,
		"altitude_m": _player_altitude_m,
		"zone": _zone_name,
		"in_city": _in_city_cached,
		"heading_rad": _heading_rad,
		"hud_visible": _hud_visible,
	}


func _process(delta: float) -> void:
	_anim_time += delta
	_sync_modal_suppression()
	if not visible:
		return

	if not _manual_position_override:
		_sample_live_player(false)
	var follow_t: float = clampf(delta * 12.0, 0.0, 1.0)
	_smooth_u = lerpf(_smooth_u, _player_u, follow_t)
	_smooth_v = lerpf(_smooth_v, _player_v, follow_t)

	_label_refresh_accum += delta
	if _label_refresh_accum >= 0.14:
		_label_refresh_accum = 0.0
		_refresh_labels()

	_animate_corner_gem()
	_queue_redraw_all()


func _sync_modal_suppression() -> void:
	var should_suppress: bool = false
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.get("is_active")):
		should_suppress = true
	if not should_suppress:
		var tree: SceneTree = get_tree()
		if tree != null:
			var map_node: Node = tree.get_first_node_in_group("isla_a1_map")
			if map_node != null:
				if map_node.has_method("is_open") and bool(map_node.call("is_open")):
					should_suppress = true
				elif bool(map_node.get("_is_open")):
					should_suppress = true

	if should_suppress != _suppressed_by_modal:
		_suppressed_by_modal = should_suppress
		var effective_vis: bool = _hud_visible and _setting_show_minimap and not _suppressed_by_modal
		if _dock != null:
			if _vis_tween != null and _vis_tween.is_valid():
				_vis_tween.kill()
			if effective_vis:
				visible = true
				_dock.modulate.a = 1.0
			else:
				visible = false
				_dock.modulate.a = 0.0
		else:
			visible = effective_vis


func _animate_corner_gem() -> void:
	var breath: float = 0.5 + 0.5 * sin(_anim_time * 2.6)
	if _gem_glow != null:
		_gem_glow.modulate.a = lerpf(0.40, 0.84, breath)
		var s: float = lerpf(0.92, 1.08, breath)
		_gem_glow.scale = Vector2(s, s)
	if _corner_gem != null:
		_corner_gem.self_modulate = Color.WHITE.lerp(Color(1.16, 1.24, 1.30, 1.0), breath)


func _on_open_full_map_pressed() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var map_node: Node = tree.get_first_node_in_group("isla_a1_map")
	if map_node == null and tree.current_scene != null:
		map_node = tree.current_scene.find_child("IslaA1Map", true, false)
	if map_node != null and map_node.has_method("toggle_map"):
		map_node.call("toggle_map")


func _load_map_texture() -> void:
	if ResourceLoader.exists(MAP_UI_TEXTURE_PATH):
		var res: Resource = ResourceLoader.load(MAP_UI_TEXTURE_PATH)
		if res is Texture2D:
			_map_texture = res as Texture2D
			return
	var abs_p: String = ProjectSettings.globalize_path(MAP_UI_TEXTURE_PATH)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			_map_texture = ImageTexture.create_from_image(img)


func _ensure_ui_textures() -> void:
	if _corner_gem != null and _corner_gem.texture == null:
		_corner_gem.texture = _load_texture_safe(PATH_CYAN_GEM)
	if _gem_glow != null and _gem_glow.texture == null:
		_gem_glow.texture = _load_texture_safe(PATH_GEM_GLOW)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _setup_typography() -> void:
	if _zone_label != null:
		var base_f: Font = _zone_label.get_theme_font("font")
		if base_f != null:
			var fv: FontVariation = FontVariation.new()
			fv.base_font = base_f
			fv.variation_embolden = 0.34
			_zone_label.add_theme_font_override("font", fv)
	if _altitude_label != null:
		var base_a: Font = _altitude_label.get_theme_font("font")
		if base_a != null:
			var fva: FontVariation = FontVariation.new()
			fva.base_font = base_a
			fva.variation_embolden = 0.28
			_altitude_label.add_theme_font_override("font", fva)


func _load_landmarks() -> void:
	_landmarks.clear()
	for entry in DEFAULT_LANDMARKS:
		_landmarks.append(entry.duplicate(true))

	if not FileAccess.file_exists(LANDMARKS_JSON_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(LANDMARKS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed as Dictionary
	var meta_var: Variant = root_dict.get("meta", {})
	if meta_var is Dictionary:
		var crop_var: Variant = (meta_var as Dictionary).get("source_crop_norm", {})
		if crop_var is Dictionary:
			var crop: Dictionary = crop_var as Dictionary
			_crop_u0 = float(crop.get("u0", DEFAULT_CROP_U0))
			_crop_v0 = float(crop.get("v0", DEFAULT_CROP_V0))
			_crop_u1 = float(crop.get("u1", DEFAULT_CROP_U1))
			_crop_v1 = float(crop.get("v1", DEFAULT_CROP_V1))

	var lm_var: Variant = root_dict.get("landmarks", {})
	if not (lm_var is Dictionary):
		return
	var lm_dict: Dictionary = lm_var as Dictionary
	for i in range(_landmarks.size()):
		var item: Dictionary = _landmarks[i]
		var lm_id: String = str(item["id"])
		if lm_dict.has(lm_id) and lm_dict[lm_id] is Dictionary:
			var src_lm: Dictionary = lm_dict[lm_id] as Dictionary
			item["u"] = float(src_lm.get("u", item["u"]))
			item["v"] = float(src_lm.get("v", item["v"]))


func _sample_live_player(snap_immediately: bool) -> void:
	var in_city: bool = _detect_is_city_interior()
	_in_city_cached = in_city
	var player: Node3D = _resolve_player()
	var has_pos: bool = false
	var pos: Vector3 = Vector3.ZERO

	if player != null:
		pos = player.global_position
		has_pos = true
		_update_heading_from_player(player)
	else:
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null:
			var gs_pos: Variant = gs.get("current_position_3d")
			if gs_pos is Vector3 and (gs_pos as Vector3) != Vector3.ZERO:
				pos = gs_pos as Vector3
				has_pos = true

	if has_pos:
		_apply_world_position(pos, in_city, snap_immediately or not _has_synced_pos)
	else:
		_player_u = 0.500
		_player_v = 0.500
		_player_altitude_m = CITY_BASE_ALTITUDE_M
		_zone_name = "Ciudad Central" if in_city else "Isla A1 — Pradera Central"
		if snap_immediately or not _has_synced_pos:
			_smooth_u = _player_u
			_smooth_v = _player_v
			_has_synced_pos = true


func _apply_world_position(p: Vector3, in_city: bool, snap: bool) -> void:
	if in_city:
		var ow_x: float = clampf((p.x / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
		var ow_z: float = clampf((p.z / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
		_player_u = clampf((ow_x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
		_player_v = clampf((ow_z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
		_player_altitude_m = CITY_BASE_ALTITUDE_M + (p.y / VISUAL_HEIGHT_SCALE)
		_zone_name = _classify_city_zone(p)
	else:
		_player_u = clampf((p.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
		_player_v = clampf((p.z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
		_player_altitude_m = _sample_overworld_altitude(p)
		_zone_name = _classify_overworld_zone(_player_u, _player_v, p)

	if snap:
		_smooth_u = _player_u
		_smooth_v = _player_v
		_has_synced_pos = true


func _update_heading_from_player(player: Node3D) -> void:
	var target_angle: float = _heading_rad
	var has_vel: bool = false
	if player is CharacterBody3D:
		var vel: Vector3 = (player as CharacterBody3D).velocity
		var flat: Vector2 = Vector2(vel.x, vel.z)
		if flat.length_squared() > 0.20:
			target_angle = atan2(flat.y, flat.x)
			has_vel = true

	if not has_vel:
		var fdir_var: Variant = player.get("_facing_dir")
		if fdir_var is String:
			match str(fdir_var):
				"up":
					target_angle = -PI * 0.5
				"down":
					target_angle = PI * 0.5
				"right":
					target_angle = 0.0
				"left":
					target_angle = PI

	_heading_rad = lerp_angle(_heading_rad, target_angle, 0.22)


func _refresh_labels() -> void:
	if _zone_label != null:
		_zone_label.text = _zone_name
	if _altitude_label != null:
		_altitude_label.text = "%d m" % int(round(_player_altitude_m))
	if _coords_label != null:
		var x_km: String = ("%.2f" % (_player_u * ISLA_WIDTH_KM)).replace(".", ",")
		var z_km: String = ("%.2f" % (_player_v * ISLA_HEIGHT_KM)).replace(".", ",")
		_coords_label.text = "%s · %s km" % [x_km, z_km]


func _queue_redraw_all() -> void:
	if _map_draw != null:
		_map_draw.queue_redraw()
	if _bezel_overlay != null:
		_bezel_overlay.queue_redraw()


func _on_map_draw() -> void:
	if _map_draw == null:
		return
	var sz: Vector2 = _map_draw.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center: Vector2 = sz * 0.5
	var radius: float = minf(sz.x, sz.y) * 0.5
	var sample_px: float = SAMPLE_PX_CITY if _in_city_cached else SAMPLE_PX_OVERWORLD
	var px_to_ui: float = sz.x / sample_px

	# 1. Draw zoomed nearest-neighbor slice of isla_a1_map_ui.png centered on player
	if _map_texture != null:
		var tex_sz: Vector2 = _map_texture.get_size()
		var player_tex_px: Vector2 = _island_uv_to_tex_px(_smooth_u, _smooth_v, tex_sz)
		var half_sample: float = sample_px * 0.5
		var desired_src: Rect2 = Rect2(
			player_tex_px.x - half_sample,
			player_tex_px.y - half_sample,
			sample_px,
			sample_px
		)
		var tex_bounds: Rect2 = Rect2(Vector2.ZERO, tex_sz)
		var clipped_src: Rect2 = desired_src.intersection(tex_bounds)
		if clipped_src.size.x > 1.0 and clipped_src.size.y > 1.0:
			var dst_pos: Vector2 = (clipped_src.position - desired_src.position) * px_to_ui
			var dst_size: Vector2 = clipped_src.size * px_to_ui
			_map_draw.draw_texture_rect_region(
				_map_texture,
				Rect2(dst_pos, dst_size),
				clipped_src,
				Color(0.96, 0.98, 1.0, 1.0)
			)

		# 2. Subtle tactical vignette & cyan-slate radar range rings
		_map_draw.draw_arc(center, radius * 0.48, 0.0, TAU, 36, Color(0.40, 0.88, 1.0, 0.14), 1.0, true)
		_map_draw.draw_arc(center, radius * 0.88, 0.0, TAU, 48, Color(0.75, 0.58, 0.32, 0.18), 1.0, true)

		# 3. Nearby landmark & teleport blips
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.8)
		for item in _landmarks:
			var lm_id: String = str(item["id"])
			var kind: String = str(item["kind"])
			var lm_px: Vector2 = _island_uv_to_tex_px(float(item["u"]), float(item["v"]), tex_sz)
			var delta_ui: Vector2 = (lm_px - player_tex_px) * px_to_ui
			var blip_pos: Vector2 = center + delta_ui

			if kind == "city":
				# Subtle golden circular ring marking Ciudad Central's Ø 1.25 km curtain wall + 4 cardinal gates (N/S/E/O)
				var city_r_px: float = ((CITY_WALL_RADIUS_OVERWORLD_M / OVERWORLD_WIDTH_M) * (_crop_u1 - _crop_u0) * tex_sz.x) * px_to_ui
				if delta_ui.length() < radius + city_r_px + 6.0:
					_map_draw.draw_arc(blip_pos, city_r_px, 0.0, TAU, 40, Color(0.95, 0.78, 0.34, 0.56), 1.6, true)
					for gate_dir in [Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 0.0), Vector2(-1.0, 0.0)]:
						var gp: Vector2 = blip_pos + gate_dir * city_r_px
						if gp.distance_to(center) <= radius - 3.5:
							_map_draw.draw_rect(Rect2(gp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.05, 0.07, 0.12, 0.96), true)
							_map_draw.draw_rect(Rect2(gp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(1.0, 0.86, 0.36, 1.0), true)
				continue

			if delta_ui.length() > radius - 7.0:
				continue

			if kind == "teleport":
				var unlocked: bool = _is_teleport_unlocked(lm_id)
				if unlocked:
					_map_draw.draw_circle(blip_pos, 7.2 + pulse * 1.6, Color(0.22, 0.90, 1.0, 0.24))
					_draw_diamond(_map_draw, blip_pos, 5.4, Color(0.04, 0.09, 0.16, 0.95))
					_draw_diamond(_map_draw, blip_pos, 3.8, Color(0.32, 0.96, 1.0, 1.0))
					_draw_diamond(_map_draw, blip_pos, 1.6, Color(0.95, 1.0, 1.0, 1.0))
				else:
					_draw_diamond(_map_draw, blip_pos, 4.8, Color(0.06, 0.08, 0.12, 0.92))
					_draw_diamond(_map_draw, blip_pos, 3.2, Color(0.56, 0.60, 0.68, 0.88))
			else:
				var col: Color = item["color"] as Color
				_map_draw.draw_circle(blip_pos, 4.4, Color(0.04, 0.06, 0.11, 0.88))
				_map_draw.draw_circle(blip_pos, 2.8, col)

		# 3b. Custom map waypoint diamond (if placed in 3D Map)
		var gs_wp: Node = get_node_or_null("/root/GameState")
		if gs_wp != null and bool(gs_wp.get("has_custom_waypoint")):
			var wp_v: Variant = gs_wp.get("custom_waypoint_world")
			if wp_v is Vector2:
				var wp_w: Vector2 = wp_v as Vector2
				var wp_u: float = clampf((wp_w.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
				var wp_vv: float = clampf((wp_w.y + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
				var wp_px: Vector2 = _island_uv_to_tex_px(wp_u, wp_vv, tex_sz)
				var wp_delta: Vector2 = (wp_px - player_tex_px) * px_to_ui
				if wp_delta.length() <= radius - 6.0:
					var wp_pos: Vector2 = center + wp_delta
					_draw_diamond(_map_draw, wp_pos, 6.0, Color(0.04, 0.07, 0.11, 0.95))
					_draw_diamond(_map_draw, wp_pos, 4.2, Color(0.98, 0.84, 0.32, 1.0))
					_draw_diamond(_map_draw, wp_pos, 1.8, Color(0.35, 0.96, 1.0, 1.0))

	# 4. Crisp live golden player arrow & aura at exact center
	var p_pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.4)
	_map_draw.draw_circle(center, 9.5 + p_pulse * 2.0, Color(1.0, 0.84, 0.28, 0.24))
	_draw_player_arrow(_map_draw, center, _heading_rad)


func _on_bezel_overlay_draw() -> void:
	if _bezel_overlay == null:
		return
	var sz: Vector2 = _bezel_overlay.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = (minf(sz.x, sz.y) * 0.5) - 6.0

	# Layered dark-steel + warm copper circular bezel matching ObjectiveCard palette
	_bezel_overlay.draw_arc(center, r_inner + 3.0, 0.0, TAU, 64, Color(0.05, 0.08, 0.13, 0.96), 4.0, true)
	_bezel_overlay.draw_arc(center, r_inner + 0.8, 0.0, TAU, 64, Color(0.76, 0.54, 0.28, 0.95), 2.4, true)
	_bezel_overlay.draw_arc(center, r_inner - 1.2, 0.0, TAU, 64, Color(0.32, 0.86, 1.0, 0.36), 1.2, true)

	# Subtle cardinal tick notches on E / S / O
	for deg in [0.0, 90.0, 180.0]:
		var a: float = deg_to_rad(deg)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		_bezel_overlay.draw_line(
			center + dir * (r_inner - 4.0),
			center + dir * (r_inner + 2.5),
			Color(0.86, 0.68, 0.38, 0.85),
			2.0,
			true
		)

	# Off-edge directional compass chevron toward nearest teleport/Ciudad Central
	_draw_offscreen_compass_pip(center, r_inner - 1.0)

	# Crisp North "N" medallion badge at 12 o'clock
	var n_center: Vector2 = center + Vector2(0.0, -r_inner)
	_bezel_overlay.draw_circle(n_center, 9.5, Color(0.08, 0.11, 0.18, 0.98))
	_bezel_overlay.draw_arc(n_center, 9.5, 0.0, TAU, 24, Color(0.86, 0.66, 0.32, 0.98), 1.6, true)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var tw: float = font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_bezel_overlay.draw_string(
			font,
			n_center + Vector2(-tw * 0.5, 4.5),
			"N",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.98, 0.84, 0.42, 1.0)
		)


func _draw_offscreen_compass_pip(center: Vector2, rim_r: float) -> void:
	if _map_texture == null or _in_city_cached:
		return
	var tex_sz: Vector2 = _map_texture.get_size()
	var player_tex_px: Vector2 = _island_uv_to_tex_px(_smooth_u, _smooth_v, tex_sz)
	var sample_px: float = SAMPLE_PX_OVERWORLD
	var px_to_ui: float = (rim_r * 2.0) / sample_px

	# Point toward Ciudad Central if outside minimap circle
	var city_px: Vector2 = _island_uv_to_tex_px(0.500, 0.500, tex_sz)
	var delta_ui: Vector2 = (city_px - player_tex_px) * px_to_ui
	if delta_ui.length() > rim_r + 8.0:
		var ang: float = atan2(delta_ui.y, delta_ui.x)
		var tip: Vector2 = center + Vector2(cos(ang), sin(ang)) * (rim_r + 1.5)
		var back: Vector2 = center + Vector2(cos(ang), sin(ang)) * (rim_r - 5.5)
		var perp: Vector2 = Vector2(-sin(ang), cos(ang)) * 4.0
		var tri: PackedVector2Array = PackedVector2Array([tip, back + perp, back - perp])
		_bezel_overlay.draw_colored_polygon(tri, Color(0.32, 0.94, 1.0, 0.92))


func _on_copper_corners_draw() -> void:
	if _copper_corners == null:
		return
	var w: float = _copper_corners.size.x
	var h: float = _copper_corners.size.y
	if w <= 16.0 or h <= 16.0:
		return

	# Hand-crafted crisp 2px pixel-art copper brackets matching ObjectiveCard's corners
	var c_outline: Color = Color(0.06, 0.08, 0.12, 1.0)
	var c_dark: Color = Color(0.48, 0.28, 0.12, 1.0)
	var c_mid: Color = Color(0.78, 0.52, 0.25, 1.0)
	var c_hi: Color = Color(0.95, 0.76, 0.44, 1.0)

	# Draw 4 symmetric L-brackets (top-left, top-right bevel, bottom-left, bottom-right)
	_draw_corner_bracket(Vector2(0.0, 0.0), Vector2(1.0, 1.0), c_outline, c_dark, c_mid, c_hi)
	_draw_corner_bracket(Vector2(w, 0.0), Vector2(-1.0, 1.0), c_outline, c_dark, c_mid, c_hi)
	_draw_corner_bracket(Vector2(0.0, h), Vector2(1.0, -1.0), c_outline, c_dark, c_mid, c_hi)
	_draw_corner_bracket(Vector2(w, h), Vector2(-1.0, -1.0), c_outline, c_dark, c_mid, c_hi)


func _draw_corner_bracket(
	origin: Vector2,
	dir: Vector2,
	c_outline: Color,
	c_dark: Color,
	c_mid: Color,
	c_hi: Color
) -> void:
	var arm: float = 20.0
	var thick: float = 6.0
	var r_h: Rect2 = _oriented_rect(origin, dir, 0.0, 0.0, arm, thick)
	var r_v: Rect2 = _oriented_rect(origin, dir, 0.0, 0.0, thick, arm)
	_copper_corners.draw_rect(r_h, c_outline, true)
	_copper_corners.draw_rect(r_v, c_outline, true)

	var in_h: Rect2 = _oriented_rect(origin, dir, 2.0, 2.0, arm - 4.0, thick - 3.0)
	var in_v: Rect2 = _oriented_rect(origin, dir, 2.0, 2.0, thick - 3.0, arm - 4.0)
	_copper_corners.draw_rect(in_h, c_mid, true)
	_copper_corners.draw_rect(in_v, c_mid, true)

	var cap: Rect2 = _oriented_rect(origin, dir, 2.0, 2.0, 5.0, 5.0)
	_copper_corners.draw_rect(cap, c_hi, true)
	var rivet: Rect2 = _oriented_rect(origin, dir, 8.0, 2.0, 2.0, 2.0)
	_copper_corners.draw_rect(rivet, c_dark, true)


func _oriented_rect(origin: Vector2, dir: Vector2, ox: float, oy: float, rw: float, rh: float) -> Rect2:
	var p1: Vector2 = origin + Vector2(dir.x * ox, dir.y * oy)
	var p2: Vector2 = origin + Vector2(dir.x * (ox + rw), dir.y * (oy + rh))
	var min_p: Vector2 = Vector2(minf(p1.x, p2.x), minf(p1.y, p2.y))
	var max_p: Vector2 = Vector2(maxf(p1.x, p2.x), maxf(p1.y, p2.y))
	return Rect2(min_p, max_p - min_p)


func _draw_player_arrow(canvas: Control, center: Vector2, angle_rad: float) -> void:
	var fwd: Vector2 = Vector2(cos(angle_rad), sin(angle_rad))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)

	var outer_pts: PackedVector2Array = PackedVector2Array([
		center + fwd * 9.5,
		center - fwd * 6.5 + right * 6.8,
		center - fwd * 3.2,
		center - fwd * 6.5 - right * 6.8,
	])
	var inner_pts: PackedVector2Array = PackedVector2Array([
		center + fwd * 7.2,
		center - fwd * 4.8 + right * 4.8,
		center - fwd * 2.0,
		center - fwd * 4.8 - right * 4.8,
	])
	canvas.draw_colored_polygon(outer_pts, Color(0.06, 0.05, 0.02, 0.96))
	canvas.draw_colored_polygon(inner_pts, Color(1.0, 0.88, 0.30, 1.0))
	canvas.draw_circle(center + fwd * 1.2, 1.6, Color(1.0, 0.99, 0.88, 0.96))


func _draw_diamond(canvas: Control, center: Vector2, radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(pts, color)


func _island_uv_to_tex_px(u: float, v: float, tex_sz: Vector2) -> Vector2:
	var img_u: float = lerpf(_crop_u0, _crop_u1, clampf(u, 0.0, 1.0))
	var img_v: float = lerpf(_crop_v0, _crop_v1, clampf(v, 0.0, 1.0))
	return Vector2(img_u * tex_sz.x, img_v * tex_sz.y)


func _sample_overworld_altitude(p: Vector3) -> float:
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		if tree.current_scene.has_method("get_real_altitude_at"):
			return float(tree.current_scene.call("get_real_altitude_at", p.x, p.z))
		if tree.current_scene.has_method("get_real_altitude_m"):
			return float(tree.current_scene.call("get_real_altitude_m", p.x, p.z))
		var terrain: Node = tree.current_scene.find_child("IslaA1Terrain", true, false)
		if terrain != null:
			if terrain.has_method("get_real_altitude_at"):
				return float(terrain.call("get_real_altitude_at", p.x, p.z))
			if terrain.has_method("get_real_altitude_m"):
				return float(terrain.call("get_real_altitude_m", p.x, p.z))
	return p.y / VISUAL_HEIGHT_SCALE


func _classify_city_zone(p: Vector3) -> String:
	var r: float = Vector2(p.x, p.z).length()
	if r <= 48.0:
		return "Ciudad Central — El Núcleo"
	if r >= 560.0:
		if absf(p.z) >= absf(p.x):
			return "Ciudad Central — Puerta Norte" if p.z < 0.0 else "Ciudad Central — Puerta Sur"
		return "Ciudad Central — Puerta Este" if p.x > 0.0 else "Ciudad Central — Puerta Oeste"
	var ang: float = rad_to_deg(atan2(p.z, p.x))
	if ang >= 90.0 and ang < 135.0:
		return "Ciudad Central — Posada"
	if ang >= 135.0 or ang < -135.0:
		return "Ciudad Central — Mercado"
	if ang >= -135.0 and ang < -90.0:
		return "Ciudad Central — Biblioteca"
	if ang >= -90.0 and ang < -45.0:
		return "Ciudad Central — Guardia"
	if ang >= -45.0 and ang < 45.0:
		return "Ciudad Central — Forja"
	return "Ciudad Central — Armería"


func _classify_overworld_zone(u: float, v: float, p: Vector3) -> String:
	if Vector2(p.x, p.z).length() <= 760.0:
		return "Ciudad Central — Murallas"
	var uv: Vector2 = Vector2(u, v)
	if uv.distance_to(Vector2(0.608, 0.152)) < 0.075:
		return "Isla A1 — Casa Misteriosa"
	if uv.distance_to(Vector2(0.232, 0.192)) < 0.085 or uv.distance_to(Vector2(0.342, 0.158)) < 0.085:
		return "Isla A1 — Puerto Noroeste"
	if uv.distance_to(Vector2(0.888, 0.440)) < 0.095 or uv.distance_to(Vector2(0.822, 0.438)) < 0.085:
		return "Isla A1 — Puerto Este"
	if uv.distance_to(Vector2(0.335, 0.940)) < 0.095 or uv.distance_to(Vector2(0.418, 0.922)) < 0.085:
		return "Isla A1 — Puerto Sur"
	if v < 0.34 and u > 0.20 and u < 0.62:
		return "Isla A1 — Cordillera Norte"
	if u > 0.62 and v > 0.42 and v < 0.88:
		return "Isla A1 — Cordillera Oriental"
	return "Isla A1 — Pradera Central"


func _is_teleport_unlocked(teleport_id: String) -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_method("is_teleport_unlocked"):
			return bool(gs.call("is_teleport_unlocked", teleport_id))
		var arr_var: Variant = gs.get("unlocked_teleports")
		if arr_var is Array:
			return (arr_var as Array).has(teleport_id)
	return teleport_id == "tp_central"


func _resolve_player() -> Node3D:
	if is_instance_valid(_player_ref):
		return _player_ref
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Node = tree.get_first_node_in_group("player_25d")
	if grouped is Node3D:
		_player_ref = grouped as Node3D
		return _player_ref
	if tree.current_scene != null:
		var found: Node = tree.current_scene.find_child("Player25D", true, false)
		if found is Node3D:
			_player_ref = found as Node3D
			return _player_ref
	return null


func _detect_is_city_interior() -> bool:
	if is_city_interior_override >= 0:
		return is_city_interior_override == 1
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var scene_path: String = tree.current_scene.scene_file_path.to_lower()
		var scene_name: String = tree.current_scene.name.to_lower()
		if scene_path.contains("ciudad_central") or scene_name.contains("ciudadcentral") or scene_name.contains("ciudad_central"):
			return true
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		var cur: String = str(gs.get("current_scene_path")).to_lower()
		if cur.contains("ciudad_central"):
			return true
	return false
