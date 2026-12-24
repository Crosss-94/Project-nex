extends Node

signal state_changed
signal objective_changed(objective_text: String)

const SAVE_PATH: String = "user://save_nex.json"
const CHARACTERS_PATH: String = "res://data/characters/characters.json"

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


func _process(delta: float) -> void:
	play_time_seconds += delta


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
	play_time_seconds = float(data.get("play_time_seconds", 0.0))
	var raw_p3: Variant = data.get("current_position_3d", [0.0, 0.0, 0.0])
	if raw_p3 is Array and (raw_p3 as Array).size() >= 3:
		current_position_3d = Vector3(float(raw_p3[0]), float(raw_p3[1]), float(raw_p3[2]))
	current_scene_path = str(data.get("current_scene_path", get_starting_bedroom_scene()))
	last_spawn_id = str(data.get("last_spawn_id", "bed_wakeup"))
	emit_state_changed()
	return true
