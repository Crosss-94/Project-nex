extends Node

## Centralized Save/Load Slot & User Settings Manager for NEX.
## Safely reads/restores GameState and ObjectiveManager properties via dynamic
## introspection so it works seamlessly before and after Phase 2 autoload extensions.

signal settings_changed(cfg: Dictionary)

const SAVE_SLOT_PATH: String = "user://save_slot_0.json"
const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_SCHEMA_VERSION: int = 2
const FPS_OVERLAY_SCENE: PackedScene = preload("res://src/ui/fps_overlay.tscn")

const DEFAULT_SETTINGS: Dictionary = {
	"master_volume": 0.9,
	"sfx_volume": 0.9,
	"music_volume": 0.8,
	"fullscreen": false,
	"dof_mode": 0, # 0 = Desactivada (default nitidez total), 1 = Sutil, 2 = Activada
	"volumetric_fog": false,
	"text_speed": "normal", # "normal" | "fast"
	"show_fps": false,
	"camera_sensitivity": 0.35,
	"camera_invert_y": false,
	"camera_rmb_only": false,
	"show_minimap": true,
}

const KNOWN_GAMESTATE_PROPS: Array[String] = [
	"selected_character",
	"player_name",
	"alarm_silenced",
	"is_dressed",
	"has_shoes",
	"has_backpack",
	"wakeup_played",
	"exterior_arrival_played",
	"class_finished",
	"visited_alley",
	"money_eur",
	"has_nex_game",
	"nex_paid",
	"returning_home_with_nex",
	"entered_home_with_nex_dialogue_done",
	"absorption_cutscene_done",
	"vertical_slice_completed",
	"marcos_door_knocks",
	"current_scene_path",
	"last_spawn_id",
	# Extended Isla A1 / Phase 2 properties (saved & restored if present on GameState)
	"window_lookout_done",
	"arrived_isla_a1",
	"current_is_3d",
	"last_position_2d",
	"last_position_3d",
	"last_facing",
	"discovered_teleports",
	"unlocked_teleports",
	"a1_fog_rle",
	"has_custom_waypoint",
	"custom_waypoint_world",
	"discovered_landmarks",
	"visited_landmarks",
	"story_flags",
	"a1_flags",
	"inventory",
	"play_time_sec",
]

const RUNTIME_ONLY_PREFIXES: Array[String] = [
	"_",
	"pending_",
	"returning_from_",
]

var current_settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var _fps_overlay: CanvasLayer = null


func _ready() -> void:
	_setup_fps_overlay()
	var loaded: Dictionary = load_settings()
	apply_settings(loaded)


func _setup_fps_overlay() -> void:
	if _fps_overlay != null and is_instance_valid(_fps_overlay):
		return
	if FPS_OVERLAY_SCENE == null:
		return
	var inst: Node = FPS_OVERLAY_SCENE.instantiate()
	if inst is CanvasLayer:
		_fps_overlay = inst as CanvasLayer
		_fps_overlay.name = "FpsOverlay"
		add_child(_fps_overlay)


# =============================================================================
# SAVE / LOAD SLOT API
# =============================================================================

func has_save() -> bool:
	if not FileAccess.file_exists(SAVE_SLOT_PATH):
		return false
	var raw: String = FileAccess.get_file_as_string(SAVE_SLOT_PATH)
	if raw.strip_edges().is_empty():
		return false
	var parsed: Variant = JSON.parse_string(raw)
	return parsed is Dictionary and not (parsed as Dictionary).is_empty()


