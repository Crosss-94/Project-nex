class_name IslaA1Map
extends CanvasLayer

## Full-screen interactive Isla A1 Map & Fast Travel modal ([M] / [Tab] / [Esc]).
## Displays res://assets/world_a1/isla_a1_map_ui.png inside a dark slate-bronze pixel-art frame,
## tracks exact real-time player coordinates (6.25 km x 7.50 km) in BOTH Isla A1 Overworld and
## Ciudad Central, labels all canonical landmarks with interactive map highlighting, and provides
## 4 live Fast Travel buttons wired to GameState.unlocked_teleports & SceneManager.change_scene_3d.

signal map_opened
signal map_closed
signal fast_travel_triggered(teleport_id: String, target_scene: String)

const MAP_UI_TEXTURE_PATH: String = "res://assets/world_a1/isla_a1_map_ui.png"
const LANDMARKS_JSON_PATH: String = "res://data/world_a1/a1_landmarks.json"
const OVERWORLD_SCENE_PATH: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const CIUDAD_CENTRAL_SCENE_PATH: String = "res://scenes/world_a1/ciudad_central_a1.tscn"

# Canonical Isla A1 dimensions & conversion constants (docs/ISLA_A1_ARCHITECTURE.md)
const ISLA_WIDTH_KM: float = 6.25
const ISLA_HEIGHT_KM: float = 7.50
const OVERWORLD_WIDTH_M: float = 1000.0
const OVERWORLD_HEIGHT_M: float = 1200.0
const CITY_WALL_RADIUS_OVERWORLD_M: float = 100.0
const CITY_INTERIOR_WALL_RADIUS_M: float = 110.0
const CITY_BASE_ALTITUDE_M: float = 65.0
const VISUAL_HEIGHT_SCALE: float = 0.055

# Default source_crop_norm matching data/world_a1/a1_landmarks.json & isla_a1_map_ui.png (1200x1600)
const DEFAULT_CROP_U0: float = 0.12
const DEFAULT_CROP_V0: float = 0.16
const DEFAULT_CROP_U1: float = 0.88
const DEFAULT_CROP_V1: float = 0.844

const TELEPORT_ORDER: Array[String] = [
	"tp_central",
	"tp_noroeste",
	"tp_este",
	"tp_sur",
]

const TELEPORT_DEFAULTS: Dictionary = {
	"tp_central": {
		"title": "El Núcleo [Central]",
		"subtitle": "Plaza del Núcleo · Ciudad Central",
		"u": 0.500,
		"v": 0.500,
		"world_x": 0.0,
		"world_y": 0.15,
		"world_z": 24.0,
		"target_scene": CIUDAD_CENTRAL_SCENE_PATH,
		"spawn_id": "tp_central",
	},
	"tp_noroeste": {
		"title": "Teletransporte Noroeste",
		"subtitle": "Costa Noroeste · Paso del Puerto",
		"u": 0.342,
		"v": 0.158,
		"world_x": -158.0,
		"world_y": 1.15,
		"world_z": -407.0,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_noroeste",
	},
	"tp_este": {
		"title": "Teletransporte Este",
		"subtitle": "Vertiente Oriental · Puerto Este",
		"u": 0.822,
		"v": 0.438,
		"world_x": 322.0,
		"world_y": 5.05,
		"world_z": -71.0,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_este",
	},
	"tp_sur": {
		"title": "Teletransporte Sur",
		"subtitle": "Cabo Meridional · Puerto Sur",
		"u": 0.418,
		"v": 0.922,
		"world_x": -82.0,
		"world_y": 3.55,
		"world_z": 509.8,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_sur",
	},
}

const LANDMARK_CATALOG_ORDER: Array[Dictionary] = [
	{"id": "ciudad_central", "label": "Ciudad Central (Ø 1,25 km)", "kind": "city", "icon": "◎", "color": Color(0.95, 0.78, 0.34), "u": 0.500, "v": 0.500},
	{"id": "cordillera_norte", "label": "Cordillera Norte", "kind": "mountain", "icon": "▲", "color": Color(0.84, 0.72, 0.54), "u": 0.435, "v": 0.255},
	{"id": "cordillera_oriental", "label": "Cordillera Oriental", "kind": "mountain", "icon": "▲", "color": Color(0.84, 0.72, 0.54), "u": 0.725, "v": 0.675},
	{"id": "puerto_noroeste", "label": "Puerto Noroeste", "kind": "port", "icon": "⚓", "color": Color(0.45, 0.76, 1.0), "u": 0.232, "v": 0.192},
	{"id": "puerto_este", "label": "Puerto Este", "kind": "port", "icon": "⚓", "color": Color(0.45, 0.76, 1.0), "u": 0.888, "v": 0.440},
	{"id": "puerto_sur", "label": "Puerto Sur", "kind": "port", "icon": "⚓", "color": Color(0.45, 0.76, 1.0), "u": 0.335, "v": 0.940},
	{"id": "civ_noroeste", "label": "Civilización NO (Por determinar)", "kind": "civ", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.318, "v": 0.200},
	{"id": "civ_este", "label": "Civilización E (Por determinar)", "kind": "civ", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.854, "v": 0.412},
	{"id": "civ_sur", "label": "Civilización S (Por determinar)", "kind": "civ", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.312, "v": 0.880},
	{"id": "casa_ser_misterioso", "label": "Casa del Ser Misterioso", "kind": "mystery", "icon": "⌂", "color": Color(0.44, 0.84, 1.0), "u": 0.608, "v": 0.152},
]

