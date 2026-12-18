extends Node

signal state_changed
signal objective_changed(objective_text: String)

const SAVE_PATH: String = "user://save_nex.json"
const CATALOG_PATH: String = "res://data/customization/catalog.json"

var player_name: String = "Álex"
var appearance: CharacterAppearance = CharacterAppearance.new()

# Prologue progression flags
var alarm_silenced: bool = false
var is_dressed: bool = false
var has_backpack: bool = false
var has_shoes: bool = false
var wakeup_played: bool = false
var exterior_arrival_played: bool = false
var vertical_slice_completed: bool = false

# Location tracking for Continue
var current_scene_path: String = "res://scenes/prologue/bedroom.tscn"
var last_spawn_id: String = "bed_wakeup"

var _catalog_cache: Dictionary = {}


func _ready() -> void:
	load_customization_catalog()


func reset_new_game() -> void:
	player_name = "Álex"
	appearance = CharacterAppearance.new()
	alarm_silenced = false
	is_dressed = false
	has_backpack = false
	has_shoes = false
	wakeup_played = false
	exterior_arrival_played = false
	vertical_slice_completed = false
	current_scene_path = "res://scenes/prologue/bedroom.tscn"
	last_spawn_id = "bed_wakeup"
	emit_state_changed()


func set_flag(flag_name: String, value: bool) -> void:
	match flag_name:
		"alarm_silenced":
			alarm_silenced = value
		"is_dressed":
			is_dressed = value
		"has_backpack":
			has_backpack = value
		"has_shoes":
			has_shoes = value
		"wakeup_played":
			wakeup_played = value
		"exterior_arrival_played":
			exterior_arrival_played = value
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
	if vertical_slice_completed:
		return "Explora la urbanización o vuelve al título"
	if not alarm_silenced:
		return "Apaga el despertador en el escritorio"
	if not is_dressed:
		return "Vístete en el armario blanco"
	if not has_backpack:
		return "Coge tu mochila escolar"
	if not has_shoes:
		if current_scene_path.ends_with("entryway.tscn"):
			return "Ponte tus zapatillas junto al salón"
		return "Baja por el pasillo hacia el recibidor"
	if current_scene_path.ends_with("bedroom.tscn") or current_scene_path.ends_with("hallway.tscn") or current_scene_path.ends_with("entryway.tscn"):
		return "Sal por la puerta principal de casa"
	if current_scene_path.ends_with("building_corridor.tscn"):
		return "Llama al ascensor ORONA para bajar"
	return "Cruza la urbanización y sal por la puerta peatonal"


func load_customization_catalog() -> Dictionary:
	if not _catalog_cache.is_empty():
		return _catalog_cache
	if not FileAccess.file_exists(CATALOG_PATH):
		push_error("[GameState] Missing catalog JSON: " + CATALOG_PATH)
		return {}
	var raw: String = FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_catalog_cache = parsed
	return _catalog_cache


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	var data: Dictionary = {
		"player_name": player_name,
		"appearance": appearance.to_dict(),
		"flags": {
			"alarm_silenced": alarm_silenced,
			"is_dressed": is_dressed,
			"has_backpack": has_backpack,
			"has_shoes": has_shoes,
			"wakeup_played": wakeup_played,
			"exterior_arrival_played": exterior_arrival_played,
			"vertical_slice_completed": vertical_slice_completed,
		},
		"current_scene_path": current_scene_path,
		"last_spawn_id": last_spawn_id,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
		file.close()


func load_game() -> bool:
	if not has_save():
		return false
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	player_name = str(data.get("player_name", "Álex"))
	if data.has("appearance") and data["appearance"] is Dictionary:
		appearance = CharacterAppearance.from_dict(data["appearance"])
	var flags: Dictionary = data.get("flags", {})
	alarm_silenced = bool(flags.get("alarm_silenced", false))
	is_dressed = bool(flags.get("is_dressed", false))
	has_backpack = bool(flags.get("has_backpack", false))
	has_shoes = bool(flags.get("has_shoes", false))
	wakeup_played = bool(flags.get("wakeup_played", false))
	exterior_arrival_played = bool(flags.get("exterior_arrival_played", false))
	vertical_slice_completed = bool(flags.get("vertical_slice_completed", false))
	current_scene_path = str(data.get("current_scene_path", "res://scenes/prologue/bedroom.tscn"))
	last_spawn_id = str(data.get("last_spawn_id", "bed_wakeup"))
	emit_state_changed()
	return true