func get_save_metadata() -> Dictionary:
	if not FileAccess.file_exists(SAVE_SLOT_PATH):
		return {}
	var raw: String = FileAccess.get_file_as_string(SAVE_SLOT_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	var data: Dictionary = parsed as Dictionary
	return {
		"selected_character": str(data.get("selected_character", "marcos")),
		"player_name": str(data.get("player_name", "Marcos")),
		"scene_path": str(data.get("scene_path", "")),
		"spawn_id": str(data.get("spawn_id", "default")),
		"is_3d": bool(data.get("is_3d", false)),
		"timestamp": str(data.get("timestamp", "")),
		"version": int(data.get("version", 1)),
	}


func save_game(extra_meta: Dictionary = {}) -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	var gs_state: Dictionary = {}
	var selected_char: String = "marcos"
	var player_name: String = "Marcos"
	var scene_path: String = "res://scenes/prologue/bedroom_marcos.tscn"
	var spawn_id: String = "bed_wakeup"
	var facing: String = "down"

	if gs != null:
		if gs.has_method("encode_a1_fog_rle"):
			gs.call("encode_a1_fog_rle")
		var prop_set: Dictionary = _get_script_property_set(gs)
		# Capture known properties safely via .get()
		for prop_name in KNOWN_GAMESTATE_PROPS:
			if prop_set.has(prop_name):
				var val: Variant = gs.get(prop_name)
				var encoded: Variant = _encode_value(val)
				if encoded != null:
					gs_state[prop_name] = encoded
		# Also capture any additional Phase 2 script variables automatically
		for prop_name_var in prop_set.keys():
			var prop_name: String = str(prop_name_var)
			if gs_state.has(prop_name) or _is_runtime_only_prop(prop_name):
				continue
			var val: Variant = gs.get(prop_name)
			var encoded: Variant = _encode_value(val)
			if encoded != null:
				gs_state[prop_name] = encoded

		var sc_val: Variant = gs.get("selected_character")
		if sc_val is String and not (sc_val as String).is_empty():
			selected_char = sc_val as String
		var pn_val: Variant = gs.get("player_name")
		if pn_val is String and not (pn_val as String).is_empty():
			player_name = pn_val as String
		var sp_val: Variant = gs.get("current_scene_path")
		if sp_val is String and not (sp_val as String).is_empty():
			scene_path = sp_val as String
		var spawn_val: Variant = gs.get("last_spawn_id")
		if spawn_val is String and not (spawn_val as String).is_empty():
			spawn_id = spawn_val as String
		var face_val: Variant = gs.get("last_facing")
		if face_val is String and not (face_val as String).is_empty():
			facing = face_val as String

	# Allow active scene / extra_meta overrides
	if extra_meta.has("scene_path") and not str(extra_meta["scene_path"]).is_empty():
		scene_path = str(extra_meta["scene_path"])
	elif get_tree() != null and get_tree().current_scene != null:
		var cur_path: String = get_tree().current_scene.scene_file_path
		if (
			not cur_path.is_empty()
			and not cur_path.ends_with("title_screen.tscn")
			and not cur_path.ends_with("spectral_creation.tscn")
			and not cur_path.ends_with("window_lookout.tscn")
		):
			scene_path = cur_path

	if extra_meta.has("spawn_id") and not str(extra_meta["spawn_id"]).is_empty():
		spawn_id = str(extra_meta["spawn_id"])
	if extra_meta.has("facing") and not str(extra_meta["facing"]).is_empty():
		facing = str(extra_meta["facing"])

	# Detect 2D vs 3D world and capture player coordinates if available
	var is_3d: bool = scene_path.contains("/world_a1/")
	if extra_meta.has("is_3d"):
		is_3d = bool(extra_meta["is_3d"])
	elif gs != null and _has_property(gs, "current_is_3d"):
		var gs_3d: Variant = gs.get("current_is_3d")
		if gs_3d is bool and (gs_3d as bool):
			is_3d = true

	var has_pos_2d: bool = false
	var pos_2d: Vector2 = Vector2.ZERO
	var has_pos_3d: bool = false
	var pos_3d: Vector3 = Vector3.ZERO

	if extra_meta.has("player_pos_2d") and extra_meta["player_pos_2d"] is Vector2:
		pos_2d = extra_meta["player_pos_2d"] as Vector2
		has_pos_2d = true
	elif gs != null and _has_property(gs, "last_position_2d") and gs.get("last_position_2d") is Vector2:
		pos_2d = gs.get("last_position_2d") as Vector2
		has_pos_2d = pos_2d != Vector2.ZERO

	if extra_meta.has("player_pos_3d") and extra_meta["player_pos_3d"] is Vector3:
		pos_3d = extra_meta["player_pos_3d"] as Vector3
		has_pos_3d = true
		is_3d = true
	elif gs != null and _has_property(gs, "last_position_3d") and gs.get("last_position_3d") is Vector3:
		pos_3d = gs.get("last_position_3d") as Vector3
		has_pos_3d = pos_3d != Vector3.ZERO
	elif gs != null and _has_property(gs, "current_position_3d") and gs.get("current_position_3d") is Vector3:
		pos_3d = gs.get("current_position_3d") as Vector3
		has_pos_3d = pos_3d != Vector3.ZERO

	if get_tree() != null:
		if not has_pos_3d:
			var p3d: Node = get_tree().get_first_node_in_group("player_25d")
			if p3d is Node3D:
				pos_3d = (p3d as Node3D).global_position
				has_pos_3d = true
				is_3d = true
		if not has_pos_2d and not is_3d:
			var p2d: Node = get_tree().get_first_node_in_group("player")
			if p2d is Node2D:
				pos_2d = (p2d as Node2D).global_position
				has_pos_2d = true

	# Serialize ObjectiveManager if registered in /root/ObjectiveManager
	var objectives_data: Dictionary = {}
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("serialize"):
		var ser: Variant = obj_mgr.call("serialize")
		if ser is Dictionary:
			objectives_data = ser as Dictionary

	# Clean extra_meta for JSON storage
	var encoded_meta: Dictionary = {}
	for k in extra_meta.keys():
		var enc: Variant = _encode_value(extra_meta[k])
		if enc != null:
			encoded_meta[str(k)] = enc

	var payload: Dictionary = {
		"version": SAVE_SCHEMA_VERSION,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"selected_character": selected_char,
		"player_name": player_name,
		"scene_path": scene_path,
		"spawn_id": spawn_id,
		"facing": facing,
		"is_3d": is_3d,
		"has_pos_2d": has_pos_2d,
		"player_pos_2d": [pos_2d.x, pos_2d.y],
		"has_pos_3d": has_pos_3d,
		"player_pos_3d": [pos_3d.x, pos_3d.y, pos_3d.z],
		"game_state": gs_state,
		"objectives": objectives_data,
		"extra_meta": encoded_meta,
	}

	var file: FileAccess = FileAccess.open(SAVE_SLOT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SaveManager] Could not open save file for writing: " + SAVE_SLOT_PATH)
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	return true


func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_SLOT_PATH):
		return { "ok": false }
	var raw: String = FileAccess.get_file_as_string(SAVE_SLOT_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_warning("[SaveManager] Corrupt save file at " + SAVE_SLOT_PATH)
		return { "ok": false }
	var data: Dictionary = parsed as Dictionary

	var selected_char: String = str(data.get("selected_character", "marcos"))
	var player_name: String = str(data.get("player_name", "Marcos"))
	var scene_path: String = str(data.get("scene_path", ""))
	var spawn_id: String = str(data.get("spawn_id", "default"))
	var facing: String = str(data.get("facing", "down"))
	var is_3d: bool = bool(data.get("is_3d", scene_path.contains("/world_a1/")))
	var has_pos_2d: bool = bool(data.get("has_pos_2d", false))
	var pos_2d: Vector2 = _parse_vec2(data.get("player_pos_2d", [0.0, 0.0]))
	var has_pos_3d: bool = bool(data.get("has_pos_3d", false))
	var pos_3d: Vector3 = _parse_vec3(data.get("player_pos_3d", [0.0, 0.0, 0.0]))

	# Restore GameState safely
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_method("select_character"):
			gs.call("select_character", selected_char)
		var prop_set: Dictionary = _get_script_property_set(gs)

		# Support both structured `game_state` and legacy `flags` sub-dictionaries
		var gs_data: Dictionary = {}
		if data.get("game_state") is Dictionary:
			gs_data = data["game_state"] as Dictionary
		elif data.get("flags") is Dictionary:
			gs_data = data["flags"] as Dictionary

		for key_var in gs_data.keys():
			var prop_name: String = str(key_var)
			if _is_runtime_only_prop(prop_name):
				continue
			if not prop_set.has(prop_name):
				continue
			var decoded: Variant = _decode_value(gs_data[key_var], gs.get(prop_name))
			if decoded != null:
				gs.set(prop_name, decoded)

		if not scene_path.is_empty() and prop_set.has("current_scene_path"):
			gs.set("current_scene_path", scene_path)
		if not spawn_id.is_empty() and prop_set.has("last_spawn_id"):
			gs.set("last_spawn_id", spawn_id)
		if has_pos_2d and prop_set.has("last_position_2d"):
			gs.set("last_position_2d", pos_2d)
		if has_pos_3d and prop_set.has("last_position_3d"):
			gs.set("last_position_3d", pos_3d)
		if has_pos_3d and prop_set.has("current_position_3d"):
			gs.set("current_position_3d", pos_3d)
		if prop_set.has("is_in_isla_a1"):
			gs.set("is_in_isla_a1", is_3d)
		if prop_set.has("current_is_3d"):
			gs.set("current_is_3d", is_3d)

		if scene_path.is_empty():
			if gs.has_method("get_starting_bedroom_scene"):
				scene_path = str(gs.call("get_starting_bedroom_scene"))
			else:
				scene_path = "res://scenes/prologue/bedroom_marcos.tscn"

		if gs.has_method("decode_a1_fog_rle") and gs_data.has("a1_fog_rle"):
			gs.call("decode_a1_fog_rle", str(gs_data["a1_fog_rle"]))

		if gs.has_method("emit_state_changed"):
			gs.call("emit_state_changed")

	# Restore ObjectiveManager if present in /root/ObjectiveManager
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null:
		var obj_data: Variant = data.get("objectives", {})
		if obj_data is Dictionary and not (obj_data as Dictionary).is_empty() and obj_mgr.has_method("deserialize"):
			obj_mgr.call("deserialize", obj_data)
		elif obj_mgr.has_method("sync_from_game_state"):
			obj_mgr.call("sync_from_game_state")

	return {
		"ok": true,
		"scene_path": scene_path,
		"spawn_id": spawn_id,
		"facing": facing,
		"is_3d": is_3d,
		"player_pos_2d": pos_2d,
		"player_pos_3d": pos_3d,
		"has_pos_2d": has_pos_2d,
		"has_pos_3d": has_pos_3d,
		"selected_character": selected_char,
		"player_name": player_name,
		"timestamp": str(data.get("timestamp", "")),
	}


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_SLOT_PATH):
		var abs_path: String = ProjectSettings.globalize_path(SAVE_SLOT_PATH)
		var err: Error = DirAccess.remove_absolute(abs_path)
		if err != OK:
			push_warning("[SaveManager] Failed removing save file (%d): %s" % [int(err), abs_path])


