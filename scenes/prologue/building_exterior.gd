extends PrologueRoom

const LIGHTNING_SHEET_TEX: Texture2D = preload("res://assets/sprites/vfx/lightning_strike_sheet.png")
const RADIAL_LIGHT_TEX: Texture2D = preload("res://assets/lights/radial_light.png")

@export var cutscene_lightning: bool = false

@onready var gate_blocker: StaticBody2D = $GateBlocker
@onready var gate_interact: Interactable = $YSort/PedestrianGate
@onready var left_gate_leaf: Polygon2D = $PedestrianGateVisuals/LeftGateLeaf
@onready var right_gate_leaf: Polygon2D = $PedestrianGateVisuals/RightGateLeaf
@onready var left_gate_shadow: Polygon2D = $PedestrianGateVisuals/LeftGateShadow
@onready var right_gate_shadow: Polygon2D = $PedestrianGateVisuals/RightGateShadow
@onready var pool_shimmer: ColorRect = $PoolShimmer
@onready var canvas_mod: CanvasModulate = $CanvasModulate
@onready var sunbeams_ext: ColorRect = $Lighting/SunbeamsExterior
@onready var sun_pollen: GPUParticles2D = $Lighting/SunPollen
@onready var morning_sun_light: PointLight2D = get_node_or_null("Lighting/MorningSunLight") as PointLight2D

var _gate_open: bool = false
var _gate_animating: bool = false
var _time: float = 0.0

# Exact gate opening coordinates (left pillar hinge x=724, center x=836, right pillar hinge x=948, y=1384..1516)
const GATE_TOP_Y: float = 1384.0
const GATE_BOT_Y: float = 1516.0
const LEFT_HINGE_X: float = 724.0
const RIGHT_HINGE_X: float = 948.0
const LEAF_W: float = 112.0


func _on_room_ready() -> void:
	gate_interact.interacted.connect(_on_gate_toggled)
	if cutscene_lightning or GameState.pending_lightning_cutscene:
		_run_lightning_cutscene()
		return

	# If returning from the school route, start with the gate cleanly open so you can re-enter smoothly!
	if SceneManager.pending_spawn_id == "from_route_01":
		_gate_open = true
		_set_gate_open_amount(1.0)
		gate_blocker.set_collision_layer_value(1, false)
		gate_interact.set_prompt_label("Cerrar puerta peatonal")
	else:
		_gate_open = false
		_set_gate_open_amount(0.0)
		gate_blocker.set_collision_layer_value(1, true)
		gate_interact.set_prompt_label("Abrir puerta peatonal")

	if not GameState.exterior_arrival_played:
		GameState.set_flag("exterior_arrival_played", true)
		await get_tree().create_timer(0.45).timeout
		DialogueManager.start_dialogue("exterior_arrival")


