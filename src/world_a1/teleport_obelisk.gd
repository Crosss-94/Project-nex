class_name TeleportObelisk
extends "res://src/world_a1/interactable_3d.gd"

## Ancient NEX Teleportation Obelisk for Isla A1.
## Supports 4 canonical fast-travel anchors: tp_central, tp_noroeste, tp_este, tp_sur.
## Automatically unlocks via 7.5 m proximity or [E] interaction, saves progress,
## notifies ObjectiveManager, and opens the Isla A1 fast-travel map on interact.

signal obelisk_discovered(teleport_id: String, display_name: String)
signal fast_travel_requested(teleport_id: String)
signal game_saved_at_obelisk(teleport_id: String)

const OBELISK_SPRITE_PATH: String = "res://assets/sprites/props_a1/prop_obelisk.png"
const DIALOGUE_DISCOVERED_ID: String = "a1_teleport_discovered"
const DIALOGUE_FAST_TRAVEL_ID: String = "a1_teleport_fast_travel"
const DIALOGUE_NEED_MORE_ID: String = "a1_teleport_need_more"
const ALL_TELEPORT_IDS: Array[String] = ["tp_central", "tp_noroeste", "tp_este", "tp_sur"]
const STONE_TEX_CANDIDATES: Array[String] = [
	"res://assets/textures_a1/stone_wall.png",
	"res://assets/textures_a1/cobblestone.png",
	"res://assets/textures_a1/cliff_rock.png",
]
const WORLD_UV_SCALE_64: float = 16.0 / 64.0
const WORLD_UV_SCALE_32: float = 16.0 / 32.0
const PLAYER_COLLISION_LAYER: int = 2
const WORLD_COLLISION_LAYER: int = 1

@export var teleport_id: String = "tp_central"
@export var display_name: String = "El Núcleo (Ciudad Central)"
@export var target_scene: String = "res://scenes/world_a1/ciudad_central_a1.tscn"
@export var discovery_radius: float = 7.5
@export var auto_discover_on_proximity: bool = true
@export var is_exterior_beacon: bool = true
@export var map_ui_node: Node = null

var _unlocked: bool = false
var _anim_time: float = 0.0
var _burst_energy_bonus: float = 0.0
var _visual_root: Node3D = null
var _crystal_pivot: Node3D = null
var _halo_ring: MeshInstance3D = null
var _beacon_beam: MeshInstance3D = null
var _omni_light: OmniLight3D = null
var _particles: GPUParticles3D = null
var _discovery_area: Area3D = null
var _rune_mats: Array[StandardMaterial3D] = []
var _crystal_mat: StandardMaterial3D = null
var _beacon_mat: StandardMaterial3D = null
var _shockwave_ring: MeshInstance3D = null
var _shockwave_mat: StandardMaterial3D = null
var _sprite_billboard: Sprite3D = null
var _active_toast_layer: CanvasLayer = null
var _pending_map_dialogue_id: String = ""


func _init() -> void:
	prompt_label = "Viaje rápido / Guardar"
	prompt_height_offset = 4.1
	interaction_radius = 2.85
	_keep_process_active = true


func _ready() -> void:
	super._ready()
	add_to_group("teleport_obelisk")
	_anim_time = float(absi(teleport_id.hash()) % 628) * 0.01

	_unlocked = _query_game_state_unlocked()
	_build_solid_base_collider()
	_build_visuals()
	_build_discovery_area()
	_apply_unlock_visuals(_unlocked, false)
	set_process(true)


func _exit_tree() -> void:
	super._exit_tree()
	_disconnect_pending_map_dialogue()
	if is_instance_valid(_active_toast_layer):
		_active_toast_layer.queue_free()
	_active_toast_layer = null


func set_map_ui(map_ui: Node) -> void:
	map_ui_node = map_ui


func is_unlocked() -> bool:
	_unlocked = _query_game_state_unlocked() or _unlocked
	return _unlocked


func get_fast_travel_spawn_position() -> Vector3:
	return global_position + global_basis.z * 3.1 + Vector3(0.0, 0.15, 0.0)


func _build_solid_base_collider() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ObeliskSolidBase"
	body.collision_layer = WORLD_COLLISION_LAYER
	body.collision_mask = 0
	add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "PedestalCollider"
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.92
	cyl.height = 3.2
	col.shape = cyl
	col.position = Vector3(0.0, 1.6, 0.0)
	body.add_child(col)


