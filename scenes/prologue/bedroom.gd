extends PrologueRoom

const EYELID_SHADER: Shader = preload("res://shaders/eyelid_wakeup.gdshader")
const WINDOW_LOOKOUT_SCENE_PATH: String = "res://scenes/prologue/window_lookout.tscn"

@onready var alarm_sprite: Sprite2D = $YSort/AlarmClockProp/AlarmSprite
@onready var alarm_light: PointLight2D = $YSort/AlarmClockProp/AlarmLight
@onready var pc_desk_prop: StoryProp = $YSort/PCDeskProp
@onready var window_prop: StoryProp = get_node_or_null("YSort/WindowProp") as StoryProp
@onready var pc_rgb_light: PointLight2D = get_node_or_null("Lighting/PCRGBLight") as PointLight2D
@onready var window_sun_light: PointLight2D = get_node_or_null("Lighting/WindowSunLight") as PointLight2D
@onready var sunbeams_overlay: ColorRect = get_node_or_null("Lighting/SunbeamsOverlay") as ColorRect
@onready var canvas_mod: CanvasModulate = get_node_or_null("CanvasModulate") as CanvasModulate

var _rgb_time: float = 0.0
var _alarm_sync_time: float = 0.0
var _eyelid_layer: CanvasLayer = null
var _eyelid_mat: ShaderMaterial = null
var _cutscene: NexAbsorptionCutscene = null
var _absorption_started: bool = false
var _window_lookout_open: bool = false


func _on_room_ready() -> void:
	GameState.state_changed.connect(_sync_alarm_visuals)
	_sync_alarm_visuals()
	_setup_window_lookout_prop()

	var is_hector_room: bool = name == "BedroomHector"
	if GameState.returning_from_lightning_cutscene:
		GameState.wakeup_played = true
		GameState.alarm_silenced = true
		_sync_alarm_visuals()
		if window_prop != null:
			window_prop.enabled = false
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
			if not pc_desk_prop.interacted.is_connected(_on_insert_nex_pc):
				pc_desk_prop.interacted.connect(_on_insert_nex_pc)
		return

	if not GameState.wakeup_played:
		_run_wakeup_sequence()
	elif not GameState.alarm_silenced:
		_alarm_sync_time = 0.0
		AudioManager.start_alarm_loop()


func _setup_window_lookout_prop() -> void:
	if window_prop == null:
		return
	window_prop.dialogue_id = ""
	window_prop.set_prompt_label("Mirar por la ventana")
	if not window_prop.interacted.is_connected(_on_window_lookout_interacted):
		window_prop.interacted.connect(_on_window_lookout_interacted)


func _on_window_lookout_interacted(_p: Player) -> void:
	if _window_lookout_open or _absorption_started or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if not ResourceLoader.exists(WINDOW_LOOKOUT_SCENE_PATH):
		DialogueManager.start_dialogue("bedroom_window")
		return

	var packed: PackedScene = load(WINDOW_LOOKOUT_SCENE_PATH) as PackedScene
	if packed == null:
		DialogueManager.start_dialogue("bedroom_window")
		return

	_window_lookout_open = true
	if player != null:
		player.controls_locked = true
	if window_prop != null:
		window_prop.set_highlighted(false)

	var hidden_hud: Array[Dictionary] = _hide_objective_hud()

	var lookout: Node = packed.instantiate()
	var wrapper_layer: CanvasLayer = null
	if lookout is CanvasLayer:
		add_child(lookout)
	else:
		wrapper_layer = CanvasLayer.new()
		wrapper_layer.name = "WindowLookoutLayer"
		wrapper_layer.layer = 55
		add_child(wrapper_layer)
		wrapper_layer.add_child(lookout)

	if lookout.has_signal("lookout_closed"):
		await lookout.lookout_closed
	elif lookout.is_inside_tree():
		await lookout.tree_exited

	await get_tree().process_frame
	if wrapper_layer != null and is_instance_valid(wrapper_layer):
		wrapper_layer.queue_free()
	elif is_instance_valid(lookout) and not lookout.is_queued_for_deletion():
		lookout.queue_free()

	while DialogueManager.is_active:
		await DialogueManager.dialogue_finished

	if not _absorption_started:
		_restore_objective_hud(hidden_hud)
		if player != null:
			player.controls_locked = false
	_window_lookout_open = false


func _on_insert_nex_pc(_p: Player) -> void:
	if _absorption_started or _window_lookout_open or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_absorption_started = true
	if window_prop != null:
		window_prop.enabled = false
		window_prop.set_highlighted(false)
	var is_hector_room: bool = name == "BedroomHector"
	_cutscene = NexAbsorptionCutscene.new()
	add_child(_cutscene)
	_cutscene.setup(self, is_hector_room)
	_cutscene.run_phase_1_insert_and_banner()