func _run_lightning_cutscene() -> void:
	# Epic 3-Act prolonged rooftop lightning cutscene (~3.4 seconds):
	#   Act A (~0.95s): 2.39:1 letterbox bars, rapid twilight blue-violet storm darkening, slow-push camera zoom
	#                   (1.04 -> 1.16) toward rooftop solar panels & antenna (426, 82), static micro-sparks & cyan corona + rising hum.
	#   Act B (~0.45s): 3 rapid real-world lightning flicker re-strikes with lightning_strike_sheet.png + additive jagged Line2D
	#                   secondary roof branches, blue-white screen flash, glazed balcony & solar reflections, 0.06s hitstop,
	#                   radial sparks explosion, dual thunder boom & strong damped shake_camera(28.0, 0.72).
	#   Act C (~1.90s): Rolling thunder, glowing embers, electric wisps & rising dark smoke from scorched antenna & solar panels,
	#                   courtyard/building lights briefly flickering twice before sharp cut back to bedroom!
	if player != null:
		player.controls_locked = true
		player.visible = false
	_hide_hud_for_cutscene()
	if sunbeams_ext != null:
		sunbeams_ext.visible = false
	if sun_pollen != null:
		sun_pollen.emitting = false
		sun_pollen.visible = false
	if morning_sun_light != null:
		morning_sun_light.energy = 0.0

	# Storm-sky backdrop above y=0 so strong camera shake never reveals empty clear color below the letterbox edge
	var storm_sky: ColorRect = ColorRect.new()
	storm_sky.name = "StormSkyBackdrop"
	storm_sky.position = Vector2(-160.0, -280.0)
	storm_sky.size = Vector2(2720.0, 310.0)
	storm_sky.color = Color(0.11, 0.15, 0.26, 1.0)
	storm_sky.z_index = -5
	add_child(storm_sky)

	var impact_pos: Vector2 = Vector2(426.0, 82.0)
	var antenna_tip: Vector2 = impact_pos + Vector2(0.0, -64.0)
	var solar_pos: Vector2 = Vector2(368.0, 48.0)

	# Frame rooftop antenna, solar panels, glazed balconies & courtyard lamps cleanly inside the 2.39:1 cinemascope window
	if camera != null:
		camera.reparent(self, false)
		camera.position_smoothing_enabled = false
		camera.limit_left = -80
		camera.limit_top = -180
		camera.limit_right = 2480
		camera.limit_bottom = 1880
		camera.global_position = Vector2(960.0, 432.0)
		camera.zoom = Vector2(1.04, 1.04)
		camera.make_current()
		camera.reset_smoothing()

	var antenna: Node2D = _build_rooftop_antenna(impact_pos)
	add_child(antenna)

	# 2.39:1 Cinematic letterbox bars on CanvasLayer 62 (top & bottom 96 px)
	var letterbox_layer: CanvasLayer = CanvasLayer.new()
	letterbox_layer.name = "CinematicLetterboxLayer"
	letterbox_layer.layer = 62
	add_child(letterbox_layer)

	var top_bar: ColorRect = ColorRect.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = 0.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.color = Color(0.01, 0.012, 0.02, 1.0)
	letterbox_layer.add_child(top_bar)

	var bot_bar: ColorRect = ColorRect.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = 0.0
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_bar.color = Color(0.01, 0.012, 0.02, 1.0)
	letterbox_layer.add_child(bot_bar)

	# Fullscreen electric flash & storm veil on CanvasLayer 65
	var flash_layer: CanvasLayer = CanvasLayer.new()
	flash_layer.name = "LightningFlashLayer"
	flash_layer.layer = 65
	add_child(flash_layer)

	var flash_rect: ColorRect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.84, 0.96, 1.0, 0.0)
	flash_layer.add_child(flash_rect)

	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Courtyard & building lights that glow softly during twilight and flicker twice in Act C
	var flicker_lights: Array[PointLight2D] = []
	var flicker_bulbs: Array[Polygon2D] = []
	var courtyard_light_coords: Array[Vector2] = [
		Vector2(1022.0, 650.0),
		Vector2(1306.0, 642.0),
		Vector2(312.0, 428.0),
		Vector2(312.0, 610.0),
		Vector2(582.0, 356.0),
	]
	for idx in range(courtyard_light_coords.size()):
		var lpos: Vector2 = courtyard_light_coords[idx]
		var cl: PointLight2D = PointLight2D.new()
		cl.texture = RADIAL_LIGHT_TEX
		cl.position = lpos
		cl.color = Color(1.0, 0.85, 0.56, 1.0) if idx < 2 else Color(1.0, 0.89, 0.66, 1.0)
		cl.energy = 0.0
		cl.texture_scale = 3.2 if idx < 2 else 2.6
		add_child(cl)
		flicker_lights.append(cl)

		var bulb: Polygon2D = Polygon2D.new()
		bulb.position = lpos
		bulb.z_index = 20
		bulb.material = add_mat
		var r: float = 11.0 if idx < 2 else 18.0
		var rh: float = 11.0 if idx < 2 else 12.0
		bulb.polygon = PackedVector2Array([
			Vector2(-r, -rh), Vector2(r, -rh), Vector2(r, rh), Vector2(-r, rh)
		])
		bulb.color = Color(1.0, 0.88, 0.62, 0.0)
		add_child(bulb)
		flicker_bulbs.append(bulb)

	# Glazed balcony & solar panel reflection lights + additive specular glass flashes
	var reflection_lights: Array[PointLight2D] = []
	var refl_specs: Array[Dictionary] = [
		{"pos": solar_pos, "scale": 7.5},
		{"pos": Vector2(288.0, 250.0), "scale": 9.0},
		{"pos": Vector2(308.0, 448.0), "scale": 8.5},
		{"pos": Vector2(692.0, 326.0), "scale": 8.5},
	]
	for spec in refl_specs:
		var rl: PointLight2D = PointLight2D.new()
		rl.texture = RADIAL_LIGHT_TEX
		rl.position = spec["pos"] as Vector2
		rl.color = Color(0.58, 0.94, 1.0, 1.0)
		rl.energy = 0.0
		rl.texture_scale = float(spec["scale"])
		add_child(rl)
		reflection_lights.append(rl)

	var glass_sheens: Array[Polygon2D] = _build_glass_reflection_sheens(add_mat)
	for sheen in glass_sheens:
		add_child(sheen)

	# Antenna tip corona glow & crackling pre-strike static micro-sparks (Act A)
	var corona_light: PointLight2D = PointLight2D.new()
	corona_light.texture = RADIAL_LIGHT_TEX
	corona_light.position = antenna_tip
	corona_light.color = Color(0.32, 0.92, 1.0, 1.0)
	corona_light.energy = 0.0
	corona_light.texture_scale = 2.6
	add_child(corona_light)

	var corona_halo: Sprite2D = Sprite2D.new()
	corona_halo.texture = RADIAL_LIGHT_TEX
	corona_halo.material = add_mat
	corona_halo.position = antenna_tip
	corona_halo.scale = Vector2(0.18, 0.18)
	corona_halo.modulate = Color(0.45, 0.96, 1.0, 0.0)
	corona_halo.z_index = 26
	add_child(corona_halo)

	var static_sparks: GPUParticles2D = GPUParticles2D.new()
	static_sparks.z_index = 27
	static_sparks.position = antenna_tip
	static_sparks.emitting = false
	static_sparks.amount = 24
	static_sparks.lifetime = 0.28
	var static_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	static_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	static_mat.emission_sphere_radius = 18.0
	static_mat.direction = Vector3(0.0, -1.0, 0.0)
	static_mat.spread = 180.0
	static_mat.initial_velocity_min = 42.0
	static_mat.initial_velocity_max = 128.0
	static_mat.gravity = Vector3(0.0, 40.0, 0.0)
	static_mat.scale_min = 2.0
	static_mat.scale_max = 4.2
	static_mat.color = Color(0.62, 0.96, 1.0, 0.95)
	static_sparks.process_material = static_mat
	add_child(static_sparks)

	# Nano Banana pixel-art lightning bolt sprite (4 frames x 256x576)
	var bolt: Sprite2D = Sprite2D.new()
	bolt.name = "LightningBoltVFX"
	bolt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bolt.texture = LIGHTNING_SHEET_TEX
	bolt.hframes = 4
	bolt.vframes = 1
	bolt.frame = 0
	bolt.centered = true
	bolt.position = impact_pos + Vector2(0.0, -288.0)
	bolt.scale = Vector2(1.18, 1.08)
	bolt.z_index = 30
	bolt.visible = false
	add_child(bolt)

	# Secondary additive glowing jagged Line2D electric branches container
	var branch_root: Node2D = Node2D.new()
	branch_root.name = "LightningBranches"
	branch_root.z_index = 31
	add_child(branch_root)

	# High-voltage primary strike illumination
	var bolt_light: PointLight2D = PointLight2D.new()
	bolt_light.texture = RADIAL_LIGHT_TEX
	bolt_light.position = impact_pos + Vector2(0.0, 44.0)
	bolt_light.color = Color(0.48, 0.94, 1.0, 1.0)
	bolt_light.energy = 0.0
	bolt_light.texture_scale = 18.0
	add_child(bolt_light)

	# Act B radial rooftop sparks explosion
	var sparks_burst: GPUParticles2D = GPUParticles2D.new()
	sparks_burst.z_index = 32
	sparks_burst.position = impact_pos
	sparks_burst.one_shot = true
	sparks_burst.explosiveness = 0.94
	sparks_burst.emitting = false
	sparks_burst.amount = 64
	sparks_burst.lifetime = 0.85
	var smat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	smat.direction = Vector3(0.0, -1.0, 0.0)
	smat.spread = 98.0
	smat.initial_velocity_min = 140.0
	smat.initial_velocity_max = 440.0
	smat.gravity = Vector3(0.0, 440.0, 0.0)
	smat.scale_min = 3.0
	smat.scale_max = 7.2
	smat.color = Color(0.76, 0.96, 1.0, 1.0)
	sparks_burst.process_material = smat
	add_child(sparks_burst)

	# Act C aftermath: glowing embers, electric wisps & curling dark rising smoke on antenna + solar panels
	var smoke_particles: GPUParticles2D = GPUParticles2D.new()
	smoke_particles.z_index = 28
	smoke_particles.position = impact_pos + Vector2(-18.0, -10.0)
	smoke_particles.emitting = false
	smoke_particles.amount = 34
	smoke_particles.lifetime = 1.75
	smoke_particles.texture = RADIAL_LIGHT_TEX
	var smoke_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	smoke_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	smoke_mat.emission_box_extents = Vector3(52.0, 16.0, 1.0)
	smoke_mat.direction = Vector3(0.24, -1.0, 0.0)
	smoke_mat.spread = 28.0
	smoke_mat.initial_velocity_min = 32.0
	smoke_mat.initial_velocity_max = 74.0
	smoke_mat.gravity = Vector3(14.0, -18.0, 0.0)
	smoke_mat.scale_min = 0.24
	smoke_mat.scale_max = 0.56
	smoke_mat.color = Color(0.11, 0.13, 0.19, 0.64)
	smoke_particles.process_material = smoke_mat
	add_child(smoke_particles)

	var ember_particles: GPUParticles2D = GPUParticles2D.new()
	ember_particles.z_index = 31
	ember_particles.position = impact_pos + Vector2(-12.0, -16.0)
	ember_particles.emitting = false
	ember_particles.amount = 36
	ember_particles.lifetime = 1.40
	var ember_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	ember_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ember_mat.emission_box_extents = Vector3(46.0, 14.0, 1.0)
	ember_mat.direction = Vector3(0.18, -1.0, 0.0)
	ember_mat.spread = 52.0
	ember_mat.initial_velocity_min = 42.0
	ember_mat.initial_velocity_max = 120.0
	ember_mat.gravity = Vector3(18.0, 32.0, 0.0)
	ember_mat.scale_min = 2.4
	ember_mat.scale_max = 5.4
	ember_mat.color = Color(1.0, 0.68, 0.26, 0.96)
	ember_particles.process_material = ember_mat
	add_child(ember_particles)

	var wisp_particles: GPUParticles2D = GPUParticles2D.new()
	wisp_particles.z_index = 32
	wisp_particles.position = antenna_tip + Vector2(0.0, 14.0)
	wisp_particles.emitting = false
	wisp_particles.amount = 22
	wisp_particles.lifetime = 0.55
	var wisp_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	wisp_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	wisp_mat.emission_sphere_radius = 30.0
	wisp_mat.direction = Vector3(0.0, -1.0, 0.0)
	wisp_mat.spread = 140.0
	wisp_mat.initial_velocity_min = 38.0
	wisp_mat.initial_velocity_max = 115.0
	wisp_mat.gravity = Vector3(0.0, -20.0, 0.0)
	wisp_mat.scale_min = 2.2
	wisp_mat.scale_max = 4.8
	wisp_mat.color = Color(0.45, 0.95, 1.0, 0.92)
	wisp_particles.process_material = wisp_mat
	add_child(wisp_particles)

	var scorch_light: PointLight2D = PointLight2D.new()
	scorch_light.texture = RADIAL_LIGHT_TEX
	scorch_light.position = impact_pos + Vector2(-8.0, -12.0)
	scorch_light.color = Color(1.0, 0.58, 0.22, 1.0)
	scorch_light.energy = 0.0
	scorch_light.texture_scale = 3.6
	add_child(scorch_light)

	# Local procedural audio players for rising electric omen hum & secondary deep thunder boom
	var sfx_bus: String = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var hum_player: AudioStreamPlayer = AudioStreamPlayer.new()
	hum_player.bus = sfx_bus
	hum_player.stream = _make_omen_hum_wav()
	hum_player.volume_db = -5.0
	add_child(hum_player)

	var boom_player: AudioStreamPlayer = AudioStreamPlayer.new()
	boom_player.bus = sfx_bus
	boom_player.stream = _make_secondary_thunder_boom_wav()
	boom_player.volume_db = -1.5
	add_child(boom_player)

	# =========================================================================
	# ACT A — OMEN (~0.95 s)
	# =========================================================================
	hum_player.play()
	var storm_twilight: Color = Color(0.22, 0.28, 0.48, 1.0)
	var tw_omen: Tween = create_tween().set_parallel(true)
	tw_omen.tween_property(top_bar, "offset_bottom", 96.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_omen.tween_property(bot_bar, "offset_top", -96.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if canvas_mod != null:
		tw_omen.tween_property(canvas_mod, "color", storm_twilight, 0.88).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if camera != null:
		tw_omen.tween_property(camera, "zoom", Vector2(1.16, 1.16), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_omen.tween_property(camera, "global_position", Vector2(865.0, 382.0), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for idx in range(flicker_lights.size()):
		tw_omen.tween_property(flicker_lights[idx], "energy", 0.56, 0.78).set_trans(Tween.TRANS_SINE)
		tw_omen.tween_property(flicker_bulbs[idx], "color:a", 0.42, 0.78).set_trans(Tween.TRANS_SINE)

	await get_tree().create_timer(0.28).timeout
	static_sparks.emitting = true

	# Faint cyan corona pulsing & escalating on the antenna tip
	var tw_corona: Tween = create_tween()
	tw_corona.tween_method(
		func(v: float) -> void:
			corona_light.energy = v * 2.2
			corona_halo.modulate.a = clampf(v * 0.92, 0.0, 0.95)
			var s: float = lerpf(0.16, 0.48, v)
			corona_halo.scale = Vector2(s, s),
		0.0, 0.58, 0.22
	).set_trans(Tween.TRANS_SINE)
	tw_corona.tween_method(
		func(v: float) -> void:
			corona_light.energy = v * 2.2
			corona_halo.modulate.a = clampf(v * 0.92, 0.0, 0.95)
			var s: float = lerpf(0.16, 0.48, v)
			corona_halo.scale = Vector2(s, s),
		0.58, 0.28, 0.14
	)
	tw_corona.tween_method(
		func(v: float) -> void:
			corona_light.energy = v * 2.6
			corona_halo.modulate.a = clampf(v * 0.95, 0.0, 1.0)
			var s: float = lerpf(0.20, 0.62, v)
			corona_halo.scale = Vector2(s, s),
		0.28, 1.0, 0.31
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_corona.finished

	# =========================================================================
	# ACT B — MULTI-PULSE BLINDING STRIKE (~0.45 s)
	# =========================================================================
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260426
	AudioManager.play_lightning_thunder()

	# Pre-stroke downward leader (0.04s)
	bolt.visible = true
	bolt.frame = 0
	bolt.flip_h = false
	bolt_light.energy = 1.6
	await get_tree().create_timer(0.04).timeout

	# RE-STRIKE 1 — Full blinding main impact + 0.06s hitstop tension beat!
	bolt.frame = 1
	bolt.modulate = Color(1.32, 1.42, 1.55, 1.0)
	bolt_light.energy = 4.4
	flash_rect.color = Color(0.86, 0.97, 1.0, 0.94)
	if canvas_mod != null:
		canvas_mod.color = Color(0.96, 0.99, 1.0, 1.0)
	_set_reflection_intensity(reflection_lights, glass_sheens, 3.8, 0.88)
	_regenerate_lightning_branches(branch_root, impact_pos, antenna_tip, add_mat, rng, 1.0)
	sparks_burst.emitting = true

	# 0.06s hitstop beat before unleashing the shockwave shake & secondary boom
	await get_tree().create_timer(0.06).timeout
	boom_player.play()
	shake_camera(28.0, 0.72)

	# Brief dip between Strike 1 & Strike 2 (0.05s)
	bolt.frame = 2
	bolt_light.energy = 1.9
	flash_rect.color.a = 0.24
	if canvas_mod != null:
		canvas_mod.color = Color(0.46, 0.56, 0.78, 1.0)
	_set_reflection_intensity(reflection_lights, glass_sheens, 1.2, 0.28)
	branch_root.modulate.a = 0.45
	await get_tree().create_timer(0.05).timeout

	# RE-STRIKE 2 — Rapid natural flicker return stroke (0.06s peak + 0.05s dip)
	bolt.frame = 1
	bolt.flip_h = true
	bolt.position = impact_pos + Vector2(3.0, -288.0)
	bolt_light.energy = 3.9
	flash_rect.color.a = 0.84
	if canvas_mod != null:
		canvas_mod.color = Color(0.88, 0.96, 1.0, 1.0)
	_set_reflection_intensity(reflection_lights, glass_sheens, 3.3, 0.78)
	branch_root.modulate.a = 1.0
	_regenerate_lightning_branches(branch_root, impact_pos, antenna_tip, add_mat, rng, 0.95)
	await get_tree().create_timer(0.06).timeout

	bolt.frame = 2
	bolt_light.energy = 1.5
	flash_rect.color.a = 0.20
	if canvas_mod != null:
		canvas_mod.color = Color(0.42, 0.52, 0.74, 1.0)
	_set_reflection_intensity(reflection_lights, glass_sheens, 0.95, 0.22)
	branch_root.modulate.a = 0.35
	await get_tree().create_timer(0.05).timeout

	# RE-STRIKE 3 — Final violent forked discharge & fragmentation (0.07s + 0.06s + 0.06s)
	bolt.frame = 2
	bolt.flip_h = false
	bolt.position = impact_pos + Vector2(-2.0, -288.0)
	bolt_light.energy = 3.4
	flash_rect.color.a = 0.72
	if canvas_mod != null:
		canvas_mod.color = Color(0.80, 0.92, 1.0, 1.0)
	_set_reflection_intensity(reflection_lights, glass_sheens, 2.7, 0.65)
	branch_root.modulate.a = 1.0
	_regenerate_lightning_branches(branch_root, impact_pos, antenna_tip, add_mat, rng, 1.15)
	await get_tree().create_timer(0.07).timeout

	bolt.frame = 3
	bolt_light.energy = 1.4
	flash_rect.color.a = 0.22
	branch_root.modulate.a = 0.32
	if canvas_mod != null:
		canvas_mod.color = Color(0.36, 0.44, 0.66, 1.0)
	await get_tree().create_timer(0.06).timeout

	bolt.visible = false
	_clear_children(branch_root)
	static_sparks.emitting = false
	corona_light.energy = 0.0
	corona_halo.modulate.a = 0.0
	await get_tree().create_timer(0.06).timeout

	# =========================================================================
	# ACT C — THUNDER & LINGERING AFTERMATH (~1.90 s)
	# =========================================================================
	smoke_particles.emitting = true
	ember_particles.emitting = true
	wisp_particles.emitting = true

	var aftermath_dark: Color = Color(0.20, 0.25, 0.44, 1.0)
	var tw_decay: Tween = create_tween().set_parallel(true)
	tw_decay.tween_property(flash_rect, "color:a", 0.0, 0.26).set_trans(Tween.TRANS_SINE)
	tw_decay.tween_property(bolt_light, "energy", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	tw_decay.tween_property(scorch_light, "energy", 1.15, 0.25).set_trans(Tween.TRANS_SINE)
	if canvas_mod != null:
		tw_decay.tween_property(canvas_mod, "color", aftermath_dark, 0.32).set_trans(Tween.TRANS_SINE)
	if camera != null:
		tw_decay.tween_property(camera, "zoom", Vector2(1.13, 1.13), 1.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for rl in reflection_lights:
		tw_decay.tween_property(rl, "energy", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
	for sheen in glass_sheens:
		tw_decay.tween_property(sheen, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)

	# Linger with rising smoke, embers & wisps while thunder rolls (0.42s)
	await get_tree().create_timer(0.42).timeout

	# Courtyard & building power-grid FLICKER #1 (0.21s)
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.06, 0.05)
	scorch_light.energy = 1.65
	await get_tree().create_timer(0.07).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.52, 0.40)
	await get_tree().create_timer(0.05).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.04, 0.04)
	await get_tree().create_timer(0.09).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.56, 0.44)
	scorch_light.energy = 0.88

	# Rolling reverberation pause (0.45s)
	await get_tree().create_timer(0.45).timeout

	# Courtyard & building power-grid FLICKER #2 (0.23s)
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.04, 0.03)
	scorch_light.energy = 1.45
	await get_tree().create_timer(0.08).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.64, 0.50)
	await get_tree().create_timer(0.04).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.08, 0.07)
	await get_tree().create_timer(0.11).timeout
	_set_courtyard_lights(flicker_lights, flicker_bulbs, 0.22, 0.16)
	scorch_light.energy = 0.65

	# Final brooding beat watching scorched smoke & wisps curl skyward (0.59s)
	await get_tree().create_timer(0.59).timeout

	GameState.pending_lightning_cutscene = false
	GameState.returning_from_lightning_cutscene = true
	SceneManager.change_scene(
		GameState.get_starting_bedroom_scene(),
		"from_hallway",
		SceneManager.TransitionStyle.FADE,
		"up"
	)


func _hide_hud_for_cutscene() -> void:
	var nodes: Array[Node] = []
	if objective_hint != null:
		nodes.append(objective_hint)
	var card_node: Node = get_node_or_null("ObjectiveCard")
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


func _build_glass_reflection_sheens(add_mat: CanvasItemMaterial) -> Array[Polygon2D]:
	var result: Array[Polygon2D] = []
	var quads: Array[PackedVector2Array] = [
		# Solar panel array specular glare
		PackedVector2Array([Vector2(304, 16), Vector2(446, 16), Vector2(430, 74), Vector2(288, 74)]),
		# Upper penthouse balcony glazed panels
		PackedVector2Array([Vector2(154, 212), Vector2(458, 212), Vector2(458, 266), Vector2(154, 266)]),
		# Mid-upper left glazed balcony
		PackedVector2Array([Vector2(154, 398), Vector2(454, 398), Vector2(454, 446), Vector2(154, 446)]),
		# Right-angled wing glazed balcony
		PackedVector2Array([Vector2(648, 250), Vector2(786, 164), Vector2(786, 218), Vector2(648, 304)]),
	]
	for q in quads:
		var poly: Polygon2D = Polygon2D.new()
		poly.polygon = q
		poly.material = add_mat
		poly.z_index = 24
		poly.color = Color(0.68, 0.96, 1.0, 0.0)
		result.append(poly)
	return result


func _set_reflection_intensity(
	lights: Array[PointLight2D],
	sheens: Array[Polygon2D],
	energy: float,
	sheen_alpha: float
) -> void:
	for rl in lights:
		rl.energy = energy
	for sheen in sheens:
		sheen.color.a = sheen_alpha


func _set_courtyard_lights(
	lights: Array[PointLight2D],
	bulbs: Array[Polygon2D],
	energy: float,
	bulb_alpha: float
) -> void:
	for idx in range(lights.size()):
		lights[idx].energy = energy
		if idx < bulbs.size():
			bulbs[idx].color.a = bulb_alpha


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _regenerate_lightning_branches(
	parent: Node2D,
	impact_pos: Vector2,
	antenna_tip: Vector2,
	add_mat: CanvasItemMaterial,
	rng: RandomNumberGenerator,
	intensity: float
) -> void:
	_clear_children(parent)
	var branch_targets: Array[Vector2] = [
		Vector2(304.0, 44.0),
		Vector2(376.0, 26.0),
		Vector2(548.0, 74.0),
		Vector2(236.0, 126.0),
		Vector2(512.0, 178.0),
		Vector2(296.0, 224.0),
	]
	for t_idx in range(branch_targets.size()):
		var start_p: Vector2 = antenna_tip if t_idx < 3 else impact_pos + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-42.0, -8.0))
		var end_p: Vector2 = branch_targets[t_idx] + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-16.0, 16.0))
		var pts: PackedVector2Array = _build_jagged_polyline(start_p, end_p, 6, 18.0, rng)
		_add_glowing_arc_line(parent, pts, add_mat, 9.5 * intensity, 2.8 * intensity, 0.85)

		# Forked secondary twig off mid-branch
		if pts.size() >= 4:
			var mid_p: Vector2 = pts[2]
			var twig_end: Vector2 = mid_p + (end_p - start_p).normalized().rotated(rng.randf_range(-0.85, 0.85)) * rng.randf_range(42.0, 88.0)
			var twig_pts: PackedVector2Array = _build_jagged_polyline(mid_p, twig_end, 4, 12.0, rng)
			_add_glowing_arc_line(parent, twig_pts, add_mat, 5.5 * intensity, 1.8 * intensity, 0.68)


func _build_jagged_polyline(
	start_p: Vector2,
	end_p: Vector2,
	segments: int,
	jitter: float,
	rng: RandomNumberGenerator
) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var dir: Vector2 = end_p - start_p
	var perp: Vector2 = Vector2(-dir.y, dir.x).normalized()
	pts.append(start_p)
	for i in range(1, segments):
		var t: float = float(i) / float(segments)
		var base: Vector2 = start_p.lerp(end_p, t)
		var offset: float = rng.randf_range(-jitter, jitter) * sin(t * PI)
		pts.append(base + perp * offset)
	pts.append(end_p)
	return pts


func _add_glowing_arc_line(
	parent: Node2D,
	pts: PackedVector2Array,
	add_mat: CanvasItemMaterial,
	glow_width: float,
	core_width: float,
	alpha: float
) -> void:
	var glow_line: Line2D = Line2D.new()
	glow_line.points = pts
	glow_line.width = glow_width
	glow_line.default_color = Color(0.24, 0.86, 1.0, alpha * 0.68)
	glow_line.material = add_mat
	glow_line.joint_mode = Line2D.LINE_JOINT_ROUND
	glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(glow_line)

	var core_line: Line2D = Line2D.new()
	core_line.points = pts
	core_line.width = core_width
	core_line.default_color = Color(0.95, 0.99, 1.0, alpha)
	core_line.material = add_mat
	core_line.joint_mode = Line2D.LINE_JOINT_ROUND
	core_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	core_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(core_line)