# =============================================================================
# USER SETTINGS API
# =============================================================================

func get_default_settings() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func get_settings() -> Dictionary:
	return current_settings.duplicate(true)


func load_settings() -> Dictionary:
	var result: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	var cfg_file: ConfigFile = ConfigFile.new()
	var err: Error = cfg_file.load(SETTINGS_PATH)
	if err == OK:
		result["master_volume"] = cfg_file.get_value("audio", "master_volume", result["master_volume"])
		var schema_ver: int = int(cfg_file.get_value("meta", "schema_version", 1))
		result["sfx_volume"] = cfg_file.get_value("audio", "sfx_volume", result["sfx_volume"])
		result["music_volume"] = cfg_file.get_value("audio", "music_volume", result["music_volume"])
		result["fullscreen"] = cfg_file.get_value("video", "fullscreen", result["fullscreen"])
		if schema_ver < 2:
			# One-time migration from legacy blurry default (dof_mode=1, volumetric_fog=true) to crisp horizon default
			result["dof_mode"] = 0
			result["volumetric_fog"] = false
		else:
			result["dof_mode"] = cfg_file.get_value("video", "dof_mode", result["dof_mode"])
			result["volumetric_fog"] = cfg_file.get_value("video", "volumetric_fog", result["volumetric_fog"])
		result["show_fps"] = cfg_file.get_value("video", "show_fps", result["show_fps"])
		result["text_speed"] = cfg_file.get_value("gameplay", "text_speed", result["text_speed"])
		result["camera_sensitivity"] = cfg_file.get_value("camera", "sensitivity", result["camera_sensitivity"])
		result["camera_invert_y"] = cfg_file.get_value("camera", "invert_y", result["camera_invert_y"])
		result["camera_rmb_only"] = cfg_file.get_value("camera", "rmb_only", result["camera_rmb_only"])
		result["show_minimap"] = cfg_file.get_value("hud", "show_minimap", result["show_minimap"])
		if schema_ver < 2:
			cfg_file.set_value("meta", "schema_version", 2)
			cfg_file.set_value("video", "dof_mode", 0)
			cfg_file.set_value("video", "volumetric_fog", false)
			cfg_file.save(SETTINGS_PATH)
	result = _sanitize_settings(result)
	current_settings = result.duplicate(true)
	return result


