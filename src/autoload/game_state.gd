extends Node

signal state_changed
signal objective_changed(objective_text: String)
signal fog_updated
signal waypoint_changed(active: bool, world_pos: Vector2)

const SAVE_PATH: String = "user://save_nex.json"
const CHARACTERS_PATH: String = "res://data/characters/characters.json"
const A1_OVERWORLD_W_M: float = 6250.0
const A1_OVERWORLD_H_M: float = 7500.0
const A1_FOG_W: int = 256
const A1_FOG_H: int = 308

enum OutfitState { PAJAMAS, DRESSED_NO_SHOES, DRESSED_WITH_SHOES }

var selected_character: String = "marcos"
var player_name: String = "Marcos"

# Prologue progression flags (identical story flow for both Marcos and Hector)
var alarm_silenced: bool = false
var is_dressed: bool = false
var has_shoes: bool = false
var has_backpack: bool = false
var wakeup_played: bool = false
var exterior_arrival_played: bool = false
var class_finished: bool = false
var visited_alley: bool = false
var money_eur: int = 30
var has_nex_game: bool = false
var nex_paid: bool = false
var returning_home_with_nex: bool = false
var entered_home_with_nex_dialogue_done: bool = false
var absorption_cutscene_done: bool = false
var is_in_isla_a1: bool = false
var a1_arrival_played: bool = false
var window_lookout_seen: bool = false
var unlocked_teleports: Array[String] = []
var current_position_3d: Vector3 = Vector3.ZERO
var play_time_seconds: float = 0.0
var text_speed: String = "normal"
var vertical_slice_completed: bool = false
var marcos_door_knocks: int = 0

# Persistent Isla A1 Fog of War (256x308 L8 mask) & custom map waypoint
var a1_fog_rle: String = ""
var has_custom_waypoint: bool = false
var custom_waypoint_world: Vector2 = Vector2.ZERO
var _a1_fog_bytes: PackedByteArray = PackedByteArray()
var _a1_fog_dirty_rle: bool = false

# Runtime-only cutscene handoff flags (not persisted to save file)
var pending_lightning_cutscene: bool = false
var returning_from_lightning_cutscene: bool = false

# Location tracking
var current_scene_path: String = "res://scenes/prologue/bedroom_marcos.tscn"
var last_spawn_id: String = "bed_wakeup"

var _characters_cache: Dictionary = {}


func _ready() -> void:
	load_characters_catalog()
	select_character("marcos")
	ensure_a1_fog_initialized()


func _process(delta: float) -> void:
	play_time_seconds += delta


# =============================================================================
# ISLA A1 FOG OF WAR & CUSTOM WAYPOINT
# =============================================================================

func ensure_a1_fog_initialized() -> void:
	var expected: int = A1_FOG_W * A1_FOG_H
	if _a1_fog_bytes.size() == expected:
		return
	_a1_fog_bytes.resize(expected)
	_a1_fog_bytes.fill(0)
	if not a1_fog_rle.is_empty():
		decode_a1_fog_rle(a1_fog_rle)


func reset_a1_fog() -> void:
	var expected: int = A1_FOG_W * A1_FOG_H
	_a1_fog_bytes.resize(expected)
	_a1_fog_bytes.fill(0)
	a1_fog_rle = ""
	_a1_fog_dirty_rle = false
	has_custom_waypoint = false
	custom_waypoint_world = Vector2.ZERO
	fog_updated.emit()
	waypoint_changed.emit(false, Vector2.ZERO)


func reveal_all_a1_fog() -> void:
	ensure_a1_fog_initialized()
	_a1_fog_bytes.fill(255)
	_a1_fog_dirty_rle = true
	fog_updated.emit()


