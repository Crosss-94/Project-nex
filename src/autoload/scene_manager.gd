extends Node

signal transition_started
signal transition_finished

enum TransitionStyle {
	WIPE_RIGHT,
	WIPE_LEFT,
	WIPE_UP,
	WIPE_DOWN,
	IRIS,
	FADE,
	ARCANE,
}

const ROOM_SHADER: Shader = preload("res://shaders/room_transition.gdshader")
const ARCANE_SHADER: Shader = preload("res://shaders/arcane_transition.gdshader")

var is_transitioning: bool = false
var pending_spawn_id: String = "default"
var pending_facing: String = ""

var _canvas_layer: CanvasLayer = null
var _room_rect: ColorRect = null
var _arcane_rect: ColorRect = null
var _room_mat: ShaderMaterial = null
var _arcane_mat: ShaderMaterial = null


func _ready() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.layer = 100
	add_child(_canvas_layer)

	_room_rect = ColorRect.new()
	_room_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_rect.visible = false
	_room_mat = ShaderMaterial.new()
	_room_mat.shader = ROOM_SHADER
	_room_mat.set_shader_parameter("progress", 0.0)
	_room_rect.material = _room_mat
	_canvas_layer.add_child(_room_rect)

	_arcane_rect = ColorRect.new()
	_arcane_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arcane_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arcane_rect.visible = false
	_arcane_mat = ShaderMaterial.new()
	_arcane_mat.shader = ARCANE_SHADER
	_arcane_mat.set_shader_parameter("progress", 0.0)
	_arcane_rect.material = _arcane_mat
	_canvas_layer.add_child(_arcane_rect)


func change_scene(
	scene_path: String,
	spawn_id: String = "default",
	style: int = TransitionStyle.FADE,
	facing: String = ""
) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	pending_spawn_id = spawn_id
	pending_facing = facing
	transition_started.emit()

	if style == TransitionStyle.ARCANE:
		await _transition_arcane(scene_path, spawn_id)
	else:
		await _transition_room(scene_path, spawn_id, style)

	is_transitioning = false
	transition_finished.emit()


func _commit_scene_metadata(scene_path: String, spawn_id: String) -> void:
	if scene_path.begins_with("res://scenes/prologue/"):
		GameState.current_scene_path = scene_path
		GameState.last_spawn_id = spawn_id
		GameState.emit_state_changed()
		GameState.save_game()


func _transition_arcane(scene_path: String, spawn_id: String) -> void:
	_arcane_rect.visible = true
	_arcane_mat.set_shader_parameter("progress", 0.0)
	AudioManager.play_arcane_swell()

	var tw_in: Tween = create_tween()
	tw_in.tween_method(
		func(v: float) -> void: _arcane_mat.set_shader_parameter("progress", v),
		0.0, 1.0, 0.72
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw_in.finished

	# Commit scene path & objective ATOMICALLY while screen is covered!
	_commit_scene_metadata(scene_path, spawn_id)
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[SceneManager] Failed changing scene to: " + scene_path)
	await get_tree().process_frame
	await get_tree().process_frame

	var tw_out: Tween = create_tween()
	tw_out.tween_method(
		func(v: float) -> void: _arcane_mat.set_shader_parameter("progress", v),
		1.0, 0.0, 0.65
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished
	_arcane_rect.visible = false


func _transition_room(scene_path: String, spawn_id: String, style: int) -> void:
	_room_rect.visible = true
	var shader_type: int = 0
	var dir_in: Vector2 = Vector2(1.0, 0.0)
	var dir_out: Vector2 = Vector2(-1.0, 0.0)

	match style:
		TransitionStyle.WIPE_RIGHT:
			shader_type = 0
			dir_in = Vector2(1.0, 0.0)
			dir_out = Vector2(-1.0, 0.0)
		TransitionStyle.WIPE_LEFT:
			shader_type = 0
			dir_in = Vector2(-1.0, 0.0)
			dir_out = Vector2(1.0, 0.0)
		TransitionStyle.WIPE_DOWN:
			shader_type = 0
			dir_in = Vector2(0.0, 1.0)
			dir_out = Vector2(0.0, -1.0)
		TransitionStyle.WIPE_UP:
			shader_type = 0
			dir_in = Vector2(0.0, -1.0)
			dir_out = Vector2(0.0, 1.0)
		TransitionStyle.IRIS:
			shader_type = 1
		_:
			shader_type = 2

	_room_mat.set_shader_parameter("transition_type", shader_type)
	_room_mat.set_shader_parameter("direction", dir_in)
	_room_mat.set_shader_parameter("iris_center", Vector2(0.5, 0.5))
	_room_mat.set_shader_parameter("progress", 0.0)

	var tw_in: Tween = create_tween()
	tw_in.tween_method(
		func(v: float) -> void: _room_mat.set_shader_parameter("progress", v),
		0.0, 1.0, 0.36
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_in.finished

	# Commit scene path & objective ATOMICALLY while transition curtain is opaque!
	_commit_scene_metadata(scene_path, spawn_id)
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[SceneManager] Failed changing scene to: " + scene_path)
	await get_tree().process_frame
	await get_tree().process_frame

	if shader_type == 0:
		_room_mat.set_shader_parameter("direction", dir_out)
	var tw_out: Tween = create_tween()
	tw_out.tween_method(
		func(v: float) -> void: _room_mat.set_shader_parameter("progress", v),
		1.0, 0.0, 0.38
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_out.finished
	_room_rect.visible = false