func _build_discovery_area() -> void:
	_discovery_area = Area3D.new()
	_discovery_area.name = "DiscoveryArea"
	_discovery_area.collision_layer = 0
	_discovery_area.collision_mask = PLAYER_COLLISION_LAYER
	_discovery_area.monitoring = auto_discover_on_proximity
	_discovery_area.monitorable = false
	add_child(_discovery_area)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "DiscoverySphere"
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = maxf(discovery_radius, 2.0)
	shape_node.shape = sphere
	shape_node.position = Vector3(0.0, 1.2, 0.0)
	_discovery_area.add_child(shape_node)
	_discovery_area.body_entered.connect(_on_discovery_body_entered)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "ObeliskVisuals"
	add_child(_visual_root)

	var stone_mat: StandardMaterial3D = _create_basalt_material(false)
	var dark_stone_mat: StandardMaterial3D = _create_basalt_material(true)

	# 1. Stepped carved stone pedestal base (sits flush and anchors into sloped ground)
	var skirt_mesh: CylinderMesh = CylinderMesh.new()
	skirt_mesh.top_radius = 1.65
	skirt_mesh.bottom_radius = 1.85
	skirt_mesh.height = 1.6
	skirt_mesh.radial_segments = 8
	var skirt: MeshInstance3D = MeshInstance3D.new()
	skirt.name = "FoundationSkirt"
	skirt.mesh = skirt_mesh
	skirt.material_override = dark_stone_mat
	skirt.position = Vector3(0.0, -0.78, 0.0)
	_visual_root.add_child(skirt)

	var outer_dais_mesh: CylinderMesh = CylinderMesh.new()
	outer_dais_mesh.top_radius = 1.50
	outer_dais_mesh.bottom_radius = 1.66
	outer_dais_mesh.height = 0.28
	outer_dais_mesh.radial_segments = 8
	var outer_dais: MeshInstance3D = MeshInstance3D.new()
	outer_dais.name = "OuterPedestal"
	outer_dais.mesh = outer_dais_mesh
	outer_dais.material_override = stone_mat
	outer_dais.position = Vector3(0.0, 0.14, 0.0)
	_visual_root.add_child(outer_dais)

	var inner_plinth_mesh: CylinderMesh = CylinderMesh.new()
	inner_plinth_mesh.top_radius = 0.96
	inner_plinth_mesh.bottom_radius = 1.16
	inner_plinth_mesh.height = 0.44
	inner_plinth_mesh.radial_segments = 8
	var inner_plinth: MeshInstance3D = MeshInstance3D.new()
	inner_plinth.name = "InnerPlinth"
	inner_plinth.mesh = inner_plinth_mesh
	inner_plinth.material_override = dark_stone_mat
	inner_plinth.position = Vector3(0.0, 0.48, 0.0)
	_visual_root.add_child(inner_plinth)

	# Glowing rune trim ring embedded in the pedestal
	var rune_trim_mat: StandardMaterial3D = _create_rune_glow_material(Color(0.20, 0.88, 1.0))
	_rune_mats.append(rune_trim_mat)

	var trim_mesh: TorusMesh = TorusMesh.new()
	trim_mesh.inner_radius = 1.18
	trim_mesh.outer_radius = 1.28
	trim_mesh.rings = 16
	trim_mesh.ring_segments = 8
	var trim_ring: MeshInstance3D = MeshInstance3D.new()
	trim_ring.name = "PedestalRuneRing"
	trim_ring.mesh = trim_mesh
	trim_ring.material_override = rune_trim_mat
	trim_ring.position = Vector3(0.0, 0.29, 0.0)
	_visual_root.add_child(trim_ring)

	# 2. Pixel-art billboard (if prop_obelisk.png exists) OR sculpted dark rune plinth fallback
	var has_billboard_sprite: bool = false
	if ResourceLoader.exists(OBELISK_SPRITE_PATH):
		var loaded: Resource = ResourceLoader.load(OBELISK_SPRITE_PATH)
		if loaded is Texture2D:
			has_billboard_sprite = true
			var tex: Texture2D = loaded as Texture2D
			_sprite_billboard = Sprite3D.new()
			_sprite_billboard.name = "ObeliskBillboard"
			_sprite_billboard.texture = tex
			var tex_h: float = maxf(float(tex.get_height()), 1.0)
			# Conform to unified 16.0 texels/m (0.03125 for 2x2-block sprites), clamped cleanly to 2.6-4.2 m tall
			var px_size: float = 0.03125
			var world_h: float = tex_h * px_size
			if world_h < 2.2 or world_h > 4.4:
				px_size = 3.25 / tex_h
			_sprite_billboard.pixel_size = px_size
			_sprite_billboard.centered = true
			_sprite_billboard.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_sprite_billboard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_sprite_billboard.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			_sprite_billboard.alpha_scissor_threshold = 0.5
			_sprite_billboard.shaded = true
			_sprite_billboard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			# 128x128 prop_obelisk.png has 6px (0.15 m) transparent bottom margin; embed 0.04 m into the 0.70 m stone plinth
			_sprite_billboard.position = Vector3(0.0, 0.51 + (tex_h * px_size) * 0.5, 0.0)
			_visual_root.add_child(_sprite_billboard)

	if not has_billboard_sprite:
		_build_procedural_rune_monolith(dark_stone_mat, rune_trim_mat)

	# 3. Floating spinning cyan-violet faceted crystal (fallback) + orbital halo ring (always)
	_crystal_pivot = Node3D.new()
	_crystal_pivot.name = "FloatingCrystalPivot"
	_crystal_pivot.position = Vector3(0.0, 3.16 if has_billboard_sprite else 3.25, 0.0)
	_visual_root.add_child(_crystal_pivot)

	_crystal_mat = StandardMaterial3D.new()
	_crystal_mat.albedo_color = Color(0.32, 0.88, 1.0, 0.94)
	_crystal_mat.metallic = 0.25
	_crystal_mat.roughness = 0.14
	_crystal_mat.emission_enabled = true
	_crystal_mat.emission = Color(0.28, 0.82, 1.0)
	_crystal_mat.emission_energy_multiplier = 2.6
	_crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	if not has_billboard_sprite:
		var outer_crystal: MeshInstance3D = MeshInstance3D.new()
		outer_crystal.name = "ArcaneCrystal"
		outer_crystal.mesh = _build_octahedron_mesh(0.36, 0.72)
		outer_crystal.material_override = _crystal_mat
		_crystal_pivot.add_child(outer_crystal)

		var inner_core_mat: StandardMaterial3D = _create_rune_glow_material(Color(0.58, 0.34, 1.0))
		_rune_mats.append(inner_core_mat)
		var inner_core: MeshInstance3D = MeshInstance3D.new()
		inner_core.name = "VioletCrystalCore"
		inner_core.mesh = _build_octahedron_mesh(0.18, 0.42)
		inner_core.material_override = inner_core_mat
		_crystal_pivot.add_child(inner_core)

	var halo_mesh: TorusMesh = TorusMesh.new()
	halo_mesh.inner_radius = 0.54 if not has_billboard_sprite else 0.50
	halo_mesh.outer_radius = 0.59 if not has_billboard_sprite else 0.55
	halo_mesh.rings = 18
	halo_mesh.ring_segments = 6
	_halo_ring = MeshInstance3D.new()
	_halo_ring.name = "OrbitalRuneHalo"
	_halo_ring.mesh = halo_mesh
	_halo_ring.material_override = rune_trim_mat
	_halo_ring.rotation_degrees = Vector3(24.0, 0.0, 16.0)
	_crystal_pivot.add_child(_halo_ring)

	# 4. Pulsing cyan OmniLight3D
	_omni_light = OmniLight3D.new()
	_omni_light.name = "ObeliskGlowLight"
	_omni_light.position = Vector3(0.0, 3.16 if has_billboard_sprite else 2.85, 0.0)
	_omni_light.light_color = Color(0.24, 0.90, 1.0)
	_omni_light.light_energy = 2.6
	_omni_light.omni_range = 12.5
	_omni_light.omni_attenuation = 1.45
	_omni_light.shadow_enabled = false
	_omni_light.distance_fade_enabled = true
	_omni_light.distance_fade_begin = 75.0
	_omni_light.distance_fade_length = 28.0
	_visual_root.add_child(_omni_light)

	# 5. Distant visible vertical beacon shaft (for exterior landscape landmarks)
	if is_exterior_beacon:
		_beacon_mat = StandardMaterial3D.new()
		_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beacon_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_beacon_mat.albedo_color = Color(0.22, 0.85, 1.0, 0.14)

		var beam_mesh: CylinderMesh = CylinderMesh.new()
		beam_mesh.top_radius = 0.52
		beam_mesh.bottom_radius = 0.22
		beam_mesh.height = 24.0
		beam_mesh.radial_segments = 10
		beam_mesh.cap_top = false
		beam_mesh.cap_bottom = false
		_beacon_beam = MeshInstance3D.new()
		_beacon_beam.name = "SkyBeaconBeam"
		_beacon_beam.mesh = beam_mesh
		_beacon_beam.material_override = _beacon_mat
		_beacon_beam.position = Vector3(0.0, 14.5, 0.0)
		_beacon_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(_beacon_beam)

	# 6. Orbital cyan GPUParticles3D
	_build_orbital_particles()

	# 7. Discovery / save ground shockwave ring (hidden until triggered)
	_shockwave_mat = StandardMaterial3D.new()
	_shockwave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shockwave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shockwave_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shockwave_mat.albedo_color = Color(0.25, 0.95, 1.0, 0.0)

	var wave_mesh: TorusMesh = TorusMesh.new()
	wave_mesh.inner_radius = 0.85
	wave_mesh.outer_radius = 1.05
	wave_mesh.rings = 24
	wave_mesh.ring_segments = 6
	_shockwave_ring = MeshInstance3D.new()
	_shockwave_ring.name = "DiscoveryShockwave"
	_shockwave_ring.mesh = wave_mesh
	_shockwave_ring.material_override = _shockwave_mat
	_shockwave_ring.position = Vector3(0.0, 0.36, 0.0)
	_shockwave_ring.visible = false
	_shockwave_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_shockwave_ring)


