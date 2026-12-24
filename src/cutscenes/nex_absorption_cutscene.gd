class_name NexAbsorptionCutscene
extends Node

# Cinematic x100 controller for the real-world prologue climax inside either Marcos's or Hector's bedroom:
#   Phase 1: 2.39:1 letterbox -> Disc insert -> NEX monitor banner + CRT scanline flicker + framed full cover showcase ->
#            excited reaction -> rapid cut to building_exterior.tscn rooftop lightning strike!
#   Phase 3: 2.39:1 letterbox -> Dim stormy flickering room -> expressive shock jump + animated bobbing "¡!" badge ->
#            escalating short-circuit sparks across monitor, PC tower & desk/wall outlet + screen-edge cyan chromatic aberration ->
#            3-layer rotating pc_vortex.gdshader portal -> rising glowing cyan energy rings lifting single-frame BodySprite clone
#            while floor shadow vanishes, spiraling completely into monitor center (0 px outside!) ->
#            blinding white-cyan flash & implosion -> fade to pure darkness (0.65 s) -> seamless handoff to Isla A1 2.5D!

const NEX_BANNER_TEX: Texture2D = preload("res://assets/sprites/ui/nex_banner.png")
const ELECTRIC_SPARKS_TEX: Texture2D = preload("res://assets/sprites/vfx/electric_sparks_sheet.png")
const RADIAL_LIGHT_TEX: Texture2D = preload("res://assets/lights/radial_light.png")
const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const PC_VORTEX_SHADER: Shader = preload("res://shaders/pc_vortex.gdshader")
const PLAYER_ABSORB_SHADER: Shader = preload("res://shaders/player_absorption.gdshader")

const ISLA_A1_OVERWORLD_SCENE: String = "res://scenes/world_a1/isla_a1_overworld.tscn"

var _room: PrologueRoom = null
var _is_hector: bool = false
var _player_stand_pos: Vector2 = Vector2(948.0, 636.0)
var _monitor_rect: Rect2 = Rect2(640.0, 160.0, 282.0, 148.0)
var _secondary_quad: PackedVector2Array = PackedVector2Array()
var _pc_tower_pos: Vector2 = Vector2(1130.0, 330.0)
var _outlet_pos: Vector2 = Vector2(1118.0, 558.0)

var _fx_root: Node2D = null
var _letterbox_layer: CanvasLayer = null
var _top_bar: ColorRect = null
var _bot_bar: ColorRect = null

var _monitor_banner: Sprite2D = null
var _scanline_rect: ColorRect = null
var _scanline_mat: ShaderMaterial = null
var _secondary_glow: Polygon2D = null
var _monitor_light: PointLight2D = null
var _outlet_light: PointLight2D = null

var _vortex_layers: Array[ColorRect] = []
var _vortex_mats: Array[ShaderMaterial] = []
var _vortex_speeds: Array[float] = [0.85, -1.55, 2.65]
var _vortex_active: bool = false

var _sparks_sprites: Array[Sprite2D] = []
var _arc_lines_root: Node2D = null
var _sparks_timer: float = 0.0
var _sparks_active: bool = false
var _arcs_active: bool = false
var _arc_redraw_accum: float = 0.0

var _aberration_layer: CanvasLayer = null
var _aberration_mat: ShaderMaterial = null
var _aberration_active: bool = false
var _aberration_strength: float = 0.0

var _room_mod: CanvasModulate = null
var _window_sun: PointLight2D = null
var _room_flicker_active: bool = false
var _room_flicker_base: Color = Color(0.46, 0.52, 0.72, 1.0)
var _flicker_time: float = 0.0

var _alert_node: Node2D = null
var _alert_base_pos: Vector2 = Vector2.ZERO
var _alert_time: float = 0.0

var _energy_rings: Array[Dictionary] = []
var _rings_active: bool = false
var _rings_center: Vector2 = Vector2.ZERO

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(room: PrologueRoom, is_hector_room: bool) -> void:
	_room = room
	_is_hector = is_hector_room
	_rng.randomize()

	if _is_hector:
		_player_stand_pos = Vector2(860.0, 686.0)
		_monitor_rect = Rect2(852.0, 376.0, 188.0, 102.0)
		_secondary_quad = PackedVector2Array()
		_pc_tower_pos = Vector2(1145.0, 475.0)
		_outlet_pos = Vector2(1152.0, 618.0)
	else:
		_player_stand_pos = Vector2(948.0, 636.0)
		_monitor_rect = Rect2(640.0, 160.0, 282.0, 148.0)
		_secondary_quad = PackedVector2Array([
			Vector2(426.0, 276.0), Vector2(598.0, 214.0),
			Vector2(624.0, 304.0), Vector2(452.0, 368.0)
		])
		_pc_tower_pos = Vector2(1130.0, 330.0)
		_outlet_pos = Vector2(1118.0, 558.0)

	_room_mod = _room.get_node_or_null("CanvasModulate") as CanvasModulate
	_window_sun = _room.get_node_or_null("Lighting/WindowSunLight") as PointLight2D

	_fx_root = Node2D.new()
	_fx_root.name = "NexCutsceneFX"
	_fx_root.z_index = 22
	_room.add_child(_fx_root)


