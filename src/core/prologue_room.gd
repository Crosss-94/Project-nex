class_name PrologueRoom
extends Node2D

const OBJECTIVE_HINT_SCENE: PackedScene = preload("res://src/ui/objective_hint.tscn")
const VIGNETTE_SHADER: Shader = preload("res://shaders/atmosphere_vignette.gdshader")

@export var room_bounds: Rect2i = Rect2i(0, 0, 1920, 1440)
@export var ambient_audio: String = "morning"
@export var footstep_surface: String = "wood"
@export var player_base_scale: float = 2.0
@export var use_perspective_scale: bool = false
@export var perspective_y_min: float = 480.0
@export var perspective_y_max: float = 2240.0
@export var perspective_scale_min: float = 1.45
@export var perspective_scale_max: float = 3.05
@export var shadow_alpha: float = 0.88

@export_group("Atmosphere")
@export var vignette_color: Color = Color(0.05, 0.04, 0.09, 1.0)
@export var vignette_intensity: float = 0.22
@export var grade_tint: Color = Color(1.0, 0.96, 0.90, 0.04)
@export var top_darkness: float = 0.0
@export var glow_intensity: float = 0.30

var player: Player = null
var camera: Camera2D = null
var objective_hint: CanvasLayer = null
var debug_overlay: DebugCollisionOverlay = null


func _ready() -> void:
	AudioManager.set_ambient(ambient_audio)
	_setup_world_environment()
	_setup_atmosphere_overlay()
	_setup_objective_hint()
	_setup_player_and_camera()
	_setup_debug_overlay()
	_on_room_ready()


func _on_room_ready() -> void:
	pass


func _setup_world_environment() -> void:
	if has_node("WorldEnvironment"):
		return
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = glow_intensity
	env.glow_strength = 0.68
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	we.environment = env
	add_child(we)


func _setup_atmosphere_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "AtmosphereLayer"
	layer.layer = 15
	add_child(layer)

	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter("vignette_color", vignette_color)
	mat.set_shader_parameter("vignette_intensity", vignette_intensity)
	mat.set_shader_parameter("grade_tint", grade_tint)
	mat.set_shader_parameter("top_darkness", top_darkness)
	rect.material = mat
	layer.add_child(rect)


func _setup_objective_hint() -> void:
	if ResourceLoader.exists("res://src/ui/objective_card.tscn"):
		var card_scene: PackedScene = ResourceLoader.load("res://src/ui/objective_card.tscn") as PackedScene
		if card_scene != null:
			objective_hint = card_scene.instantiate() as CanvasLayer
			add_child(objective_hint)
			return
	objective_hint = OBJECTIVE_HINT_SCENE.instantiate()
	add_child(objective_hint)


func _setup_debug_overlay() -> void:
	debug_overlay = DebugCollisionOverlay.new()
	debug_overlay.name = "DebugCollisionOverlay"
	add_child(debug_overlay)
	debug_overlay.setup(self)


func _setup_player_and_camera() -> void:
	player = get_node_or_null("YSort/Player") as Player
	if player == null:
		player = get_node_or_null("Player") as Player
	if player == null:
		return

	player.footstep_surface = footstep_surface
	player.base_scale = player_base_scale
	player.enable_perspective_scale = use_perspective_scale
	player.perspective_y_min = perspective_y_min
	player.perspective_y_max = perspective_y_max
	player.perspective_scale_min = perspective_scale_min
	player.perspective_scale_max = perspective_scale_max
	if player.visual != null:
		player.visual.set_shadow_alpha(shadow_alpha)

	var spawn_node: Marker2D = _find_spawn_point(SceneManager.pending_spawn_id)
	if spawn_node != null:
		player.global_position = spawn_node.global_position
		var meta_facing: String = str(spawn_node.get_meta("facing", "down"))
		var facing: String = SceneManager.pending_facing if not SceneManager.pending_facing.is_empty() else meta_facing
		player.set_facing_direction(facing)

	# CRITICAL: Apply exact room scale & visibility SYNCHRONOUSLY before first painted frame (0 giant frames!)
	player.visible = true
	player.rotation_degrees = 0.0
	if player.visual != null:
		player.visual.set_shadow_visible(true)
	player.apply_scale_immediately()

	# Full HD 1920x1080 smooth Camera2D with instant initial snap (no zoom/smoothing jump!)
	camera = Camera2D.new()
	camera.name = "RoomCamera"
	camera.zoom = Vector2.ONE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.5
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	player.add_child(camera)

	var vp_w: int = 1920
	var vp_h: int = 1080
	if room_bounds.size.x >= vp_w:
		camera.limit_left = room_bounds.position.x
		camera.limit_right = room_bounds.position.x + room_bounds.size.x
	else:
		var cx: int = room_bounds.position.x + room_bounds.size.x / 2
		camera.limit_left = cx - vp_w / 2
		camera.limit_right = cx + vp_w / 2
	if room_bounds.size.y >= vp_h:
		camera.limit_top = room_bounds.position.y
		camera.limit_bottom = room_bounds.position.y + room_bounds.size.y
	else:
		var cy: int = room_bounds.position.y + room_bounds.size.y / 2
		camera.limit_top = cy - vp_h / 2
		camera.limit_bottom = cy + vp_h / 2

	camera.make_current()
	camera.reset_smoothing()


func _find_spawn_point(spawn_id: String) -> Marker2D:
	var container: Node = get_node_or_null("SpawnPoints")
	if container == null:
		return null
	if not spawn_id.is_empty() and container.has_node(spawn_id):
		return container.get_node(spawn_id) as Marker2D
	for child in container.get_children():
		if child is Marker2D:
			return child as Marker2D
	return null


func shake_camera(intensity: float = 10.0, duration: float = 0.45) -> void:
	if camera == null:
		return
	var elapsed: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	while elapsed < duration:
		var t: float = 1.0 - (elapsed / duration)
		camera.offset = Vector2(
			rng.randf_range(-intensity, intensity) * t,
			rng.randf_range(-intensity, intensity) * t
		)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	camera.offset = Vector2.ZERO
