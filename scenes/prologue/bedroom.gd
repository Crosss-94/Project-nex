extends PrologueRoom

const EYELID_SHADER: Shader = preload("res://shaders/eyelid_wakeup.gdshader")

@onready var alarm_sprite: Sprite2D = $YSort/AlarmClockProp/AlarmSprite
@onready var alarm_light: PointLight2D = $YSort/AlarmClockProp/AlarmLight
@onready var pc_desk_prop: StoryProp = $YSort/PCDeskProp
@onready var pc_rgb_light: PointLight2D = get_node_or_null("Lighting/PCRGBLight") as PointLight2D

var _rgb_time: float = 0.0
var _eyelid_layer: CanvasLayer = null
var _eyelid_mat: ShaderMaterial = null
var _cutscene: NexAbsorptionCutscene = null
var _absorption_started: bool = false


func _on_room_ready() -> void:
	GameState.state_changed.connect(_sync_alarm_visuals)
	_sync_alarm_visuals()

	var is_hector_room: bool = name == "BedroomHector"
	if GameState.returning_from_lightning_cutscene:
		GameState.wakeup_played = true
		GameState.alarm_silenced = true
		_sync_alarm_visuals()
		_cutscene = NexAbsorptionCutscene.new()
		add_child(_cutscene)
		_cutscene.setup(self, is_hector_room)
		_cutscene.run_phase_3_shock_sparks_absorption()
		return

	if GameState.returning_home_with_nex:
		# Returning home with NEX: NEVER re-trigger morning wakeup/alarm! Enable PC insertion prompt!
		GameState.wakeup_played = true
		GameState.alarm_silenced = true
		_sync_alarm_visuals()
		if pc_desk_prop != null and not GameState.absorption_cutscene_done:
			pc_desk_prop.dialogue_id = ""
			pc_desk_prop.set_prompt_label("Insertar NEX en el PC")
			pc_desk_prop.interacted.connect(_on_insert_nex_pc)
		return

	if not GameState.wakeup_played:
		_run_wakeup_sequence()
	elif not GameState.alarm_silenced:
		AudioManager.start_alarm_loop()


func _on_insert_nex_pc(_p: Player) -> void:
	if _absorption_started or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_absorption_started = true
	var is_hector_room: bool = name == "BedroomHector"
	_cutscene = NexAbsorptionCutscene.new()
	add_child(_cutscene)
	_cutscene.setup(self, is_hector_room)
	_cutscene.run_phase_1_insert_and_banner()


func _process(delta: float) -> void:
	_rgb_time += delta
	if pc_rgb_light != null:
		var hue: float = fmod(_rgb_time * 0.14, 1.0)
		pc_rgb_light.color = Color.from_hsv(hue, 0.72, 1.0)
	if alarm_light != null and alarm_light.visible:
		alarm_light.energy = 0.55 + 0.45 * absf(sin(_rgb_time * 9.0))


func _sync_alarm_visuals() -> void:
	var active: bool = not GameState.alarm_silenced
	if alarm_sprite != null and alarm_sprite.material is ShaderMaterial:
		(alarm_sprite.material as ShaderMaterial).set_shader_parameter("active", active)
	if alarm_light != null:
		alarm_light.visible = active
	if not active:
		AudioManager.stop_alarm_loop()


func _run_wakeup_sequence() -> void:
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")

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

	AudioManager.start_alarm_loop()
	await get_tree().create_timer(0.35).timeout

	shake_camera(11.0, 0.42)
	var tw: Tween = create_tween()
	tw.tween_method(_set_eyelid_openness, 0.0, 0.36, 0.42).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_eyelid_openness, 0.36, 0.14, 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_eyelid_openness, 0.14, 0.62, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(_set_eyelid_openness, 0.62, 0.42, 0.16).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_eyelid_openness, 0.42, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

	_eyelid_layer.queue_free()
	GameState.set_flag("wakeup_played", true)

	await DialogueManager.play_and_wait("bedroom_wakeup")
	if player != null:
		player.controls_locked = false


func _set_eyelid_openness(val: float) -> void:
	if _eyelid_mat != null:
		_eyelid_mat.set_shader_parameter("openness", val)