func save_settings(cfg: Dictionary) -> void:
	var clean: Dictionary = _sanitize_settings(cfg)
	var cfg_file: ConfigFile = ConfigFile.new()
	cfg_file.set_value("meta", "schema_version", 2)
	cfg_file.set_value("audio", "master_volume", clean["master_volume"])
	cfg_file.set_value("audio", "sfx_volume", clean["sfx_volume"])
	cfg_file.set_value("audio", "music_volume", clean["music_volume"])
	cfg_file.set_value("video", "fullscreen", clean["fullscreen"])
	cfg_file.set_value("video", "dof_mode", clean["dof_mode"])
	cfg_file.set_value("video", "volumetric_fog", clean["volumetric_fog"])
	cfg_file.set_value("video", "show_fps", clean["show_fps"])
	cfg_file.set_value("gameplay", "text_speed", clean["text_speed"])
	cfg_file.set_value("camera", "sensitivity", clean["camera_sensitivity"])
	cfg_file.set_value("camera", "invert_y", clean["camera_invert_y"])
	cfg_file.set_value("camera", "rmb_only", clean["camera_rmb_only"])
	cfg_file.set_value("hud", "show_minimap", clean["show_minimap"])

	var err: Error = cfg_file.save(SETTINGS_PATH)
	if err != OK:
		push_warning("[SaveManager] Could not save settings (%d): %s" % [int(err), SETTINGS_PATH])
	apply_settings(clean)