func _process(delta: float) -> void:
	_flicker_time += delta

	# Subtle live monitor scanline flicker whenever the NEX banner is active
	if _scanline_mat != null:
		_scanline_mat.set_shader_parameter("t", _flicker_time)

	# Expressive animated bobbing "¡!" shock badge
	if _alert_node != null and is_instance_valid(_alert_node):
		_alert_time += delta
		_alert_node.position = _alert_base_pos + Vector2(
			sin(_alert_time * 18.0) * 3.0,
			-absf(sin(_alert_time * 9.5)) * 14.0
		)

	# Stormy electrical room flicker in Phase 3
	if _room_flicker_active and _room_mod != null:
		var pulse: float = sin(_flicker_time * 23.0) * sin(_flicker_time * 9.3)
		var spike: float = 0.22 if pulse > 0.78 else (0.08 if pulse > 0.45 else -0.05)
		_room_mod.color = Color(
			clampf(_room_flicker_base.r + spike * 0.75, 0.14, 0.92),
			clampf(_room_flicker_base.g + spike * 0.95, 0.18, 0.96),
			clampf(_room_flicker_base.b + spike * 1.15, 0.30, 1.0),
			1.0
		)
		if _window_sun != null:
			_window_sun.energy = 0.08 + maxf(0.0, spike) * 1.25

	# Short-circuit spark frame cycling + crackling arcs between outlet, PC tower & monitor
	if _sparks_active:
		_sparks_timer += delta
		var frame_idx: int = int(floor(_sparks_timer * 20.0)) % 4
		for i in range(_sparks_sprites.size()):
			var sp: Sprite2D = _sparks_sprites[i]
			if sp != null and is_instance_valid(sp):
				sp.frame = (frame_idx + i * 2) % 4
				sp.rotation = sin(_sparks_timer * 26.0 + float(i) * 1.9) * 0.28

	if _arcs_active and _arc_lines_root != null and is_instance_valid(_arc_lines_root):
		_arc_redraw_accum += delta
		if _arc_redraw_accum >= 0.055:
			_arc_redraw_accum = 0.0
			_redraw_overload_arcs()

	# 3-layer counter-rotating pc_vortex.gdshader portal
	if _vortex_active:
		for i in range(_vortex_layers.size()):
			var vr: ColorRect = _vortex_layers[i]
			if vr != null and is_instance_valid(vr):
				vr.rotation += _vortex_speeds[i] * delta

	# Screen-edge cyan chromatic aberration pulse
	if _aberration_active and _aberration_mat != null:
		_aberration_mat.set_shader_parameter("pulse_time", _flicker_time)
		_aberration_mat.set_shader_parameter("strength", _aberration_strength)

	# Rising glowing cyan energy rings lifting the protagonist clone
	if _rings_active:
		for ring_data in _energy_rings:
			var line: Line2D = ring_data["line"] as Line2D
			if line == null or not is_instance_valid(line):
				continue
			var phase: float = float(ring_data["phase"]) + delta * 1.35
			if phase > 1.0:
				phase -= 1.0
			ring_data["phase"] = phase
			var rx: float = lerpf(82.0, 26.0, phase) * float(ring_data["scale"])
			var ry: float = rx * 0.34
			var y_off: float = lerpf(62.0, -96.0, phase)
			line.position = _rings_center + Vector2(0.0, y_off)
			line.points = _make_ellipse_points(rx, ry, 28)
			var alpha: float = sin(phase * PI) * 0.92
			line.default_color = Color(0.45, 0.96, 1.0, alpha)


