class_name Player25D
extends CharacterBody3D

# 2.5D HD-2D Chibi Player Controller for Isla A1 (Marcos & Hector)
# Conforms strictly to docs/ISLA_A1_ARCHITECTURE.md:
#   - TEXELS_PER_METER = 16.0 -> AnimatedSprite3D pixel_size = 0.03125
#   - Group "player_25d", collision_layer = 2, collision_mask = 1
#   - floor_snap_length = 0.65, floor_max_angle = deg_to_rad(52.0)
#   - Camera-relative movement, HD-2D Camera3D rig (-35 deg, FOV 36, zoom 11.5..20.0, DoF sync)
#   - Grounded normal-aligned elliptical contact shadow, surface footsteps, sprint dust
#   - Attack showcase (J / F / Left Click -> ready -> attack + cyan slash light + swoosh SFX)
#   - 3D Interaction detector (Area3D radius 2.6m, mask 4) + projected 1080p [E] <label> HUD prompt

signal interactable_changed(target: Node)
signal attack_performed(weapon_type: String)

const CHIBI_BASE_DIR: String = "res://assets/sprites/characters_a1"
const TEXELS_PER_METER: float = 16.0
const SPRITE_PIXEL_SIZE: float = 0.03125 # 16.0 logical texels/m -> 56 px body = exact 1.75 m hero!
const WALK_CELL_W: int = 48
const WALK_CELL_H: int = 64
const IDLE_OFFSET_Y: float = 28.5 # idle/ready/attack bottom shoe row y=59 -> +0.5 px (+1.56 cm) flush above y=0.0
const WALK_OFFSET_Y: float = 30.5 # walk_sheet bottom shoe row y=61 -> +0.5 px (+1.56 cm) flush above y=0.0
const SPRITE_OFFSET_Y: float = IDLE_OFFSET_Y
const READY_TORSO_OFFSET_X: float = 6.0 # ready.png torso at x=26 in 64px -> +/-6px keeps torso centered at x=0

# Realistic calibrated speeds for 6.25 x 7.50 km Isla A1 (no foot sliding!)
const WALK_SPEED: float = 2.6
const SPRINT_SPEED: float = 6.4
const ACCEL: float = 26.0
const DECEL: float = 30.0
const GRAVITY: float = 26.0
const WALK_BASE_FPS: float = 10.5

# EthrA-style Free 360° Third-Person Orbital Camera
const CAM_PITCH_DEFAULT_DEG: float = -22.0
const CAM_PITCH_MIN_DEG: float = -72.0
const CAM_PITCH_MAX_DEG: float = -8.0
const CAM_FOV: float = 44.0
const CAM_LERP_SPEED: float = 10.0
const CAM_DIST_MIN: float = 4.5
const CAM_DIST_MAX: float = 18.0
const CAM_DIST_DEFAULT: float = 8.5
const CAM_ZOOM_STEP: float = 1.0
const CAM_KEY_ORBIT_SPEED_DEG: float = 95.0
const CAM_KEY_PITCH_SPEED_DEG: float = 55.0

const SAMPLE_RATE: int = 22050

@export var default_surface: String = "grass"
@export var camera_follow_height: float = 1.35

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var contact_shadow: MeshInstance3D = $ContactShadow
@onready var ground_ray: RayCast3D = $GroundRay
@onready var sprint_dust: GPUParticles3D = $SprintDust
@onready var slash_light: OmniLight3D = $SlashLight
@onready var slash_sparks: GPUParticles3D = $SlashSparks
@onready var interact_area: Area3D = $InteractArea3D
@onready var camera_rig: Node3D = $CameraRig
@onready var camera_yaw: Node3D = $CameraRig/CameraYaw
@onready var camera_pitch: Node3D = $CameraRig/CameraYaw/CameraPitch
@onready var spring_arm: SpringArm3D = $CameraRig/CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraRig/CameraYaw/CameraPitch/SpringArm3D/Camera3D
@onready var prompt_layer: CanvasLayer = $PromptLayer

var controls_locked: bool = false
var debug_fly_enabled: bool = false
var debug_noclip_enabled: bool = false
var debug_speed_multiplier: float = 1.0

var _loaded_character: String = ""
var _facing_dir: String = "up"
var _world_facing_xz: Vector2 = Vector2(0.0, -1.0) # True world-space heading (for 360° camera-relative sprite facing!)
var _last_horiz_sign: int = 1 # +1 right, -1 left
var _cinematic_mode: bool = false

# Free 360° EthrA orbital camera rig state
var _target_cam_dist: float = CAM_DIST_DEFAULT
var _current_cam_dist: float = CAM_DIST_DEFAULT
var _target_yaw_deg: float = 0.0
var _current_yaw_deg: float = 0.0
var _target_pitch_deg: float = CAM_PITCH_DEFAULT_DEG
var _current_pitch_deg: float = CAM_PITCH_DEFAULT_DEG
var _camera_sensitivity: float = 0.35
var _camera_invert_y: bool = false
var _camera_rmb_only: bool = false
var _rmb_orbiting: bool = false
var _walk_frame_count: int = 4
var _cam_attributes: CameraAttributesPractical = null
var _dof_mode: int = 0 # 0=Desactivada (default crisp horizon), 1=Sutil, 2=Activada

# Custom waypoint compass HUD (for Horizon-style [M] map marker!)
var _compass_panel: PanelContainer = null
var _compass_label: Label = null

# Animation & footsteps state
var _last_walk_frame: int = -1
var _current_surface: String = "grass"

# Attack showcase state
var _is_attacking: bool = false
var _attack_elapsed: float = 0.0
var _attack_phase: int = 0 # 0=idle, 1=ready windup, 2=attack slash, 3=ready recovery
var _attack_flip_h: bool = false
var _attack_cooldown: float = 0.0
var _slash_light_energy: float = 0.0

# 3D Interaction & projected HUD prompt state
var _nearby_interactables: Array[Area3D] = []
var _active_interactable: Area3D = null
var _prompt_root: Control = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _prompt_bob_t: float = 0.0

# Local procedural audio players (sword/bat swoosh + grass/sand footsteps)
var _sfx_player: AudioStreamPlayer = null
var _step_player: AudioStreamPlayer = null
var _local_streams: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("player_25d")
	_rng.randomize()

	# Enforce physics contract strictly
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.65
	floor_max_angle = deg_to_rad(52.0)
	floor_stop_on_slope = true
	floor_block_on_wall = true

	_setup_sprite_rendering()
	_setup_contact_shadow()
	_setup_particles()
	_setup_camera_rig()
	_setup_local_audio()
	_setup_interact_prompt_ui()

	if interact_area != null:
		interact_area.collision_layer = 0
		interact_area.collision_mask = 4
		interact_area.monitoring = true
		interact_area.monitorable = false
		if not interact_area.area_entered.is_connected(_on_interact_area_entered):
			interact_area.area_entered.connect(_on_interact_area_entered)
		if not interact_area.area_exited.is_connected(_on_interact_area_exited):
			interact_area.area_exited.connect(_on_interact_area_exited)

	var gs: Node = _get_game_state()
	if gs != null and gs.has_signal("state_changed"):
		var cb: Callable = Callable(self, "_on_game_state_changed")
		if not gs.is_connected("state_changed", cb):
			gs.connect("state_changed", cb)

	_connect_save_manager_settings()
	refresh_character()
	set_facing_direction(_facing_dir)
	snap_camera_to_player()
	_sync_mouse_capture(is_input_blocked())


func _exit_tree() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _get_audio_manager() -> Node:
	return get_node_or_null("/root/AudioManager")


func _get_dialogue_manager() -> Node:
	return get_node_or_null("/root/DialogueManager")


func _get_scene_manager() -> Node:
	return get_node_or_null("/root/SceneManager")


# ==============================================================================
# PUBLIC API (ISLA_A1_ARCHITECTURE.md Section 3.4)
# ==============================================================================

func set_facing_direction(dir: String) -> void:
	match dir:
		"up":
			_facing_dir = "up"
			_world_facing_xz = Vector2(0.0, -1.0)
		"down":
			_facing_dir = "down"
			_world_facing_xz = Vector2(0.0, 1.0)
		"left":
			_facing_dir = "left"
			_world_facing_xz = Vector2(-1.0, 0.0)
			_last_horiz_sign = -1
		"right":
			_facing_dir = "right"
			_world_facing_xz = Vector2(1.0, 0.0)
			_last_horiz_sign = 1
		_:
			_facing_dir = "down"
			_world_facing_xz = Vector2(0.0, 1.0)
	_update_sprite_facing_from_camera()
	if not _is_attacking:
		_play_locomotion_anim(false, false)


func get_facing_direction() -> String:
	return _facing_dir


func refresh_character() -> void:
	var char_id: String = "marcos"
	var gs: Node = _get_game_state()
	if gs != null:
		var sel: Variant = gs.get("selected_character")
		if sel != null and not str(sel).is_empty():
			char_id = str(sel)
	if char_id != "marcos" and char_id != "hector":
		char_id = "marcos"
	if char_id == _loaded_character and sprite != null and sprite.sprite_frames != null:
		return
	_loaded_character = char_id
	_build_sprite_frames(char_id)
	if not _is_attacking:
		_play_locomotion_anim(false, false)


func trigger_attack() -> void:
	if _is_attacking or _attack_cooldown > 0.0:
		return
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation("attack"):
		return

	_is_attacking = true
	_attack_elapsed = 0.0
	_attack_phase = 1
	_attack_cooldown = 0.42
	_attack_flip_h = (_facing_dir == "left") or ((_facing_dir == "up" or _facing_dir == "down") and _last_horiz_sign < 0)

	# Enter ready stance windup immediately
	sprite.flip_h = _attack_flip_h
	sprite.offset = Vector2(-READY_TORSO_OFFSET_X if _attack_flip_h else READY_TORSO_OFFSET_X, SPRITE_OFFSET_Y)
	sprite.speed_scale = 1.0
	sprite.play("ready")

	# Crisp small forward lunge aligned with attack facing
	var cam_right: Vector3 = _get_camera_right_xz()
	var lunge_dir: Vector3 = -cam_right if _attack_flip_h else cam_right
	velocity.x = lunge_dir.x * 2.8
	velocity.z = lunge_dir.z * 2.8

	var weapon_type: String = "bat" if _loaded_character == "hector" else "sword"
	attack_performed.emit(weapon_type)


func get_current_surface() -> String:
	return _current_surface


func set_camera_cinematic(active: bool) -> void:
	_cinematic_mode = active
	if camera != null:
		camera.current = not active
	if active:
		_hide_prompt()
	else:
		snap_camera_to_player()


func get_camera() -> Camera3D:
	return camera


func snap_camera_to_player() -> void:
	if camera_rig == null:
		return
	camera_rig.global_position = global_position + Vector3(0.0, camera_follow_height, 0.0)


func is_input_blocked() -> bool:
	var dm: Node = _get_dialogue_manager()
	var sm: Node = _get_scene_manager()
	var dbg: Node = get_node_or_null("/root/DebugMenu")
	var dlg_active: bool = dm != null and bool(dm.get("is_active"))
	var scene_busy: bool = sm != null and bool(sm.get("is_transitioning"))
	var debug_open: bool = dbg != null and bool(dbg.get("is_open"))
	var map_open: bool = false
	if get_tree() != null:
		for m in get_tree().get_nodes_in_group("isla_a1_map"):
			if is_instance_valid(m) and bool(m.get("_is_open")):
				map_open = true
				break
	return controls_locked or _cinematic_mode or dlg_active or scene_busy or map_open or debug_open


func set_debug_fly(enabled: bool, noclip: bool = false) -> void:
	debug_fly_enabled = enabled
	debug_noclip_enabled = enabled and noclip
	if debug_fly_enabled and debug_noclip_enabled:
		collision_mask = 0
	else:
		collision_mask = 1
	if not debug_fly_enabled:
		velocity = Vector3.ZERO
		# Safe floor recovery so disabling fly/noclip never drops the player into the void
		var safe_y: float = 0.08
		var tree: SceneTree = get_tree()
		if tree != null and tree.current_scene != null and tree.current_scene.has_method("get_height_at"):
			safe_y = float(tree.current_scene.call("get_height_at", global_position.x, global_position.z)) + 0.14
		if global_position.y < safe_y:
			global_position.y = safe_y


func set_debug_speed_multiplier(mult: float) -> void:
	debug_speed_multiplier = clampf(mult, 0.5, 15.0)


func get_camera_yaw_deg() -> float:
	return _current_yaw_deg


func get_camera_pitch_deg() -> float:
	return _current_pitch_deg


