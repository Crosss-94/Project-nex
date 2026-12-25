class_name HD2DEnvironment
extends Node3D

# HD-2D Atmosphere, Lighting, DoF, Atmospheric Fog & Sunlit Dust Motes Controller for Isla A1 (NEX).
# Recreates the crisp Octopath Traveler / Radiant Historia / Sea of Stars HD-2D aesthetic (Refs #2 & #3):
#   - Warm golden directional sunlight casting crisp cool-tinted diagonal shadows
#   - Stylized azure coastal sky + gentle depth fog + toggleable volumetric sun-shaft fog
#   - Subtle HDR glow (blooms El Núcleo beam & waterfall splashes without blurring pixel-art texels)
#   - Toggleable tilt-shift Depth of Field (0=Desactivada, 1=Sutil, 2=Activada)
#   - Floating golden-white sunlit dust motes GPUParticles3D tracking the active player/camera
#   - Live synchronization with SaveManager.settings_changed & SaveManager.load_settings()

enum Preset {
	OVERWORLD_SUNLIT,
	CIUDAD_CENTRAL,
	MOUNTAIN_HIGHLAND,
	GOLDEN_HOUR,
}

const TEXELS_PER_METER: float = 16.0
const TILE_PIXEL_SIZE: float = 64.0
const WORLD_UV_SCALE: float = TEXELS_PER_METER / TILE_PIXEL_SIZE # 0.25 exact

@export var preset: Preset = Preset.OVERWORLD_SUNLIT:
	set(value):
		preset = value
		if _initialized:
			_apply_preset(preset)

@export var enable_dust_motes: bool = true:
	set(value):
		enable_dust_motes = value
		if dust_particles != null:
			dust_particles.emitting = enable_dust_motes
			dust_particles.visible = enable_dust_motes

@export var sun_shadow_max_distance: float = 220.0:
	set(value):
		sun_shadow_max_distance = maxf(value, 20.0)
		if sun_light != null:
			sun_light.directional_shadow_max_distance = sun_shadow_max_distance

@export var follow_target_path: NodePath = NodePath("")

var world_environment: WorldEnvironment = null
var sun_light: DirectionalLight3D = null
var dust_particles: GPUParticles3D = null
var environment: Environment = null
var camera_attributes: CameraAttributesPractical = null

var _initialized: bool = false
var _follow_target: Node3D = null
var _current_dof_mode: int = 0
var _current_volumetric_fog: bool = false
var _save_manager_connected: bool = false


func _ready() -> void:
	setup()
	_resolve_follow_target()
	_connect_save_manager()


func _exit_tree() -> void:
	if _save_manager_connected:
		var save_mgr: Node = get_node_or_null("/root/SaveManager")
		if save_mgr != null and save_mgr.has_signal("settings_changed"):
			if save_mgr.is_connected("settings_changed", Callable(self, "_on_save_manager_settings_changed")):
				save_mgr.disconnect("settings_changed", Callable(self, "_on_save_manager_settings_changed"))
		_save_manager_connected = false


func _process(_delta: float) -> void:
	if not enable_dust_motes or dust_particles == null:
		return
	if _follow_target == null or not is_instance_valid(_follow_target):
		_resolve_follow_target()
	if _follow_target != null and is_instance_valid(_follow_target):
		var target_pos: Vector3 = _follow_target.global_position
		dust_particles.global_position = Vector3(target_pos.x, target_pos.y + 4.5, target_pos.z)


# ==============================================================================
# PUBLIC API
# ==============================================================================
func setup() -> void:
	if _initialized:
		return
	_build_world_environment()
	_build_sun_light()
	_build_dust_particles()
	_initialized = true
	_apply_preset(preset)
	set_dof_mode(_current_dof_mode)
	set_volumetric_fog(_current_volumetric_fog)


func set_preset(new_preset: Preset) -> void:
	preset = new_preset
	if _initialized:
		_apply_preset(new_preset)


func set_follow_target(target: Node3D) -> void:
	_follow_target = target


func apply_to_camera(cam: Camera3D) -> void:
	if cam == null:
		return
	if not _initialized:
		setup()
	cam.attributes = camera_attributes


func apply_settings(cfg: Dictionary) -> void:
	if not _initialized:
		setup()
	if cfg.has("dof_mode"):
		set_dof_mode(int(cfg["dof_mode"]))
	if cfg.has("volumetric_fog"):
		set_volumetric_fog(bool(cfg["volumetric_fog"]))