func apply_settings(cfg: Dictionary) -> void:
	var clean: Dictionary = _sanitize_settings(cfg)
	current_settings = clean.duplicate(true)

	# 1. Audio volumes
	_apply_bus_volume("Master", float(clean["master_volume"]))
	_apply_bus_volume("SFX", float(clean["sfx_volume"]))
	_apply_bus_volume("Music", float(clean["music_volume"]))

	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("apply_volume_settings"):
			audio_mgr.call(
				"apply_volume_settings",
				float(clean["master_volume"]),
				float(clean["sfx_volume"]),
				float(clean["music_volume"])
			)
		else:
			if audio_mgr.has_method("set_sfx_volume"):
				audio_mgr.call("set_sfx_volume", float(clean["sfx_volume"]))
			if audio_mgr.has_method("set_music_volume"):
				audio_mgr.call("set_music_volume", float(clean["music_volume"]))

	# 2. Display mode (skip in headless mode)
	if DisplayServer.get_name() != "headless":
		var want_fs: bool = bool(clean["fullscreen"])
		var cur_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
		var is_fs: bool = (
			cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
			or cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		)
		if want_fs and not is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not want_fs and is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

	# 3. Dialogue text speed hook (if DialogueManager exposes setter)
	var dlg_mgr: Node = get_node_or_null("/root/DialogueManager")
	if dlg_mgr != null and dlg_mgr.has_method("set_text_speed"):
		dlg_mgr.call("set_text_speed", str(clean["text_speed"]))

	# 4. Active HD-2D environment hooks (DoF + Volumetric Fog)
	if get_tree() != null:
		for env_node in get_tree().get_nodes_in_group("hd2d_environment"):
			if env_node.has_method("apply_settings"):
				env_node.call("apply_settings", clean)
			elif env_node.has_method("apply_graphics_settings"):
				env_node.call("apply_graphics_settings", int(clean["dof_mode"]), bool(clean["volumetric_fog"]))

	# 5. FPS overlay
	_setup_fps_overlay()
	if _fps_overlay != null and _fps_overlay.has_method("set_enabled"):
		_fps_overlay.call("set_enabled", bool(clean["show_fps"]))

	settings_changed.emit(current_settings.duplicate(true))


# =============================================================================
# INTERNAL HELPERS
# =============================================================================

func _sanitize_settings(raw: Dictionary) -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	out["master_volume"] = clampf(float(raw.get("master_volume", out["master_volume"])), 0.0, 1.0)
	out["sfx_volume"] = clampf(float(raw.get("sfx_volume", out["sfx_volume"])), 0.0, 1.0)
	out["music_volume"] = clampf(float(raw.get("music_volume", out["music_volume"])), 0.0, 1.0)
	out["fullscreen"] = bool(raw.get("fullscreen", out["fullscreen"]))
	out["dof_mode"] = clampi(int(raw.get("dof_mode", out["dof_mode"])), 0, 2)
	out["volumetric_fog"] = bool(raw.get("volumetric_fog", out["volumetric_fog"]))
	var speed_str: String = str(raw.get("text_speed", out["text_speed"])).to_lower()
	out["text_speed"] = "fast" if speed_str == "fast" else "normal"
	out["show_fps"] = bool(raw.get("show_fps", out["show_fps"]))
	out["camera_sensitivity"] = clampf(float(raw.get("camera_sensitivity", out["camera_sensitivity"])), 0.10, 1.50)
	out["camera_invert_y"] = bool(raw.get("camera_invert_y", out["camera_invert_y"]))
	out["camera_rmb_only"] = bool(raw.get("camera_rmb_only", out["camera_rmb_only"]))
	out["show_minimap"] = bool(raw.get("show_minimap", out["show_minimap"]))
	return out