func _process(delta: float) -> void:
	_rgb_time += delta
	_alarm_sync_time = fmod(_alarm_sync_time + delta, 1.0)
	if pc_rgb_light != null:
		var hue: float = fmod(_rgb_time * 0.14, 1.0)
		pc_rgb_light.color = Color.from_hsv(hue, 0.72, 1.0)
	if alarm_light != null and alarm_light.visible:
		# Sync red bedside alarm LED cleanly to AudioManager's 4-beep digital pattern (1.0 s cycle)
		var beep_on: bool = (
			(_alarm_sync_time >= 0.02 and _alarm_sync_time < 0.11) or
			(_alarm_sync_time >= 0.15 and _alarm_sync_time < 0.24) or
			(_alarm_sync_time >= 0.28 and _alarm_sync_time < 0.37) or
			(_alarm_sync_time >= 0.41 and _alarm_sync_time < 0.50)
		)
		if beep_on:
			alarm_light.energy = 1.18
		elif _alarm_sync_time < 0.52:
			alarm_light.energy = 0.42
		else:
			alarm_light.energy = 0.24 + 0.10 * (sin(_rgb_time * 7.0) * 0.5 + 0.5)


func _sync_alarm_visuals() -> void:
	var active: bool = not GameState.alarm_silenced
	if alarm_sprite != null and alarm_sprite.material is ShaderMaterial:
		(alarm_sprite.material as ShaderMaterial).set_shader_parameter("active", active)
	if alarm_light != null:
		alarm_light.visible = active
	if not active:
		AudioManager.stop_alarm_loop()


func _hide_objective_hud() -> Array[Dictionary]:
	var saved: Array[Dictionary] = []
	var seen: Array[Node] = []
	var candidates: Array[Node] = []
	if objective_hint != null:
		candidates.append(objective_hint)
	var card_node: Node = get_node_or_null("ObjectiveCard")
	if card_node != null:
		candidates.append(card_node)
	for g_node in get_tree().get_nodes_in_group("objective_card"):
		candidates.append(g_node)
	for n in candidates:
		if n == null or not is_instance_valid(n) or seen.has(n):
			continue
		seen.append(n)
		if n.has_method("set_hud_visible"):
			var was_vis: bool = bool(n.call("is_hud_visible")) if n.has_method("is_hud_visible") else true
			saved.append({"node": n, "visible": was_vis, "uses_hud_method": true})
			n.call("set_hud_visible", false, true)
		elif n is CanvasLayer:
			var cl: CanvasLayer = n as CanvasLayer
			saved.append({"node": cl, "visible": cl.visible, "uses_hud_method": false})
			cl.visible = false
		elif n is CanvasItem:
			var ci: CanvasItem = n as CanvasItem
			saved.append({"node": ci, "visible": ci.visible, "uses_hud_method": false})
			ci.visible = false
	return saved


func _restore_objective_hud(saved: Array[Dictionary]) -> void:
	for entry in saved:
		var n: Node = entry.get("node", null) as Node
		var was_vis: bool = bool(entry.get("visible", true))
		if n == null or not is_instance_valid(n):
			continue
		if bool(entry.get("uses_hud_method", false)) and n.has_method("set_hud_visible"):
			n.call("set_hud_visible", was_vis, false)
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = was_vis
		elif n is CanvasItem:
			(n as CanvasItem).visible = was_vis