func set_dof_mode(mode: int) -> void:
	_current_dof_mode = clampi(mode, 0, 2)
	if camera_attributes == null:
		return
	match _current_dof_mode:
		0:
			# Desactivada — razor-sharp full depth everywhere
			camera_attributes.dof_blur_far_enabled = false
			camera_attributes.dof_blur_near_enabled = false
			camera_attributes.dof_blur_amount = 0.0
		1:
			# Sutil — gentle Octopath HD-2D miniature polish
			camera_attributes.dof_blur_far_enabled = true
			camera_attributes.dof_blur_far_distance = 54.0
			camera_attributes.dof_blur_far_transition = 38.0
			camera_attributes.dof_blur_near_enabled = true
			camera_attributes.dof_blur_near_distance = 6.5
			camera_attributes.dof_blur_near_transition = 4.5
			camera_attributes.dof_blur_amount = 0.045
		2:
			# Activada — classic pronounced HD-2D tilt-shift diorama (Ref #3)
			camera_attributes.dof_blur_far_enabled = true
			camera_attributes.dof_blur_far_distance = 36.0
			camera_attributes.dof_blur_far_transition = 22.0
			camera_attributes.dof_blur_near_enabled = true
			camera_attributes.dof_blur_near_distance = 9.5
			camera_attributes.dof_blur_near_transition = 5.5
			camera_attributes.dof_blur_amount = 0.10


func set_volumetric_fog(enabled: bool) -> void:
	_current_volumetric_fog = enabled
	if environment == null:
		return
	environment.volumetric_fog_enabled = _current_volumetric_fog