func _build_procedural_rune_monolith(dark_stone_mat: StandardMaterial3D, rune_mat: StandardMaterial3D) -> void:
	var shaft_mesh: CylinderMesh = CylinderMesh.new()
	shaft_mesh.top_radius = 0.40
	shaft_mesh.bottom_radius = 0.62
	shaft_mesh.height = 1.95
	shaft_mesh.radial_segments = 4
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.name = "RuneMonolithShaft"
	shaft.mesh = shaft_mesh
	shaft.material_override = dark_stone_mat
	shaft.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	shaft.position = Vector3(0.0, 1.65, 0.0)
	_visual_root.add_child(shaft)

	# Four carved basalt corner buttresses framing the monolith
	for idx in range(4):
		var angle: float = float(idx) * (PI * 0.5) + PI * 0.25
		var buttress_mesh: BoxMesh = BoxMesh.new()
		buttress_mesh.size = Vector3(0.22, 1.15, 0.26)
		var buttress: MeshInstance3D = MeshInstance3D.new()
		buttress.name = "RuneButtress_%d" % idx
		buttress.mesh = buttress_mesh
		buttress.material_override = dark_stone_mat
		buttress.position = Vector3(cos(angle) * 0.68, 1.15, sin(angle) * 0.68)
		buttress.rotation = Vector3(0.0, -angle, 0.0)
		_visual_root.add_child(buttress)

	# Four vertical glowing cyan-violet rune channels carved along the shaft faces
	for face_idx in range(4):
		var angle: float = float(face_idx) * (PI * 0.5)
		var strip_mesh: BoxMesh = BoxMesh.new()
		strip_mesh.size = Vector3(0.11, 1.48, 0.05)
		var strip: MeshInstance3D = MeshInstance3D.new()
		strip.name = "RuneStrip_%d" % face_idx
		strip.mesh = strip_mesh
		strip.material_override = rune_mat
		strip.position = Vector3(cos(angle) * 0.39, 1.68, sin(angle) * 0.39)
		strip.rotation = Vector3(0.0, -angle + PI * 0.5, 0.0)
		_visual_root.add_child(strip)

	# Crown collar holding the floating crystal aloft
	var crown_mesh: CylinderMesh = CylinderMesh.new()
	crown_mesh.top_radius = 0.52
	crown_mesh.bottom_radius = 0.36
	crown_mesh.height = 0.22
	crown_mesh.radial_segments = 4
	var crown: MeshInstance3D = MeshInstance3D.new()
	crown.name = "MonolithCrown"
	crown.mesh = crown_mesh
	crown.material_override = dark_stone_mat
	crown.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	crown.position = Vector3(0.0, 2.66, 0.0)
	_visual_root.add_child(crown)