func reveal_a1_fog_world(wx: float, wz: float, radius_m: float = 280.0) -> bool:
	ensure_a1_fog_initialized()
	var u: float = clampf((wx + A1_OVERWORLD_W_M * 0.5) / A1_OVERWORLD_W_M, 0.0, 1.0)
	var v: float = clampf((wz + A1_OVERWORLD_H_M * 0.5) / A1_OVERWORLD_H_M, 0.0, 1.0)
	return reveal_a1_fog_uv(u, v, radius_m / A1_OVERWORLD_W_M, radius_m / A1_OVERWORLD_H_M)


func reveal_a1_fog_uv(u: float, v: float, rad_u: float, rad_v: float) -> bool:
	ensure_a1_fog_initialized()
	var cx: float = u * float(A1_FOG_W - 1)
	var cy: float = v * float(A1_FOG_H - 1)
	var rx: float = maxf(rad_u * float(A1_FOG_W), 2.5)
	var ry: float = maxf(rad_v * float(A1_FOG_H), 2.5)
	var x0: int = clampi(int(floorf(cx - rx - 1.0)), 0, A1_FOG_W - 1)
	var x1: int = clampi(int(ceilf(cx + rx + 1.0)), 0, A1_FOG_W - 1)
	var y0: int = clampi(int(floorf(cy - ry - 1.0)), 0, A1_FOG_H - 1)
	var y1: int = clampi(int(ceilf(cy + ry + 1.0)), 0, A1_FOG_H - 1)
	var changed: bool = false
	for y in range(y0, y1 + 1):
		var dy: float = (float(y) - cy) / ry
		var dy2: float = dy * dy
		if dy2 >= 1.0:
			continue
		var row_off: int = y * A1_FOG_W
		for x in range(x0, x1 + 1):
			var dx: float = (float(x) - cx) / rx
			var d2: float = dx * dx + dy2
			if d2 >= 1.0:
				continue
			var d: float = sqrt(d2)
			var val_f: float = 1.0 if d <= 0.58 else clampf(1.0 - (d - 0.58) / 0.42, 0.0, 1.0)
			val_f = val_f * val_f * (3.0 - 2.0 * val_f)
			var target: int = clampi(int(round(val_f * 255.0)), 0, 255)
			var idx: int = row_off + x
			if target > _a1_fog_bytes[idx]:
				_a1_fog_bytes[idx] = target
				changed = true
	if changed:
		_a1_fog_dirty_rle = true
		fog_updated.emit()
	return changed


func is_a1_fog_revealed_uv(u: float, v: float, threshold: int = 44) -> bool:
	ensure_a1_fog_initialized()
	var px: int = clampi(int(round(clampf(u, 0.0, 1.0) * float(A1_FOG_W - 1))), 0, A1_FOG_W - 1)
	var py: int = clampi(int(round(clampf(v, 0.0, 1.0) * float(A1_FOG_H - 1))), 0, A1_FOG_H - 1)
	return int(_a1_fog_bytes[py * A1_FOG_W + px]) >= threshold


func get_a1_fog_explored_ratio() -> float:
	ensure_a1_fog_initialized()
	var total: int = _a1_fog_bytes.size()
	if total <= 0:
		return 0.0
	var lit: int = 0
	for i in range(0, total, 4):
		if int(_a1_fog_bytes[i]) >= 64:
			lit += 1
	return clampf(float(lit) / float(maxi(total / 4, 1)), 0.0, 1.0)


func get_a1_fog_image() -> Image:
	ensure_a1_fog_initialized()
	return Image.create_from_data(A1_FOG_W, A1_FOG_H, false, Image.FORMAT_L8, _a1_fog_bytes)


func encode_a1_fog_rle() -> String:
	ensure_a1_fog_initialized()
	if not _a1_fog_dirty_rle and not a1_fog_rle.is_empty():
		return a1_fog_rle
	const HEX: String = "0123456789ABCDEF"
	var parts: PackedStringArray = PackedStringArray()
	var n: int = _a1_fog_bytes.size()
	var i: int = 0
	while i < n:
		var q: int = int(_a1_fog_bytes[i]) >> 4
		var run: int = 1
		while i + run < n and (int(_a1_fog_bytes[i + run]) >> 4) == q:
			run += 1
		parts.append("%s%d" % [HEX[q], run])
		i += run
	a1_fog_rle = ";".join(parts)
	_a1_fog_dirty_rle = false
	return a1_fog_rle