@export var toggle_enabled: bool = true
@export var is_city_interior_override: int = -1  # -1 = auto-detect, 0 = overworld, 1 = ciudad_central

@onready var _backdrop: Control = $Backdrop
@onready var _modal_panel: PanelContainer = $Backdrop/CenterContainer/ModalPanel
@onready var _close_button: Button = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/HeaderRow/CloseButton
@onready var _map_texture_rect: TextureRect = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/MapFrame/MapHolder/MapTexture
@onready var _map_overlay: Control = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/MapFrame/MapHolder/MapOverlay
@onready var _zone_label: Label = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/TelemetryPanel/TelemetryMargin/TelemetryVBox/ZoneValueLabel
@onready var _coords_label: Label = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/TelemetryPanel/TelemetryMargin/TelemetryVBox/TelemetryRow/CoordsValueLabel
@onready var _altitude_label: Label = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/TelemetryPanel/TelemetryMargin/TelemetryVBox/TelemetryRow/AltitudeValueLabel
@onready var _tp_counter_label: Label = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/FastTravelPanel/FTMargin/FTVBox/FTHeaderRow/TeleportCountLabel
@onready var _feedback_label: Label = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/FastTravelPanel/FTMargin/FTVBox/FeedbackLabel
@onready var _teleport_list: VBoxContainer = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/FastTravelPanel/FTMargin/FTVBox/TeleportList
@onready var _legend_grid: GridContainer = $Backdrop/CenterContainer/ModalPanel/Margin/MainVBox/ContentHBox/RightColumn/LegendPanel/LegendMargin/LegendVBox/LegendGrid

var _is_open: bool = false
var _fast_travel_source_id: String = ""
var _player_ref: Node3D = null
var _previous_player_locked: bool = false
var _anim_time: float = 0.0
var _crop_u0: float = DEFAULT_CROP_U0
var _crop_v0: float = DEFAULT_CROP_V0
var _crop_u1: float = DEFAULT_CROP_U1
var _crop_v1: float = DEFAULT_CROP_V1

var _landmarks_data: Dictionary = {}
var _teleports_data: Dictionary = {}
var _teleport_buttons: Dictionary = {}  # tp_id -> {button, style_normal, style_hover, badge, subtitle}
var _map_pin_buttons: Dictionary = {}   # tp_id -> Button
var _hovered_id: String = ""
var _player_u: float = 0.500
var _player_v: float = 0.500
var _player_altitude_m: float = CITY_BASE_ALTITUDE_M
var _player_zone_name: String = "Ciudad Central"
var _feedback_timer: float = 0.0
var _open_tween: Tween = null


func _ready() -> void:
	layer = 50
	add_to_group("isla_a1_map")
	process_mode = Node.PROCESS_MODE_ALWAYS

	_load_landmarks_catalog()
	_load_map_texture()
	_build_teleport_buttons()
	_build_legend_items()
	_build_map_pin_hotspots()

	if _close_button != null:
		_close_button.pressed.connect(close_map)
	if _map_overlay != null:
		_map_overlay.draw.connect(_on_map_overlay_draw)
		_map_overlay.resized.connect(_reposition_map_pins)

	if _backdrop != null:
		_backdrop.visible = false
	_is_open = false
	set_process(false)


func _exit_tree() -> void:
	set_process(false)
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null
	if _is_open:
		_is_open = false
		_lock_player_controls(false)


func _load_map_texture() -> void:
	if _map_texture_rect == null:
		return
	_map_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _map_texture_rect.texture == null and ResourceLoader.exists(MAP_UI_TEXTURE_PATH):
		var res: Resource = ResourceLoader.load(MAP_UI_TEXTURE_PATH)
		if res is Texture2D:
			_map_texture_rect.texture = res as Texture2D


func _load_landmarks_catalog() -> void:
	_teleports_data = TELEPORT_DEFAULTS.duplicate(true)
	_landmarks_data.clear()
	for entry in LANDMARK_CATALOG_ORDER:
		_landmarks_data[str(entry["id"])] = entry.duplicate(true)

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

	for key in _landmarks_data.keys():
		if lm_dict.has(key) and lm_dict[key] is Dictionary:
			var src_lm: Dictionary = lm_dict[key] as Dictionary
			var dst_lm: Dictionary = _landmarks_data[key] as Dictionary
			dst_lm["u"] = float(src_lm.get("u", dst_lm["u"]))
			dst_lm["v"] = float(src_lm.get("v", dst_lm["v"]))
			dst_lm["altitude_m"] = float(src_lm.get("altitude_m", 0.0))

	for tp_id in TELEPORT_ORDER:
		if lm_dict.has(tp_id) and lm_dict[tp_id] is Dictionary:
			var src_tp: Dictionary = lm_dict[tp_id] as Dictionary
			var dst_tp: Dictionary = _teleports_data[tp_id] as Dictionary
			dst_tp["u"] = float(src_tp.get("u", dst_tp["u"]))
			dst_tp["v"] = float(src_tp.get("v", dst_tp["v"]))
			if tp_id != "tp_central":
				dst_tp["world_x"] = float(src_tp.get("world_x", dst_tp["world_x"]))
				dst_tp["world_y"] = float(src_tp.get("world_y", dst_tp["world_y"]))
				dst_tp["world_z"] = float(src_tp.get("world_z", dst_tp["world_z"]))
			dst_tp["target_scene"] = str(src_tp.get("target_scene", dst_tp["target_scene"]))


func set_player_node(player: Node3D) -> void:
	_player_ref = player


func set_is_city_interior(inside_city: bool) -> void:
	is_city_interior_override = 1 if inside_city else 0


