class_name IslaA1ArrivalCutscene
extends Node

# Cinematic 2.5D HD-2D arrival sequence on Isla A1:
#   1. Deep resonant dark Core hum in pitch blackness
#   2. eyelid_wakeup.gdshader double-blink reveal onto bright warm 2.5D HD-2D sunlight & swaying grass
#   3. Smooth 3D camera orbit & descent framing chibi Marcos / Hector rising on the scenic overlook road
#      with the circular walls of Ciudad Central & blazing cyan Core spire gleaming ahead
#   4. Character-specific arrival dialogue (a1_arrival_marcos / a1_arrival_hector from isla_a1_story.json)
#   5. Smooth glide back to Player25D's standard HD-2D camera angle + 2.39:1 letterbox retract
#   6. Sets GameState.set_flag("a1_arrival_played", true) -> unveils ObjectiveCard (RUMBO AL NÚCLEO (ISLA A1))
#      -> triggers initial auto-save via SaveManager.save_game()!

signal cutscene_started
signal cutscene_finished

const EYELID_SHADER: Shader = preload("res://shaders/eyelid_wakeup.gdshader")
const ISLA_A1_STORY_DIALOGUE_PATH: String = "res://data/dialogue/isla_a1_story.json"

@export var core_focus_fallback: Vector3 = Vector3(0.0, 26.0, 0.0)

var overworld: Node3D = null
var player: Node3D = null
var objective_card: Node = null

var _is_playing: bool = false
var _eyelid_mat: ShaderMaterial = null
var _letterbox_layer: CanvasLayer = null
var _top_bar: ColorRect = null
var _bot_bar: ColorRect = null


func setup(world_node: Node3D, player_node: Node3D, obj_card: Node = null) -> void:
	overworld = world_node
	player = player_node
	if obj_card != null:
		objective_card = obj_card


func start(world_node: Node3D = null, player_node: Node3D = null, obj_card: Node = null) -> void:
	await play(world_node, player_node, obj_card)


func run(world_node: Node3D = null, player_node: Node3D = null, obj_card: Node = null) -> void:
	await play(world_node, player_node, obj_card)


func run_arrival_sequence(world_node: Node3D = null, player_node: Node3D = null, obj_card: Node = null) -> void:
	await play(world_node, player_node, obj_card)