func decode_a1_fog_rle(encoded: String) -> void:
	var expected: int = A1_FOG_W * A1_FOG_H
	_a1_fog_bytes.resize(expected)
	_a1_fog_bytes.fill(0)
	a1_fog_rle = encoded
	_a1_fog_dirty_rle = false
	if encoded.is_empty():
		fog_updated.emit()
		return
	var tokens: PackedStringArray = encoded.split(";", false)
	var cursor: int = 0
	for tok in tokens:
		if tok.length() < 2:
			continue
		var hex_char: String = tok.substr(0, 1).to_upper()
		var q: int = "0123456789ABCDEF".find(hex_char)
		if q < 0:
			continue
		var run: int = int(tok.substr(1))
		var byte_val: int = q * 17
		var end_idx: int = mini(cursor + run, expected)
		for k in range(cursor, end_idx):
			_a1_fog_bytes[k] = byte_val
		cursor = end_idx
		if cursor >= expected:
			break
	fog_updated.emit()


func set_custom_waypoint(wx: float, wz: float) -> void:
	has_custom_waypoint = true
	custom_waypoint_world = Vector2(
		clampf(wx, -A1_OVERWORLD_W_M * 0.5, A1_OVERWORLD_W_M * 0.5),
		clampf(wz, -A1_OVERWORLD_H_M * 0.5, A1_OVERWORLD_H_M * 0.5)
	)
	waypoint_changed.emit(true, custom_waypoint_world)
	emit_state_changed()


func clear_custom_waypoint() -> void:
	if not has_custom_waypoint:
		return
	has_custom_waypoint = false
	custom_waypoint_world = Vector2.ZERO
	waypoint_changed.emit(false, Vector2.ZERO)
	emit_state_changed()


func unlock_teleport(tp_id: String) -> bool:
	if tp_id.is_empty():
		return false
	if unlocked_teleports.has(tp_id):
		return false
	unlocked_teleports.append(tp_id)
	emit_state_changed()
	return true


func is_teleport_unlocked(tp_id: String) -> bool:
	return unlocked_teleports.has(tp_id)