func _run_wakeup_sequence() -> void:
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")

	var hidden_hud: Array[Dictionary] = _hide_objective_hud()

	# Capture original morning lighting targets for gentle sunlit fade-in
	var target_sun_energy: float = window_sun_light.energy if window_sun_light != null else 0.62
	var target_beams_alpha: float = sunbeams_overlay.modulate.a if sunbeams_overlay != null else 1.0
	var target_mod_color: Color = canvas_mod.color if canvas_mod != null else Color(0.93, 0.91, 0.89, 1.0)

	if window_sun_light != null:
		window_sun_light.energy = 0.06
	if sunbeams_overlay != null:
		sunbeams_overlay.modulate.a = 0.0
	if canvas_mod != null:
		canvas_mod.color = Color(0.56, 0.56, 0.65, 1.0)
	if camera != null:
		camera.zoom = Vector2(1.07, 1.07)
		camera.offset = Vector2(0.0, -8.0)

	_eyelid_layer = CanvasLayer.new()
	_eyelid_layer.name = "WakeupEyelidLayer"
	_eyelid_layer.layer = 50
	add_child(_eyelid_layer)

	# Warm golden morning sunlight haze bleeding gently through half-open eyelids
	var warm_veil: ColorRect = ColorRect.new()
	warm_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	warm_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warm_veil.color = Color(1.0, 0.90, 0.66, 0.28)
	_eyelid_layer.add_child(warm_veil)

	var lid_rect: ColorRect = ColorRect.new()
	lid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	lid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_mat = ShaderMaterial.new()
	_eyelid_mat.shader = EYELID_SHADER
	_eyelid_mat.set_shader_parameter("openness", 0.0)
	_eyelid_mat.set_shader_parameter("softness", 0.16)
	lid_rect.material = _eyelid_mat
	_eyelid_layer.add_child(lid_rect)

	# Alarm starts in darkness; sync timer with the 1.0 s 4-beep digital alarm cycle
	_alarm_sync_time = 0.0
	AudioManager.start_alarm_loop()
	await get_tree().create_timer(0.28).timeout

	# First groggy eyelid slit + warm window sunlight glow + subtle micro focus sway
	shake_camera(5.5, 0.22)
	await get_tree().create_timer(0.22).timeout

	var tw_blink1: Tween = create_tween().set_parallel(true)
	tw_blink1.tween_method(_set_eyelid_openness, 0.0, 0.34, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if window_sun_light != null:
		tw_blink1.tween_property(window_sun_light, "energy", target_sun_energy * 0.45, 0.44).set_trans(Tween.TRANS_SINE)
	if sunbeams_overlay != null:
		tw_blink1.tween_property(sunbeams_overlay, "modulate:a", target_beams_alpha * 0.34, 0.44).set_trans(Tween.TRANS_SINE)
	if canvas_mod != null:
		tw_blink1.tween_property(canvas_mod, "color", target_mod_color.lerp(Color(0.56, 0.56, 0.65, 1.0), 0.55), 0.44)
	if camera != null:
		tw_blink1.tween_property(camera, "offset", Vector2(7.0, -4.0), 0.42).set_trans(Tween.TRANS_SINE)
		tw_blink1.tween_property(camera, "zoom", Vector2(1.045, 1.045), 0.44).set_trans(Tween.TRANS_SINE)
	await tw_blink1.finished

	# Heavy sleepy droop before the second alarm burst hits
	var tw_droop: Tween = create_tween().set_parallel(true)
	tw_droop.tween_method(_set_eyelid_openness, 0.34, 0.08, 0.22).set_trans(Tween.TRANS_SINE)
	if camera != null:
		tw_droop.tween_property(camera, "offset", Vector2(2.0, 2.0), 0.22).set_trans(Tween.TRANS_SINE)
	await tw_droop.finished

	# Sync second wider blink directly with the next alarm burst!
	shake_camera(10.0, 0.32)
	var tw_blink2: Tween = create_tween().set_parallel(true)
	tw_blink2.tween_method(_set_eyelid_openness, 0.08, 0.68, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_blink2.tween_property(warm_veil, "color:a", 0.14, 0.36).set_trans(Tween.TRANS_SINE)
	if window_sun_light != null:
		tw_blink2.tween_property(window_sun_light, "energy", target_sun_energy * 0.84, 0.38).set_trans(Tween.TRANS_SINE)
	if sunbeams_overlay != null:
		tw_blink2.tween_property(sunbeams_overlay, "modulate:a", target_beams_alpha * 0.78, 0.38).set_trans(Tween.TRANS_SINE)
	if canvas_mod != null:
		tw_blink2.tween_property(canvas_mod, "color", target_mod_color.lerp(Color(0.56, 0.56, 0.65, 1.0), 0.18), 0.38)
	if camera != null:
		tw_blink2.tween_property(camera, "zoom", Vector2(1.02, 1.02), 0.38).set_trans(Tween.TRANS_CUBIC)
	await tw_blink2.finished

	# Quick natural refocus blink + micro focus sway settling cleanly onto morning clarity
	var tw_refocus: Tween = create_tween().set_parallel(true)
	tw_refocus.tween_method(_set_eyelid_openness, 0.68, 0.26, 0.14).set_trans(Tween.TRANS_SINE)
	if camera != null:
		tw_refocus.tween_property(camera, "offset", Vector2(-5.0, 2.0), 0.14).set_trans(Tween.TRANS_SINE)
	await tw_refocus.finished

	var tw_open: Tween = create_tween().set_parallel(true)
	tw_open.tween_method(_set_eyelid_openness, 0.26, 1.0, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(warm_veil, "color:a", 0.0, 0.52).set_trans(Tween.TRANS_SINE)
	if window_sun_light != null:
		tw_open.tween_property(window_sun_light, "energy", target_sun_energy, 0.52).set_trans(Tween.TRANS_SINE)
	if sunbeams_overlay != null:
		tw_open.tween_property(sunbeams_overlay, "modulate:a", target_beams_alpha, 0.52).set_trans(Tween.TRANS_SINE)
	if canvas_mod != null:
		tw_open.tween_property(canvas_mod, "color", target_mod_color, 0.52).set_trans(Tween.TRANS_SINE)
	if camera != null:
		tw_open.tween_property(camera, "zoom", Vector2.ONE, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_open.tween_property(camera, "offset", Vector2.ZERO, 0.54).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_open.finished

	if _eyelid_layer != null and is_instance_valid(_eyelid_layer):
		_eyelid_layer.queue_free()
		_eyelid_layer = null
	_eyelid_mat = null

	if camera != null:
		camera.zoom = Vector2.ONE
		camera.offset = Vector2.ZERO

	_restore_objective_hud(hidden_hud)
	GameState.set_flag("wakeup_played", true)

	await DialogueManager.play_and_wait("bedroom_wakeup")
	if player != null:
		player.controls_locked = false


func _set_eyelid_openness(val: float) -> void:
	if _eyelid_mat != null:
		_eyelid_mat.set_shader_parameter("openness", val)