func is_open() -> bool:
	return _is_open


func is_map_open() -> bool:
	return _is_open


func get_player_telemetry() -> Dictionary:
	_update_player_telemetry()
	return {
		"u": _player_u,
		"v": _player_v,
		"x_km": _player_u * ISLA_WIDTH_KM,
		"z_km": _player_v * ISLA_HEIGHT_KM,
		"altitude_m": _player_altitude_m,
		"zone": _player_zone_name,
	}


func open_fast_travel(from_teleport_id: String = "") -> void:
	_fast_travel_source_id = from_teleport_id
	open_map(true)


func open_for_fast_travel(from_teleport_id: String = "") -> void:
	open_fast_travel(from_teleport_id)


func show_map(fast_travel_mode: bool = false) -> void:
	open_map(fast_travel_mode)


func toggle_map() -> void:
	if _is_open:
		close_map()
	else:
		_fast_travel_source_id = ""
		open_map(false)


func open_map(fast_travel_mode: bool = false) -> void:
	if _is_open:
		_refresh_all_ui()
		return
	var dm: Node = get_node_or_null("/root/DialogueManager")
	var sm: Node = get_node_or_null("/root/SceneManager")
	if (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
		return
	if _has_blocking_modal_open():
		return

	_is_open = true
	_hovered_id = ""
	_anim_time = 0.0
	_lock_player_controls(true)
	_update_player_telemetry()
	_refresh_all_ui()

	if fast_travel_mode:
		_set_feedback("Obelisco sintonizado — Selecciona un destino desbloqueado para viajar al instante.", Color(0.42, 0.94, 1.0))
	else:
		_set_feedback("Haz clic en un teletransporte activo en la lista o sobre el mapa para viajar.", Color(0.75, 0.85, 0.94))

	if _backdrop != null:
		_backdrop.visible = true
		_backdrop.modulate.a = 0.0
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		_open_tween = create_tween()
		_open_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	call_deferred("_reposition_map_pins")
	call_deferred("_focus_first_unlocked_button")
	set_process(true)
	_play_sfx("play_ui_confirm")
	map_opened.emit()


func close_map() -> void:
	if not _is_open:
		return
	_is_open = false
	_fast_travel_source_id = ""
	_hovered_id = ""
	_lock_player_controls(false)
	set_process(false)

	if _backdrop != null:
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		_open_tween = create_tween()
		_open_tween.tween_property(_backdrop, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_open_tween.tween_callback(func() -> void:
			if not _is_open and _backdrop != null:
				_backdrop.visible = false
		)

	_play_sfx("play_ui_cancel")
	map_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not toggle_enabled:
		return
	if not (event is InputEventKey):
		return
	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	var code: Key = key_ev.keycode
	var phys: Key = key_ev.physical_keycode
	var is_map_key: bool = (code == KEY_M or phys == KEY_M or code == KEY_TAB or phys == KEY_TAB)
	if is_map_key:
		toggle_map()
		get_viewport().set_input_as_handled()
		return

	if _is_open and (code == KEY_ESCAPE or phys == KEY_ESCAPE or event.is_action_pressed("cancel")):
		close_map()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _is_open:
		set_process(false)
		return
	_anim_time += delta
	_update_player_telemetry()
	_animate_unlocked_buttons()

	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			_set_feedback("Haz clic en un teletransporte activo en la lista o sobre el mapa para viajar.", Color(0.75, 0.85, 0.94))

	if _map_overlay != null:
		_map_overlay.queue_redraw()


func _build_teleport_buttons() -> void:
	if _teleport_list == null:
		return
	for child in _teleport_list.get_children():
		child.queue_free()
	_teleport_buttons.clear()

	for tp_id in TELEPORT_ORDER:
		var info: Dictionary = _teleports_data.get(tp_id, {})
		var btn: Button = Button.new()
		btn.name = "Btn_" + tp_id
		btn.custom_minimum_size = Vector2(0.0, 62.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var margin: MarginContainer = MarginContainer.new()
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 16)
		margin.add_theme_constant_override("margin_right", 16)
		margin.add_theme_constant_override("margin_top", 8)
		margin.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(margin)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		margin.add_child(row)

		var icon_lbl: Label = Label.new()
		icon_lbl.name = "IconLabel"
		icon_lbl.custom_minimum_size = Vector2(28.0, 0.0)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 22)
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_lbl)

		var text_col: VBoxContainer = VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_theme_constant_override("separation", 1)
		text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text_col)

		var title_lbl: Label = Label.new()
		title_lbl.name = "TitleLabel"
		title_lbl.text = str(info.get("title", tp_id))
		title_lbl.add_theme_font_size_override("font_size", 19)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(title_lbl)

		var sub_lbl: Label = Label.new()
		sub_lbl.name = "SubtitleLabel"
		var x_km: float = float(info.get("u", 0.5)) * ISLA_WIDTH_KM
		var z_km: float = float(info.get("v", 0.5)) * ISLA_HEIGHT_KM
		sub_lbl.text = "%s · %s km E, %s km S" % [str(info.get("subtitle", "")), _fmt_km(x_km), _fmt_km(z_km)]
		sub_lbl.add_theme_font_size_override("font_size", 13)
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_col.add_child(sub_lbl)

		var badge_lbl: Label = Label.new()
		badge_lbl.name = "BadgeLabel"
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge_lbl.add_theme_font_size_override("font_size", 14)
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(badge_lbl)

		var style_normal: StyleBoxFlat = _make_button_style(Color(0.08, 0.11, 0.17, 0.94), Color(0.28, 0.34, 0.44, 0.80), 2)
		var style_hover: StyleBoxFlat = _make_button_style(Color(0.11, 0.18, 0.27, 0.98), Color(0.32, 0.92, 1.0, 0.96), 2)
		var style_pressed: StyleBoxFlat = _make_button_style(Color(0.06, 0.24, 0.34, 1.0), Color(0.55, 0.98, 1.0, 1.0), 2)
		btn.add_theme_stylebox_override("normal", style_normal)
		btn.add_theme_stylebox_override("hover", style_hover)
		btn.add_theme_stylebox_override("focus", style_hover)
		btn.add_theme_stylebox_override("pressed", style_pressed)

		btn.pressed.connect(request_fast_travel.bind(tp_id))
		btn.mouse_entered.connect(_on_item_hovered.bind(tp_id))
		btn.mouse_exited.connect(_on_item_unhovered.bind(tp_id))
		btn.focus_entered.connect(_on_item_hovered.bind(tp_id))

		_teleport_list.add_child(btn)
		_teleport_buttons[tp_id] = {
			"button": btn,
			"icon": icon_lbl,
			"title": title_lbl,
			"subtitle": sub_lbl,
			"badge": badge_lbl,
			"style_normal": style_normal,
			"style_hover": style_hover,
		}