func _apply_bus_volume(bus_name: String, linear_vol: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(linear_vol, 0.0, 1.0)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func _get_script_property_set(target: Object) -> Dictionary:
	var props: Dictionary = {}
	for info in target.get_property_list():
		if info is Dictionary:
			var usage: int = int(info.get("usage", 0))
			if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				var pname: String = str(info.get("name", ""))
				if not pname.is_empty():
					props[pname] = true
	return props


func _has_property(target: Object, prop_name: String) -> bool:
	return _get_script_property_set(target).has(prop_name)


func _is_runtime_only_prop(prop_name: String) -> bool:
	for prefix in RUNTIME_ONLY_PREFIXES:
		if prop_name.begins_with(prefix):
			return true
	return false


func _encode_value(val: Variant) -> Variant:
	match typeof(val):
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return val
		TYPE_VECTOR2:
			var v2: Vector2 = val as Vector2
			return { "__vec2": [v2.x, v2.y] }
		TYPE_VECTOR3:
			var v3: Vector3 = val as Vector3
			return { "__vec3": [v3.x, v3.y, v3.z] }
		TYPE_ARRAY:
			var arr: Array = []
			for item in (val as Array):
				var enc: Variant = _encode_value(item)
				if enc != null:
					arr.append(enc)
			return arr
		TYPE_PACKED_STRING_ARRAY:
			var p_arr: Array = []
			for s in (val as PackedStringArray):
				p_arr.append(s)
			return p_arr
		TYPE_DICTIONARY:
			var out_d: Dictionary = {}
			var src_d: Dictionary = val as Dictionary
			for k in src_d.keys():
				var enc_v: Variant = _encode_value(src_d[k])
				if enc_v != null:
					out_d[str(k)] = enc_v
			return out_d
		_:
			return null


func _decode_value(raw: Variant, current_val: Variant) -> Variant:
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("__vec2"):
			return _parse_vec2(d["__vec2"])
		if d.has("__vec3"):
			return _parse_vec3(d["__vec3"])
		var out_d: Dictionary = {}
		for k in d.keys():
			out_d[k] = _decode_value(d[k], null)
		return out_d
	if raw is Array:
		var out_a: Array = []
		for item in (raw as Array):
			out_a.append(_decode_value(item, null))
		if current_val is PackedStringArray:
			var psa: PackedStringArray = PackedStringArray()
			for s in out_a:
				psa.append(str(s))
			return psa
		if current_val is Array and (current_val as Array).is_typed():
			var cur_arr: Array = current_val as Array
			var typed_builtin: int = cur_arr.get_typed_builtin()
			var typed_out: Array = Array([], typed_builtin, cur_arr.get_typed_class_name(), cur_arr.get_typed_script())
			for elem in out_a:
				if typed_builtin == TYPE_STRING:
					typed_out.append(str(elem))
				elif typed_builtin == TYPE_INT:
					typed_out.append(int(elem))
				elif typed_builtin == TYPE_FLOAT:
					typed_out.append(float(elem))
				elif typed_builtin == TYPE_BOOL:
					typed_out.append(bool(elem))
				else:
					typed_out.append(elem)
			return typed_out
		return out_a
	match typeof(current_val):
		TYPE_BOOL:
			return bool(raw)
		TYPE_INT:
			return int(raw)
		TYPE_FLOAT:
			return float(raw)
		TYPE_STRING:
			return str(raw)
		TYPE_VECTOR2:
			return _parse_vec2(raw)
		TYPE_VECTOR3:
			return _parse_vec3(raw)
		_:
			return raw


func _parse_vec2(raw: Variant) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array and (raw as Array).size() >= 2:
		var a: Array = raw as Array
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.ZERO


func _parse_vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array and (raw as Array).size() >= 3:
		var a: Array = raw as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO
