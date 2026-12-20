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
	# Dramatic rapid exterior shot: dark storm cloud -> lightning bolt strikes rooftop antenna/solar panels -> thunder & sparks -> cut back to bedroom!
	if player != null:
		player.controls_locked = true
		player.visible = false
	if objective_hint != null:
		objective_hint.visible = false
	if sunbeams_ext != null:
		sunbeams_ext.visible = false
	if sun_pollen != null:
		sun_pollen.emitting = false
		sun_pollen.visible = false
	if canvas_mod != null:
		canvas_mod.color = Color(0.32, 0.38, 0.56, 1.0)

	# Frame the upper-left residential building facade, balconies, rooftop solar panels & sky
	if camera != null:
		camera.reparent(self, false)
		camera.position_smoothing_enabled = false
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = 2400
		camera.limit_bottom = 1800
		camera.global_position = Vector2(900.0, 510.0)
		camera.zoom = Vector2(1.08, 1.08)
		camera.make_current()
		camera.reset_smoothing()

	# Rooftop TV antenna mast right beside the solar panels (exact lightning strike target!)
	var impact_pos: Vector2 = Vector2(426.0, 82.0)
	var antenna: Node2D = _build_rooftop_antenna(impact_pos)
	add_child(antenna)

	# Fullscreen electric flash layer
	var flash_layer: CanvasLayer = CanvasLayer.new()
	flash_layer.layer = 65
	add_child(flash_layer)
	var flash_rect: ColorRect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.84, 0.96, 1.0, 0.0)
	flash_layer.add_child(flash_rect)

	# Nano Banana 3 pixel-art lightning bolt sprite (4 frames x 256x576)
	var bolt: Sprite2D = Sprite2D.new()
	bolt.name = "LightningBoltVFX"
	bolt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bolt.texture = LIGHTNING_SHEET_TEX
	bolt.hframes = 4
	bolt.vframes = 1
	bolt.frame = 0
	bolt.centered = true
	bolt.position = impact_pos + Vector2(0.0, -248.0)
	bolt.scale = Vector2(1.15, 1.05)
	bolt.z_index = 30
	bolt.visible = false
	add_child(bolt)

	# High-voltage rooftop reflection light
	var bolt_light: PointLight2D = PointLight2D.new()
	bolt_light.texture = RADIAL_LIGHT_TEX
	bolt_light.position = impact_pos + Vector2(0.0, 48.0)
	bolt_light.color = Color(0.42, 0.92, 1.0, 1.0)
	bolt_light.energy = 0.0
	bolt_light.texture_scale = 15.0
	add_child(bolt_light)

	# Pixel-art rooftop impact sparks
	var sparks: GPUParticles2D = GPUParticles2D.new()
	sparks.z_index = 31
	sparks.position = impact_pos
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.emitting = false
	sparks.amount = 44
	sparks.lifetime = 0.72
	var smat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	smat.direction = Vector3(0.0, -1.0, 0.0)
	smat.spread = 82.0
	smat.initial_velocity_min = 120.0
	smat.initial_velocity_max = 380.0
	smat.gravity = Vector3(0.0, 420.0, 0.0)
	smat.scale_min = 3.0
	smat.scale_max = 7.0
	smat.color = Color(0.62, 0.95, 1.0, 1.0)
	sparks.process_material = smat
	add_child(sparks)

	# Wait briefly for dark storm tension, then strike ULTRA fast (~0.18s across 4 crisp frames)!
	await get_tree().create_timer(0.32).timeout
	AudioManager.play_lightning_thunder()

	bolt.visible = true
	bolt.frame = 0
	bolt_light.energy = 1.1
	await get_tree().create_timer(0.045).timeout

	# Frame 1: FULL BLINDING IMPACT!
	bolt.frame = 1
	bolt_light.energy = 3.2
	flash_rect.color.a = 0.88
	sparks.emitting = true
	if canvas_mod != null:
		canvas_mod.color = Color(0.92, 0.98, 1.0, 1.0)
	shake_camera(22.0, 0.48)
	await get_tree().create_timer(0.065).timeout

	# Frame 2: Secondary forked surge
	bolt.frame = 2
	bolt_light.energy = 2.4
	flash_rect.color.a = 0.42
	if canvas_mod != null:
		canvas_mod.color = Color(0.55, 0.68, 0.88, 1.0)
	await get_tree().create_timer(0.065).timeout

	# Frame 3: Residual crackling fragments
	bolt.frame = 3
	bolt_light.energy = 1.2
	var tw_fade: Tween = create_tween().set_parallel(true)
	tw_fade.tween_property(flash_rect, "color:a", 0.0, 0.24)
	tw_fade.tween_property(bolt_light, "energy", 0.0, 0.32)
	if canvas_mod != null:
		tw_fade.tween_property(canvas_mod, "color", Color(0.32, 0.38, 0.56, 1.0), 0.28)
	await get_tree().create_timer(0.085).timeout
	bolt.visible = false

	# Linger ~0.85s while sparks rain down & thunder rumbles (total shot ~1.55s)
	await get_tree().create_timer(0.85).timeout

	GameState.pending_lightning_cutscene = false
	GameState.returning_from_lightning_cutscene = true
	SceneManager.change_scene(
		GameState.get_starting_bedroom_scene(),
		"from_hallway",
		SceneManager.TransitionStyle.FADE,
		"up"
	)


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