func _build_orbital_particles() -> void:
	_particles = GPUParticles3D.new()
	_particles.name = "OrbitalCyanParticles"
	_particles.position = Vector3(0.0, 1.85, 0.0)
	_particles.amount = 22
	_particles.lifetime = 2.6
	_particles.preprocess = 1.2
	_particles.visibility_aabb = AABB(Vector3(-3.0, -2.5, -3.0), Vector3(6.0, 7.0, 6.0))
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proc_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc_mat.emission_ring_axis = Vector3.UP
	proc_mat.emission_ring_height = 2.2
	proc_mat.emission_ring_radius = 1.28
	proc_mat.emission_ring_inner_radius = 0.82
	proc_mat.gravity = Vector3(0.0, 0.42, 0.0)
	proc_mat.tangential_accel_min = 0.85
	proc_mat.tangential_accel_max = 1.45
	proc_mat.radial_accel_min = -0.35
	proc_mat.radial_accel_max = -0.10
	proc_mat.scale_min = 0.65
	proc_mat.scale_max = 1.25

	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.28, 0.96, 1.0, 0.0),
		Color(0.28, 0.96, 1.0, 0.95),
		Color(0.56, 0.44, 1.0, 0.72),
		Color(0.45, 0.30, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.20, 0.72, 1.0])
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	proc_mat.color_ramp = grad_tex
	_particles.process_material = proc_mat

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var quad_mat: StandardMaterial3D = StandardMaterial3D.new()
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad_mat.vertex_color_use_as_albedo = true
	quad_mat.albedo_color = Color(0.55, 0.96, 1.0, 1.0)
	quad.material = quad_mat
	_particles.draw_pass_1 = quad

	_visual_root.add_child(_particles)