func _make_omen_hum_wav() -> AudioStreamWAV:
	var sr: int = 22050
	var duration: float = 0.98
	var count: int = int(duration * float(sr))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001
	for i in range(count):
		var sec: float = float(i) / float(sr)
		var t: float = sec / duration
		var freq: float = lerpf(58.0, 152.0, t * t)
		phase += TAU * freq / float(sr)
		var sub: float = sin(phase) * 0.42 + sin(phase * 2.0) * 0.18 + sin(phase * 3.0) * 0.08
		var env: float = smoothstep(0.0, 0.25, t) * (0.28 + 0.72 * t)
		var crackle: float = 0.0
		if t > 0.28 and rng.randf() < (0.015 + 0.055 * t):
			crackle = rng.randf_range(-0.35, 0.35) * t
		var sample: float = clampf((sub * env + crackle) * 0.55, -0.95, 0.95)
		bytes.encode_s16(i * 2, clampi(int(round(sample * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	return wav


func _make_secondary_thunder_boom_wav() -> AudioStreamWAV:
	var sr: int = 22050
	var duration: float = 2.10
	var count: int = int(duration * float(sr))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var lp1: float = 0.0
	var lp2: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42077
	for i in range(count):
		var sec: float = float(i) / float(sr)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.045)
		lp2 = lerpf(lp2, lp1, 0.06)
		var sub_hit: float = sin(TAU * lerpf(82.0, 34.0, minf(sec / 0.85, 1.0)) * sec) * exp(-sec * 2.1) * 0.72
		var echo_surge: float = 0.55 + 0.45 * sin(sec * 7.8) * cos(sec * 3.1)
		var roll: float = lp2 * 3.2 * exp(-sec * 0.92) * echo_surge
		var second_crack: float = 0.0
		if sec >= 0.26 and sec <= 0.62:
			var sc: float = sec - 0.26
			second_crack = n * exp(-sc * 12.0) * 0.38
		var sample: float = clampf((sub_hit + roll + second_crack) * 0.78, -0.98, 0.98)
		bytes.encode_s16(i * 2, clampi(int(round(sample * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = bytes
	return wav


func _build_rooftop_antenna(base_pos: Vector2) -> Node2D:
	var root_n: Node2D = Node2D.new()
	root_n.name = "RooftopAntenna"
	root_n.position = base_pos
	root_n.z_index = 15

	var mast: Polygon2D = Polygon2D.new()
	mast.color = Color(0.16, 0.19, 0.24, 1.0)
	mast.polygon = PackedVector2Array([Vector2(-3, -64), Vector2(3, -64), Vector2(4, 16), Vector2(-4, 16)])
	root_n.add_child(mast)

	for bar_y in [-56.0, -40.0, -24.0]:
		var half_w: float = 22.0 if bar_y < -45.0 else (18.0 if bar_y < -30.0 else 14.0)
		var bar: Polygon2D = Polygon2D.new()
		bar.color = Color(0.22, 0.26, 0.34, 1.0)
		bar.polygon = PackedVector2Array([
			Vector2(-half_w, bar_y - 2.0), Vector2(half_w, bar_y - 2.0),
			Vector2(half_w, bar_y + 2.0), Vector2(-half_w, bar_y + 2.0)
		])
		root_n.add_child(bar)
	return root_n


func _process(delta: float) -> void:
	_time += delta
	if pool_shimmer != null:
		pool_shimmer.color.a = 0.08 + 0.06 * (sin(_time * 2.4) * 0.5 + 0.5)


# Swings both dark-iron double gate leaves smoothly on their side hinges with perspective depth + shadows!
func _set_gate_open_amount(t: float) -> void:
	var clamped: float = clampf(t, 0.0, 1.0)
	var angle: float = clamped * deg_to_rad(84.0)
	var cos_a: float = cos(angle)
	var sin_a: float = sin(angle)

	# Swinging inward toward the courtyard (negative Y in top-down perspective!)
	var depth_y: float = -62.0 * sin_a
	var proj_x: float = LEAF_W * cos_a

	# Left leaf hinged at LEFT_HINGE_X (724)
	var lx_free: float = LEFT_HINGE_X + proj_x
	left_gate_leaf.polygon = PackedVector2Array([
		Vector2(LEFT_HINGE_X, GATE_TOP_Y),
		Vector2(lx_free, GATE_TOP_Y + depth_y),
		Vector2(lx_free, GATE_BOT_Y + depth_y),
		Vector2(LEFT_HINGE_X, GATE_BOT_Y),
	])
	left_gate_shadow.polygon = PackedVector2Array([
		Vector2(LEFT_HINGE_X, GATE_BOT_Y),
		Vector2(lx_free, GATE_BOT_Y + depth_y),
		Vector2(lx_free + 10.0, GATE_BOT_Y + depth_y + 20.0),
		Vector2(LEFT_HINGE_X + 6.0, GATE_BOT_Y + 18.0),
	])

	# Right leaf hinged at RIGHT_HINGE_X (948)
	var rx_free: float = RIGHT_HINGE_X - proj_x
	right_gate_leaf.polygon = PackedVector2Array([
		Vector2(rx_free, GATE_TOP_Y + depth_y),
		Vector2(RIGHT_HINGE_X, GATE_TOP_Y),
		Vector2(RIGHT_HINGE_X, GATE_BOT_Y),
		Vector2(rx_free, GATE_BOT_Y + depth_y),
	])
	right_gate_shadow.polygon = PackedVector2Array([
		Vector2(rx_free, GATE_BOT_Y + depth_y),
		Vector2(RIGHT_HINGE_X, GATE_BOT_Y),
		Vector2(RIGHT_HINGE_X - 6.0, GATE_BOT_Y + 18.0),
		Vector2(rx_free - 10.0, GATE_BOT_Y + depth_y + 20.0),
	])


func _on_gate_toggled(_p: Player) -> void:
	if _gate_animating:
		return
	_gate_animating = true
	AudioManager.play_gate_creak()

	if not _gate_open:
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate_open_amount, 0.0, 1.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished
		# Disable solid collision ONLY once the metal leaves have visibly swung open!
		gate_blocker.set_collision_layer_value(1, false)
		_gate_open = true
		gate_interact.set_prompt_label("Cerrar puerta peatonal")
	else:
		# Re-enable blocker before closing so player never clips through closing bars
		gate_blocker.set_collision_layer_value(1, true)
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate_open_amount, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		_gate_open = false
		gate_interact.set_prompt_label("Abrir puerta peatonal")

	_gate_animating = false
