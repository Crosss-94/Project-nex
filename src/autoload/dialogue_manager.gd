extends Node

signal dialogue_started(dialogue_id: String)
signal dialogue_finished(dialogue_id: String)

const DIALOGUE_BOX_SCENE: PackedScene = preload("res://src/ui/dialogue_box.tscn")

var is_active: bool = false
var text_speed: String = "normal"
var _entries: Dictionary = {}
var _canvas_layer: CanvasLayer = null
var _dialogue_box: Control = null
var _current_id: String = ""
var _queue: Array[Dictionary] = []
var _index: int = 0


func _ready() -> void:
	_load_dialogue_file("res://data/dialogue/spectral_creation.json")
	_load_dialogue_file("res://data/dialogue/prologue.json")
	_load_dialogue_file("res://data/dialogue/classroom.json")
	_load_dialogue_file("res://data/dialogue/game_store.json")
	_load_dialogue_file("res://data/dialogue/isla_a1_story.json")

	_canvas_layer = CanvasLayer.new()
	_canvas_layer.layer = 60
	add_child(_canvas_layer)

	_dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	_canvas_layer.add_child(_dialogue_box)
	_dialogue_box.visible = false
	_dialogue_box.advance_requested.connect(_on_advance_requested)


func set_text_speed(speed: String) -> void:
	text_speed = "fast" if speed.to_lower() == "fast" else "normal"
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("text_speed", text_speed)


func _load_dialogue_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("[DialogueManager] Missing dialogue file: " + path)
		return
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		for key in parsed.keys():
			_entries[key] = parsed[key]


func start_dialogue(dialogue_id: String) -> void:
	if not _entries.has(dialogue_id):
		push_warning("[DialogueManager] Unknown dialogue ID: " + dialogue_id)
		return
	var raw_lines: Variant = _entries[dialogue_id]
	if raw_lines is Array:
		start_custom_lines(raw_lines, dialogue_id)


func start_custom_lines(lines: Array, dialogue_id: String = "custom") -> void:
	if lines.is_empty():
		return
	_queue.clear()
	for item in lines:
		if item is Dictionary:
			var speaker: String = _format_text(str(item.get("speaker", "")))
			var text: String = _format_text(str(item.get("text", "")))
			var voice: String = str(item.get("voice", "player"))
			var style: String = str(item.get("style", "normal"))
			_queue.append({"speaker": speaker, "text": text, "voice": voice, "style": style})
	if _queue.is_empty():
		return
	_current_id = dialogue_id
	_index = 0
	is_active = true
	_dialogue_box.visible = true
	dialogue_started.emit(dialogue_id)
	_show_current_line()


func play_and_wait(dialogue_id: String) -> void:
	if not _entries.has(dialogue_id):
		return
	start_dialogue(dialogue_id)
	while is_active:
		await dialogue_finished


func _format_text(raw: String) -> String:
	var result: String = raw.replace("{player_name}", GameState.player_name)
	var shoe_lbl: String = str(GameState.get_character_data().get("shoe_name", "zapatillas"))
	result = result.replace("{shoe_name}", shoe_lbl)
	result = result.replace("{course}", GameState.get_course_label())
	result = result.replace("{summer_note}", GameState.get_summer_note())
	return result


func _show_current_line() -> void:
	if _index >= _queue.size():
		_finish_dialogue()
		return
	var line: Dictionary = _queue[_index]
	_dialogue_box.show_line(
		str(line["speaker"]),
		str(line["text"]),
		str(line["voice"]),
		str(line.get("style", "normal"))
	)


func _on_advance_requested() -> void:
	if not is_active:
		return
	_index += 1
	_show_current_line()


func _finish_dialogue() -> void:
	var finished_id: String = _current_id
	is_active = false
	_current_id = ""
	_queue.clear()
	_dialogue_box.visible = false
	dialogue_finished.emit(finished_id)