func _build_octahedron_mesh(radius: float, half_height: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0.0, half_height, 0.0)
	var bottom: Vector3 = Vector3(0.0, -half_height, 0.0)
	var ring: Array[Vector3] = [
		Vector3(radius, 0.0, 0.0),
		Vector3(0.0, 0.0, radius),
		Vector3(-radius, 0.0, 0.0),
		Vector3(0.0, 0.0, -radius),
	]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		# Upper facet
		var n_up: Vector3 = (b - top).cross(a - top).normalized()
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(top)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(b)
		st.set_uv(Vector2(0.0, 0.5))
		st.add_vertex(a)
		# Lower facet
		var n_dn: Vector3 = (a - bottom).cross(b - bottom).normalized()
		st.set_normal(n_dn)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(bottom)
		st.set_uv(Vector2(0.0, 0.5))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(b)
	return st.commit()


func _create_basalt_material(darker: bool) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.88
	mat.metallic = 0.06
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var loaded_tex: Texture2D = null
	for path in STONE_TEX_CANDIDATES:
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is Texture2D:
				loaded_tex = res as Texture2D
				break

	if loaded_tex != null:
		mat.albedo_texture = loaded_tex
		var uv_scale: float = WORLD_UV_SCALE_64 if loaded_tex.get_width() >= 64 else WORLD_UV_SCALE_32
		mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
		mat.albedo_color = Color(0.42, 0.45, 0.54) if darker else Color(0.62, 0.65, 0.72)
	else:
		mat.albedo_texture = _get_procedural_basalt_texture(darker)
		mat.uv1_scale = Vector3(WORLD_UV_SCALE_32, WORLD_UV_SCALE_32, WORLD_UV_SCALE_32)
		mat.albedo_color = Color.WHITE
	return mat


