extends Node2D

const EYELID_SHADER: Shader = preload("res://shaders/eyelid_wakeup.gdshader")
const VIGNETTE_SHADER: Shader = preload("res://shaders/atmosphere_vignette.gdshader")

@onready var camera: Camera2D = $Camera2D

var _eyelid_layer: CanvasLayer = null
var _eyelid_mat: ShaderMaterial = null
var _time: float = 0.0
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0


func _ready() -> void:
	AudioManager.set_ambient("morning")
	_setup_vignette()
	_setup_eyelid_overlay()
	_run_classroom_sequence()


func _setup_vignette() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter("vignette_color", Color(0.06, 0.05, 0.04, 1.0))
	mat.set_shader_parameter("intensity", 0.18)
	mat.set_shader_parameter("softness", 0.62)
	mat.set_shader_parameter("grade_tint", Color(1.0, 0.96, 0.88, 0.04))
	rect.material = mat
	layer.add_child(rect)


func _setup_eyelid_overlay() -> void:
	_eyelid_layer = CanvasLayer.new()
	_eyelid_layer.layer = 50
	add_child(_eyelid_layer)

	var lid_rect: ColorRect = ColorRect.new()
	lid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	lid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_mat = ShaderMaterial.new()
	_eyelid_mat.shader = EYELID_SHADER
	_eyelid_mat.set_shader_parameter("openness", 0.0)
	lid_rect.material = _eyelid_mat
	_eyelid_layer.add_child(lid_rect)


func _process(delta: float) -> void:
	_time += delta
	if camera == null:
		return
	# Subtle classroom breathing / micro Ken Burns (zoom >= 1.008 ensures zero edge reveal)
	var z: float = 1.012 + 0.006 * sin(_time * 0.45)
	camera.zoom = Vector2(z, z)
	var drift: Vector2 = Vector2(sin(_time * 0.32) * 3.5, cos(_time * 0.28) * 2.0)
	if _shake_timer > 0.0:
		_shake_timer -= delta
		var mag: float = _shake_intensity * maxf(0.0, _shake_timer / 0.35)
		camera.offset = drift + Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		camera.offset = drift


func _run_classroom_sequence() -> void:
	# Wait cleanly for SceneManager fade-in to settle, then blink eyes open inside the classroom
	await get_tree().create_timer(0.32).timeout

	var tw: Tween = create_tween()
	tw.tween_method(_set_eyelid_openness, 0.0, 0.42, 0.36).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_eyelid_openness, 0.42, 0.18, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_eyelid_openness, 0.18, 1.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

	if _eyelid_layer != null:
		_eyelid_layer.queue_free()
		_eyelid_layer = null

	await get_tree().create_timer(0.28).timeout

	var dlg_id: String = "classroom_hector" if GameState.selected_character == "hector" else "classroom_marcos"
	await DialogueManager.play_and_wait(dlg_id)

	# Brief silence -> school bell rings!
	await get_tree().create_timer(0.32).timeout
	AudioManager.play_school_bell()
	_shake_intensity = 5.5
	_shake_timer = 0.35

	await get_tree().create_timer(1.55).timeout
	GameState.set_flag("class_finished", true)

	SceneManager.change_scene(
		"res://scenes/prologue/school_exterior.tscn",
		"from_classroom",
		SceneManager.TransitionStyle.FADE,
		"down"
	)


func _set_eyelid_openness(val: float) -> void:
	if _eyelid_mat != null:
		_eyelid_mat.set_shader_parameter("openness", val)