func play(world_node: Node3D = null, player_node: Node3D = null, obj_card: Node = null) -> void:
	if _is_playing:
		return
	if world_node != null:
		overworld = world_node
	if player_node != null:
		player = player_node
	if obj_card != null:
		objective_card = obj_card

	if bool(GameState.get("a1_arrival_played")):
		return

	_resolve_scene_references()
	if overworld == null or player == null:
		push_warning("[IslaA1ArrivalCutscene] Missing overworld or Player25D reference; skipping arrival sequence.")
		GameState.set_flag("a1_arrival_played", true)
		cutscene_finished.emit()
		return

	_is_playing = true
	cutscene_started.emit()

	# Lock Player25D controls & enter cinematic camera mode cleanly
	_set_player_controls_locked(true)
	if player.has_method("set_camera_cinematic"):
		player.call("set_camera_cinematic", true)

	# Hide ObjectiveCard & A1 HUD overlays during arrival cinema (restored smoothly at end!)
	var hidden_hud: Array[Dictionary] = _hide_a1_hud()

	var player_pos: Vector3 = player.global_position
	var city_focus: Vector3 = _find_core_focus_position(player_pos)
	var flat_to_core: Vector3 = Vector3(city_focus.x - player_pos.x, 0.0, city_focus.z - player_pos.z)
	if flat_to_core.length_squared() < 1.0:
		flat_to_core = Vector3(0.0, 0.0, -1.0)
	var forward_dir: Vector3 = flat_to_core.normalized()
	var right_dir: Vector3 = Vector3(-forward_dir.z, 0.0, forward_dir.x).normalized()

	# Orient chibi protagonist toward Ciudad Central & El Núcleo
	if player.has_method("set_facing_direction"):
		player.call("set_facing_direction", _direction_to_facing_string(forward_dir))

	# Capture Player25D's standard HD-2D camera for exact zero-pop return glide
	var player_cam: Camera3D = _find_player_camera()
	var target_cam_tf: Transform3D = player_cam.global_transform if player_cam != null else Transform3D(
		_make_look_basis(player_pos - forward_dir * 9.0 + Vector3(0.0, 7.0, 0.0), player_pos + Vector3(0.0, 1.0, 0.0)),
		player_pos - forward_dir * 9.0 + Vector3(0.0, 7.0, 0.0)
	)
	var target_cam_fov: float = player_cam.fov if player_cam != null else 40.0

	# Subtle chibi rising pose prep (non-destructive: restores exact original sprite offset & scale!)
	var chibi_sprite: Node3D = _find_chibi_sprite(player)
	var orig_sprite_pos: Vector3 = chibi_sprite.position if chibi_sprite != null else Vector3.ZERO
	var orig_sprite_scale: Vector3 = chibi_sprite.scale if chibi_sprite != null else Vector3.ONE
	if chibi_sprite != null:
		chibi_sprite.position = orig_sprite_pos + Vector3(0.0, -0.18, 0.0)
		chibi_sprite.scale = Vector3(orig_sprite_scale.x * 1.06, orig_sprite_scale.y * 0.86, orig_sprite_scale.z)

	# Dedicated cinematic Camera3D so Player25D's internal camera rig stays completely untouched
	var cin_cam: Camera3D = Camera3D.new()
	cin_cam.name = "IslaA1ArrivalCamera"
	cin_cam.fov = 44.0
	cin_cam.near = 0.25
	cin_cam.far = 6500.0
	if player_cam != null:
		cin_cam.cull_mask = player_cam.cull_mask
		cin_cam.environment = player_cam.environment
		cin_cam.attributes = player_cam.attributes
	overworld.add_child(cin_cam)

	# Initial low grass-level waking frame looking across swaying grass toward sunlight & Core spire
	var wake_pos_start: Vector3 = player_pos - forward_dir * 3.8 + right_dir * 1.45 + Vector3(0.0, 1.28, 0.0)
	var wake_look_start: Vector3 = player_pos + forward_dir * 24.0 + Vector3(0.0, 5.4, 0.0)
	cin_cam.global_position = wake_pos_start
	cin_cam.global_basis = _make_look_basis(wake_pos_start, wake_look_start)
	cin_cam.make_current()

	# 2.39:1 cinematic letterbox bars (layer 52, cleanly below DialogueManager layer 60!)
	_build_letterbox_overlay()

	# Eyelid wakeup shader + warm golden HD-2D sunlight bleed veil (layer 58)
	var eyelid_layer: CanvasLayer = CanvasLayer.new()
	eyelid_layer.name = "A1WakeupEyelidLayer"
	eyelid_layer.layer = 58
	overworld.add_child(eyelid_layer)

	var sunlight_veil: ColorRect = ColorRect.new()
	sunlight_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	sunlight_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sunlight_veil.color = Color(1.0, 0.94, 0.78, 0.38)
	eyelid_layer.add_child(sunlight_veil)

	var lid_rect: ColorRect = ColorRect.new()
	lid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	lid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_mat = ShaderMaterial.new()
	_eyelid_mat.shader = EYELID_SHADER
	_eyelid_mat.set_shader_parameter("openness", 0.0)
	_eyelid_mat.set_shader_parameter("softness", 0.16)
	_eyelid_mat.set_shader_parameter("lid_color", Color(0.012, 0.018, 0.036, 1.0))
	lid_rect.material = _eyelid_mat
	eyelid_layer.add_child(lid_rect)

	# =========================================================================
	# BEAT 1 — DARK CORE HUM (~0.80 s)
	# =========================================================================
	var sfx_bus: String = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var core_hum_player: AudioStreamPlayer = AudioStreamPlayer.new()
	core_hum_player.name = "CoreHumPlayer"
	core_hum_player.bus = sfx_bus
	core_hum_player.stream = _make_core_hum_wav()
	core_hum_player.volume_db = -4.0
	add_child(core_hum_player)
	core_hum_player.play()

	await get_tree().create_timer(0.76).timeout

	# =========================================================================
	# BEAT 2 — EYELID WAKEUP BLINK ONTO WARM 2.5D HD-2D SUNLIGHT & GRASS (~1.90 s)
	# =========================================================================
	AudioManager.set_ambient("morning")
	var wake_pos_end: Vector3 = player_pos - forward_dir * 5.2 + right_dir * 1.95 + Vector3(0.0, 2.35, 0.0)
	var wake_look_end: Vector3 = player_pos.lerp(city_focus, 0.30) + Vector3(0.0, 4.6, 0.0)

	# Slow camera lift during the natural double eyelid blink
	var tw_wake_cam: Tween = create_tween()
	tw_wake_cam.tween_method(
		func(t: float) -> void:
			var p: Vector3 = wake_pos_start.lerp(wake_pos_end, t)
			var lk: Vector3 = wake_look_start.lerp(wake_look_end, t)
			cin_cam.global_position = p
			cin_cam.global_basis = _make_look_basis(p, lk),
		0.0, 1.0, 1.85
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var tw_lids: Tween = create_tween()
	tw_lids.tween_method(_set_eyelid_openness, 0.0, 0.34, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_lids.tween_method(_set_eyelid_openness, 0.34, 0.10, 0.22).set_trans(Tween.TRANS_SINE)
	tw_lids.tween_method(_set_eyelid_openness, 0.10, 0.68, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_lids.tween_method(_set_eyelid_openness, 0.68, 0.30, 0.16).set_trans(Tween.TRANS_SINE)
	tw_lids.tween_method(_set_eyelid_openness, 0.30, 1.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var tw_veil: Tween = create_tween()
	tw_veil.tween_property(sunlight_veil, "color:a", 0.18, 0.95).set_trans(Tween.TRANS_SINE)
	tw_veil.tween_property(sunlight_veil, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)

	await tw_lids.finished
	eyelid_layer.queue_free()
	_eyelid_mat = null

	# =========================================================================
	# BEAT 3 — SMOOTH 3D ORBIT & DESCENT FRAMING CHIBI HERO + CIUDAD CENTRAL + CORE (~3.25 s)
	# =========================================================================
	# Chibi protagonist rises cleanly onto their feet on the scenic overlook road
	if chibi_sprite != null and is_instance_valid(chibi_sprite):
		var tw_rise: Tween = create_tween().set_parallel(true)
		tw_rise.tween_property(chibi_sprite, "position", orig_sprite_pos + Vector3(0.0, 0.08, 0.0), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_rise.tween_property(chibi_sprite, "scale", Vector3(orig_sprite_scale.x * 0.97, orig_sprite_scale.y * 1.04, orig_sprite_scale.z), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_rise.chain().set_parallel(true)
		tw_rise.tween_property(chibi_sprite, "position", orig_sprite_pos, 0.24).set_trans(Tween.TRANS_SINE)
		tw_rise.tween_property(chibi_sprite, "scale", orig_sprite_scale, 0.24).set_trans(Tween.TRANS_SINE)

	# Fade down the dark Core hum gently as the sunlit vista opens
	var tw_hum_fade: Tween = create_tween()
	tw_hum_fade.tween_property(core_hum_player, "volume_db", -28.0, 2.2).set_trans(Tween.TRANS_SINE)

	# Subtle HD-2D location title banner during the vista sweep
	var vista_banner: CanvasLayer = _spawn_location_banner()

	# Arc A: Heroic pull-up & sweeping orbit behind protagonist revealing circular walls & cyan Core spire
	var orbit_ctrl_a: Vector3 = player_pos - forward_dir * 11.2 - right_dir * 1.2 + Vector3(0.0, 7.6, 0.0)
	var orbit_apex: Vector3 = player_pos - forward_dir * 13.4 - right_dir * 4.6 + Vector3(0.0, 8.0, 0.0)
	var look_vista: Vector3 = player_pos.lerp(city_focus, 0.50) + Vector3(0.0, 6.2, 0.0)

	var tw_orbit: Tween = create_tween().set_parallel(true)
	tw_orbit.tween_method(
		func(t: float) -> void:
			var p: Vector3 = _quad_bezier(wake_pos_end, orbit_ctrl_a, orbit_apex, t)
			var lk: Vector3 = wake_look_end.lerp(look_vista, t)
			cin_cam.global_position = p
			cin_cam.global_basis = _make_look_basis(p, lk),
		0.0, 1.0, 1.80
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_orbit.tween_property(cin_cam, "fov", 48.0, 1.80).set_trans(Tween.TRANS_SINE)
	await tw_orbit.finished

	# Arc B: Smooth 3D descent onto the overlook hero angle framing chibi hero & Core horizon
	var descend_ctrl: Vector3 = player_pos - forward_dir * 11.4 + right_dir * 0.4 + Vector3(0.0, 6.4, 0.0)
	var hero_pos: Vector3 = player_pos - forward_dir * 8.4 + right_dir * 2.6 + Vector3(0.0, 4.35, 0.0)
	var hero_look: Vector3 = player_pos.lerp(city_focus, 0.36) + Vector3(0.0, 4.1, 0.0)

	var tw_descend: Tween = create_tween().set_parallel(true)
	tw_descend.tween_method(
		func(t: float) -> void:
			var p: Vector3 = _quad_bezier(orbit_apex, descend_ctrl, hero_pos, t)
			var lk: Vector3 = look_vista.lerp(hero_look, t)
			cin_cam.global_position = p
			cin_cam.global_basis = _make_look_basis(p, lk),
		0.0, 1.0, 1.45
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_descend.tween_property(cin_cam, "fov", 45.0, 1.45).set_trans(Tween.TRANS_SINE)
	await tw_descend.finished

	if vista_banner != null and is_instance_valid(vista_banner):
		var banner_box: Control = vista_banner.get_node_or_null("BannerRoot") as Control
		if banner_box != null:
			var tw_bfade: Tween = create_tween()
			tw_bfade.tween_property(banner_box, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
			await tw_bfade.finished
		vista_banner.queue_free()

	# =========================================================================
	# BEAT 4 — CHARACTER-SPECIFIC ARRIVAL DIALOGUE (a1_arrival_marcos / a1_arrival_hector)
	# =========================================================================
	var dlg_id: String = "a1_arrival_hector" if GameState.selected_character == "hector" else "a1_arrival_marcos"
	await _play_arrival_dialogue(dlg_id)

	# =========================================================================
	# BEAT 5 — SMOOTH GLIDE BACK TO PLAYER25D STANDARD HD-2D ANGLE (~1.20 s)
	# =========================================================================
	if player_cam != null and is_instance_valid(player_cam):
		target_cam_tf = player_cam.global_transform
		target_cam_fov = player_cam.fov

	var start_pos: Vector3 = cin_cam.global_position
	var start_quat: Quaternion = cin_cam.global_basis.orthonormalized().get_rotation_quaternion()
	var end_pos: Vector3 = target_cam_tf.origin
	var end_quat: Quaternion = target_cam_tf.basis.orthonormalized().get_rotation_quaternion()

	var tw_return: Tween = create_tween().set_parallel(true)
	tw_return.tween_method(
		func(t: float) -> void:
			cin_cam.global_position = start_pos.lerp(end_pos, t)
			cin_cam.global_basis = Basis(start_quat.slerp(end_quat, t)),
		0.0, 1.0, 1.20
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_return.tween_property(cin_cam, "fov", target_cam_fov, 1.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _top_bar != null:
		tw_return.tween_property(_top_bar, "offset_bottom", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _bot_bar != null:
		tw_return.tween_property(_bot_bar, "offset_top", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw_return.finished

	if player_cam != null and is_instance_valid(player_cam):
		player_cam.make_current()
	cin_cam.queue_free()

	if _letterbox_layer != null and is_instance_valid(_letterbox_layer):
		_letterbox_layer.queue_free()
		_letterbox_layer = null

	if core_hum_player != null and is_instance_valid(core_hum_player):
		core_hum_player.stop()
		core_hum_player.queue_free()

	if player.has_method("set_camera_cinematic"):
		player.call("set_camera_cinematic", false)

	# =========================================================================
	# BEAT 6 — FLAG, OBJECTIVECARD UNVEIL & INITIAL AUTO-SAVE
	# =========================================================================
	GameState.set_flag("a1_arrival_played", true)

	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("sync_from_game_state"):
		obj_mgr.call("sync_from_game_state")

	_unveil_a1_hud(hidden_hud, obj_mgr != null)

	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	if save_mgr != null and save_mgr.has_method("save_game"):
		save_mgr.call("save_game")
	else:
		GameState.save_game()

	_set_player_controls_locked(false)
	_is_playing = false
	cutscene_finished.emit()


func _resolve_scene_references() -> void:
	if overworld == null:
		var p_node: Node = get_parent()
		if p_node is Node3D:
			overworld = p_node as Node3D
		elif get_tree().current_scene is Node3D:
			overworld = get_tree().current_scene as Node3D

	if player == null:
		var grouped: Node = get_tree().get_first_node_in_group("player_25d")
		if grouped is Node3D:
			player = grouped as Node3D
		elif overworld != null:
			player = overworld.get_node_or_null("Player25D") as Node3D

	if objective_card == null:
		var grouped_card: Node = get_tree().get_first_node_in_group("objective_card")
		if grouped_card != null:
			objective_card = grouped_card
		elif overworld != null:
			for candidate_path in ["ObjectiveCard", "HUD/ObjectiveCard", "ObjectiveHint", "HUD/ObjectiveHint"]:
				var found: Node = overworld.get_node_or_null(candidate_path)
				if found != null:
					objective_card = found
					break
			if objective_card == null:
				objective_card = _find_node_with_method(overworld, "apply_objective_data")


func _find_node_with_method(root: Node, method_name: String) -> Node:
	if root == null:
		return null
	if root.has_method(method_name):
		return root
	for child in root.get_children():
		var hit: Node = _find_node_with_method(child, method_name)
		if hit != null:
			return hit
	return null


func _find_player_camera() -> Camera3D:
	if player != null:
		var cam: Camera3D = _find_camera_recursive(player)
		if cam != null:
			return cam
	return get_viewport().get_camera_3d()


func _find_camera_recursive(node: Node) -> Camera3D:
	if node is Camera3D:
		return node as Camera3D
	for child in node.get_children():
		var hit: Camera3D = _find_camera_recursive(child)
		if hit != null:
			return hit
	return null


func _find_chibi_sprite(node: Node) -> Node3D:
	if node is AnimatedSprite3D:
		return node as Node3D
	for child in node.get_children():
		var hit: Node3D = _find_chibi_sprite(child)
		if hit != null:
			return hit
	return null


func _find_core_focus_position(player_pos: Vector3) -> Vector3:
	var core_node: Node = get_tree().get_first_node_in_group("a1_core")
	if core_node is Node3D:
		return (core_node as Node3D).global_position + Vector3(0.0, 22.0, 0.0)
	if overworld != null:
		for path in ["CoreSpire", "ElNucleo", "CiudadCentral", "Landmarks/CoreSpire", "Landmarks/CiudadCentral"]:
			var n: Node3D = overworld.get_node_or_null(path) as Node3D
			if n != null:
				return n.global_position + Vector3(0.0, 22.0, 0.0)
	return Vector3(core_focus_fallback.x, maxf(core_focus_fallback.y, player_pos.y + 16.0), core_focus_fallback.z)


func _direction_to_facing_string(dir: Vector3) -> String:
	if absf(dir.x) > absf(dir.z):
		return "right" if dir.x > 0.0 else "left"
	return "down" if dir.z > 0.0 else "up"


func _set_player_controls_locked(locked: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set("controls_locked", locked)


func _hide_a1_hud() -> Array[Dictionary]:
	var hidden: Array[Dictionary] = []
	var seen: Array[Node] = []
	var targets: Array[Node] = []

	if objective_card != null:
		targets.append(objective_card)
	for g_name in ["objective_card", "a1_hud", "a1_minimap"]:
		for n in get_tree().get_nodes_in_group(g_name):
			targets.append(n)
	if overworld != null:
		for name_hint in ["IslaA1Minimap", "Minimap", "HUD/IslaA1Minimap", "HUD/Minimap"]:
			var found: Node = overworld.get_node_or_null(name_hint)
			if found != null:
				targets.append(found)

	for n in targets:
		if n == null or not is_instance_valid(n) or seen.has(n):
			continue
		seen.append(n)
		if n.has_method("set_hud_visible"):
			var was_vis: bool = bool(n.call("is_hud_visible")) if n.has_method("is_hud_visible") else true
			hidden.append({"node": n, "visible": was_vis, "uses_hud_method": true})
			n.call("set_hud_visible", false, true)
		elif n is CanvasLayer:
			var cl: CanvasLayer = n as CanvasLayer
			hidden.append({"node": cl, "visible": cl.visible, "uses_hud_method": false})
			cl.visible = false
		elif n is CanvasItem:
			var ci: CanvasItem = n as CanvasItem
			hidden.append({"node": ci, "visible": ci.visible, "uses_hud_method": false})
			ci.visible = false
	return hidden


func _unveil_a1_hud(hidden: Array[Dictionary], has_objective_manager: bool) -> void:
	if objective_card != null and is_instance_valid(objective_card):
		if not has_objective_manager and objective_card.has_method("apply_objective_data"):
			objective_card.call("apply_objective_data", {
				"id": "a1_rumbo_nucleo",
				"title": "RUMBO AL NÚCLEO (ISLA A1)",
				"task": "Acércate a Ciudad Central y descubre el Núcleo",
				"current": 0,
				"total": 0,
				"completed": false,
			}, false)

	for entry in hidden:
		var n: Node = entry.get("node", null) as Node
		if n == null or not is_instance_valid(n):
			continue
		var is_obj: bool = (n == objective_card)
		var should_show: bool = true if is_obj else bool(entry.get("visible", true))
		if bool(entry.get("uses_hud_method", false)) and n.has_method("set_hud_visible"):
			n.call("set_hud_visible", should_show, false)
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = should_show
		elif n is CanvasItem:
			(n as CanvasItem).visible = should_show


func _build_letterbox_overlay() -> void:
	_letterbox_layer = CanvasLayer.new()
	_letterbox_layer.name = "A1ArrivalLetterbox"
	_letterbox_layer.layer = 52
	overworld.add_child(_letterbox_layer)

	_top_bar = ColorRect.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = 96.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.color = Color(0.01, 0.012, 0.02, 1.0)
	_letterbox_layer.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.anchor_left = 0.0
	_bot_bar.anchor_right = 1.0
	_bot_bar.anchor_top = 1.0
	_bot_bar.anchor_bottom = 1.0
	_bot_bar.offset_top = -96.0
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_bar.color = Color(0.01, 0.012, 0.02, 1.0)
	_letterbox_layer.add_child(_bot_bar)


func _spawn_location_banner() -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "A1VistaTitleBanner"
	layer.layer = 54
	overworld.add_child(layer)

	var root: CenterContainer = CenterContainer.new()
	root.name = "BannerRoot"
	root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.offset_top = 114.0
	root.offset_bottom = 228.0
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	layer.add_child(root)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 96.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NexPanel.apply_to_panel(panel, false, 32.0, 14.0, true)
	root.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = "✦  ISLA A1  ✦"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	title_lbl.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	title_lbl.add_theme_constant_override("outline_size", 6)
	vbox.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Mirador hacia Ciudad Central y El Núcleo"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 19)
	sub_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	sub_lbl.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	sub_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(sub_lbl)

	var tw_in: Tween = create_tween()
	tw_in.tween_property(root, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return layer


func _play_arrival_dialogue(dlg_id: String) -> void:
	DialogueManager.start_dialogue(dlg_id)
	if DialogueManager.is_active:
		while DialogueManager.is_active:
			await DialogueManager.dialogue_finished
		return

	# Safe fallback if isla_a1_story.json has not yet been preloaded into DialogueManager
	var lines: Array = []
	if FileAccess.file_exists(ISLA_A1_STORY_DIALOGUE_PATH):
		var raw: String = FileAccess.get_file_as_string(ISLA_A1_STORY_DIALOGUE_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary and (parsed as Dictionary).has(dlg_id):
			var entry: Variant = (parsed as Dictionary)[dlg_id]
			if entry is Array:
				lines = entry as Array

	if lines.is_empty():
		if dlg_id == "a1_arrival_hector":
			lines = [
				{
					"speaker": "Héctor",
					"voice": "player",
					"text": "¡Ay, mi cabeza! ¿Dónde narices está mi cuarto? ¡Oye, que parezco un muñeco chibi de consola retro!",
				},
				{
					"speaker": "Héctor",
					"voice": "player",
					"text": "¡Hala, flipa con esas murallas circulares y el rayo azul gigante que sube hasta las nubes! Esa tiene que ser Ciudad Central... Vamos a echar un ojo.",
				},
			]
		else:
			lines = [
				{
					"speaker": "Marcos",
					"voice": "player",
					"text": "Agh... ¿Qué es esta hierba? ¿Y por qué me veo como un personaje chibi con una gema cian en el pecho y una espada a la espalda?!",
				},
				{
					"speaker": "Marcos",
					"voice": "player",
					"text": "Esas murallas circulares de ahí delante tienen que ser Ciudad Central... y ese pilar de luz azul es el Núcleo. Toca acercarse y descubrir dónde he caído.",
				},
			]

	DialogueManager.start_custom_lines(lines, dlg_id)
	while DialogueManager.is_active:
		await DialogueManager.dialogue_finished


func _set_eyelid_openness(val: float) -> void:
	if _eyelid_mat != null:
		_eyelid_mat.set_shader_parameter("openness", val)


func _quad_bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return (u * u) * p0 + (2.0 * u * t) * p1 + (t * t) * p2


func _make_look_basis(from_pos: Vector3, target_pos: Vector3) -> Basis:
	var forward: Vector3 = target_pos - from_pos
	if forward.length_squared() < 0.0001:
		return Basis.IDENTITY
	var dir: Vector3 = forward.normalized()
	var up_ref: Vector3 = Vector3.UP
	if absf(dir.dot(up_ref)) > 0.995:
		up_ref = Vector3.FORWARD
	return Basis.looking_at(dir, up_ref)


func _make_core_hum_wav() -> AudioStreamWAV:
	# Deep ethereal resonant Core hum (C2/C3/G3 sub-pad + shimmering crystalline harmonic overtones)
	var sr: int = 22050
	var duration: float = 5.4
	var count: int = int(duration * float(sr))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var sec: float = float(i) / float(sr)
		var t: float = sec / duration
		var env: float = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.76, 1.0, t))
		var breathe: float = 0.80 + 0.20 * sin(TAU * 0.42 * sec)
		var sub: float = sin(TAU * 65.41 * sec) * 0.36 + sin(TAU * 130.81 * sec) * 0.28
		var fifth: float = sin(TAU * 196.00 * sec) * 0.18
		var shimmer: float = (
			sin(TAU * 392.00 * sec + sin(sec * 2.1) * 0.4) * 0.10 +
			sin(TAU * 523.25 * sec + sin(sec * 1.6) * 0.5) * 0.08
		)
		var sample: float = clampf((sub + fifth + shimmer) * env * breathe * 0.58, -0.95, 0.95)
		bytes.encode_s16(i * 2, clampi(int(round(sample * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	return wav