func _build_legend_items() -> void:
	if _legend_grid == null:
		return
	for child in _legend_grid.get_children():
		child.queue_free()

	for entry in LANDMARK_CATALOG_ORDER:
		var lm_id: String = str(entry["id"])
		var item_btn: Button = Button.new()
		item_btn.name = "Legend_" + lm_id
		item_btn.flat = false
		item_btn.custom_minimum_size = Vector2(0.0, 34.0)
		item_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item_btn.focus_mode = Control.FOCUS_NONE
		item_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var s_norm: StyleBoxFlat = _make_button_style(Color(0.07, 0.09, 0.14, 0.82), Color(0.30, 0.24, 0.16, 0.65), 1)
		s_norm.content_margin_left = 10.0
		s_norm.content_margin_right = 8.0
		s_norm.content_margin_top = 4.0
		s_norm.content_margin_bottom = 4.0
		var s_hov: StyleBoxFlat = _make_button_style(Color(0.12, 0.15, 0.22, 0.96), Color(0.84, 0.66, 0.34, 0.95), 1)
		s_hov.content_margin_left = 10.0
		s_hov.content_margin_right = 8.0
		s_hov.content_margin_top = 4.0
		s_hov.content_margin_bottom = 4.0
		item_btn.add_theme_stylebox_override("normal", s_norm)
		item_btn.add_theme_stylebox_override("hover", s_hov)
		item_btn.add_theme_stylebox_override("pressed", s_hov)

		var col: Color = entry["color"] as Color
		item_btn.text = "%s  %s" % [str(entry["icon"]), str(entry["label"])]
		item_btn.add_theme_font_size_override("font_size", 14)
		item_btn.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
		item_btn.add_theme_color_override("font_hover_color", col.lightened(0.20))

		item_btn.mouse_entered.connect(_on_item_hovered.bind(lm_id))
		item_btn.mouse_exited.connect(_on_item_unhovered.bind(lm_id))
		_legend_grid.add_child(item_btn)


func _build_map_pin_hotspots() -> void:
	if _map_overlay == null:
		return
	for child in _map_overlay.get_children():
		child.queue_free()
	_map_pin_buttons.clear()

	for tp_id in TELEPORT_ORDER:
		var pin: Button = Button.new()
		pin.name = "MapPin_" + tp_id
		pin.flat = true
		pin.text = ""
		pin.custom_minimum_size = Vector2(36.0, 36.0)
		pin.size = Vector2(36.0, 36.0)
		pin.focus_mode = Control.FOCUS_NONE
		pin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
		pin.add_theme_stylebox_override("normal", empty_sb)
		pin.add_theme_stylebox_override("hover", empty_sb)
		pin.add_theme_stylebox_override("pressed", empty_sb)
		pin.add_theme_stylebox_override("focus", empty_sb)
		pin.pressed.connect(request_fast_travel.bind(tp_id))
		pin.mouse_entered.connect(_on_item_hovered.bind(tp_id))
		pin.mouse_exited.connect(_on_item_unhovered.bind(tp_id))
		_map_overlay.add_child(pin)
		_map_pin_buttons[tp_id] = pin


func _reposition_map_pins() -> void:
	if _map_overlay == null:
		return
	var map_rect: Rect2 = _get_rendered_map_rect()
	for tp_id in _map_pin_buttons.keys():
		var pin: Button = _map_pin_buttons[tp_id] as Button
		var info: Dictionary = _teleports_data.get(tp_id, {})
		var pos: Vector2 = _island_uv_to_overlay_pos(float(info.get("u", 0.5)), float(info.get("v", 0.5)), map_rect)
		pin.position = pos - pin.size * 0.5
		var unlocked: bool = _is_teleport_unlocked(tp_id)
		var title: String = str(info.get("title", tp_id))
		pin.tooltip_text = (
			"%s — Haz clic para viajar al instante" % title
			if unlocked else
			"%s (Bloqueado) — Descubre este obelisco explorando Isla A1" % title
		)


func _on_item_hovered(item_id: String) -> void:
	_hovered_id = item_id
	_play_sfx("play_ui_hover")
	if _map_overlay != null:
		_map_overlay.queue_redraw()


func _on_item_unhovered(item_id: String) -> void:
	if _hovered_id == item_id:
		_hovered_id = ""
		if _map_overlay != null:
			_map_overlay.queue_redraw()