func _sync_mouse_capture(blocked: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if blocked:
		_rmb_orbiting = false
		if Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return
	if _camera_rmb_only:
		var want_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED if _rmb_orbiting else Input.MOUSE_MODE_VISIBLE
		if Input.get_mouse_mode() != want_mode:
			Input.set_mouse_mode(want_mode)
	else:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


# ==============================================================================
# RUNTIME SETUP HELPERS
# ==============================================================================

func _setup_sprite_rendering() -> void:
	if sprite == null:
		return
	sprite.pixel_size = SPRITE_PIXEL_SIZE
	sprite.centered = true
	sprite.offset = Vector2(0.0, SPRITE_OFFSET_Y)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.5
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _setup_contact_shadow() -> void:
	if contact_shadow == null:
		return
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(0.86, 0.58)
	contact_shadow.mesh = mesh
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact_shadow.position = Vector3(0.0, 0.008, 0.0)

	# Generate soft elliptical radial contact shadow texture
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var nx: float = (float(x) - half) / half
			var ny: float = (float(y) - half) / half
			var r: float = sqrt(nx * nx + ny * ny)
			var alpha: float = clampf(1.0 - smoothstep(0.22, 0.96, r), 0.0, 1.0)
			alpha = alpha * alpha * 0.58
			img.set_pixel(x, y, Color(0.04, 0.05, 0.10, alpha))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -1
	contact_shadow.material_override = mat


func _setup_particles() -> void:
	# 1. Tiny ground dust particles when sprinting
	if sprint_dust != null:
		sprint_dust.emitting = false
		sprint_dust.amount = 18
		sprint_dust.lifetime = 0.42
		sprint_dust.explosiveness = 0.12
		sprint_dust.randomness = 0.35
		sprint_dust.local_coords = false

		var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pmat.emission_sphere_radius = 0.16
		pmat.direction = Vector3(0.0, 0.85, 0.0)
		pmat.spread = 52.0
		pmat.initial_velocity_min = 0.45
		pmat.initial_velocity_max = 1.25
		pmat.gravity = Vector3(0.0, -1.4, 0.0)
		pmat.damping_min = 1.8
		pmat.damping_max = 2.8
		pmat.scale_min = 0.7
		pmat.scale_max = 1.35

		var grad: Gradient = Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.88, 0.85, 0.74, 0.72),
			Color(0.82, 0.80, 0.70, 0.42),
			Color(0.76, 0.74, 0.66, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		var ramp: GradientTexture1D = GradientTexture1D.new()
		ramp.gradient = grad
		pmat.color_ramp = ramp
		sprint_dust.process_material = pmat

		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(0.14, 0.14)
		var qmat: StandardMaterial3D = StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.vertex_color_use_as_albedo = true
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.albedo_texture = _make_soft_dot_texture(16)
		quad.material = qmat
		sprint_dust.draw_pass_1 = quad

	# 2. One-shot electric cyan slash sparks on attack
	if slash_sparks != null:
		slash_sparks.emitting = false
		slash_sparks.one_shot = true
		slash_sparks.amount = 12
		slash_sparks.lifetime = 0.28
		slash_sparks.explosiveness = 0.92
		slash_sparks.local_coords = false

		var smat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		smat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		smat.emission_sphere_radius = 0.22
		smat.direction = Vector3(1.0, 0.4, 0.0)
		smat.spread = 85.0
		smat.initial_velocity_min = 1.6
		smat.initial_velocity_max = 3.8
		smat.gravity = Vector3(0.0, -2.5, 0.0)
		smat.damping_min = 4.0
		smat.damping_max = 6.0

		var sgrad: Gradient = Gradient.new()
		sgrad.colors = PackedColorArray([
			Color(0.86, 1.0, 1.0, 1.0),
			Color(0.24, 0.88, 1.0, 0.85),
			Color(0.10, 0.55, 0.95, 0.0),
		])
		sgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var sramp: GradientTexture1D = GradientTexture1D.new()
		sramp.gradient = sgrad
		smat.color_ramp = sramp
		slash_sparks.process_material = smat

		var squad: QuadMesh = QuadMesh.new()
		squad.size = Vector2(0.11, 0.11)
		var sqmat: StandardMaterial3D = StandardMaterial3D.new()
		sqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sqmat.vertex_color_use_as_albedo = true
		sqmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sqmat.emission_enabled = true
		sqmat.emission = Color(0.32, 0.92, 1.0)
		sqmat.emission_energy_multiplier = 2.4
		squad.material = sqmat
		slash_sparks.draw_pass_1 = squad

	if slash_light != null:
		slash_light.light_color = Color(0.26, 0.92, 1.0, 1.0)
		slash_light.light_energy = 0.0
		slash_light.omni_range = 4.8
		slash_light.omni_attenuation = 1.5
		slash_light.shadow_enabled = false


func _make_soft_dot_texture(sz: int) -> ImageTexture:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - smoothstep(0.30, 0.95, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _setup_camera_rig() -> void:
	if camera_rig != null:
		camera_rig.top_level = true
	if camera_pitch != null:
		camera_pitch.rotation_degrees = Vector3(CAM_PITCH_DEFAULT_DEG, 0.0, 0.0)
	if spring_arm != null:
		spring_arm.spring_length = CAM_DIST_DEFAULT
		spring_arm.collision_mask = 1
		spring_arm.margin = 0.35
		spring_arm.add_excluded_object(get_rid())
	if camera != null:
		camera.fov = CAM_FOV
		camera.near = 0.25
		camera.far = 6500.0
		camera.current = not _cinematic_mode
		_cam_attributes = CameraAttributesPractical.new()
		camera.attributes = _cam_attributes
		_apply_dof_settings()


func _connect_save_manager_settings() -> void:
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	if save_mgr == null:
		return
	if save_mgr.has_method("load_settings"):
		var cfg_var: Variant = save_mgr.call("load_settings")
		if cfg_var is Dictionary:
			_on_settings_changed(cfg_var as Dictionary)
	if save_mgr.has_signal("settings_changed"):
		var cb: Callable = Callable(self, "_on_settings_changed")
		if not save_mgr.is_connected("settings_changed", cb):
			save_mgr.connect("settings_changed", cb)


func _on_settings_changed(cfg: Dictionary) -> void:
	if cfg.has("dof_mode"):
		_dof_mode = clampi(int(cfg.get("dof_mode", 0)), 0, 2)
		_apply_dof_settings()
	if cfg.has("camera_sensitivity"):
		_camera_sensitivity = clampf(float(cfg.get("camera_sensitivity", 0.35)), 0.10, 1.50)
	if cfg.has("camera_invert_y"):
		_camera_invert_y = bool(cfg.get("camera_invert_y", false))
	if cfg.has("camera_rmb_only"):
		_camera_rmb_only = bool(cfg.get("camera_rmb_only", false))
		_sync_mouse_capture(is_input_blocked())


func _apply_dof_settings() -> void:
	if _cam_attributes == null:
		return
	match _dof_mode:
		0:
			_cam_attributes.dof_blur_far_enabled = false
			_cam_attributes.dof_blur_near_enabled = false
		2:
			_cam_attributes.dof_blur_far_enabled = true
			_cam_attributes.dof_blur_near_enabled = true
			_cam_attributes.dof_blur_amount = 0.11
			_cam_attributes.dof_blur_far_distance = _current_cam_dist + 11.0
			_cam_attributes.dof_blur_far_transition = 14.0
			_cam_attributes.dof_blur_near_distance = maxf(3.5, _current_cam_dist - 6.0)
			_cam_attributes.dof_blur_near_transition = 4.5
		_:
			# 1 = Sutil (clean HD-2D background depth without muddying the chibi hero!)
			_cam_attributes.dof_blur_far_enabled = true
			_cam_attributes.dof_blur_near_enabled = true
			_cam_attributes.dof_blur_amount = 0.055
			_cam_attributes.dof_blur_far_distance = _current_cam_dist + 18.0
			_cam_attributes.dof_blur_far_transition = 22.0
			_cam_attributes.dof_blur_near_distance = maxf(3.0, _current_cam_dist - 8.0)
			_cam_attributes.dof_blur_near_transition = 5.0


func _setup_local_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "AttackSfxPlayer"
	_sfx_player.bus = "Master"
	add_child(_sfx_player)

	_step_player = AudioStreamPlayer.new()
	_step_player.name = "SurfaceStepPlayer"
	_step_player.bus = "Master"
	add_child(_step_player)

	_local_streams["slash_sword"] = _make_sword_slash_wav()
	_local_streams["slash_bat"] = _make_bat_swoosh_wav()
	_local_streams["step_grass"] = _make_surface_step_wav(0.068, 0.24, 0.34, 165.0)
	_local_streams["step_sand"] = _make_surface_step_wav(0.082, 0.21, 0.56, 260.0)


func _pcm_to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


func _make_sword_slash_wav() -> AudioStreamWAV:
	# Crisp metallic blade whoosh + bright electric-cyan shimmer
	var duration: float = 0.28
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(1.0, float(count - 1))
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(minf(t / 0.22, 1.0) * PI * 0.5) * pow(1.0 - t, 1.75)
		var n: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, lerpf(0.65, 0.16, t))
		var sweep_freq: float = lerpf(1680.0, 420.0, pow(t, 0.7))
		phase += TAU * sweep_freq / float(SAMPLE_RATE)
		var ring: float = (sin(phase) * 0.28 + sin(TAU * 2340.0 * sec) * 0.14 * exp(-sec * 16.0))
		buf[i] = clampf((lp * 0.62 + ring) * env * 0.72, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_bat_swoosh_wav() -> AudioStreamWAV:
	# Snappy wooden baseball bat swing whoosh + bright cyan energy snap
	var duration: float = 0.25
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(1.0, float(count - 1))
		var env: float = sin(minf(t / 0.20, 1.0) * PI * 0.5) * pow(1.0 - t, 1.9)
		var n: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, lerpf(0.45, 0.12, t))
		var freq: float = lerpf(580.0, 145.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var wood_thump: float = sin(phase) * 0.42
		buf[i] = clampf((lp * 0.58 + wood_thump) * env * 0.78, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_surface_step_wav(duration: float, amp: float, brightness: float, body_freq: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(1.0, float(count - 1))
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(t * 22.0, 1.0) * pow(1.0 - t, 1.8)
		var n: float = _rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, brightness)
		var thud: float = sin(TAU * body_freq * sec) * 0.16 * exp(-t * 8.0)
		buf[i] = clampf((prev * 0.85 + thud) * env * amp, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _setup_interact_prompt_ui() -> void:
	if prompt_layer == null:
		return
	prompt_layer.layer = 35

	_prompt_root = Control.new()
	_prompt_root.name = "InteractPromptRoot"
	_prompt_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prompt_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_layer.add_child(_prompt_root)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "PromptPill"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	NexPanel.apply_to_panel(_prompt_panel, true, 14.0, 7.0, false)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(hbox)

	# Crisp pixel-art keycap [E] badge (straight borders, bronze/cyan accent)
	var key_badge: PanelContainer = PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ksb: StyleBoxFlat = StyleBoxFlat.new()
	ksb.bg_color = Color(0.11, 0.21, 0.30, 0.96)
	ksb.border_color = NexPanel.COLOR_BRONZE
	ksb.set_border_width_all(2)
	ksb.set_corner_radius_all(0)
	ksb.content_margin_left = 8
	ksb.content_margin_right = 8
	ksb.content_margin_top = 2
	ksb.content_margin_bottom = 2
	key_badge.add_theme_stylebox_override("panel", ksb)
	hbox.add_child(key_badge)

	var key_lbl: Label = Label.new()
	key_lbl.text = "E"
	key_lbl.add_theme_font_size_override("font_size", 18)
	key_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_badge.add_child(key_lbl)

	_prompt_label = Label.new()
	_prompt_label.text = "Interactuar"
	_prompt_label.add_theme_font_size_override("font_size", 20)
	_prompt_label.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.95))
	_prompt_label.add_theme_constant_override("outline_size", 3)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_prompt_label)

	_prompt_root.add_child(_prompt_panel)


# ==============================================================================
# RUNTIME SPRITEFRAMES BUILDER
# ==============================================================================

func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null:
			return ImageTexture.create_from_image(img)
	push_warning("[Player25D] Missing chibi sprite texture: " + res_path)
	return null


func _make_atlas_frame(sheet: Texture2D, col: int, row: int) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(col * WALK_CELL_W, row * WALK_CELL_H, WALK_CELL_W, WALK_CELL_H)
	atlas.filter_clip = true
	return atlas


func _build_sprite_frames(char_id: String) -> void:
	if sprite == null:
		return
	var dir_path: String = CHIBI_BASE_DIR + "/" + char_id
	var walk_tex: Texture2D = _load_texture_safe(dir_path + "/walk_sheet.png")
	var idle_down_tex: Texture2D = _load_texture_safe(dir_path + "/idle_down.png")
	var idle_up_tex: Texture2D = _load_texture_safe(dir_path + "/idle_up.png")
	var idle_right_tex: Texture2D = _load_texture_safe(dir_path + "/idle_right.png")
	var idle_left_tex: Texture2D = _load_texture_safe(dir_path + "/idle_left.png")
	var ready_tex: Texture2D = _load_texture_safe(dir_path + "/ready.png")
	var attack_tex: Texture2D = _load_texture_safe(dir_path + "/attack.png")

	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	# Walk row order strictly matches extract_chibi_a1.gd: 0=down, 1=up, 2=right, 3=left
	var dir_rows: Dictionary = {
		"down": 0,
		"up": 1,
		"right": 2,
		"left": 3,
	}
	var idle_textures: Dictionary = {
		"down": idle_down_tex,
		"up": idle_up_tex,
		"right": idle_right_tex,
		"left": idle_left_tex,
	}

	# Auto-detect 8-frame (384x256) or 4-frame (192x256) walk sheet cleanly!
	_walk_frame_count = 4
	if walk_tex != null:
		var detected_cols: int = maxi(1, int(walk_tex.get_width() / WALK_CELL_W))
		_walk_frame_count = detected_cols

	for dir_name in ["down", "up", "right", "left"]:
		var row: int = int(dir_rows[dir_name])
		var walk_anim: String = "walk_" + dir_name
		frames.add_animation(walk_anim)
		frames.set_animation_speed(walk_anim, WALK_BASE_FPS if _walk_frame_count >= 8 else 8.0)
		frames.set_animation_loop(walk_anim, true)
		if walk_tex != null:
			for col in range(_walk_frame_count):
				frames.add_frame(walk_anim, _make_atlas_frame(walk_tex, col, row))

		var idle_anim: String = "idle_" + dir_name
		frames.add_animation(idle_anim)
		frames.set_animation_speed(idle_anim, 2.0)
		frames.set_animation_loop(idle_anim, true)
		var itex: Texture2D = idle_textures[dir_name]
		if itex != null:
			frames.add_frame(idle_anim, itex)
		elif walk_tex != null:
			frames.add_frame(idle_anim, _make_atlas_frame(walk_tex, 0, row))

	frames.add_animation("ready")
	frames.set_animation_speed("ready", 8.0)
	frames.set_animation_loop("ready", false)
	if ready_tex != null:
		frames.add_frame("ready", ready_tex)

	frames.add_animation("attack")
	frames.set_animation_speed("attack", 8.0)
	frames.set_animation_loop("attack", false)
	if attack_tex != null:
		frames.add_frame("attack", attack_tex)

	sprite.sprite_frames = frames


# ==============================================================================
# INPUT HANDLING
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if is_input_blocked():
		return

	# EthrA Free 360° Mouse Look (when mouse captured OR right mouse held)
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var allow_orbit: bool = (
			(not _camera_rmb_only and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)
			or _rmb_orbiting
		)
		if allow_orbit:
			var sens: float = _camera_sensitivity * 0.42
			_target_yaw_deg = wrapf(_target_yaw_deg - mm.relative.x * sens, -180.0, 180.0)
			var y_sign: float = 1.0 if _camera_invert_y else -1.0
			_target_pitch_deg = clampf(
				_target_pitch_deg + mm.relative.y * sens * y_sign,
				CAM_PITCH_MIN_DEG,
				CAM_PITCH_MAX_DEG
			)
			get_viewport().set_input_as_handled()
			return

	# Interact trigger ([E], Space, Enter)
	if event.is_action_pressed("interact") and is_instance_valid(_active_interactable):
		if _is_interactable_enabled(_active_interactable):
			get_viewport().set_input_as_handled()
			_trigger_interact(_active_interactable)
			return

	# Mouse buttons: Wheel Zoom (4.5..18.0 m), RMB Orbit toggle, LMB Attack / Recapture
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_orbiting = mb.pressed
			_sync_mouse_capture(false)
			get_viewport().set_input_as_handled()
			return
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_cam_dist = clampf(_target_cam_dist - CAM_ZOOM_STEP, CAM_DIST_MIN, CAM_DIST_MAX)
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_cam_dist = clampf(_target_cam_dist + CAM_ZOOM_STEP, CAM_DIST_MIN, CAM_DIST_MAX)
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if not _camera_rmb_only and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
					_sync_mouse_capture(false)
					get_viewport().set_input_as_handled()
					return
				get_viewport().set_input_as_handled()
				trigger_attack()
				return

	# Attack showcase keys: J or F
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_J or ke.physical_keycode == KEY_F:
				get_viewport().set_input_as_handled()
				trigger_attack()
				return


# ==============================================================================
# PHYSICS, CAMERA, SHADOW, ATTACK & INTERACTION LOOP
# ==============================================================================

func _physics_process(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	_update_attack_sequence(delta)

	var blocked: bool = is_input_blocked()
	_sync_mouse_capture(blocked)
	var input_vec: Vector2 = Vector2.ZERO
	var is_sprinting: bool = false

	if not blocked:
		input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		is_sprinting = Input.is_action_pressed("sprint")

	# Horizontal camera-relative movement (WASD projected strictly onto current 360° camera XZ!)
	var is_moving: bool = false
	var speed_mult: float = clampf(debug_speed_multiplier, 0.5, 15.0)

	if debug_fly_enabled:
		if not blocked:
			var cam_forward: Vector3 = _get_camera_forward_xz()
			var cam_right: Vector3 = _get_camera_right_xz()
			var fly_dir: Vector3 = (cam_right * input_vec.x + cam_forward * (-input_vec.y))
			if fly_dir.length_squared() > 0.0001:
				fly_dir = fly_dir.normalized()
				_world_facing_xz = Vector2(fly_dir.x, fly_dir.z).normalized()
				is_moving = true
			var fly_v: float = 0.0
			if Input.is_key_pressed(KEY_SPACE):
				fly_v += 1.0
			if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C):
				fly_v -= 1.0
			var fly_horiz_spd: float = (28.0 if is_sprinting else 12.0) * speed_mult
			var fly_vert_spd: float = (22.0 if is_sprinting else 10.0) * speed_mult
			velocity.x = move_toward(velocity.x, fly_dir.x * fly_horiz_spd, ACCEL * 4.5 * delta)
			velocity.z = move_toward(velocity.z, fly_dir.z * fly_horiz_spd, ACCEL * 4.5 * delta)
			velocity.y = move_toward(velocity.y, fly_v * fly_vert_spd, ACCEL * 4.5 * delta)
		else:
			velocity = Vector3.ZERO

		if debug_noclip_enabled:
			global_position += velocity * delta
		else:
			move_and_slide()
	else:
		if _is_attacking:
			velocity.x = move_toward(velocity.x, 0.0, DECEL * 0.55 * delta)
			velocity.z = move_toward(velocity.z, 0.0, DECEL * 0.55 * delta)
		elif input_vec.length_squared() > 0.01:
			var cam_forward: Vector3 = _get_camera_forward_xz()
			var cam_right: Vector3 = _get_camera_right_xz()
			var move_dir: Vector3 = (cam_right * input_vec.x + cam_forward * (-input_vec.y))
			if move_dir.length_squared() > 0.0001:
				move_dir = move_dir.normalized()
				_world_facing_xz = Vector2(move_dir.x, move_dir.z).normalized()
			var target_speed: float = (SPRINT_SPEED if is_sprinting else WALK_SPEED) * speed_mult
			velocity.x = move_toward(velocity.x, move_dir.x * target_speed, ACCEL * maxf(1.0, speed_mult) * delta)
			velocity.z = move_toward(velocity.z, move_dir.z * target_speed, ACCEL * maxf(1.0, speed_mult) * delta)
			is_moving = true
		else:
			velocity.x = move_toward(velocity.x, 0.0, DECEL * maxf(1.0, speed_mult * 0.5) * delta)
			velocity.z = move_toward(velocity.z, 0.0, DECEL * maxf(1.0, speed_mult * 0.5) * delta)

		# Gravity & floor snapping
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		elif velocity.y < 0.0:
			velocity.y = -0.15

		move_and_slide()

	# Free 360° EthrA Camera rig update BEFORE computing angle-relative sprite facing!
	_update_camera_rig(delta, blocked)

	# Update 2.5D sprite view angle dynamically relative to live 360° camera (even when standing still!)
	if not _is_attacking:
		_update_sprite_facing_from_camera()
		_play_locomotion_anim(is_moving, is_sprinting)

	# Ground raycast -> surface detection & normal-aligned contact shadow
	_update_ground_surface_and_shadow(delta)

	# Sprint ground dust particles
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var show_dust: bool = (not blocked) and (not _is_attacking) and is_sprinting and is_on_floor() and horiz_speed > WALK_SPEED * 1.15
	if sprint_dust != null:
		sprint_dust.emitting = show_dust

	# Footsteps synced strictly to stride contact frames (1/3 for 4-frame, 0/4 for 8-frame)
	_update_footsteps(not blocked and not _is_attacking and is_on_floor() and horiz_speed > 0.65)

	# Nearest 3D interactable, projected [E] prompt & custom waypoint compass
	if blocked:
		_clear_active_interactable()
		if _compass_panel != null:
			_compass_panel.visible = false
	else:
		_update_active_interactable()
		_update_interact_prompt_position(delta)
		_update_waypoint_compass()


func _get_camera_forward_xz() -> Vector3:
	if camera_yaw != null:
		var fwd: Vector3 = -camera_yaw.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.0001:
			return fwd.normalized()
	return Vector3.FORWARD


func _get_camera_right_xz() -> Vector3:
	if camera_yaw != null:
		var rgt: Vector3 = camera_yaw.global_transform.basis.x
		rgt.y = 0.0
		if rgt.length_squared() > 0.0001:
			return rgt.normalized()
	return Vector3.RIGHT


func _update_sprite_facing_from_camera() -> void:
	# EthrA-style angle-relative 2.5D sprite facing:
	# Compare character's true world heading (_world_facing_xz) against current 360° camera forward!
	# Orbiting the camera around a stationary character seamlessly rotates front/side/back views!
	var cam_fwd3: Vector3 = _get_camera_forward_xz()
	var cam_rgt3: Vector3 = _get_camera_right_xz()
	var cam_fwd: Vector2 = Vector2(cam_fwd3.x, cam_fwd3.z).normalized()
	var cam_rgt: Vector2 = Vector2(cam_rgt3.x, cam_rgt3.z).normalized()
	var heading: Vector2 = _world_facing_xz.normalized() if _world_facing_xz.length_squared() > 0.001 else Vector2(0.0, -1.0)

	var dot_fwd: float = heading.dot(cam_fwd)
	var dot_rgt: float = heading.dot(cam_rgt)
	if absf(dot_fwd) >= absf(dot_rgt) * 0.92:
		_facing_dir = "up" if dot_fwd > 0.0 else "down"
	else:
		if dot_rgt >= 0.0:
			_facing_dir = "right"
			_last_horiz_sign = 1
		else:
			_facing_dir = "left"
			_last_horiz_sign = -1


func _play_locomotion_anim(moving: bool, sprinting: bool) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	sprite.flip_h = false
	var anim_name: String = ("walk_" if moving else "idle_") + _facing_dir
	if not sprite.sprite_frames.has_animation(anim_name):
		return

	# Calibrate animation speed directly to live physical velocity (ZERO foot sliding!)
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if moving:
		var speed_ratio: float = clampf(horiz_speed / WALK_SPEED, 0.72, 2.2)
		sprite.speed_scale = clampf(speed_ratio * (0.95 if not sprinting else 0.78), 0.80, 1.75)
		# Strictly non-negative subtle vertical stride bob (NEVER dips shoes below y=0.0!)
		var bob_px: float = 0.0
		if _walk_frame_count >= 8:
			var f: int = sprite.frame % 8
			bob_px = 1.5 if (f == 3 or f == 7) else (0.5 if (f == 2 or f == 6) else 0.0)
		else:
			bob_px = 1.0 if (sprite.frame == 1 or sprite.frame == 3) else 0.0
		sprite.offset = Vector2(0.0, WALK_OFFSET_Y + bob_px)
	else:
		sprite.speed_scale = 1.0
		sprite.offset = Vector2(0.0, IDLE_OFFSET_Y)

	# Preserve current stride frame index when camera orbits across facing boundaries mid-walk!
	if sprite.animation != anim_name:
		var prev_frame: int = sprite.frame
		var prev_prog: float = sprite.frame_progress
		var was_walking: bool = sprite.animation.begins_with("walk_")
		sprite.play(anim_name)
		if moving and was_walking:
			var fcount: int = sprite.sprite_frames.get_frame_count(anim_name)
			if fcount > 0:
				sprite.set_frame_and_progress(prev_frame % fcount, prev_prog)
	elif not sprite.is_playing():
		sprite.play(anim_name)

	if not moving:
		_last_walk_frame = -1


func _update_attack_sequence(delta: float) -> void:
	# Smooth decay of cyan slash burst light
	if slash_light != null and _slash_light_energy > 0.0:
		_slash_light_energy = maxf(0.0, _slash_light_energy - delta * 22.0)
		slash_light.light_energy = _slash_light_energy

	if not _is_attacking:
		return

	_attack_elapsed += delta
	if _attack_phase == 1 and _attack_elapsed >= 0.08:
		# Snap into full attack pose with cyan slash arc + burst light + swoosh SFX!
		_attack_phase = 2
		sprite.flip_h = _attack_flip_h
		sprite.offset = Vector2(0.0, SPRITE_OFFSET_Y)
		sprite.play("attack")
		_trigger_slash_vfx_and_sfx()
	elif _attack_phase == 2 and _attack_elapsed >= 0.28:
		# Crisp follow-through recovery in ready stance
		_attack_phase = 3
		sprite.flip_h = _attack_flip_h
		sprite.offset = Vector2(-READY_TORSO_OFFSET_X if _attack_flip_h else READY_TORSO_OFFSET_X, SPRITE_OFFSET_Y)
		sprite.play("ready")
	elif _attack_phase == 3 and _attack_elapsed >= 0.35:
		_is_attacking = false
		_attack_phase = 0
		sprite.flip_h = false
		sprite.offset = Vector2(0.0, SPRITE_OFFSET_Y)
		_play_locomotion_anim(false, false)


func _trigger_slash_vfx_and_sfx() -> void:
	var cam_right: Vector3 = _get_camera_right_xz()
	var cam_fwd: Vector3 = _get_camera_forward_xz()
	var side_sign: float = -1.0 if _attack_flip_h else 1.0
	var burst_world: Vector3 = global_position + Vector3(0.0, 0.80, 0.0) + cam_right * (side_sign * 0.68) - cam_fwd * 0.14

	if slash_light != null:
		slash_light.global_position = burst_world
		_slash_light_energy = 5.4
		slash_light.light_energy = _slash_light_energy

	if slash_sparks != null:
		slash_sparks.global_position = burst_world
		var pmat: ParticleProcessMaterial = slash_sparks.process_material as ParticleProcessMaterial
		if pmat != null:
			pmat.direction = cam_right * side_sign + Vector3(0.0, 0.35, 0.0)
		slash_sparks.restart()
		slash_sparks.emitting = true

	var is_bat: bool = (_loaded_character == "hector")
	var am: Node = _get_audio_manager()
	if am != null and am.has_method("play_attack_swoosh"):
		am.call("play_attack_swoosh", "bat" if is_bat else "sword")
	elif _sfx_player != null:
		var key: String = "slash_bat" if is_bat else "slash_sword"
		if _local_streams.has(key):
			_sfx_player.stream = _local_streams[key]
			_sfx_player.volume_db = -4.5
			_sfx_player.pitch_scale = _rng.randf_range(0.94, 1.07)
			_sfx_player.play()


func _update_ground_surface_and_shadow(delta: float) -> void:
	if ground_ray == null or contact_shadow == null:
		return
	ground_ray.force_raycast_update()
	if ground_ray.is_colliding():
		var hit_pos: Vector3 = ground_ray.get_collision_point()
		var hit_normal: Vector3 = ground_ray.get_collision_normal().normalized()
		var collider: Object = ground_ray.get_collider()
		_current_surface = _detect_surface(collider)

		# Keep shadow grounded right at y + 0.008 (below +1.56 cm shoe soles, zero boot clipping!)
		var height_above: float = clampf(global_position.y - hit_pos.y, 0.0, 2.0)
		contact_shadow.visible = height_above < 1.8
		contact_shadow.global_position = Vector3(global_position.x, hit_pos.y + 0.008, global_position.z)

		var target_basis: Basis = _basis_aligned_to_normal(hit_normal)
		var cur_rot: Basis = contact_shadow.global_transform.basis.orthonormalized()
		var blended_rot: Basis = cur_rot.slerp(target_basis, minf(1.0, delta * 18.0)).orthonormalized()
		var shrink: float = clampf(1.0 - height_above * 0.32, 0.45, 1.0)
		contact_shadow.global_transform.basis = blended_rot.scaled(Vector3(shrink, 1.0, shrink))
	else:
		contact_shadow.position = Vector3(0.0, 0.008, 0.0)
		contact_shadow.rotation = Vector3.ZERO
		contact_shadow.scale = Vector3.ONE
		contact_shadow.visible = is_on_floor()


func _basis_aligned_to_normal(up_vec: Vector3) -> Basis:
	var n: Vector3 = up_vec.normalized()
	if n.length_squared() < 0.001:
		return Basis.IDENTITY
	var ref_fwd: Vector3 = Vector3.FORWARD
	if absf(n.dot(ref_fwd)) > 0.98:
		ref_fwd = Vector3.RIGHT
	var x_axis: Vector3 = n.cross(ref_fwd).normalized()
	var z_axis: Vector3 = x_axis.cross(n).normalized()
	return Basis(x_axis, n, z_axis).orthonormalized()


func _detect_surface(collider: Object) -> String:
	if collider == null:
		return default_surface
	if collider.has_meta("surface_type"):
		return _normalize_surface(str(collider.get_meta("surface_type")))
	if collider.has_method("get_surface_at"):
		return _normalize_surface(str(collider.call("get_surface_at", global_position)))
	if collider is Node:
		var node: Node = collider as Node
		if node.is_in_group("surface_sand"):
			return "sand"
		if node.is_in_group("surface_wood"):
			return "wood"
		if node.is_in_group("surface_stone"):
			return "stone"
		if node.is_in_group("surface_grass"):
			return "grass"
		var lname: String = node.name.to_lower()
		if lname.contains("wood") or lname.contains("bridge") or lname.contains("pier") or lname.contains("dock") or lname.contains("plank") or lname.contains("muelle") or lname.contains("puente"):
			return "wood"
		if lname.contains("sand") or lname.contains("beach") or lname.contains("shore") or lname.contains("playa") or lname.contains("arena"):
			return "sand"
		if lname.contains("stone") or lname.contains("cobble") or lname.contains("plaza") or lname.contains("road") or lname.contains("pave") or lname.contains("city") or lname.contains("ciudad") or lname.contains("piedra"):
			return "stone"
		if lname.contains("grass") or lname.contains("terrain") or lname.contains("meadow") or lname.contains("hierba"):
			return "grass"
	return default_surface


func _normalize_surface(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	match s:
		"grass", "hierba", "meadow", "forest":
			return "grass"
		"stone", "piedra", "cobble", "road", "tile", "rock", "mountain":
			return "stone"
		"wood", "madera", "bridge", "pier", "dock":
			return "wood"
		"sand", "arena", "beach", "shore":
			return "sand"
		_:
			return default_surface


func _update_footsteps(is_walking: bool) -> void:
	if not is_walking or sprite == null:
		_last_walk_frame = -1
		return
	var cur_frame: int = sprite.frame
	if cur_frame != _last_walk_frame:
		_last_walk_frame = cur_frame
		var step_hit: bool = (cur_frame == 0 or cur_frame == 4) if _walk_frame_count >= 8 else (cur_frame == 1 or cur_frame == 3)
		if step_hit:
			_play_surface_footstep(_current_surface)


func _play_surface_footstep(surface: String) -> void:
	var am: Node = _get_audio_manager()
	if am != null and am.has_method("play_footstep_3d"):
		am.call("play_footstep_3d", surface)
		return
	match surface:
		"grass", "sand":
			if _step_player != null and _local_streams.has("step_" + surface):
				_step_player.stream = _local_streams["step_" + surface]
				_step_player.volume_db = -10.5 if surface == "grass" else -9.5
				_step_player.pitch_scale = _rng.randf_range(0.88, 1.14)
				_step_player.play()
			elif am != null and am.has_method("play_footstep"):
				am.call("play_footstep", "wood")
		"stone":
			if am != null and am.has_method("play_footstep"):
				am.call("play_footstep", "stone")
		_:
			if am != null and am.has_method("play_footstep"):
				am.call("play_footstep", "wood")


func _update_camera_rig(delta: float, blocked: bool) -> void:
	if camera_rig == null:
		return

	# Smooth world-space follow lerp
	var target_pos: Vector3 = global_position + Vector3(0.0, camera_follow_height, 0.0)
	var follow_t: float = 1.0 - exp(-CAM_LERP_SPEED * delta)
	camera_rig.global_position = camera_rig.global_position.lerp(target_pos, follow_t)

	# Keyboard fallback for 360° free orbit (Q / R yaw, PageUp / PageDown pitch)
	if not blocked:
		var yaw_dir: float = 0.0
		if Input.is_physical_key_pressed(KEY_Q):
			yaw_dir += 1.0
		if Input.is_physical_key_pressed(KEY_R):
			yaw_dir -= 1.0
		if yaw_dir != 0.0:
			_target_yaw_deg = wrapf(_target_yaw_deg + yaw_dir * CAM_KEY_ORBIT_SPEED_DEG * delta, -180.0, 180.0)

		var pitch_dir: float = 0.0
		if Input.is_physical_key_pressed(KEY_PAGEUP):
			pitch_dir += 1.0
		if Input.is_physical_key_pressed(KEY_PAGEDOWN):
			pitch_dir -= 1.0
		if pitch_dir != 0.0:
			_target_pitch_deg = clampf(_target_pitch_deg + pitch_dir * CAM_KEY_PITCH_SPEED_DEG * delta, CAM_PITCH_MIN_DEG, CAM_PITCH_MAX_DEG)

	var smooth_t: float = 1.0 - exp(-14.0 * delta)
	var yaw_diff: float = wrapf(_target_yaw_deg - _current_yaw_deg, -180.0, 180.0)
	_current_yaw_deg = wrapf(_current_yaw_deg + yaw_diff * smooth_t, -180.0, 180.0)
	_current_pitch_deg = lerpf(_current_pitch_deg, _target_pitch_deg, smooth_t)

	if camera_yaw != null:
		camera_yaw.rotation_degrees.y = _current_yaw_deg
	if camera_pitch != null:
		camera_pitch.rotation_degrees.x = _current_pitch_deg

	# Smooth zoom distance (4.5..18.0 m) & live DoF focal range sync
	var prev_dist: float = _current_cam_dist
	_current_cam_dist = lerpf(_current_cam_dist, _target_cam_dist, smooth_t)
	if spring_arm != null:
		spring_arm.spring_length = _current_cam_dist
	if absf(_current_cam_dist - prev_dist) > 0.01:
		_apply_dof_settings()


func _update_waypoint_compass() -> void:
	var gs: Node = _get_game_state()
	if gs == null:
		return
	var has_wp: bool = bool(gs.get("has_custom_waypoint"))
	if not has_wp:
		if _compass_panel != null:
			_compass_panel.visible = false
		return

	if _compass_panel == null and _prompt_root != null:
		_compass_panel = PanelContainer.new()
		_compass_panel.name = "WaypointCompassBadge"
		_compass_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_compass_panel.offset_left = -175.0
		_compass_panel.offset_right = 175.0
		_compass_panel.offset_top = 20.0
		_compass_panel.offset_bottom = 58.0
		_compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		NexPanel.apply_to_panel(_compass_panel, true, 16.0, 6.0, false)
		_compass_label = Label.new()
		_compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_compass_label.add_theme_font_size_override("font_size", 16)
		_compass_label.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
		_compass_label.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
		_compass_label.add_theme_constant_override("outline_size", 3)
		_compass_panel.add_child(_compass_label)
		_prompt_root.add_child(_compass_panel)

	if _compass_panel == null or _compass_label == null:
		return

	var wp_v: Variant = gs.get("custom_waypoint_world")
	if not (wp_v is Vector2):
		_compass_panel.visible = false
		return
	var wp_xz: Vector2 = wp_v as Vector2
	var to_wp: Vector2 = wp_xz - Vector2(global_position.x, global_position.z)
	var dist_m: float = to_wp.length()
	if dist_m < 14.0:
		gs.set("has_custom_waypoint", false)
		_compass_panel.visible = false
		return

	var cam_fwd3: Vector3 = _get_camera_forward_xz()
	var cam_rgt3: Vector3 = _get_camera_right_xz()
	var dir_n: Vector2 = to_wp / maxf(dist_m, 0.01)
	var fwd_dot: float = dir_n.dot(Vector2(cam_fwd3.x, cam_fwd3.z).normalized())
	var rgt_dot: float = dir_n.dot(Vector2(cam_rgt3.x, cam_rgt3.z).normalized())
	var arrow: String = "▲"
	if fwd_dot > 0.72:
		arrow = "▲"
	elif fwd_dot < -0.72:
		arrow = "▼"
	elif rgt_dot > 0.35:
		arrow = "↗" if fwd_dot > 0.15 else ("↘" if fwd_dot < -0.15 else "►")
	else:
		arrow = "↖" if fwd_dot > 0.15 else ("↙" if fwd_dot < -0.15 else "◄")

	var dist_str: String = "%d m" % int(round(dist_m)) if dist_m < 1000.0 else ("%.2f km" % (dist_m / 1000.0)).replace(".", ",")
	_compass_label.text = "◆  MARCADOR  %s  %s" % [arrow, dist_str]
	_compass_panel.visible = true


# ==============================================================================
# 3D INTERACTION DETECTOR & PROJECTED 1080p [E] PROMPT
# ==============================================================================

func _is_interactable_candidate(area: Area3D) -> bool:
	if area == null:
		return false
	return (
		area.has_method("interact")
		or area.has_signal("interacted")
		or area.is_in_group("interactable_3d")
	)


func _is_interactable_enabled(area: Area3D) -> bool:
	if not is_instance_valid(area) or not area.is_visible_in_tree():
		return false
	var en: Variant = area.get("enabled")
	if en != null and not bool(en):
		return false
	return true


func _get_interactable_label(area: Area3D) -> String:
	if not is_instance_valid(area):
		return "Interactuar"
	var raw: Variant = area.get("prompt_label")
	if raw != null and not str(raw).strip_edges().is_empty():
		return str(raw)
	return "Interactuar"


func _trigger_interact(area: Area3D) -> void:
	if not is_instance_valid(area):
		return
	if area.has_method("interact"):
		area.call("interact", self)
	elif area.has_signal("interacted"):
		area.emit_signal("interacted", self)


func _on_interact_area_entered(area: Area3D) -> void:
	if _is_interactable_candidate(area) and not _nearby_interactables.has(area):
		_nearby_interactables.append(area)


func _on_interact_area_exited(area: Area3D) -> void:
	_nearby_interactables.erase(area)
	if _active_interactable == area:
		_set_active_interactable(null)


func _update_active_interactable() -> void:
	var best: Area3D = null
	var best_score: float = INF
	var facing_vec: Vector3 = _get_facing_world_xz()

	for i in range(_nearby_interactables.size() - 1, -1, -1):
		var item: Area3D = _nearby_interactables[i]
		if not is_instance_valid(item):
			_nearby_interactables.remove_at(i)
			continue
		if not _is_interactable_enabled(item):
			continue
		var diff: Vector3 = item.global_position - global_position
		diff.y *= 0.4
		var dist: float = diff.length()
		var align_penalty: float = 0.0
		if dist > 0.15:
			var flat: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
			align_penalty = (1.0 - facing_vec.dot(flat)) * 0.45
		var score: float = dist + align_penalty
		if score < best_score:
			best_score = score
			best = item

	_set_active_interactable(best)


func _get_facing_world_xz() -> Vector3:
	var fwd: Vector3 = _get_camera_forward_xz()
	var rgt: Vector3 = _get_camera_right_xz()
	match _facing_dir:
		"up":
			return fwd
		"left":
			return -rgt
		"right":
			return rgt
		_:
			return -fwd


func _set_active_interactable(next_target: Area3D) -> void:
	if next_target == _active_interactable:
		return
	if is_instance_valid(_active_interactable) and _active_interactable.has_method("set_highlighted"):
		_active_interactable.call("set_highlighted", false)
	_active_interactable = next_target
	if is_instance_valid(_active_interactable):
		if _active_interactable.has_method("set_highlighted"):
			_active_interactable.call("set_highlighted", true)
		if _prompt_label != null:
			_prompt_label.text = _get_interactable_label(_active_interactable)
	else:
		_hide_prompt()
	interactable_changed.emit(_active_interactable)


func _clear_active_interactable() -> void:
	if _active_interactable != null:
		_set_active_interactable(null)
	else:
		_hide_prompt()


func _hide_prompt() -> void:
	if _prompt_panel != null:
		_prompt_panel.visible = false


func _update_interact_prompt_position(delta: float) -> void:
	if _prompt_panel == null or camera == null or not is_instance_valid(_active_interactable):
		_hide_prompt()
		return
	if not _is_interactable_enabled(_active_interactable):
		_hide_prompt()
		return

	var y_off: float = 1.85
	var custom_off: Variant = _active_interactable.get("prompt_offset_y")
	if custom_off != null:
		y_off = float(custom_off)
	var world_anchor: Vector3 = _active_interactable.global_position + Vector3(0.0, y_off, 0.0)

	if camera.is_position_behind(world_anchor):
		_hide_prompt()
		return

	var screen_pos: Vector2 = camera.unproject_position(world_anchor)
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	_prompt_bob_t += delta * 3.6
	var bob_y: float = sin(_prompt_bob_t) * 3.5

	if _prompt_label != null:
		_prompt_label.text = _get_interactable_label(_active_interactable)
	_prompt_panel.visible = true
	var panel_sz: Vector2 = _prompt_panel.size
	if panel_sz.x < 10.0:
		panel_sz = _prompt_panel.get_combined_minimum_size()

	var px: float = clampf(screen_pos.x - panel_sz.x * 0.5, 48.0, maxf(48.0, vp_size.x - panel_sz.x - 48.0))
	var py: float = clampf(screen_pos.y - panel_sz.y + bob_y, 48.0, maxf(48.0, vp_size.y - panel_sz.y - 48.0))
	_prompt_panel.position = Vector2(px, py)


func _on_game_state_changed() -> void:
	refresh_character()