func _ensure_letterbox(instant: bool = false) -> void:
	if _letterbox_layer == null or not is_instance_valid(_letterbox_layer):
		_letterbox_layer = CanvasLayer.new()
		_letterbox_layer.name = "CutsceneLetterboxLayer"
		# Layer 52 sits cleanly below DialogueManager (layer 60) so Spanish dialogue stays crisp & unobstructed!
		_letterbox_layer.layer = 52
		_room.add_child(_letterbox_layer)

		_top_bar = ColorRect.new()
		_top_bar.anchor_left = 0.0
		_top_bar.anchor_right = 1.0
		_top_bar.anchor_top = 0.0
		_top_bar.anchor_bottom = 0.0
		_top_bar.offset_bottom = 96.0 if instant else 0.0
		_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top_bar.color = Color(0.01, 0.012, 0.02, 1.0)
		_letterbox_layer.add_child(_top_bar)

		_bot_bar = ColorRect.new()
		_bot_bar.anchor_left = 0.0
		_bot_bar.anchor_right = 1.0
		_bot_bar.anchor_top = 1.0
		_bot_bar.anchor_bottom = 1.0
		_bot_bar.offset_top = -96.0 if instant else 0.0
		_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bot_bar.color = Color(0.01, 0.012, 0.02, 1.0)
		_letterbox_layer.add_child(_bot_bar)

	if not instant:
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(_top_bar, "offset_bottom", 96.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_bot_bar, "offset_top", -96.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _hide_room_hud() -> void:
	var nodes: Array[Node] = []
	if _room.objective_hint != null:
		nodes.append(_room.objective_hint)
	var card_node: Node = _room.get_node_or_null("ObjectiveCard")
	if card_node != null:
		nodes.append(card_node)
	for g_node in get_tree().get_nodes_in_group("objective_card"):
		nodes.append(g_node)
	for n in nodes:
		if n == null or not is_instance_valid(n):
			continue
		if n.has_method("set_hud_visible"):
			n.call("set_hud_visible", false, true)
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = false
		elif n is CanvasItem:
			(n as CanvasItem).visible = false


func _mount_monitor_banner(glitch_intensity: float = 0.16) -> void:
	if _monitor_banner != null:
		if _scanline_mat != null:
			_scanline_mat.set_shader_parameter("flicker_strength", glitch_intensity)
		return

	# Fit NEX cover cleanly inside exact monitor LCD screen bounds
	_monitor_banner = Sprite2D.new()
	_monitor_banner.name = "NexMonitorBanner"
	_monitor_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_monitor_banner.texture = NEX_BANNER_TEX
	_monitor_banner.region_enabled = true
	_monitor_banner.region_rect = Rect2(0.0, 48.0, 750.0, 560.0)
	_monitor_banner.centered = true
	_monitor_banner.position = _monitor_rect.get_center()
	_monitor_banner.scale = Vector2(_monitor_rect.size.x / 750.0, _monitor_rect.size.y / 560.0)
	_monitor_banner.modulate = Color(1.18, 1.24, 1.35, 1.0)
	_fx_root.add_child(_monitor_banner)

	# Subtle animated CRT/LCD scanline flicker right across the monitor screen
	_scanline_rect = ColorRect.new()
	_scanline_rect.name = "MonitorScanlines"
	_scanline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scanline_rect.position = _monitor_rect.position
	_scanline_rect.size = _monitor_rect.size
	_scanline_rect.z_index = 23
	var scan_shader: Shader = Shader.new()
	scan_shader.code = """
shader_type canvas_item;
uniform float t = 0.0;
uniform float flicker_strength : hint_range(0.0, 1.0) = 0.18;
void fragment() {
	float scan = sin(UV.y * 140.0 + t * 14.0) * 0.5 + 0.5;
	float sweep = smoothstep(0.92, 1.0, sin(UV.y * 6.2831 - t * 2.8) * 0.5 + 0.5);
	float jitter = 0.85 + 0.15 * sin(t * 42.0) * sin(t * 17.0);
	float alpha = (scan * 0.14 + sweep * 0.22) * flicker_strength * jitter;
	COLOR = vec4(0.56, 0.94, 1.0, clamp(alpha, 0.0, 0.55));
}
"""
	_scanline_mat = ShaderMaterial.new()
	_scanline_mat.shader = scan_shader
	_scanline_mat.set_shader_parameter("flicker_strength", glitch_intensity)
	_scanline_rect.material = _scanline_mat
	_fx_root.add_child(_scanline_rect)

	if not _secondary_quad.is_empty():
		_secondary_glow = Polygon2D.new()
		_secondary_glow.name = "SecondaryMonitorGlow"
		_secondary_glow.polygon = _secondary_quad
		_secondary_glow.color = Color(0.18, 0.74, 1.0, 0.80)
		_fx_root.add_child(_secondary_glow)

	_monitor_light = PointLight2D.new()
	_monitor_light.name = "NexMonitorGlowLight"
	_monitor_light.texture = RADIAL_LIGHT_TEX
	_monitor_light.position = _monitor_rect.get_center()
	_monitor_light.color = Color(0.32, 0.88, 1.0, 1.0)
	_monitor_light.energy = 1.08
	_monitor_light.texture_scale = 5.4
	_fx_root.add_child(_monitor_light)


func run_phase_1_insert_and_banner() -> void:
	if _room == null or _room.player == null:
		return

	_room.player.controls_locked = true
	_hide_room_hud()
	var pc_prop: Interactable = _room.get_node_or_null("YSort/PCDeskProp") as Interactable
	if pc_prop != null:
		pc_prop.set_highlighted(false)
		pc_prop.enabled = false

	# Smooth 2.39:1 cinematic letterbox bars slide in
	_ensure_letterbox(false)

	# 1. Step smoothly in front of the PC desk facing upward
	_room.player.set_facing_direction("up")
	var tw_move: Tween = create_tween()
	tw_move.tween_property(_room.player, "global_position", _player_stand_pos, 0.36).set_trans(Tween.TRANS_SINE)
	await tw_move.finished
	_room.player.apply_scale_immediately()

	# 2. Insert NEX disc / launch game
	AudioManager.play_disc_insert()
	await get_tree().create_timer(0.48).timeout

	# 3. Light up the in-world PC monitor(s) with NEX banner + scanline flicker + gentle desk zoom
	_mount_monitor_banner(0.22)
	if _monitor_banner != null:
		_monitor_banner.modulate.a = 0.0
		var tw_mon: Tween = create_tween().set_parallel(true)
		tw_mon.tween_property(_monitor_banner, "modulate:a", 1.0, 0.40)
		if _room.camera != null:
			tw_mon.tween_property(_room.camera, "zoom", Vector2(1.16, 1.16), 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_mon.finished

	# 4. Crisp framed full cover art showcase overlay
	var showcase: CanvasLayer = _build_banner_showcase_overlay()
	_room.add_child(showcase)
	var card: Control = showcase.get_node("Center/MonitorBezel") as Control
	card.modulate.a = 0.0
	card.scale = Vector2(0.86, 0.86)
	var tw_show: Tween = create_tween().set_parallel(true)
	tw_show.tween_property(card, "modulate:a", 1.0, 0.32)
	tw_show.tween_property(card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw_show.finished

	await get_tree().create_timer(0.52).timeout
	await DialogueManager.play_and_wait("bedroom_nex_banner_react")

	var tw_hide: Tween = create_tween()
	tw_hide.tween_property(card, "modulate:a", 0.0, 0.22)
	await tw_hide.finished
	showcase.queue_free()

	# 5. Rapid dramatic cut to building_exterior.tscn for the 3.4 s rooftop lightning strike!
	GameState.pending_lightning_cutscene = true
	SceneManager.change_scene(
		"res://scenes/prologue/building_exterior.tscn",
		"from_portal",
		SceneManager.TransitionStyle.FADE
	)


func run_phase_3_shock_sparks_absorption() -> void:
	if _room == null or _room.player == null:
		return

	GameState.returning_from_lightning_cutscene = false
	_room.player.controls_locked = true
	_room.player.global_position = _player_stand_pos
	_room.player.set_facing_direction("up")
	_room.player.apply_scale_immediately()
	_hide_room_hud()
	var pc_prop: Interactable = _room.get_node_or_null("YSort/PCDeskProp") as Interactable
	if pc_prop != null:
		pc_prop.enabled = false
		pc_prop.set_highlighted(false)

	# Maintain 2.39:1 cinematic letterbox bars seamlessly across the cut
	_ensure_letterbox(true)

	# Dim stormy electrically flickering room with blazing scanline-glitching NEX monitor
	_room_flicker_base = Color(0.46, 0.52, 0.72, 1.0)
	_room_flicker_active = true
	if _room_mod != null:
		_room_mod.color = _room_flicker_base
	_mount_monitor_banner(0.68)
	if _monitor_light != null:
		_monitor_light.energy = 1.75
		_monitor_light.texture_scale = 7.0

	# Mount subtle screen-edge cyan chromatic aberration layer (starts at 0.0, ramps during overload!)
	_setup_chromatic_aberration_overlay()

	# Brief aftermath beat, then electrical power surge jolts the bedroom!
	await get_tree().create_timer(0.30).timeout
	AudioManager.play_electric_overload()
	_room.shake_camera(12.0, 0.42)
	_aberration_active = true
	_aberration_strength = 0.22

	# 1. Expressive shock jump + animated bobbing "¡!" badge
	_spawn_bobbing_shock_badge()
	var start_pos: Vector2 = _room.player.global_position
	var tw_shock: Tween = create_tween()
	tw_shock.tween_property(_room.player, "global_position", start_pos + Vector2(0.0, -30.0), 0.085).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_shock.tween_property(_room.player, "global_position", start_pos + Vector2(0.0, 36.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_shock.finished
	_room.player.apply_scale_immediately()

	await DialogueManager.play_and_wait("bedroom_lightning_shock")

	if _alert_node != null and is_instance_valid(_alert_node):
		var tw_badge_out: Tween = create_tween()
		tw_badge_out.tween_property(_alert_node, "scale", Vector2(0.05, 0.05), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		await tw_badge_out.finished
		_alert_node.queue_free()
		_alert_node = null

	# 2. Escalating short-circuit sparks across DESK/WALL OUTLET -> PC TOWER -> MONITOR!
	_spawn_outlet_short_circuit()
	AudioManager.play_electric_overload()
	_room.shake_camera(10.0, 0.35)
	await get_tree().create_timer(0.26).timeout

	_spawn_pc_and_monitor_overload_sparks()
	_spawn_three_layer_vortex()
	_room.shake_camera(16.0, 1.35)

	# Expand 3-layer rotating vortex portal & intensify chromatic aberration + monitor glare
	var tw_vortex: Tween = create_tween().set_parallel(true)
	tw_vortex.tween_method(_set_vortex_progress, 0.0, 1.0, 0.98).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_vortex.tween_method(
		func(v: float) -> void: _aberration_strength = v,
		0.22, 0.62, 0.98
	).set_trans(Tween.TRANS_SINE)
	if _monitor_light != null:
		tw_vortex.tween_property(_monitor_light, "energy", 3.4, 0.98)
		tw_vortex.tween_property(_monitor_light, "texture_scale", 13.0, 0.98)
	tw_vortex.tween_method(
		func(c: Color) -> void: _room_flicker_base = c,
		_room_flicker_base, Color(0.24, 0.34, 0.60, 1.0), 0.92
	)
	if _room.camera != null:
		tw_vortex.tween_property(_room.camera, "zoom", Vector2(1.16, 1.16), 0.98).set_trans(Tween.TRANS_CUBIC)
	await tw_vortex.finished

	# 3. Rising glowing cyan energy rings + complete spiral absorption of single-frame BodySprite clone (0 px outside!)
	await _run_player_absorption_animation()

	# 4. Snap 3-layer vortex portal implosion into blinding white-cyan flash -> fade to pure darkness (0.65 s)!
	AudioManager.play_arcane_swell()
	var tw_implode: Tween = create_tween().set_parallel(true)
	for vr in _vortex_layers:
		if vr != null and is_instance_valid(vr):
			tw_implode.tween_property(vr, "scale", Vector2(0.03, 0.03), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw_implode.tween_method(
		func(v: float) -> void: _aberration_strength = v,
		_aberration_strength, 0.98, 0.24
	)

	var flash_layer: CanvasLayer = CanvasLayer.new()
	flash_layer.name = "AbsorptionFlashLayer"
	flash_layer.layer = 75
	_room.add_child(flash_layer)

	var flash_rect: ColorRect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.80, 0.98, 1.0, 0.0)
	flash_layer.add_child(flash_rect)

	var tw_flash: Tween = create_tween()
	tw_flash.tween_property(flash_rect, "color:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_flash.finished

	# Silence overload particles behind the blinding white-cyan flash
	_sparks_active = false
	_arcs_active = false
	_vortex_active = false
	_room_flicker_active = false
	_aberration_active = false
	_aberration_strength = 0.0

	# Hold incandescent white-cyan peak briefly, then fade cleanly to pure darkness (0.65 s)
	await get_tree().create_timer(0.12).timeout
	var tw_dark: Tween = create_tween()
	tw_dark.tween_property(flash_rect, "color", Color(0.008, 0.012, 0.024, 1.0), 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_dark.finished

	await get_tree().create_timer(0.14).timeout

	# CRITICAL NEW HANDOFF: Seamlessly transition from real-world Móstoles into Isla A1 2.5D!
	GameState.set_flag("absorption_cutscene_done", true)
	GameState.set_flag("is_in_isla_a1", true)
	GameState.set_flag("a1_arrival_played", false)
	SceneManager.change_scene(
		ISLA_A1_OVERWORLD_SCENE,
		"arrival_clearing",
		SceneManager.TransitionStyle.ARCANE
	)


func _spawn_bobbing_shock_badge() -> void:
	_alert_node = Node2D.new()
	_alert_node.name = "ShockAlertBadge"
	_alert_base_pos = _room.player.global_position + Vector2(0.0, -342.0)
	_alert_node.position = _alert_base_pos
	_alert_node.scale = Vector2(0.15, 0.15)
	_alert_node.z_index = 42
	_fx_root.add_child(_alert_node)

	var alert_lbl: Label = Label.new()
	alert_lbl.text = "¡!"
	alert_lbl.position = Vector2(-24.0, -34.0)
	alert_lbl.add_theme_font_size_override("font_size", 58)
	alert_lbl.add_theme_color_override("font_color", Color(1.0, 0.91, 0.24, 1.0))
	alert_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.04, 0.04, 1.0))
	alert_lbl.add_theme_constant_override("outline_size", 9)
	_alert_node.add_child(alert_lbl)

	_alert_time = 0.0
	var tw_pop: Tween = create_tween()
	tw_pop.tween_property(_alert_node, "scale", Vector2(1.22, 1.22), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_pop.tween_property(_alert_node, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_SINE)


func _setup_chromatic_aberration_overlay() -> void:
	_aberration_layer = CanvasLayer.new()
	_aberration_layer.name = "ChromaticAberrationLayer"
	_aberration_layer.layer = 56
	_room.add_child(_aberration_layer)

	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_center = uv - vec2(0.5);
	float dist = length(from_center);
	float edge = smoothstep(0.24, 0.74, dist);
	float pulse = 0.78 + 0.22 * sin(pulse_time * 34.0 + uv.y * 18.0);
	vec2 shift = from_center * edge * strength * 0.020 * pulse;
	float r = texture(screen_tex, clamp(uv + shift, vec2(0.0), vec2(1.0))).r;
	float g = texture(screen_tex, uv).g;
	float b = texture(screen_tex, clamp(uv - shift * 1.25, vec2(0.0), vec2(1.0))).b;
	vec3 col = vec3(r, g, b);
	vec3 cyan_glow = vec3(0.20, 0.94, 1.0) * edge * strength * 0.22 * pulse;
	COLOR = vec4(col + cyan_glow, clamp(strength * 1.25, 0.0, 1.0));
}
"""
	_aberration_mat = ShaderMaterial.new()
	_aberration_mat.shader = shader
	_aberration_mat.set_shader_parameter("strength", 0.0)
	_aberration_mat.set_shader_parameter("pulse_time", 0.0)
	rect.material = _aberration_mat
	_aberration_layer.add_child(rect)


func _spawn_outlet_short_circuit() -> void:
	# Stage 1 escalation: desk/wall power outlet explodes with short-circuit sparks!
	_outlet_light = PointLight2D.new()
	_outlet_light.name = "OutletSurgeLight"
	_outlet_light.texture = RADIAL_LIGHT_TEX
	_outlet_light.position = _outlet_pos
	_outlet_light.color = Color(0.55, 0.94, 1.0, 1.0)
	_outlet_light.energy = 2.2
	_outlet_light.texture_scale = 3.6
	_fx_root.add_child(_outlet_light)

	_add_spark_sprite(_outlet_pos, Vector2(0.92, 0.92), 1)
	_add_gpu_spark_shower(_outlet_pos, 32, Color(0.95, 0.92, 0.56, 1.0))
	_sparks_active = true


func _spawn_pc_and_monitor_overload_sparks() -> void:
	var mon_center: Vector2 = _monitor_rect.get_center()
	_add_spark_sprite(mon_center, Vector2(1.12, 1.12), 0)
	_add_spark_sprite(_pc_tower_pos, Vector2(0.96, 0.96), 2)
	if not _secondary_quad.is_empty():
		_add_spark_sprite(mon_center + Vector2(-215.0, 56.0), Vector2(0.84, 0.84), 3)
	else:
		_add_spark_sprite(mon_center + Vector2(-92.0, 22.0), Vector2(0.82, 0.82), 3)

	_add_gpu_spark_shower(mon_center, 42, Color(0.54, 0.96, 1.0, 1.0))
	_add_gpu_spark_shower(_pc_tower_pos, 36, Color(0.62, 0.96, 1.0, 1.0))

	_arc_lines_root = Node2D.new()
	_arc_lines_root.name = "OverloadArcLines"
	_arc_lines_root.z_index = 29
	_fx_root.add_child(_arc_lines_root)
	_arcs_active = true
	_redraw_overload_arcs()


func _add_spark_sprite(pos: Vector2, sc: Vector2, start_frame: int) -> void:
	var sp: Sprite2D = Sprite2D.new()
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = ELECTRIC_SPARKS_TEX
	sp.hframes = 4
	sp.vframes = 1
	sp.frame = start_frame % 4
	sp.position = pos
	sp.scale = sc
	sp.z_index = 27
	_fx_root.add_child(sp)
	_sparks_sprites.append(sp)


func _add_gpu_spark_shower(origin: Vector2, count: int, tint: Color) -> void:
	var pts: GPUParticles2D = GPUParticles2D.new()
	pts.position = origin
	pts.z_index = 28
	pts.amount = count
	pts.lifetime = 0.64
	var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 24.0
	mat.direction = Vector3(0.0, -0.35, 0.0)
	mat.spread = 180.0
	mat.initial_velocity_min = 95.0
	mat.initial_velocity_max = 310.0
	mat.gravity = Vector3(0.0, 210.0, 0.0)
	mat.scale_min = 2.8
	mat.scale_max = 6.2
	mat.color = tint
	pts.process_material = mat
	_fx_root.add_child(pts)


func _redraw_overload_arcs() -> void:
	for c in _arc_lines_root.get_children():
		c.queue_free()
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var mon_center: Vector2 = _monitor_rect.get_center()
	var pairs: Array[Array] = [
		[_outlet_pos, _pc_tower_pos],
		[_pc_tower_pos, mon_center],
	]
	if not _secondary_quad.is_empty():
		pairs.append([mon_center, mon_center + Vector2(-215.0, 56.0)])
	for pair in pairs:
		var a: Vector2 = pair[0] as Vector2
		var b: Vector2 = pair[1] as Vector2
		var pts: PackedVector2Array = PackedVector2Array()
		var dir: Vector2 = b - a
		var perp: Vector2 = Vector2(-dir.y, dir.x).normalized()
		pts.append(a)
		for seg in range(1, 7):
			var t: float = float(seg) / 7.0
			pts.append(a.lerp(b, t) + perp * _rng.randf_range(-18.0, 18.0) * sin(t * PI))
		pts.append(b)

		var outer: Line2D = Line2D.new()
		outer.points = pts
		outer.width = 7.5
		outer.default_color = Color(0.24, 0.88, 1.0, 0.64)
		outer.material = add_mat
		_arc_lines_root.add_child(outer)

		var inner: Line2D = Line2D.new()
		inner.points = pts
		inner.width = 2.4
		inner.default_color = Color(0.95, 0.99, 1.0, 0.95)
		inner.material = add_mat
		_arc_lines_root.add_child(inner)


func _spawn_three_layer_vortex() -> void:
	var mon_center: Vector2 = _monitor_rect.get_center()
	var layer_specs: Array[Dictionary] = [
		{
			"name": "PCVortexOuter",
			"size": Vector2(468.0, 468.0),
			"z": 24,
			"speed": 2.4,
			"core": Color(0.55, 0.88, 1.0, 1.0),
			"mid": Color(0.24, 0.56, 1.0, 1.0),
			"outer": Color(0.36, 0.14, 0.88, 1.0),
			"alpha": 0.78,
		},
		{
			"name": "PCVortexMid",
			"size": Vector2(364.0, 364.0),
			"z": 25,
			"speed": 3.6,
			"core": Color(0.92, 1.0, 1.0, 1.0),
			"mid": Color(0.18, 0.88, 1.0, 1.0),
			"outer": Color(0.38, 0.24, 0.94, 1.0),
			"alpha": 0.94,
		},
		{
			"name": "PCVortexCore",
			"size": Vector2(236.0, 236.0),
			"z": 26,
			"speed": 5.2,
			"core": Color(1.0, 1.0, 1.0, 1.0),
			"mid": Color(0.52, 0.96, 1.0, 1.0),
			"outer": Color(0.20, 0.74, 1.0, 1.0),
			"alpha": 1.0,
		},
	]

	_vortex_layers.clear()
	_vortex_mats.clear()

	for spec in layer_specs:
		var v_size: Vector2 = spec["size"] as Vector2
		var vr: ColorRect = ColorRect.new()
		vr.name = str(spec["name"])
		vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vr.position = mon_center - v_size * 0.5
		vr.size = v_size
		vr.pivot_offset = v_size * 0.5
		vr.z_index = int(spec["z"])
		vr.modulate.a = float(spec["alpha"])
		var vm: ShaderMaterial = ShaderMaterial.new()
		vm.shader = PC_VORTEX_SHADER
		vm.set_shader_parameter("progress", 0.0)
		vm.set_shader_parameter("time_speed", float(spec["speed"]))
		vm.set_shader_parameter("core_color", spec["core"] as Color)
		vm.set_shader_parameter("mid_color", spec["mid"] as Color)
		vm.set_shader_parameter("outer_color", spec["outer"] as Color)
		vr.material = vm
		_fx_root.add_child(vr)
		_vortex_layers.append(vr)
		_vortex_mats.append(vm)

	_vortex_active = true


func _set_vortex_progress(v: float) -> void:
	for vm in _vortex_mats:
		if vm != null:
			vm.set_shader_parameter("progress", v)


func _run_player_absorption_animation() -> void:
	var p: Player = _room.player
	var mon_center: Vector2 = _monitor_rect.get_center()
	var start_pos: Vector2 = p.global_position
	var start_scale: Vector2 = p.scale

	# Extract EXACT single current frame of BodySprite into a standalone ImageTexture
	# so player_absorption.gdshader applies strictly to this visual clone with zero side effects on Player!
	var tex_to_clone: Texture2D = null
	var body_sp: Sprite2D = p.visual.get_node_or_null("BodySprite") as Sprite2D
	if body_sp != null and body_sp.texture != null:
		var sheet_img: Image = body_sp.texture.get_image()
		if sheet_img != null:
			var cols: int = maxi(1, body_sp.hframes)
			var rows: int = maxi(1, body_sp.vframes)
			var cw: int = sheet_img.get_width() / cols
			var ch: int = sheet_img.get_height() / rows
			var col: int = body_sp.frame % cols
			var row: int = body_sp.frame / cols
			var frame_img: Image = sheet_img.get_region(Rect2i(col * cw, row * ch, cw, ch))
			tex_to_clone = ImageTexture.create_from_image(frame_img)

	# Hide real player cleanly (zero residual artifacts!)
	p.visible = false

	# Temporary contact shadow shrinking & vanishing on floor as protagonist lifts off the ground
	var floor_shadow: Sprite2D = Sprite2D.new()
	floor_shadow.texture = CONTACT_SHADOW_TEX
	floor_shadow.position = start_pos + Vector2(0.0, -4.0)
	floor_shadow.scale = start_scale * Vector2(1.4, 1.25)
	floor_shadow.modulate.a = 0.80
	floor_shadow.z_index = 24
	_fx_root.add_child(floor_shadow)

	# Temporary absorption visual clone with cyan-white rim & spiral dissolve shader
	var clone: Sprite2D = Sprite2D.new()
	clone.name = "AbsorptionPlayerClone"
	clone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clone.texture = tex_to_clone
	clone.centered = true
	clone.position = start_pos + Vector2(0.0, -72.0 * start_scale.y)
	clone.scale = start_scale
	clone.z_index = 32
	var absorb_mat: ShaderMaterial = ShaderMaterial.new()
	absorb_mat.shader = PLAYER_ABSORB_SHADER
	absorb_mat.set_shader_parameter("absorb_progress", 0.0)
	clone.material = absorb_mat
	_fx_root.add_child(clone)

	# Rising glowing cyan energy rings swirling upward around the protagonist clone!
	_spawn_rising_energy_rings(clone.position)

	# Converging cyan-white energy filaments streaming straight into the monitor center
	var filaments: GPUParticles2D = GPUParticles2D.new()
	filaments.position = clone.position
	filaments.z_index = 31
	filaments.amount = 56
	filaments.lifetime = 0.72
	var fmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	fmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fmat.emission_sphere_radius = 72.0
	var pull_dir: Vector2 = (mon_center - clone.position).normalized()
	fmat.direction = Vector3(pull_dir.x, pull_dir.y, 0.0)
	fmat.spread = 22.0
	fmat.initial_velocity_min = 190.0
	fmat.initial_velocity_max = 360.0
	fmat.gravity = Vector3(pull_dir.x * 280.0, pull_dir.y * 280.0, 0.0)
	fmat.scale_min = 3.0
	fmat.scale_max = 6.8
	fmat.color = Color(0.45, 0.96, 1.0, 0.96)
	filaments.process_material = fmat
	_fx_root.add_child(filaments)

	AudioManager.play_vortex_absorb()
	_room.shake_camera(20.0, 1.56)

	# Step 1 (0.0 -> 0.46s): Rising cyan rings lift protagonist off the floor; floor shadow shrinks & vanishes!
	var lift_pos: Vector2 = clone.position.lerp(mon_center, 0.25) + Vector2(0.0, -36.0)
	var tw_lift: Tween = create_tween().set_parallel(true)
	tw_lift.tween_property(clone, "position", lift_pos, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_lift.tween_method(
		func(pos: Vector2) -> void: _rings_center = pos,
		clone.position, lift_pos, 0.46
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_lift.tween_property(floor_shadow, "scale", Vector2(0.10, 0.10), 0.44)
	tw_lift.tween_property(floor_shadow, "modulate:a", 0.0, 0.44)
	tw_lift.tween_method(
		func(v: float) -> void: absorb_mat.set_shader_parameter("absorb_progress", v),
		0.0, 0.28, 0.46
	)
	tw_lift.tween_method(
		func(v: float) -> void: _aberration_strength = v,
		_aberration_strength, 0.78, 0.46
	)
	await tw_lift.finished
	floor_shadow.queue_free()

	# Step 2 (0.46 -> 1.52s): Violent spiral pull straight into monitor center -> 0 px left outside!
	var tw_suck: Tween = create_tween().set_parallel(true)
	tw_suck.tween_property(clone, "position", mon_center, 1.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(clone, "scale", Vector2(0.01, 0.01), 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(clone, "rotation_degrees", 600.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(filaments, "position", mon_center, 0.96).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_method(
		func(pos: Vector2) -> void: _rings_center = pos,
		lift_pos, mon_center, 0.98
	).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw_suck.tween_method(
		func(s: float) -> void:
			for ring_data in _energy_rings:
				ring_data["scale"] = s,
		1.0, 0.08, 1.02
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_method(
		func(v: float) -> void: absorb_mat.set_shader_parameter("absorb_progress", v),
		0.28, 1.0, 1.05
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_suck.finished

	clone.visible = false
	clone.queue_free()
	filaments.emitting = false
	_clear_energy_rings()


func _spawn_rising_energy_rings(center: Vector2) -> void:
	_clear_energy_rings()
	_rings_center = center
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var ring_count: int = 5
	for i in range(ring_count):
		var line: Line2D = Line2D.new()
		line.closed = true
		line.width = 4.2 if (i % 2 == 0) else 2.6
		line.default_color = Color(0.45, 0.96, 1.0, 0.0)
		line.material = add_mat
		line.z_index = 33
		line.position = center
		line.points = _make_ellipse_points(68.0, 24.0, 28)
		_fx_root.add_child(line)
		_energy_rings.append({
			"line": line,
			"phase": float(i) / float(ring_count),
			"scale": 1.0,
		})
	_rings_active = true


func _clear_energy_rings() -> void:
	_rings_active = false
	for ring_data in _energy_rings:
		var line: Line2D = ring_data.get("line", null) as Line2D
		if line != null and is_instance_valid(line):
			line.queue_free()
	_energy_rings.clear()


func _make_ellipse_points(rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments):
		var ang: float = TAU * float(i) / float(segments)
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts


func _build_banner_showcase_overlay() -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 55

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 96.0
	center.offset_bottom = -180.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var bezel: PanelContainer = PanelContainer.new()
	bezel.name = "MonitorBezel"
	bezel.pivot_offset = Vector2(215.0, 275.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.10, 0.96)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(0.32, 0.90, 1.0, 0.96)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_top = 18.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 18.0
	bezel.add_theme_stylebox_override("panel", style)
	center.add_child(bezel)

	var tex_rect: TextureRect = TextureRect.new()
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.texture = NEX_BANNER_TEX
	tex_rect.custom_minimum_size = Vector2(380.0, 506.0)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bezel.add_child(tex_rect)

	return layer