func _refresh_all_ui() -> void:
	var unlocked_count: int = 0
	for tp_id in TELEPORT_ORDER:
		var unlocked: bool = _is_teleport_unlocked(tp_id)
		if unlocked:
			unlocked_count += 1
		var widgets_var: Variant = _teleport_buttons.get(tp_id, null)
		if not (widgets_var is Dictionary):
			continue
		var w: Dictionary = widgets_var as Dictionary
		var icon_lbl: Label = w["icon"] as Label
		var title_lbl: Label = w["title"] as Label
		var sub_lbl: Label = w["subtitle"] as Label
		var badge_lbl: Label = w["badge"] as Label
		var s_norm: StyleBoxFlat = w["style_normal"] as StyleBoxFlat
		var s_hov: StyleBoxFlat = w["style_hover"] as StyleBoxFlat
		var btn: Button = w["button"] as Button

		if unlocked:
			icon_lbl.text = "◆"
			icon_lbl.add_theme_color_override("font_color", Color(0.28, 0.95, 1.0))
			title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
			sub_lbl.add_theme_color_override("font_color", Color(0.62, 0.85, 0.95))
			var is_here: bool = (tp_id == _fast_travel_source_id) or (tp_id == "tp_central" and _detect_is_city_interior())
			badge_lbl.text = "✦ AQUÍ · VIAJAR" if is_here else "✦ VIAJAR"
			badge_lbl.add_theme_color_override("font_color", Color(0.38, 0.96, 1.0))
			s_norm.bg_color = Color(0.06, 0.14, 0.22, 0.95)
			s_norm.border_color = Color(0.22, 0.82, 0.98, 0.92)
			s_hov.bg_color = Color(0.09, 0.22, 0.34, 0.99)
			s_hov.border_color = Color(0.55, 0.98, 1.0, 1.0)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			icon_lbl.text = "🔒"
			icon_lbl.add_theme_color_override("font_color", Color(0.46, 0.50, 0.58))
			title_lbl.add_theme_color_override("font_color", Color(0.52, 0.56, 0.64))
			sub_lbl.add_theme_color_override("font_color", Color(0.38, 0.42, 0.50))
			badge_lbl.text = "BLOQUEADO"
			badge_lbl.add_theme_color_override("font_color", Color(0.48, 0.50, 0.58))
			s_norm.bg_color = Color(0.07, 0.08, 0.11, 0.88)
			s_norm.border_color = Color(0.24, 0.26, 0.32, 0.72)
			s_hov.bg_color = Color(0.09, 0.10, 0.14, 0.92)
			s_hov.border_color = Color(0.42, 0.44, 0.52, 0.85)
			btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN

	if _tp_counter_label != null:
		_tp_counter_label.text = "[%d/%d]" % [unlocked_count, TELEPORT_ORDER.size()]

	_reposition_map_pins()
	if _map_overlay != null:
		_map_overlay.queue_redraw()


func _animate_unlocked_buttons() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.8)
	for tp_id in TELEPORT_ORDER:
		if not _is_teleport_unlocked(tp_id):
			continue
		var w_var: Variant = _teleport_buttons.get(tp_id, null)
		if not (w_var is Dictionary):
			continue
		var w: Dictionary = w_var as Dictionary
		var s_norm: StyleBoxFlat = w["style_normal"] as StyleBoxFlat
		var icon_lbl: Label = w["icon"] as Label
		s_norm.border_color = Color(
			lerpf(0.16, 0.46, pulse),
			lerpf(0.76, 0.98, pulse),
			1.0,
			lerpf(0.78, 1.0, pulse)
		)
		icon_lbl.add_theme_color_override(
			"font_color",
			Color(lerpf(0.26, 0.65, pulse), lerpf(0.90, 1.0, pulse), 1.0)
		)


func _focus_first_unlocked_button() -> void:
	for tp_id in TELEPORT_ORDER:
		if _is_teleport_unlocked(tp_id) and _teleport_buttons.has(tp_id):
			var btn: Button = (_teleport_buttons[tp_id] as Dictionary)["button"] as Button
			if is_instance_valid(btn):
				btn.grab_focus()
				return


func request_fast_travel(teleport_id: String) -> void:
	if not _teleports_data.has(teleport_id):
		return
	if not _is_teleport_unlocked(teleport_id):
		_play_sfx("play_ui_cancel")
		var locked_title: String = str((_teleports_data[teleport_id] as Dictionary).get("title", teleport_id))
		_set_feedback("%s está bloqueado. Acércate al obelisco en Isla A1 para sintonizarlo." % locked_title, Color(0.98, 0.68, 0.36))
		_feedback_timer = 3.2
		return

	var sm: Node = get_node_or_null("/root/SceneManager")
	if sm != null and bool(sm.get("is_transitioning")):
		return

	var info: Dictionary = _teleports_data[teleport_id] as Dictionary
	var target_scene: String = str(info.get("target_scene", OVERWORLD_SCENE_PATH))
	var spawn_id: String = str(info.get("spawn_id", teleport_id))
	var fallback_pos: Vector3 = Vector3(
		float(info.get("world_x", 0.0)),
		float(info.get("world_y", 0.5)),
		float(info.get("world_z", 0.0))
	)

	_play_warp_sfx()
	fast_travel_triggered.emit(teleport_id, target_scene)

	# Close modal cleanly BEFORE initiating SceneManager warp so player controls reset cleanly
	_is_open = false
	_fast_travel_source_id = ""
	set_process(false)
	if _backdrop != null:
		_backdrop.visible = false
	_lock_player_controls(false)

	if sm == null:
		return

	# Use SceneManager.change_scene_3d with TELEPORT_CYAN when available (Phase 2 contract),
	# gracefully falling back to SceneManager.change_scene(..., ARCANE) if invoked pre-Phase-2.
	var style_dict_var: Variant = sm.get("TransitionStyle")
	var style_cyan: int = 6  # TransitionStyle.ARCANE fallback
	if style_dict_var is Dictionary:
		var style_dict: Dictionary = style_dict_var as Dictionary
		if style_dict.has("TELEPORT_CYAN"):
			style_cyan = int(style_dict["TELEPORT_CYAN"])
		elif style_dict.has("ARCANE"):
			style_cyan = int(style_dict["ARCANE"])

	if sm.has_method("change_scene_3d"):
		sm.call("change_scene_3d", target_scene, spawn_id, fallback_pos, false, style_cyan, "down")
	elif sm.has_method("change_scene"):
		sm.call("change_scene", target_scene, spawn_id, style_cyan, "down")