# ==============================================================================
# STATIC PIXEL-ART 3D HELPERS (FOR SA-07 / SA-08 / SA-10)
# ==============================================================================
static func load_pixel_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func create_pixel_material(
	tex_path: String,
	uv_scale: float = WORLD_UV_SCALE,
	use_world_triplanar: bool = true
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load_pixel_texture(tex_path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	mat.uv1_triplanar = use_world_triplanar
	mat.uv1_world_triplanar = use_world_triplanar
	mat.uv1_triplanar_sharpness = 32.0
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	return mat


# ==============================================================================
# INTERNAL BUILDERS
# ==============================================================================
func _build_world_environment() -> void:
	world_environment = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_environment == null:
		world_environment = WorldEnvironment.new()
		world_environment.name = "WorldEnvironment"
		add_child(world_environment)

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY

	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2a72c4")
	sky_mat.sky_horizon_color = Color("#9ad8f2")
	sky_mat.sky_curve = 0.14
	sky_mat.sky_energy_multiplier = 1.12
	sky_mat.ground_bottom_color = Color("#1d4963")
	sky_mat.ground_horizon_color = Color("#6fb2cc")
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.18
	sky.sky_material = sky_mat
	environment.sky = sky

	# Cool-azure sky ambient fill contrasting against warm golden sunlight (Ref #3)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color("#7ea6d6")
	environment.ambient_light_sky_contribution = 0.62
	environment.ambient_light_energy = 0.56

	# Vibrant painterly Filmic tonemapper preserving rich emerald & turquoise pixel palettes
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.04
	environment.tonemap_white = 4.5

	# Subtle grounded SSAO under buildings, cliffs & props
	environment.ssao_enabled = true
	environment.ssao_radius = 1.45
	environment.ssao_intensity = 1.12
	environment.ssao_power = 1.55

	# Crisp HDR-only glow so El Núcleo beam & lanterns bloom while pixel art stays 100% sharp
	environment.glow_enabled = true
	environment.glow_normalized = false
	environment.glow_intensity = 0.34
	environment.glow_strength = 0.62
	environment.glow_bloom = 0.025
	environment.glow_hdr_threshold = 1.30
	environment.glow_hdr_scale = 2.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.set_glow_level(0, 0.0)
	environment.set_glow_level(1, 0.25)
	environment.set_glow_level(2, 0.55)
	environment.set_glow_level(3, 0.35)
	environment.set_glow_level(4, 0.12)
	environment.set_glow_level(5, 0.0)

	# Enhanced Minecraft-style crisp distance fog:
	# 100% crystal-clear near & mid-distance (0 milky haze, 0 DoF blur), smooth horizon fade synced to sky!
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#9ad8f2")
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.24
	environment.fog_density = 1.0
	environment.fog_depth_begin = 380.0
	environment.fog_depth_end = 3600.0
	environment.fog_depth_curve = 1.65
	environment.fog_sky_affect = 0.0

	# Volumetric light-shaft fog (off by default for crystal sharpness; toggleable in Options)
	environment.volumetric_fog_enabled = _current_volumetric_fog
	environment.volumetric_fog_density = 0.0022
	environment.volumetric_fog_albedo = Color("#dceeff")
	environment.volumetric_fog_emission = Color("#18324a")
	environment.volumetric_fog_emission_energy = 0.04
	environment.volumetric_fog_anisotropy = 0.62
	environment.volumetric_fog_length = 140.0
	environment.volumetric_fog_sky_affect = 0.08

	# Subtle HD-2D vibrancy & contrast polish
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.12

	camera_attributes = CameraAttributesPractical.new()
	world_environment.environment = environment
	world_environment.camera_attributes = camera_attributes


func _build_sun_light() -> void:
	sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)

	# Classic HD-2D diagonal golden sunlight casting lush tree & building shadows (Ref #3)
	sun_light.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun_light.light_color = Color("#fff0d2")
	sun_light.light_energy = 1.48
	sun_light.light_indirect_energy = 0.85
	sun_light.light_volumetric_fog_energy = 1.35

	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = sun_shadow_max_distance
	sun_light.directional_shadow_blend_splits = true
	sun_light.directional_shadow_fade_start = 0.82
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 1.15
	sun_light.shadow_blur = 0.85
	sun_light.shadow_opacity = 0.92


func _build_dust_particles() -> void:
	dust_particles = get_node_or_null("SunlitDustMotes") as GPUParticles3D
	if dust_particles == null:
		dust_particles = GPUParticles3D.new()
		dust_particles.name = "SunlitDustMotes"
		add_child(dust_particles)

	dust_particles.amount = 140
	dust_particles.lifetime = 7.5
	dust_particles.preprocess = 3.0
	dust_particles.local_coords = false
	dust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust_particles.visibility_aabb = AABB(Vector3(-32.0, -14.0, -32.0), Vector3(64.0, 28.0, 64.0))
	dust_particles.emitting = enable_dust_motes
	dust_particles.visible = enable_dust_motes

	var proc: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(22.0, 8.0, 22.0)
	proc.direction = Vector3(0.45, 0.35, 0.20)
	proc.spread = 48.0
	proc.gravity = Vector3(0.0, 0.04, 0.0)
	proc.initial_velocity_min = 0.18
	proc.initial_velocity_max = 0.55
	proc.scale_min = 0.55
	proc.scale_max = 1.25
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 0.45
	proc.turbulence_noise_scale = 2.8

	# Soft fade-in and fade-out sunlit warm golden-white dust motes (Ref #3)
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.80, 0.0),
		Color(1.0, 0.96, 0.82, 0.72),
		Color(0.84, 0.97, 1.0, 0.62),
		Color(0.84, 0.97, 1.0, 0.0),
	])
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	dust_particles.process_material = proc

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)

	var mote_mat: StandardMaterial3D = StandardMaterial3D.new()
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.albedo_texture = _create_pixel_mote_texture()
	quad.material = mote_mat

	dust_particles.draw_pass_1 = quad


func _create_pixel_mote_texture() -> ImageTexture:
	# Crisp 8x8 pixel-art diamond dust mote so floating motes harmonize with HD-2D sprites
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(8):
		for x in range(8):
			var dx: float = absf(float(x) - 3.5)
			var dy: float = absf(float(y) - 3.5)
			var d: float = dx + dy
			if d <= 1.2:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
			elif d <= 2.4:
				img.set_pixel(x, y, Color(1.0, 0.98, 0.88, 0.55))
			elif d <= 3.3:
				img.set_pixel(x, y, Color(0.92, 0.96, 1.0, 0.18))
	return ImageTexture.create_from_image(img)