func _create_rune_glow_material(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	mat.roughness = 0.25
	return mat


func _get_procedural_basalt_texture(darker: bool) -> ImageTexture:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color = Color(0.14, 0.16, 0.22) if darker else Color(0.24, 0.27, 0.34)
	for y in range(32):
		for x in range(32):
			var h: int = ((x * 73856093) ^ (y * 19349663) ^ (1337 if darker else 421)) & 0xFF
			var jitter: float = (float(h) / 255.0 - 0.5) * 0.08
			var mortar: bool = (y % 8 == 0) or ((x + (y / 8) * 7) % 16 == 0)
			var c: Color = base
			if mortar:
				c = base.darkened(0.32)
			else:
				c = Color(
					clampf(base.r + jitter, 0.04, 0.95),
					clampf(base.g + jitter, 0.05, 0.95),
					clampf(base.b + jitter * 1.15, 0.08, 0.98),
					1.0
				)
				if y % 8 == 1:
					c = c.lightened(0.12)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_update_floating_prompt(delta)
	_anim_time += delta

	if _crystal_pivot != null:
		var base_y: float = 3.16 if _sprite_billboard != null else 3.25
		_crystal_pivot.position.y = base_y + sin(_anim_time * 2.15) * 0.14
		_crystal_pivot.rotation.y += delta * (1.25 if _unlocked else 0.55)

	if _halo_ring != null:
		_halo_ring.rotation.y -= delta * (2.1 if _unlocked else 0.9)
		_halo_ring.rotation.x = deg_to_rad(24.0) + sin(_anim_time * 1.6) * 0.14

	var pulse: float = 0.5 + 0.5 * sin(_anim_time * (2.8 if _unlocked else 1.4))
	if _omni_light != null:
		var base_energy: float = (2.65 + pulse * 1.15) if _unlocked else (1.15 + pulse * 0.45)
		_omni_light.light_energy = base_energy + _burst_energy_bonus

	if _beacon_mat != null:
		var beam_alpha: float = (0.14 + pulse * 0.08) if _unlocked else (0.06 + pulse * 0.04)
		_beacon_mat.albedo_color = Color(0.24, 0.88, 1.0, beam_alpha)


func _on_discovery_body_entered(body: Node3D) -> void:
	if body == null:
		return
	if not (body.is_in_group("player_25d") or body is CharacterBody3D):
		return
	if not is_unlocked():
		discover_obelisk(false)


func discover_obelisk(_from_interact: bool = false) -> void:
	var already_unlocked: bool = _query_game_state_unlocked()
	_unlocked = true
	_unlock_in_game_state()
	_reveal_regional_fog()
	_apply_unlock_visuals(true, true)

	if already_unlocked:
		return

	_play_discovery_burst_fx(true)
	_play_obelisk_chime(true)
	_notify_objective_manager()
	_trigger_autosave()
	_show_toast_banner(
		"✦ PUNTO DE TELETRANSPORTE DESCUBIERTO ✦",
		display_name,
		"Viaje rápido desbloqueado · Partida guardada"
	)
	obelisk_discovered.emit(teleport_id, display_name)
	game_saved_at_obelisk.emit(teleport_id)


func interact(player: Node) -> void:
	if not enabled:
		return
	var dlg: Node = _get_dialogue_manager()
	if dlg != null and bool(dlg.get("is_active")):
		return
	var sm: Node = _get_scene_manager()
	if sm != null and bool(sm.get("is_transitioning")):
		return

	interacted.emit(player)

	var newly_discovered: bool = not _query_game_state_unlocked()
	if newly_discovered:
		discover_obelisk(true)
	else:
		_play_discovery_burst_fx(false)
		_play_obelisk_chime(false)
		_trigger_autosave()
		game_saved_at_obelisk.emit(teleport_id)

	fast_travel_requested.emit(teleport_id)

	var has_map_ui: bool = _resolve_map_ui() != null
	var unlocked_count: int = _count_unlocked_teleports()

	# First discovery via [E]: play canonical a1_teleport_discovered dialogue, then open map if 2+ anchors exist.
	if newly_discovered:
		if _dialogue_exists(DIALOGUE_DISCOVERED_ID):
			if has_map_ui and unlocked_count >= 2:
				_queue_open_map_after_dialogue(DIALOGUE_DISCOVERED_ID)
			_trigger_dialogue(DIALOGUE_DISCOVERED_ID)
		elif has_map_ui:
			_open_fast_travel_map()
		return

	# Already tuned, but only 1 obelisk unlocked so far: play a1_teleport_need_more, then open map to inspect island.
	if unlocked_count <= 1:
		if _dialogue_exists(DIALOGUE_NEED_MORE_ID):
			if has_map_ui:
				_queue_open_map_after_dialogue(DIALOGUE_NEED_MORE_ID)
			_trigger_dialogue(DIALOGUE_NEED_MORE_ID)
		elif has_map_ui:
			_open_fast_travel_map()
		else:
			_show_toast_banner(
				"✦ OBELISCO SINTONIZADO ✦",
				display_name,
				"Progreso guardado · Descubre otro obelisco para viajar"
			)
		return

	# 2+ obelisks unlocked: open IslaA1Map directly for crisp, snappy fast travel!
	if has_map_ui:
		_open_fast_travel_map()
		return

	# Fallback if no IslaA1Map is mounted and no external listener opened a fallback modal
	var tree: SceneTree = get_tree()
	var external_modal_open: bool = (
		tree != null
		and tree.root != null
		and tree.root.find_child("FallbackTeleportModal", true, false) != null
	)
	if not external_modal_open:
		if _dialogue_exists(DIALOGUE_FAST_TRAVEL_ID):
			_trigger_dialogue(DIALOGUE_FAST_TRAVEL_ID)
		else:
			_show_toast_banner(
				"✦ OBELISCO SINTONIZADO ✦",
				display_name,
				"Progreso guardado automáticamente"
			)


func _apply_unlock_visuals(unlocked: bool, animate_burst: bool) -> void:
	var glow_color: Color = Color(0.22, 0.92, 1.0) if unlocked else Color(0.32, 0.46, 0.78)
	var emission_mult: float = 3.0 if unlocked else 1.15
	for mat in _rune_mats:
		mat.albedo_color = glow_color
		mat.emission = glow_color
		mat.emission_energy_multiplier = emission_mult

	if _crystal_mat != null:
		_crystal_mat.albedo_color = Color(0.32, 0.92, 1.0, 0.95) if unlocked else Color(0.42, 0.56, 0.84, 0.85)
		_crystal_mat.emission = Color(0.28, 0.86, 1.0) if unlocked else Color(0.36, 0.44, 0.82)
		_crystal_mat.emission_energy_multiplier = 3.1 if unlocked else 1.25

	if _omni_light != null:
		_omni_light.light_color = Color(0.22, 0.92, 1.0) if unlocked else Color(0.38, 0.54, 0.86)

	if _particles != null:
		_particles.emitting = true
		_particles.speed_scale = 1.15 if unlocked else 0.65

	if animate_burst:
		_play_discovery_burst_fx(true)


func _play_discovery_burst_fx(major: bool) -> void:
	if not is_inside_tree():
		return
	var peak_bonus: float = 9.5 if major else 4.2
	var dur: float = 1.15 if major else 0.55
	var light_tw: Tween = create_tween()
	light_tw.tween_property(self, "_burst_energy_bonus", peak_bonus, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	light_tw.tween_property(self, "_burst_energy_bonus", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _shockwave_ring != null and _shockwave_mat != null:
		_shockwave_ring.visible = true
		_shockwave_ring.scale = Vector3(0.6, 1.0, 0.6)
		_shockwave_mat.albedo_color = Color(0.32, 0.96, 1.0, 0.85 if major else 0.55)
		var ring_tw: Tween = create_tween().set_parallel(true)
		var target_scale: float = 6.2 if major else 3.4
		ring_tw.tween_property(_shockwave_ring, "scale", Vector3(target_scale, 1.0, target_scale), 0.75 if major else 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ring_tw.tween_property(_shockwave_mat, "albedo_color:a", 0.0, 0.75 if major else 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ring_tw.chain().tween_callback(func() -> void:
			if _shockwave_ring != null:
				_shockwave_ring.visible = false
		)


func _play_obelisk_chime(discovery: bool) -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr == null:
		return
	if audio_mgr.has_method("play_teleport_warp"):
		audio_mgr.call("play_teleport_warp")
		if discovery and audio_mgr.has_method("play_objective_complete"):
			audio_mgr.call("play_objective_complete")
		return
	if discovery:
		if audio_mgr.has_method("play_arcane_swell"):
			audio_mgr.call("play_arcane_swell")
		if audio_mgr.has_method("play_ui_confirm"):
			audio_mgr.call("play_ui_confirm")
	elif audio_mgr.has_method("play_ui_confirm"):
		audio_mgr.call("play_ui_confirm")


func _count_unlocked_teleports() -> int:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return 1 if _unlocked else 0
	var count: int = 0
	if gs.has_method("is_teleport_unlocked"):
		for tp_id in ALL_TELEPORT_IDS:
			if bool(gs.call("is_teleport_unlocked", tp_id)):
				count += 1
		return maxi(count, 1 if _unlocked else 0)
	var unlocked_var: Variant = gs.get("unlocked_teleports")
	if unlocked_var is Array:
		return maxi((unlocked_var as Array).size(), 1 if _unlocked else 0)
	return 1 if _unlocked else 0


func _dialogue_exists(target_id: String) -> bool:
	if target_id.is_empty():
		return false
	var dlg: Node = _get_dialogue_manager()
	if dlg == null:
		return false
	if dlg.has_method("has_dialogue"):
		return bool(dlg.call("has_dialogue", target_id))
	var entries_var: Variant = dlg.get("_entries")
	if entries_var is Dictionary:
		return (entries_var as Dictionary).has(target_id)
	return false


func _queue_open_map_after_dialogue(expected_id: String) -> void:
	var dlg: Node = _get_dialogue_manager()
	if dlg == null or not dlg.has_signal("dialogue_finished"):
		return
	_pending_map_dialogue_id = expected_id
	var cb: Callable = Callable(self, "_on_pending_dialogue_finished")
	if not dlg.is_connected("dialogue_finished", cb):
		dlg.connect("dialogue_finished", cb)


func _disconnect_pending_map_dialogue() -> void:
	_pending_map_dialogue_id = ""
	var dlg: Node = _get_dialogue_manager()
	if dlg == null or not dlg.has_signal("dialogue_finished"):
		return
	var cb: Callable = Callable(self, "_on_pending_dialogue_finished")
	if dlg.is_connected("dialogue_finished", cb):
		dlg.disconnect("dialogue_finished", cb)


func _on_pending_dialogue_finished(finished_id: String) -> void:
	var expected: String = _pending_map_dialogue_id
	_disconnect_pending_map_dialogue()
	if expected.is_empty() or finished_id != expected:
		return
	if is_inside_tree():
		call_deferred("_open_fast_travel_map")


func _query_game_state_unlocked() -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return teleport_id == "tp_central"
	if gs.has_method("is_teleport_unlocked"):
		return bool(gs.call("is_teleport_unlocked", teleport_id))
	var unlocked_var: Variant = gs.get("unlocked_teleports")
	if unlocked_var is Array:
		return (unlocked_var as Array).has(teleport_id)
	if gs.has_meta("unlocked_teleports"):
		var meta_var: Variant = gs.get_meta("unlocked_teleports")
		if meta_var is Array:
			return (meta_var as Array).has(teleport_id)
	return teleport_id == "tp_central"


func _unlock_in_game_state() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.has_method("unlock_teleport"):
		gs.call("unlock_teleport", teleport_id)
		return
	var unlocked_var: Variant = gs.get("unlocked_teleports")
	if unlocked_var is Array:
		var arr: Array = unlocked_var as Array
		if not arr.has(teleport_id):
			arr.append(teleport_id)
			if gs.has_method("emit_state_changed"):
				gs.call("emit_state_changed")
		return
	var local_arr: Array = []
	if gs.has_meta("unlocked_teleports"):
		var existing: Variant = gs.get_meta("unlocked_teleports")
		if existing is Array:
			local_arr = existing as Array
	if not local_arr.has(teleport_id):
		local_arr.append(teleport_id)
	gs.set_meta("unlocked_teleports", local_arr)


func _reveal_regional_fog() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reveal_a1_fog_world"):
		# Tallneck-style massive regional Fog of War reveal around the obelisk (1.65 km radius!)
		var wx: float = 0.0 if teleport_id == "tp_central" else global_position.x
		var wz: float = 0.0 if teleport_id == "tp_central" else global_position.z
		gs.call("reveal_a1_fog_world", wx, wz, 1650.0)


func _notify_objective_manager() -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr == null:
		return
	if obj_mgr.has_method("advance_subtask"):
		var step_key: String = "visit_core_tower" if teleport_id == "tp_central" else "explore_isla_a1"
		obj_mgr.call("advance_subtask", "isla_a1_core", step_key)
	if obj_mgr.has_method("sync_from_game_state"):
		obj_mgr.call("sync_from_game_state")


func _trigger_autosave() -> void:
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	var meta: Dictionary = {
		"spawn_id": teleport_id,
		"is_3d": true,
		"last_teleport_id": teleport_id,
		"last_teleport_name": display_name,
		"target_scene": target_scene,
		"obelisk_position": [global_position.x, global_position.y, global_position.z],
	}
	if save_mgr != null and save_mgr.has_method("save_game"):
		save_mgr.call("save_game", meta)
		return
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("save_game"):
		gs.call("save_game")


func _open_fast_travel_map() -> bool:
	var map_node: Node = _resolve_map_ui()
	if map_node == null:
		return false
	if map_node.has_method("open_fast_travel"):
		map_node.call("open_fast_travel", teleport_id)
		return true
	if map_node.has_method("open_for_fast_travel"):
		map_node.call("open_for_fast_travel", teleport_id)
		return true
	if map_node.has_method("open_map"):
		map_node.call("open_map", true)
		return true
	if map_node.has_method("show_map"):
		map_node.call("show_map", true)
		return true
	if map_node.has_method("toggle_map"):
		map_node.call("toggle_map")
		return true
	return false


func _resolve_map_ui() -> Node:
	if is_instance_valid(map_ui_node):
		return map_ui_node
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Node = tree.get_first_node_in_group("isla_a1_map")
	if grouped != null:
		map_ui_node = grouped
		return grouped
	var root: Node = tree.current_scene
	if root != null:
		var found: Node = root.find_child("IslaA1Map", true, false)
		if found != null:
			map_ui_node = found
			return found
	return null


func _show_toast_banner(header_text: String, title_text: String, subtitle_text: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return

	if is_instance_valid(_active_toast_layer):
		_active_toast_layer.queue_free()
		_active_toast_layer = null

	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ObeliskToastLayer"
	layer.layer = 55
	tree.root.add_child(layer)
	_active_toast_layer = layer

	var anchor: CenterContainer = CenterContainer.new()
	anchor.set_anchors_preset(Control.PRESET_TOP_WIDE)
	anchor.offset_top = 42.0
	anchor.offset_bottom = 176.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(anchor)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560.0, 108.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	NexPanel.apply_to_panel(panel, false, 28.0, 16.0, true)
	anchor.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var lbl_header: Label = Label.new()
	lbl_header.text = header_text
	lbl_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_header.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	lbl_header.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	lbl_header.add_theme_constant_override("outline_size", 4)
	lbl_header.add_theme_font_size_override("font_size", 16)
	vbox.add_child(lbl_header)

	var lbl_title: Label = Label.new()
	lbl_title.text = title_text
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_color_override("font_color", NexPanel.COLOR_WHITE)
	lbl_title.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	lbl_title.add_theme_constant_override("outline_size", 4)
	lbl_title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(lbl_title)

	var lbl_sub: Label = Label.new()
	lbl_sub.text = subtitle_text
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	lbl_sub.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	lbl_sub.add_theme_constant_override("outline_size", 3)
	lbl_sub.add_theme_font_size_override("font_size", 15)
	vbox.add_child(lbl_sub)

	var tw: Tween = layer.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if _active_toast_layer == layer:
			_active_toast_layer = null
		if is_instance_valid(layer):
			layer.queue_free()
	)