func _update_player_telemetry() -> void:
	var player: Node3D = _resolve_player()
	var in_city: bool = _detect_is_city_interior()
	var has_pos: bool = false
	var p: Vector3 = Vector3.ZERO

	if player != null:
		p = player.global_position
		has_pos = true
	else:
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null:
			var gs_pos: Variant = gs.get("current_position_3d")
			if gs_pos is Vector3 and (gs_pos as Vector3) != Vector3.ZERO:
				p = gs_pos as Vector3
				has_pos = true

	if has_pos:
		if in_city:
			# Map interior Ciudad Central walkable radius (110m) cleanly into overworld Ø 200m (r=100m)
			var ow_x: float = clampf((p.x / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
			var ow_z: float = clampf((p.z / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
			_player_u = clampf((ow_x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
			_player_v = clampf((ow_z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
			_player_altitude_m = CITY_BASE_ALTITUDE_M + (p.y / VISUAL_HEIGHT_SCALE)
			_player_zone_name = _classify_city_district(p)
		else:
			_player_u = clampf((p.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
			_player_v = clampf((p.z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
			_player_altitude_m = _sample_overworld_altitude(p)
			_player_zone_name = _classify_overworld_region(_player_u, _player_v, p)
	else:
		_player_u = 0.500
		_player_v = 0.500
		_player_altitude_m = CITY_BASE_ALTITUDE_M
		_player_zone_name = "Ciudad Central" if in_city else "Isla A1"

	var x_km: float = _player_u * ISLA_WIDTH_KM
	var z_km: float = _player_v * ISLA_HEIGHT_KM
	if _zone_label != null:
		_zone_label.text = "Zona actual: %s" % _player_zone_name
	if _coords_label != null:
		_coords_label.text = "Coordenadas: %s km E, %s km S" % [_fmt_km(x_km), _fmt_km(z_km)]
	if _altitude_label != null:
		_altitude_label.text = "Altitud: %d m" % int(round(_player_altitude_m))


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


func _classify_city_district(p: Vector3) -> String:
	var r: float = Vector2(p.x, p.z).length()
	if r <= 35.0:
		return "Ciudad Central · Plaza del Núcleo"
	if r >= 96.0:
		if absf(p.z) >= absf(p.x):
			return "Ciudad Central · Puerta Norte" if p.z < 0.0 else "Ciudad Central · Puerta Sur"
		return "Ciudad Central · Puerta Este" if p.x > 0.0 else "Ciudad Central · Puerta Oeste"
	var ang: float = rad_to_deg(atan2(p.z, p.x))
	if ang >= 90.0 and ang < 135.0:
		return "Ciudad Central · Posada y Jardín Sur"
	if ang >= 135.0 or ang < -135.0:
		return "Ciudad Central · Mercado y Gremio"
	if ang >= -135.0 and ang < -90.0:
		return "Ciudad Central · Biblioteca Arcana"
	if ang >= -90.0 and ang < -45.0:
		return "Ciudad Central · Botica y Guardia"
	if ang >= -45.0 and ang < 45.0:
		return "Ciudad Central · Barrio Artesano"
	return "Ciudad Central · Armería y Alameda"


func _classify_overworld_region(u: float, v: float, p: Vector3) -> String:
	if Vector2(p.x, p.z).length() <= 125.0:
		return "Isla A1 · Murallas de Ciudad Central"
	var uv: Vector2 = Vector2(u, v)
	if uv.distance_to(Vector2(0.608, 0.152)) < 0.075:
		return "Isla A1 · Casa del Ser Misterioso"
	if uv.distance_to(Vector2(0.232, 0.192)) < 0.085 or uv.distance_to(Vector2(0.342, 0.158)) < 0.085:
		return "Isla A1 · Costa y Puerto Noroeste"
	if uv.distance_to(Vector2(0.888, 0.440)) < 0.095 or uv.distance_to(Vector2(0.822, 0.438)) < 0.085:
		return "Isla A1 · Costa y Puerto Este"
	if uv.distance_to(Vector2(0.335, 0.940)) < 0.095 or uv.distance_to(Vector2(0.418, 0.922)) < 0.085:
		return "Isla A1 · Costa y Puerto Sur"
	if v < 0.34 and u > 0.20 and u < 0.62:
		return "Isla A1 · Cordillera Norte"
	if u > 0.62 and v > 0.42 and v < 0.88:
		return "Isla A1 · Cordillera Oriental"
	return "Isla A1 · Llanuras Exteriores"


func _on_map_overlay_draw() -> void:
	if _map_overlay == null:
		return
	var map_rect: Rect2 = _get_rendered_map_rect()
	if map_rect.size.x <= 4.0 or map_rect.size.y <= 4.0:
		return

	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.2)
	var slow_pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.4)
	var font: Font = ThemeDB.fallback_font

	# 1. Subtle interactive landmark pips & hovered target highlight ring
	for entry in LANDMARK_CATALOG_ORDER:
		var lm_id: String = str(entry["id"])
		var lm: Dictionary = _landmarks_data.get(lm_id, entry)
		var pos: Vector2 = _island_uv_to_overlay_pos(float(lm["u"]), float(lm["v"]), map_rect)
		var col: Color = entry["color"] as Color
		var is_hov: bool = (_hovered_id == lm_id)

		if is_hov:
			var ring_r: float = 16.0 + pulse * 8.0
			_map_overlay.draw_arc(pos, ring_r, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.92), 2.5, true)
			_map_overlay.draw_circle(pos, 7.0, Color(col.r, col.g, col.b, 0.38))
			_map_overlay.draw_circle(pos, 4.0, Color(1.0, 0.98, 0.92, 0.96))
		elif lm_id != "ciudad_central":
			_map_overlay.draw_circle(pos, 3.8, Color(0.04, 0.06, 0.10, 0.78))
			_map_overlay.draw_circle(pos, 2.4, Color(col.r, col.g, col.b, 0.85))

	# 2. 4 Interactive Teleport Pins directly on Isla A1 map
	for tp_id in TELEPORT_ORDER:
		var info: Dictionary = _teleports_data.get(tp_id, {})
		var pos: Vector2 = _island_uv_to_overlay_pos(float(info.get("u", 0.5)), float(info.get("v", 0.5)), map_rect)
		var unlocked: bool = _is_teleport_unlocked(tp_id)
		var is_hov: bool = (_hovered_id == tp_id)

		if unlocked:
			var ripple_t: float = fmod(_anim_time * 0.75 + float(TELEPORT_ORDER.find(tp_id)) * 0.23, 1.0)
			var ripple_r: float = lerpf(8.0, 24.0, ripple_t)
			_map_overlay.draw_arc(pos, ripple_r, 0.0, TAU, 28, Color(0.24, 0.94, 1.0, (1.0 - ripple_t) * 0.75), 2.0, true)
			var glow_r: float = (13.0 if is_hov else 10.5) + slow_pulse * 2.0
			_map_overlay.draw_circle(pos, glow_r, Color(0.18, 0.88, 1.0, 0.32 if is_hov else 0.22))
			_draw_diamond(_map_overlay, pos, 8.5 if is_hov else 7.0, Color(0.04, 0.10, 0.16, 0.95))
			_draw_diamond(_map_overlay, pos, 6.5 if is_hov else 5.2, Color(0.32, 0.96, 1.0, 1.0))
			_draw_diamond(_map_overlay, pos, 2.8, Color(0.92, 1.0, 1.0, 1.0))
		else:
			var r_lock: float = 8.0 if is_hov else 6.8
			_draw_diamond(_map_overlay, pos, r_lock, Color(0.08, 0.09, 0.12, 0.92))
			_draw_diamond(_map_overlay, pos, r_lock - 1.8, Color(0.42, 0.45, 0.52, 0.88))
			if is_hov:
				_map_overlay.draw_arc(pos, 13.0, 0.0, TAU, 24, Color(0.75, 0.78, 0.84, 0.75), 1.8, true)

	# 3. Live Pulsing Gold Player Position Dot
	var p_pos: Vector2 = _island_uv_to_overlay_pos(_player_u, _player_v, map_rect)
	var p_wave: float = fmod(_anim_time * 0.95, 1.0)
	_map_overlay.draw_arc(p_pos, lerpf(8.0, 26.0, p_wave), 0.0, TAU, 32, Color(1.0, 0.86, 0.24, (1.0 - p_wave) * 0.88), 2.5, true)
	_map_overlay.draw_circle(p_pos, 10.5 + pulse * 2.0, Color(1.0, 0.82, 0.22, 0.32))
	_map_overlay.draw_circle(p_pos, 7.2, Color(0.08, 0.06, 0.02, 0.95))
	_map_overlay.draw_circle(p_pos, 5.4, Color(1.0, 0.88, 0.28, 1.0))
	_map_overlay.draw_circle(p_pos + Vector2(-1.3, -1.3), 1.8, Color(1.0, 1.0, 0.90, 0.95))

	# Clean "TÚ" pill tag beside player dot
	if font != null:
		var tag_text: String = "TÚ"
		var tag_size: Vector2 = font.get_string_size(tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var pill_pos: Vector2 = p_pos + Vector2(12.0, -10.0)
		if pill_pos.x + tag_size.x + 14.0 > map_rect.end.x - 8.0:
			pill_pos.x = p_pos.x - tag_size.x - 24.0
		var pill_rect: Rect2 = Rect2(pill_pos, Vector2(tag_size.x + 12.0, 20.0))
		_map_overlay.draw_rect(pill_rect, Color(0.07, 0.09, 0.15, 0.92), true)
		_map_overlay.draw_rect(pill_rect, Color(0.98, 0.82, 0.30, 0.95), false, 1.5)
		_map_overlay.draw_string(font, pill_pos + Vector2(6.0, 14.5), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.92, 0.56))

	# 4. Crisp Floating Tooltip Callout for hovered landmark or teleport
	if not _hovered_id.is_empty() and font != null:
		_draw_hover_callout(font, map_rect)


func _draw_hover_callout(font: Font, map_rect: Rect2) -> void:
	var pos: Vector2 = Vector2.ZERO
	var title: String = ""
	var detail: String = ""
	var accent: Color = Color(0.94, 0.78, 0.36)

	if _teleports_data.has(_hovered_id):
		var tp: Dictionary = _teleports_data[_hovered_id] as Dictionary
		pos = _island_uv_to_overlay_pos(float(tp["u"]), float(tp["v"]), map_rect)
		title = str(tp["title"])
		var unlocked: bool = _is_teleport_unlocked(_hovered_id)
		detail = "Clic para viaje rápido" if unlocked else "Obelisco bloqueado"
		accent = Color(0.32, 0.95, 1.0) if unlocked else Color(0.62, 0.65, 0.72)
	elif _landmarks_data.has(_hovered_id):
		var lm: Dictionary = _landmarks_data[_hovered_id] as Dictionary
		pos = _island_uv_to_overlay_pos(float(lm["u"]), float(lm["v"]), map_rect)
		title = str(lm["label"])
		var x_km: float = float(lm["u"]) * ISLA_WIDTH_KM
		var z_km: float = float(lm["v"]) * ISLA_HEIGHT_KM
		detail = "%s km E, %s km S" % [_fmt_km(x_km), _fmt_km(z_km)]
		accent = lm["color"] as Color
	else:
		return

	var w1: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var w2: float = font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var box_w: float = maxf(w1, w2) + 22.0
	var box_h: float = 44.0
	var bx: float = clampf(pos.x - box_w * 0.5, map_rect.position.x + 8.0, map_rect.end.x - box_w - 8.0)
	var by: float = pos.y - box_h - 16.0
	if by < map_rect.position.y + 8.0:
		by = pos.y + 18.0

	var box: Rect2 = Rect2(Vector2(bx, by), Vector2(box_w, box_h))
	_map_overlay.draw_rect(box, Color(0.05, 0.07, 0.13, 0.95), true)
	_map_overlay.draw_rect(box, accent, false, 1.8)
	_map_overlay.draw_string(font, Vector2(bx + 11.0, by + 19.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.98, 1.0))
	_map_overlay.draw_string(font, Vector2(bx + 11.0, by + 35.0), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent.lightened(0.18))


func _draw_diamond(canvas: Control, center: Vector2, radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(pts, color)


func _get_rendered_map_rect() -> Rect2:
	if _map_overlay == null:
		return Rect2()
	var avail: Vector2 = _map_overlay.size
	var tex_aspect: float = 1200.0 / 1600.0
	if _map_texture_rect != null and _map_texture_rect.texture != null:
		var tsize: Vector2 = _map_texture_rect.texture.get_size()
		if tsize.y > 0.0:
			tex_aspect = tsize.x / tsize.y
	if avail.x <= 1.0 or avail.y <= 1.0:
		return Rect2(Vector2.ZERO, avail)
	var avail_aspect: float = avail.x / avail.y
	if avail_aspect > tex_aspect:
		var rh: float = avail.y
		var rw: float = rh * tex_aspect
		return Rect2(Vector2((avail.x - rw) * 0.5, 0.0), Vector2(rw, rh))
	var rw2: float = avail.x
	var rh2: float = rw2 / tex_aspect
	return Rect2(Vector2(0.0, (avail.y - rh2) * 0.5), Vector2(rw2, rh2))


func _island_uv_to_overlay_pos(u: float, v: float, map_rect: Rect2) -> Vector2:
	var img_u: float = lerpf(_crop_u0, _crop_u1, clampf(u, 0.0, 1.0))
	var img_v: float = lerpf(_crop_v0, _crop_v1, clampf(v, 0.0, 1.0))
	return Vector2(
		map_rect.position.x + img_u * map_rect.size.x,
		map_rect.position.y + img_v * map_rect.size.y
	)


func _is_teleport_unlocked(teleport_id: String) -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_method("is_teleport_unlocked"):
			return bool(gs.call("is_teleport_unlocked", teleport_id))
		var arr_var: Variant = gs.get("unlocked_teleports")
		if arr_var is Array:
			return (arr_var as Array).has(teleport_id)
		if gs.has_meta("unlocked_teleports"):
			var meta_var: Variant = gs.get_meta("unlocked_teleports")
			if meta_var is Array:
				return (meta_var as Array).has(teleport_id)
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


func _lock_player_controls(lock: bool) -> void:
	var player: Node3D = _resolve_player()
	if player == null:
		return
	if lock:
		var prev_var: Variant = player.get("controls_locked")
		_previous_player_locked = bool(prev_var) if prev_var != null else false
		player.set("controls_locked", true)
	else:
		var dm: Node = get_node_or_null("/root/DialogueManager")
		var sm: Node = get_node_or_null("/root/SceneManager")
		if (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
			return
		player.set("controls_locked", _previous_player_locked)


func _set_feedback(msg: String, color: Color) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = msg
	_feedback_label.add_theme_color_override("font_color", color)


func _play_sfx(method_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method(method_name):
		am.call(method_name)


func _play_warp_sfx() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_teleport_warp"):
		am.call("play_teleport_warp")
		return
	if am.has_method("play_arcane_swell"):
		am.call("play_arcane_swell")
	if am.has_method("play_ui_confirm"):
		am.call("play_ui_confirm")


func _fmt_km(val: float) -> String:
	return ("%.2f" % val).replace(".", ",")


func _has_blocking_modal_open() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return false
	if tree.current_scene.find_child("OptionsMenuLayer", true, false) != null:
		return true
	if tree.current_scene.find_child("FallbackTeleportModal", true, false) != null:
		return true
	return false


func _make_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(4)
	return sb