func load_characters_catalog() -> Dictionary:
	if not _characters_cache.is_empty():
		return _characters_cache
	if not FileAccess.file_exists(CHARACTERS_PATH):
		push_error("[GameState] Missing characters JSON: " + CHARACTERS_PATH)
		return {}
	var raw: String = FileAccess.get_file_as_string(CHARACTERS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_characters_cache = parsed
	return _characters_cache


func get_character_data(char_id: String = "") -> Dictionary:
	var catalog: Dictionary = load_characters_catalog()
	var key: String = selected_character if char_id.is_empty() else char_id
	if catalog.has(key) and catalog[key] is Dictionary:
		return catalog[key]
	if catalog.has("marcos") and catalog["marcos"] is Dictionary:
		return catalog["marcos"]
	return {
		"id": "marcos",
		"player_name": "Marcos",
		"starting_scene": "res://scenes/prologue/bedroom_marcos.tscn",
		"sprite_dir": "res://assets/sprites/characters/marcos",
		"open_door_id": "marcos_room",
		"closed_door_id": "hector_room",
		"shoe_name": "zapatillas",
	}


func select_character(char_id: String) -> void:
	var catalog: Dictionary = load_characters_catalog()
	selected_character = char_id if catalog.has(char_id) else "marcos"
	var data: Dictionary = get_character_data(selected_character)
	player_name = str(data.get("player_name", "Marcos"))
	current_scene_path = str(data.get("starting_scene", "res://scenes/prologue/bedroom_marcos.tscn"))
	emit_state_changed()


func get_starting_bedroom_scene() -> String:
	return str(get_character_data().get("starting_scene", "res://scenes/prologue/bedroom_marcos.tscn"))


func get_character_sprite_dir(char_id: String = "") -> String:
	return str(get_character_data(char_id).get("sprite_dir", "res://assets/sprites/characters/marcos"))


func get_outfit_state_enum() -> OutfitState:
	if not is_dressed:
		return OutfitState.PAJAMAS
	if not has_shoes:
		return OutfitState.DRESSED_NO_SHOES
	return OutfitState.DRESSED_WITH_SHOES


func get_outfit_state() -> String:
	match get_outfit_state_enum():
		OutfitState.PAJAMAS:
			return "pajamas"
		OutfitState.DRESSED_NO_SHOES:
			return "dressed_no_shoes"
		_:
			return "dressed_with_shoes"


func get_course_label() -> String:
	return str(get_character_data().get("course", "2.º de Bachillerato"))


func get_summer_note() -> String:
	return str(get_character_data().get("summer_note", "tras la selectividad"))


func increment_marcos_door_knocks() -> int:
	marcos_door_knocks += 1
	return marcos_door_knocks


func reset_new_game() -> void:
	selected_character = "marcos"
	player_name = "Marcos"
	alarm_silenced = false
	is_dressed = false
	has_shoes = false
	has_backpack = false
	wakeup_played = false
	exterior_arrival_played = false
	class_finished = false
	visited_alley = false
	money_eur = 30
	has_nex_game = false
	nex_paid = false
	returning_home_with_nex = false
	entered_home_with_nex_dialogue_done = false
	absorption_cutscene_done = false
	is_in_isla_a1 = false
	a1_arrival_played = false
	window_lookout_seen = false
	unlocked_teleports.clear()
	current_position_3d = Vector3.ZERO
	play_time_seconds = 0.0
	vertical_slice_completed = false
	marcos_door_knocks = 0
	reset_a1_fog()
	pending_lightning_cutscene = false
	returning_from_lightning_cutscene = false
	current_scene_path = get_starting_bedroom_scene()
	last_spawn_id = "bed_wakeup"
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("reset"):
		obj_mgr.call("reset")
	emit_state_changed()


func reset_state() -> void:
	reset_new_game()


func pay_for_nex(cost: int = 30) -> bool:
	if money_eur < cost:
		return false
	money_eur = maxi(0, money_eur - cost)
	nex_paid = true
	emit_state_changed()
	save_game()
	return true


func set_flag(flag_name: String, value: bool) -> void:
	match flag_name:
		"alarm_silenced":
			alarm_silenced = value
		"is_dressed":
			is_dressed = value
		"has_shoes":
			has_shoes = value
		"has_backpack":
			has_backpack = value
		"wakeup_played":
			wakeup_played = value
		"exterior_arrival_played":
			exterior_arrival_played = value
		"class_finished":
			class_finished = value
		"visited_alley":
			visited_alley = value
		"has_nex_game":
			has_nex_game = value
		"nex_paid":
			nex_paid = value
		"returning_home_with_nex":
			returning_home_with_nex = value
		"entered_home_with_nex_dialogue_done":
			entered_home_with_nex_dialogue_done = value
		"absorption_cutscene_done":
			absorption_cutscene_done = value
		"is_in_isla_a1":
			is_in_isla_a1 = value
		"a1_arrival_played":
			a1_arrival_played = value
		"window_lookout_seen":
			window_lookout_seen = value
		"vertical_slice_completed":
			vertical_slice_completed = value
		_:
			push_warning("[GameState] Unknown flag: " + flag_name)
	emit_state_changed()
	save_game()


func emit_state_changed() -> void:
	state_changed.emit()
	objective_changed.emit(get_current_objective())


func get_current_objective() -> String:
	if is_in_isla_a1 or current_scene_path.begins_with("res://scenes/world_a1/"):
		if current_scene_path.ends_with("ciudad_central_a1.tscn"):
			return "Explora Ciudad Central y acércate a la Torre del Núcleo"
		return "Dirígete a Ciudad Central y descubre el Núcleo"
	if absorption_cutscene_done or vertical_slice_completed:
		return "Explora Isla A1 y descubre el secreto del Núcleo"
	if returning_home_with_nex:
		return "Ve a tu habitación e inserta NEX en el PC"
	if not alarm_silenced:
		return "Apaga el despertador en el escritorio"
	if not is_dressed:
		return "Vístete en el armario blanco"
	if not has_shoes or not has_backpack:
		if current_scene_path.ends_with("entryway.tscn"):
			if not has_shoes and not has_backpack:
				return "Ponte las zapatillas y coge tu mochila"
			elif not has_shoes:
				return "Ponte tus zapatillas junto al salón"
			else:
				return "Coge tu mochila escolar en el recibidor"
		return "Baja por el pasillo hacia el recibidor"
	if current_scene_path.ends_with("game_store_interior.tscn"):
		if nex_paid:
			return "Sal de la tienda para volver a casa"
		if has_nex_game:
			return "Paga NEX en caja (30 €)"
		return "Encuentra NEX en el expositor amarillo"
	if current_scene_path.ends_with("classroom.tscn"):
		return "Aguanta en clase hasta que suene el timbre"
	if current_scene_path.ends_with("alley_game_store_plaza.tscn"):
		return "Entra en la tienda de videojuegos"
	if current_scene_path.ends_with("alley_corridor.tscn"):
		return "Avanza por el callejón hacia el este"
	if class_finished:
		return "Ve al callejón junto a CaixaBank hacia la tienda de videojuegos"
	if current_scene_path.contains("bedroom") or current_scene_path.ends_with("hallway.tscn") or current_scene_path.ends_with("entryway.tscn"):
		return "Sal por la puerta principal de casa"
	if current_scene_path.ends_with("building_corridor.tscn"):
		return "Llama al ascensor ORONA para bajar"
	if current_scene_path.ends_with("building_exterior.tscn"):
		return "Sal por la puerta peatonal y sigue la acera a la izquierda"
	if current_scene_path.ends_with("school_route_01.tscn"):
		return "Cruza el parque hacia el paso de cebra de C. Granada"
	if current_scene_path.ends_with("plaza_bk_vips.tscn"):
		return "Cruza la plaza entre Burger King y VIPS"
	if current_scene_path.ends_with("mercadona_street.tscn"):
		return "Recorre la acera del Mercadona hacia CaixaBank y el instituto"
	if current_scene_path.ends_with("school_route_03.tscn"):
		return "Continúa por el paseo arbolado hasta el instituto"
	if current_scene_path.ends_with("school_exterior.tscn"):
		return "Entra al instituto para empezar la clase"
	return "Sigue el camino hasta el instituto"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	var data: Dictionary = {
		"selected_character": selected_character,
		"player_name": player_name,
		"flags": {
			"alarm_silenced": alarm_silenced,
			"is_dressed": is_dressed,
			"has_shoes": has_shoes,
			"has_backpack": has_backpack,
			"wakeup_played": wakeup_played,
			"exterior_arrival_played": exterior_arrival_played,
			"class_finished": class_finished,
			"visited_alley": visited_alley,
			"money_eur": money_eur,
			"has_nex_game": has_nex_game,
			"nex_paid": nex_paid,
			"returning_home_with_nex": returning_home_with_nex,
			"entered_home_with_nex_dialogue_done": entered_home_with_nex_dialogue_done,
			"absorption_cutscene_done": absorption_cutscene_done,
			"is_in_isla_a1": is_in_isla_a1,
			"a1_arrival_played": a1_arrival_played,
			"window_lookout_seen": window_lookout_seen,
			"vertical_slice_completed": vertical_slice_completed,
			"marcos_door_knocks": marcos_door_knocks,
		},
		"unlocked_teleports": unlocked_teleports,
		"a1_fog_rle": encode_a1_fog_rle(),
		"has_custom_waypoint": has_custom_waypoint,
		"custom_waypoint_world": [custom_waypoint_world.x, custom_waypoint_world.y],
		"play_time_seconds": play_time_seconds,
		"current_position_3d": [current_position_3d.x, current_position_3d.y, current_position_3d.z],
		"current_scene_path": current_scene_path,
		"last_spawn_id": last_spawn_id,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
		file.close()
	var sm: Node = get_node_or_null("/root/SaveManager")
	if (
		sm != null
		and sm.has_method("save_game")
		and (current_scene_path.begins_with("res://scenes/prologue/") or current_scene_path.begins_with("res://scenes/world_a1/"))
		and not current_scene_path.ends_with("window_lookout.tscn")
	):
		sm.call("save_game", {"scene_path": current_scene_path, "spawn_id": last_spawn_id})


func load_game() -> bool:
	if not has_save():
		return false
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	select_character(str(data.get("selected_character", "marcos")))
	var flags: Dictionary = data.get("flags", {})
	alarm_silenced = bool(flags.get("alarm_silenced", false))
	is_dressed = bool(flags.get("is_dressed", false))
	has_shoes = bool(flags.get("has_shoes", false))
	has_backpack = bool(flags.get("has_backpack", false))
	wakeup_played = bool(flags.get("wakeup_played", false))
	exterior_arrival_played = bool(flags.get("exterior_arrival_played", false))
	class_finished = bool(flags.get("class_finished", false))
	visited_alley = bool(flags.get("visited_alley", false))
	money_eur = int(flags.get("money_eur", 30))
	has_nex_game = bool(flags.get("has_nex_game", false))
	nex_paid = bool(flags.get("nex_paid", false))
	returning_home_with_nex = bool(flags.get("returning_home_with_nex", false))
	entered_home_with_nex_dialogue_done = bool(flags.get("entered_home_with_nex_dialogue_done", false))
	absorption_cutscene_done = bool(flags.get("absorption_cutscene_done", false))
	is_in_isla_a1 = bool(flags.get("is_in_isla_a1", false))
	a1_arrival_played = bool(flags.get("a1_arrival_played", false))
	window_lookout_seen = bool(flags.get("window_lookout_seen", false))
	vertical_slice_completed = bool(flags.get("vertical_slice_completed", false))
	marcos_door_knocks = int(flags.get("marcos_door_knocks", 0))
	unlocked_teleports.clear()
	var raw_tps: Variant = data.get("unlocked_teleports", [])
	if raw_tps is Array:
		for tp in raw_tps:
			unlocked_teleports.append(str(tp))
	decode_a1_fog_rle(str(data.get("a1_fog_rle", "")))
	has_custom_waypoint = bool(data.get("has_custom_waypoint", false))
	var raw_wp: Variant = data.get("custom_waypoint_world", [0.0, 0.0])
	if raw_wp is Array and (raw_wp as Array).size() >= 2:
		custom_waypoint_world = Vector2(float(raw_wp[0]), float(raw_wp[1]))
	else:
		custom_waypoint_world = Vector2.ZERO
	play_time_seconds = float(data.get("play_time_seconds", 0.0))
	var raw_p3: Variant = data.get("current_position_3d", [0.0, 0.0, 0.0])
	if raw_p3 is Array and (raw_p3 as Array).size() >= 3:
		current_position_3d = Vector3(float(raw_p3[0]), float(raw_p3[1]), float(raw_p3[2]))
	current_scene_path = str(data.get("current_scene_path", get_starting_bedroom_scene()))
	last_spawn_id = str(data.get("last_spawn_id", "bed_wakeup"))
	emit_state_changed()
	return true