func _apply_preset(target_preset: Preset) -> void:
	if environment == null or sun_light == null:
		return
	var sky_mat: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial

	match target_preset:
		Preset.OVERWORLD_SUNLIT:
			sun_light.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
			sun_light.light_color = Color("#fff0d2")
			sun_light.light_energy = 1.48
			environment.ambient_light_color = Color("#7ea6d6")
			environment.ambient_light_energy = 0.58
			environment.fog_light_color = Color("#9ad8f2")
			environment.fog_sun_scatter = 0.24
			environment.fog_depth_begin = 380.0
			environment.fog_depth_end = 3600.0
			environment.fog_depth_curve = 1.65
			environment.fog_sky_affect = 0.0
			environment.volumetric_fog_density = 0.0022
			environment.volumetric_fog_albedo = Color("#dceeff")
			if sky_mat != null:
				sky_mat.sky_top_color = Color("#2a72c4")
				sky_mat.sky_horizon_color = Color("#9ad8f2")

		Preset.CIUDAD_CENTRAL:
			sun_light.rotation_degrees = Vector3(-46.0, -28.0, 0.0)
			sun_light.light_color = Color("#fff4dc")
			sun_light.light_energy = 1.52
			environment.ambient_light_color = Color("#86b6e0")
			environment.ambient_light_energy = 0.62
			environment.fog_light_color = Color("#a6e2f8")
			environment.fog_sun_scatter = 0.20
			environment.fog_depth_begin = 260.0
			environment.fog_depth_end = 2100.0
			environment.fog_depth_curve = 1.65
			environment.fog_sky_affect = 0.0
			environment.volumetric_fog_density = 0.0018
			environment.volumetric_fog_albedo = Color("#d8f3ff")
			if sky_mat != null:
				sky_mat.sky_top_color = Color("#246ac0")
				sky_mat.sky_horizon_color = Color("#a6e2f8")

		Preset.MOUNTAIN_HIGHLAND:
			sun_light.rotation_degrees = Vector3(-38.0, -40.0, 0.0)
			sun_light.light_color = Color("#fff5e6")
			sun_light.light_energy = 1.56
			environment.ambient_light_color = Color("#8eb4e8")
			environment.ambient_light_energy = 0.64
			environment.fog_light_color = Color("#b8dff7")
			environment.fog_sun_scatter = 0.22
			environment.fog_depth_begin = 340.0
			environment.fog_depth_end = 3400.0
			environment.fog_depth_curve = 1.65
			environment.fog_sky_affect = 0.0
			environment.volumetric_fog_density = 0.0024
			environment.volumetric_fog_albedo = Color("#e3f0ff")
			if sky_mat != null:
				sky_mat.sky_top_color = Color("#1e5cb3")
				sky_mat.sky_horizon_color = Color("#b8dff7")

		Preset.GOLDEN_HOUR:
			sun_light.rotation_degrees = Vector3(-26.0, -48.0, 0.0)
			sun_light.light_color = Color("#ffd59c")
			sun_light.light_energy = 1.62
			environment.ambient_light_color = Color("#6c88bd")
			environment.ambient_light_energy = 0.50
			environment.fog_light_color = Color("#f2b683")
			environment.fog_sun_scatter = 0.30
			environment.fog_depth_begin = 320.0
			environment.fog_depth_end = 2800.0
			environment.fog_depth_curve = 1.60
			environment.fog_sky_affect = 0.0
			environment.volumetric_fog_density = 0.0030
			environment.volumetric_fog_albedo = Color("#ffe5c4")
			if sky_mat != null:
				sky_mat.sky_top_color = Color("#34589c")
				sky_mat.sky_horizon_color = Color("#f2b683")


func _resolve_follow_target() -> void:
	if not follow_target_path.is_empty():
		var explicit_node: Node = get_node_or_null(follow_target_path)
		if explicit_node is Node3D:
			_follow_target = explicit_node as Node3D
			return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var player_node: Node = tree.get_first_node_in_group("player_25d")
	if player_node is Node3D:
		_follow_target = player_node as Node3D
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			_follow_target = cam


func _connect_save_manager() -> void:
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	if save_mgr == null:
		return
	if save_mgr.has_method("load_settings"):
		var loaded: Variant = save_mgr.call("load_settings")
		if loaded is Dictionary:
			apply_settings(loaded as Dictionary)
	if save_mgr.has_signal("settings_changed"):
		var cb: Callable = Callable(self, "_on_save_manager_settings_changed")
		if not save_mgr.is_connected("settings_changed", cb):
			save_mgr.connect("settings_changed", cb)
			_save_manager_connected = true


func _on_save_manager_settings_changed(cfg: Dictionary) -> void:
	apply_settings(cfg)
