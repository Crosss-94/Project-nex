class_name CiudadCentralBuilder
extends Node3D

## Procedural 2.5D HD-2D Urban Architect & Builder for Ciudad Central (Isla A1).
## Constructs the complete circular walled city (r = 110.0 m, Ø = 220.0 m)
## conforming strictly to TEXELS_PER_METER = 20.0 (WORLD_UV_SCALE = 0.3125),
## wide HD-2D sightline boulevards (10-14 m), monumental Torre del Núcleo,
## Teletransporte Central, 4 cardinal gates, 9 interactive districts, 4 lush
## garden plazas, and varied residential quarters without redundant inns.

signal gate_triggered(gate_id: String, overworld_spawn_id: String, facing: String)
signal landmark_interacted(landmark_id: String, player: Node)
signal core_tower_inspected(player: Node)
signal inn_rest_requested(player: Node)

const CITY_RADIUS_M: float = 625.0
const WALKABLE_RADIUS_M: float = 616.0
const WALL_CENTER_RADIUS_M: float = 625.0
const PLAZA_RADIUS_M: float = 34.0
const RING_ROAD_INNER_M: float = 62.0
const RING_ROAD_OUTER_M: float = 74.0
const OUTER_RING_INNER_M: float = 290.0
const OUTER_RING_OUTER_M: float = 312.0
const CARDINAL_ROAD_HALF_W: float = 7.0
const DIAGONAL_ROAD_HALF_W: float = 5.0
const GATE_OPENING_HALF_W: float = 7.5

const TEXELS_PER_METER: float = 16.0
const WORLD_UV_SCALE: float = 16.0 / 64.0
const WORLD_COLLISION_LAYER: int = 1
const PLAYER_COLLISION_LAYER: int = 2

const TEX_COBBLESTONE: String = "res://assets/textures_a1/city_cobblestone.png"
const TEX_STONE_WALL: String = "res://assets/textures_a1/stone_wall.png"
const TEX_TIMBER_WALL: String = "res://assets/textures_a1/timber_wall.png"
const TEX_ROOF_TERRACOTTA: String = "res://assets/textures_a1/roof_terracotta.png"
const TEX_ROOF_SLATE: String = "res://assets/textures_a1/roof_slate.png"
const TEX_WOOD_PLANK: String = "res://assets/textures_a1/wood_plank.png"
const TEX_GRASS: String = "res://assets/textures_a1/grass_meadow.png"
const TEX_GRASS_FLOWER: String = "res://assets/textures_a1/grass_flower.png"
const TEX_DIRT_ROAD: String = "res://assets/textures_a1/dirt_path.png"
const TEX_WATER: String = "res://assets/textures_a1/water_tile.png"
const TEX_CLIFF_ROCK: String = "res://assets/textures_a1/cliff_rock.png"
const TEX_SNOW_PEAK: String = "res://assets/textures_a1/alpine_snow_peak.png"

const CITY_GROUND_SHADER_PATH: String = "res://shaders/world_3d/city_ground_pixel_25d.gdshader"

const CORE_BEAM_SHADER_PATH: String = "res://shaders/world_3d/core_beam_3d.gdshader"
const WATER_SHADER_PATH: String = "res://shaders/world_3d/water_pixel_25d.gdshader"
const TELEPORT_OBELISK_SCRIPT_PATH: String = "res://src/world_a1/teleport_obelisk.gd"
const INTERACTABLE_3D_SCRIPT_PATH: String = "res://src/world_a1/interactable_3d.gd"

const PROP_TREE_OAK: String = "res://assets/sprites/props_a1/prop_blossom.png"
const PROP_TREE_BLOSSOM: String = "res://assets/sprites/props_a1/prop_blossom.png"
const PROP_TREE_PINE: String = "res://assets/sprites/props_a1/prop_pine.png"
const PROP_BUSH: String = "res://assets/sprites/props_a1/prop_rocks.png"

var central_obelisk: Node = null
var spawn_markers: Dictionary = {}
var district_landmarks: Array[Dictionary] = []
var npc_spawn_specs: Array[Dictionary] = []

var _is_built: bool = false
var _anim_time: float = 0.0
var _gate_triggers_enabled: bool = true

var _mat_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _tree_tex_cache: Dictionary = {}
var _garden_rects: Array[Dictionary] = []
var _wood_rects: Array[Dictionary] = []

var _core_crystal_pivot: Node3D = null
var _core_ring_outer: MeshInstance3D = null
var _core_ring_inner: MeshInstance3D = null
var _core_omni_top: OmniLight3D = null
var _core_omni_plaza: OmniLight3D = null
var _forge_fire_light: OmniLight3D = null
var _enchant_crystal_pivot: Node3D = null
var _alchemy_light: OmniLight3D = null
var _floor_body: StaticBody3D = null
var _gate_areas: Array[Area3D] = []


func _ready() -> void:
	set_process(true)


func build_city() -> void:
	if _is_built:
		return
	_is_built = true
	district_landmarks.clear()
	npc_spawn_specs.clear()
	_garden_rects.clear()
	_wood_rects.clear()
	_gate_areas.clear()

	_init_spawn_markers()
	_init_npc_spawn_specs()

	_build_ground_and_streets()
	_build_core_tower_and_teleport()
	_build_curtain_wall_and_gates()
	_build_all_districts()
	_build_outer_city_wards()
	_build_boulevard_lanterns_and_banners()


func get_spawn_position(spawn_id: String) -> Vector3:
	if spawn_markers.has(spawn_id):
		return spawn_markers[spawn_id]["pos"] as Vector3
	return Vector3(0.0, 0.0, 598.0)


func get_spawn_facing(spawn_id: String) -> String:
	if spawn_markers.has(spawn_id):
		return str(spawn_markers[spawn_id]["facing"])
	return "up"


func set_gate_triggers_enabled(enabled: bool) -> void:
	_gate_triggers_enabled = enabled
	for area in _gate_areas:
		if is_instance_valid(area):
			area.monitoring = enabled


func get_surface_at(world_pos: Vector3) -> String:
	var p2: Vector2 = Vector2(world_pos.x, world_pos.z)
	for rec in _wood_rects:
		var c: Vector2 = rec["center"] as Vector2
		var r: float = float(rec["radius"])
		if p2.distance_squared_to(c) <= r * r:
			return "wood"
	for rec in _garden_rects:
		var c: Vector2 = rec["center"] as Vector2
		var r: float = float(rec["radius"])
		if p2.distance_squared_to(c) <= r * r:
			return "grass"
	if p2.length() > CITY_RADIUS_M:
		return "grass"
	return "stone"


func set_floor_surface_hint(surface: String) -> void:
	if _floor_body != null and is_instance_valid(_floor_body):
		_floor_body.set_meta("surface_type", surface)
		_floor_body.set_meta("surface", surface)


func _process(delta: float) -> void:
	_anim_time += delta

	if _core_crystal_pivot != null:
		_core_crystal_pivot.position.y = 28.8 + sin(_anim_time * 1.85) * 0.48
		_core_crystal_pivot.rotation.y += delta * 0.72
		_core_crystal_pivot.rotation.z = sin(_anim_time * 0.9) * 0.12

	if _core_ring_outer != null:
		_core_ring_outer.rotation.y -= delta * 1.15
		_core_ring_outer.rotation.x = deg_to_rad(28.0) + sin(_anim_time * 1.1) * 0.18

	if _core_ring_inner != null:
		_core_ring_inner.rotation.y += delta * 1.65
		_core_ring_inner.rotation.z = deg_to_rad(-34.0) + cos(_anim_time * 1.35) * 0.22

	var core_pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.2)
	if _core_omni_top != null:
		_core_omni_top.light_energy = 7.2 + core_pulse * 2.2
	if _core_omni_plaza != null:
		_core_omni_plaza.light_energy = 1.9 + core_pulse * 0.65

	if _forge_fire_light != null:
		var flicker: float = sin(_anim_time * 11.3) * 0.28 + cos(_anim_time * 17.7) * 0.18
		_forge_fire_light.light_energy = 3.8 + flicker

	if _enchant_crystal_pivot != null:
		_enchant_crystal_pivot.position.y = 2.05 + sin(_anim_time * 2.4) * 0.14
		_enchant_crystal_pivot.rotation.y += delta * 1.4

	if _alchemy_light != null:
		_alchemy_light.light_energy = 2.1 + sin(_anim_time * 3.1) * 0.45


# ==============================================================================
# SPAWN MARKERS & NPC MANIFEST
# ==============================================================================
func _init_spawn_markers() -> void:
	spawn_markers = {
		"default": {"pos": Vector3(0.0, 0.0, 598.0), "facing": "up"},
		"from_overworld_south": {"pos": Vector3(0.0, 0.0, 598.0), "facing": "up"},
		"from_overworld_north": {"pos": Vector3(0.0, 0.0, -598.0), "facing": "down"},
		"from_overworld_east": {"pos": Vector3(598.0, 0.0, 0.0), "facing": "left"},
		"from_overworld_west": {"pos": Vector3(-598.0, 0.0, 0.0), "facing": "right"},
		"tp_central": {"pos": Vector3(0.0, 0.0, 24.0), "facing": "up"},
	}


func _init_npc_spawn_specs() -> void:
	npc_spawn_specs = [
		{"pool": "guard_south", "role": "guard", "pos": Vector3(5.6, 0.0, 608.0), "facing": "left", "name": "Guardia de la Puerta Sur"},
		{"pool": "guard_north", "role": "guard", "pos": Vector3(-5.6, 0.0, -608.0), "facing": "right", "name": "Guardia de la Puerta Norte"},
		{"pool": "guard_east", "role": "guard", "pos": Vector3(608.0, 0.0, -5.6), "facing": "down", "name": "Guardia de la Puerta Este"},
		{"pool": "guard_west", "role": "guard", "pos": Vector3(-608.0, 0.0, 5.6), "facing": "up", "name": "Guardia de la Puerta Oeste"},
		{"pool": "blacksmith", "role": "artisan", "pos": Vector3(38.0, 0.0, -15.5), "facing": "left", "name": "Herrero"},
		{"pool": "armorer", "role": "artisan", "pos": Vector3(16.5, 0.0, 38.5), "facing": "up", "name": "Armero"},
		{"pool": "upgrade_artisan", "role": "mage", "pos": Vector3(38.5, 0.0, 16.5), "facing": "left", "name": "Artesano de Mejoras"},
		{"pool": "alchemist", "role": "mage", "pos": Vector3(16.5, 0.0, -38.5), "facing": "down", "name": "Alquimista"},
		{"pool": "guild_receptionist", "role": "guild", "pos": Vector3(-66.5, 0.0, -28.0), "facing": "right", "name": "Recepcionista del Gremio"},
		{"pool": "innkeeper", "role": "merchant", "pos": Vector3(-26.5, 0.0, 67.5), "facing": "up", "name": "Posadero"},
		{"pool": "market_vendor_1", "role": "merchant", "pos": Vector3(-39.5, 0.0, 15.5), "facing": "right", "name": "Mercader de Víveres"},
		{"pool": "market_vendor_2", "role": "merchant", "pos": Vector3(-39.5, 0.0, -15.5), "facing": "right", "name": "Vendedor de Curiosidades"},
		{"pool": "nuclearis_acolyte", "role": "acolyte", "pos": Vector3(12.5, 0.0, 10.5), "facing": "down", "name": "Acólito de Nuclearis"},
		{"pool": "nuclearis_acolyte", "role": "acolyte", "pos": Vector3(-26.5, 0.0, -67.5), "facing": "down", "name": "Archivero de Nuclearis"},
		{"pool": "town_citizen_1", "role": "citizen", "pos": Vector3(-12.2, 0.0, 43.8), "facing": "right", "name": "Habitante de Ciudad Central"},
		{"pool": "town_citizen_2", "role": "citizen", "pos": Vector3(-12.4, 0.0, -43.5), "facing": "down", "name": "Vecina de la Plaza"},
	]


# ==============================================================================
# GROUND, STREETS, PLAZA DEL NÚCLEO & EXTERIOR BACKDROP
# ==============================================================================
func _build_ground_and_streets() -> void:
	var root: Node3D = Node3D.new()
	root.name = "GroundAndStreets"
	add_child(root)

	# Solid walkable floor collider covering the entire city & gate thresholds
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "CityFloorCollider"
	floor_body.collision_layer = WORLD_COLLISION_LAYER
	floor_body.collision_mask = 0
	floor_body.set_meta("surface", "stone")
	floor_body.set_meta("surface_type", "stone")
	floor_body.add_to_group("surface_stone")
	root.add_child(floor_body)
	_floor_body = floor_body

	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_cyl: CylinderShape3D = CylinderShape3D.new()
	floor_cyl.radius = CITY_RADIUS_M + 45.0
	floor_cyl.height = 1.0
	floor_col.shape = floor_cyl
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)

	# Exterior Isla A1 emerald meadow backdrop beyond the Ø = 1250 m curtain walls (sits cleanly below y=0!)
	var meadow_mesh: CylinderMesh = CylinderMesh.new()
	meadow_mesh.top_radius = 1450.0
	meadow_mesh.bottom_radius = 1450.0
	meadow_mesh.height = 0.40
	meadow_mesh.radial_segments = 64
	var meadow: MeshInstance3D = MeshInstance3D.new()
	meadow.name = "ExteriorMeadowBackdrop"
	meadow.mesh = meadow_mesh
	meadow.material_override = _get_mat("exterior_grass", TEX_GRASS, Color(0.84, 0.94, 0.78), 0.95)
	meadow.position = Vector3(0.0, -0.45, 0.0)
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(meadow)

	# 4 exterior dirt roads extending away from the 4 cardinal gates (strictly outside CITY_RADIUS_M!)
	var dirt_mat: StandardMaterial3D = _get_mat("dirt_road", TEX_DIRT_ROAD, Color(0.95, 0.89, 0.78), 0.94)
	var road_dirs: Array[Vector3] = [
		Vector3(0.0, -0.14, -(CITY_RADIUS_M + 190.0)),
		Vector3(0.0, -0.14, CITY_RADIUS_M + 190.0),
		Vector3(CITY_RADIUS_M + 190.0, -0.14, 0.0),
		Vector3(-(CITY_RADIUS_M + 190.0), -0.14, 0.0),
	]
	for i in range(road_dirs.size()):
		var road_box: BoxMesh = BoxMesh.new()
		var ns: bool = i < 2
		road_box.size = Vector3(16.0 if ns else 360.0, 0.10, 360.0 if ns else 16.0)
		var road_inst: MeshInstance3D = MeshInstance3D.new()
		road_inst.name = "ExteriorRoad_%d" % i
		road_inst.mesh = road_box
		road_inst.material_override = dirt_mat
		road_inst.position = road_dirs[i]
		road_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(road_inst)

	# Distant stylized Cordilleras mountain horizon ring outside the Ø = 1250 m city
	_build_distant_mountain_ring(root)

	# UNIFIED SINGLE-MESH GROUND DISC (r = 629 m, top at exact y = 0.0) — ZERO COPLANAR OVERLAP, ZERO Z-FIGHTING!
	# Renders cobbles, Plaza del Núcleo, glowing cyan runic rings, 4 cardinal boulevards,
	# 4 diagonal promenades, Ronda del Núcleo, Ronda Exterior, Ronda de la Muralla & stone curbs in ONE shader!
	var base_cobble_mesh: CylinderMesh = CylinderMesh.new()
	base_cobble_mesh.top_radius = CITY_RADIUS_M + 4.0
	base_cobble_mesh.bottom_radius = CITY_RADIUS_M + 5.0
	base_cobble_mesh.height = 0.24
	base_cobble_mesh.radial_segments = 96
	var base_cobble: MeshInstance3D = MeshInstance3D.new()
	base_cobble.name = "CityCobblestoneBase"
	base_cobble.mesh = base_cobble_mesh
	base_cobble.material_override = _create_unified_city_ground_material()
	base_cobble.position = Vector3(0.0, -0.12, 0.0)
	base_cobble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(base_cobble)


func _create_unified_city_ground_material() -> Material:
	if ResourceLoader.exists(CITY_GROUND_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(CITY_GROUND_SHADER_PATH)
		if sh is Shader:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = sh as Shader
			smat.set_shader_parameter("cobble_tex", _load_texture_safe(TEX_COBBLESTONE))
			smat.set_shader_parameter("trim_stone_tex", _load_texture_safe(TEX_STONE_WALL))
			smat.set_shader_parameter("world_uv_scale", WORLD_UV_SCALE)
			smat.set_shader_parameter("texels_per_meter", TEXELS_PER_METER)
			smat.set_shader_parameter("city_radius", CITY_RADIUS_M)
			smat.set_shader_parameter("plaza_radius", PLAZA_RADIUS_M)
			smat.set_shader_parameter("ring1_inner", RING_ROAD_INNER_M)
			smat.set_shader_parameter("ring1_outer", RING_ROAD_OUTER_M)
			smat.set_shader_parameter("ring2_inner", OUTER_RING_INNER_M)
			smat.set_shader_parameter("ring2_outer", OUTER_RING_OUTER_M)
			smat.set_shader_parameter("wall_walk_inner", 596.0)
			smat.set_shader_parameter("cardinal_half_w", CARDINAL_ROAD_HALF_W)
			smat.set_shader_parameter("diagonal_half_w", DIAGONAL_ROAD_HALF_W)
			smat.set_shader_parameter("curb_width", 0.55)
			smat.set_shader_parameter("rune_r1", 16.5)
			smat.set_shader_parameter("rune_r2", 28.2)
			smat.set_shader_parameter("rune_r3", 33.8)
			smat.set_shader_parameter("rune_width", 0.36)
			return smat
	return _get_mat("cobble_base", TEX_COBBLESTONE, Color(0.92, 0.90, 0.86), 0.90)


func _build_outer_city_wards() -> void:
	# Populates the spacious middle & outer residential wards (r = 122..582 m) of Ø = 1250 m Ciudad Central
	# via high-FPS MultiMeshInstance3D (Tudor townhouses, terracotta/slate roofs, garden pines & blossoms)
	# so the avenues from the 4 cardinal gates feel genuinely alive without empty stretches!
	var wards_root: Node3D = Node3D.new()
	wards_root.name = "OuterResidentialWards"
	add_child(wards_root)

	var house_body_xforms: Array[Transform3D] = []
	var house_roof_terra_xforms: Array[Transform3D] = []
	var house_roof_slate_xforms: Array[Transform3D] = []
	var tree_xforms: Array[Transform3D] = []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261225

	var ring_radii: Array[float] = [138.0, 178.0, 222.0, 260.0, 342.0, 392.0, 444.0, 496.0, 548.0]
	for r_idx in range(ring_radii.size()):
		var rad_m: float = ring_radii[r_idx]
		var circumference: float = TAU * rad_m
		var slots: int = maxi(16, int(circumference / 32.0))
		for s_idx in range(slots):
			var ang: float = (float(s_idx) + 0.5) * (TAU / float(slots))
			var px: float = cos(ang) * rad_m
			var pz: float = sin(ang) * rad_m

			# Keep the 4 grand cardinal avenues (14m + generous margin) & 4 diagonal promenades completely clear!
			if absf(px) < 19.0 or absf(pz) < 19.0:
				continue
			var d1: float = absf(px - pz) * 0.70710678
			var d2: float = absf(px + pz) * 0.70710678
			if minf(d1, d2) < 13.5:
				continue
			# Keep Ronda Exterior (r = 290..312 m) clear!
			if rad_m >= OUTER_RING_INNER_M - 12.0 and rad_m <= OUTER_RING_OUTER_M + 12.0:
				continue

			# Alternate cozy town houses with lush courtyard trees so wards breathe naturally
			if (s_idx + r_idx) % 4 == 0:
				var tsc: float = rng.randf_range(1.25, 1.85)
				tree_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(tsc, tsc, tsc)), Vector3(px, -0.15, pz)))
				continue

			var bw: float = rng.randf_range(9.0, 13.5)
			var bh: float = rng.randf_range(6.4, 10.2)
			var bd: float = rng.randf_range(8.5, 12.0)
			var rot_y: float = -ang + PI * 0.5
			var b_basis: Basis = Basis(Vector3.UP, rot_y).scaled(Vector3(bw, bh, bd))
			house_body_xforms.append(Transform3D(b_basis, Vector3(px, bh * 0.5, pz)))

			var r_basis: Basis = Basis(Vector3.UP, rot_y).scaled(Vector3(bw + 1.0, 3.6, bd + 1.0))
			var r_xf: Transform3D = Transform3D(r_basis, Vector3(px, bh + 1.8, pz))
			if (s_idx + r_idx) % 3 == 0:
				house_roof_slate_xforms.append(r_xf)
			else:
				house_roof_terra_xforms.append(r_xf)

	# 1. MultiMesh House Bodies (Tudor timber walls)
	if not house_body_xforms.is_empty():
		var b_mesh: BoxMesh = BoxMesh.new()
		b_mesh.size = Vector3.ONE
		var b_mm: MultiMesh = MultiMesh.new()
		b_mm.transform_format = MultiMesh.TRANSFORM_3D
		b_mm.mesh = b_mesh
		b_mm.instance_count = house_body_xforms.size()
		for i in range(house_body_xforms.size()):
			b_mm.set_instance_transform(i, house_body_xforms[i])
		var b_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		b_mmi.name = "WardHousesBodyMM"
		b_mmi.multimesh = b_mm
		b_mmi.material_override = _get_mat("ward_timber", TEX_TIMBER_WALL, Color(0.96, 0.94, 0.90), 0.88)
		b_mmi.visibility_range_end = 900.0
		wards_root.add_child(b_mmi)

	# 2. MultiMesh Terracotta & Slate Pitched Roofs
	for roof_pair in [
		["WardRoofsTerraMM", house_roof_terra_xforms, _get_mat("ward_terra", TEX_ROOF_TERRACOTTA, Color(0.95, 0.88, 0.82), 0.85)],
		["WardRoofsSlateMM", house_roof_slate_xforms, _get_mat("ward_slate", TEX_ROOF_SLATE, Color(0.84, 0.88, 0.94), 0.85)],
	]:
		var xfs: Array[Transform3D] = roof_pair[1] as Array[Transform3D]
		if xfs.is_empty():
			continue
		var r_mesh: PrismMesh = PrismMesh.new()
		r_mesh.size = Vector3.ONE
		var r_mm: MultiMesh = MultiMesh.new()
		r_mm.transform_format = MultiMesh.TRANSFORM_3D
		r_mm.mesh = r_mesh
		r_mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			r_mm.set_instance_transform(i, xfs[i])
		var r_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		r_mmi.name = str(roof_pair[0])
		r_mmi.multimesh = r_mm
		r_mmi.material_override = roof_pair[2] as Material
		r_mmi.visibility_range_end = 900.0
		wards_root.add_child(r_mmi)

	# 3. Courtyard Trees (3D cross-cards so they look great from 360° EthrA camera!)
	if not tree_xforms.is_empty():
		var t_tex: Texture2D = _load_texture_safe(PROP_TREE_BLOSSOM)
		if t_tex != null:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for ang in [0.0, PI * 0.5]:
				var ca: float = cos(ang)
				var sa: float = sin(ang)
				st.set_normal(Vector3(-sa, 0.25, ca).normalized())
				st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-2.0 * ca, 0.0, -2.0 * sa))
				st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(2.0 * ca, 0.0, 2.0 * sa))
				st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-2.0 * ca, 4.0, -2.0 * sa))
				st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(2.0 * ca, 0.0, 2.0 * sa))
				st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(2.0 * ca, 4.0, 2.0 * sa))
				st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-2.0 * ca, 4.0, -2.0 * sa))
			var t_mm: MultiMesh = MultiMesh.new()
			t_mm.transform_format = MultiMesh.TRANSFORM_3D
			t_mm.mesh = st.commit()
			t_mm.instance_count = tree_xforms.size()
			for i in range(tree_xforms.size()):
				t_mm.set_instance_transform(i, tree_xforms[i])
			var t_mat: StandardMaterial3D = StandardMaterial3D.new()
			t_mat.albedo_texture = t_tex
			t_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			t_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			t_mat.alpha_scissor_threshold = 0.5
			t_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var t_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			t_mmi.name = "WardCourtyardTreesMM"
			t_mmi.multimesh = t_mm
			t_mmi.material_override = t_mat
			t_mmi.visibility_range_end = 720.0
			wards_root.add_child(t_mmi)


func _build_distant_mountain_ring(parent: Node3D) -> void:
	var mtn_root: Node3D = Node3D.new()
	mtn_root.name = "DistantCordilleraSilhouettes"
	parent.add_child(mtn_root)

	var rock_mat: StandardMaterial3D = _get_mat("distant_rock", TEX_CLIFF_ROCK, Color(0.62, 0.66, 0.72), 0.95)
	var snow_mat: StandardMaterial3D = _get_mat("distant_snow", TEX_SNOW_PEAK, Color(0.92, 0.95, 1.0), 0.88)

	# Cordillera Norte (-Z) & Cordillera Oriental (+X) towering peaks beyond the Ø = 1250 m walls
	var peaks: Array[Dictionary] = [
		{"a": -115.0, "r": 1080.0, "w": 220.0, "h": 310.0, "snow": true},
		{"a": -92.0, "r": 1140.0, "w": 260.0, "h": 390.0, "snow": true},
		{"a": -68.0, "r": 1060.0, "w": 230.0, "h": 330.0, "snow": true},
		{"a": -42.0, "r": 1040.0, "w": 210.0, "h": 250.0, "snow": false},
		{"a": -12.0, "r": 1090.0, "w": 250.0, "h": 350.0, "snow": true},
		{"a": 16.0, "r": 1120.0, "w": 240.0, "h": 315.0, "snow": true},
		{"a": 42.0, "r": 1070.0, "w": 200.0, "h": 230.0, "snow": false},
		{"a": -146.0, "r": 1090.0, "w": 210.0, "h": 210.0, "snow": false},
		{"a": 148.0, "r": 1110.0, "w": 195.0, "h": 170.0, "snow": false},
		{"a": 115.0, "r": 1130.0, "w": 185.0, "h": 150.0, "snow": false},
	]
	for idx in range(peaks.size()):
		var p: Dictionary = peaks[idx]
		var rad: float = deg_to_rad(float(p["a"]))
		var dist: float = float(p["r"])
		var h: float = float(p["h"])
		var w: float = float(p["w"])
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = w * 0.14
		cone.bottom_radius = w * 0.65
		cone.height = h
		cone.radial_segments = 6
		var m: MeshInstance3D = MeshInstance3D.new()
		m.name = "DistantPeak_%d" % idx
		m.mesh = cone
		m.material_override = rock_mat
		m.position = Vector3(cos(rad) * dist, h * 0.45 - 2.0, sin(rad) * dist)
		m.rotation.y = float(idx) * 0.7
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mtn_root.add_child(m)

		if bool(p["snow"]):
			var cap: CylinderMesh = CylinderMesh.new()
			cap.top_radius = w * 0.12
			cap.bottom_radius = w * 0.30
			cap.height = h * 0.30
			cap.radial_segments = 6
			var cap_inst: MeshInstance3D = MeshInstance3D.new()
			cap_inst.mesh = cap
			cap_inst.material_override = snow_mat
			cap_inst.position = Vector3(0.0, h * 0.37, 0.0)
			cap_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.add_child(cap_inst)


# ==============================================================================
# MONUMENTAL TORRE DEL NÚCLEO (0, 0, 0) & TELETRANSPORTE CENTRAL (0, 0, 18)
# ==============================================================================
func _build_core_tower_and_teleport() -> void:
	var tower_root: Node3D = Node3D.new()
	tower_root.name = "TorreDelNucleo"
	add_child(tower_root)

	var stone_light: StandardMaterial3D = _get_mat("tower_stone_light", TEX_STONE_WALL, Color(0.92, 0.90, 0.86), 0.84)
	var stone_dark: StandardMaterial3D = _get_mat("tower_stone_dark", TEX_STONE_WALL, Color(0.62, 0.63, 0.68), 0.86)
	var slate_mat: StandardMaterial3D = _get_mat("tower_slate", TEX_ROOF_SLATE, Color(0.46, 0.56, 0.72), 0.78)
	var cyan_glow: StandardMaterial3D = _get_emissive_mat("tower_cyan_glow", Color(0.28, 0.92, 1.0), 3.4)
	var core_white_cyan: StandardMaterial3D = _get_emissive_mat("core_crystal_mat", Color(0.70, 0.98, 1.0), 6.5)

	# Solid tower base collider (octagonal cylinder core)
	var tower_body: StaticBody3D = StaticBody3D.new()
	tower_body.name = "CoreTowerCollider"
	tower_body.collision_layer = WORLD_COLLISION_LAYER
	tower_body.collision_mask = 0
	tower_root.add_child(tower_body)

	var main_col: CollisionShape3D = CollisionShape3D.new()
	var main_cyl: CylinderShape3D = CylinderShape3D.new()
	main_cyl.radius = 11.4
	main_cyl.height = 28.0
	main_col.shape = main_cyl
	main_col.position = Vector3(0.0, 14.0, 0.0)
	tower_body.add_child(main_col)

	# Tier 0: 3 concentric stepped octagonal stone plinths
	var step_specs: Array[Array] = [
		[12.4, 12.8, 0.75, 0.375],
		[11.2, 11.6, 0.80, 1.15],
		[10.0, 10.4, 0.85, 1.975],
	]
	for idx in range(step_specs.size()):
		var s: Array = step_specs[idx]
		var step_m: CylinderMesh = CylinderMesh.new()
		step_m.top_radius = float(s[0])
		step_m.bottom_radius = float(s[1])
		step_m.height = float(s[2])
		step_m.radial_segments = 8
		var step_inst: MeshInstance3D = MeshInstance3D.new()
		step_inst.name = "PlinthStep_%d" % idx
		step_inst.mesh = step_m
		step_inst.material_override = stone_light if idx % 2 == 0 else stone_dark
		step_inst.position = Vector3(0.0, float(s[3]), 0.0)
		tower_root.add_child(step_inst)

	# Tier 1: Fortified lower keep drum (y = 2.4..12.2 m, r = 8.4 m)
	var keep1_m: CylinderMesh = CylinderMesh.new()
	keep1_m.top_radius = 8.1
	keep1_m.bottom_radius = 8.7
	keep1_m.height = 10.0
	keep1_m.radial_segments = 8
	var keep1: MeshInstance3D = MeshInstance3D.new()
	keep1.name = "LowerKeepDrum"
	keep1.mesh = keep1_m
	keep1.material_override = stone_light
	keep1.position = Vector3(0.0, 7.4, 0.0)
	tower_root.add_child(keep1)

	# Battlement collar at y = 12.4 m
	var collar1_m: CylinderMesh = CylinderMesh.new()
	collar1_m.top_radius = 8.9
	collar1_m.bottom_radius = 8.4
	collar1_m.height = 1.2
	collar1_m.radial_segments = 8
	var collar1: MeshInstance3D = MeshInstance3D.new()
	collar1.mesh = collar1_m
	collar1.material_override = stone_dark
	collar1.position = Vector3(0.0, 12.4, 0.0)
	tower_root.add_child(collar1)

	# 8 Radial Flying Buttresses + 8 Perimeter Mini-Turrets (matching Image 11 silhouette!)
	for i in range(8):
		var angle: float = deg_to_rad(float(i) * 45.0 + 22.5)
		var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))

		# Outer octagonal perimeter turret pier at r = 14.8 m
		var pier_pos: Vector3 = dir * 14.8
		var pier_m: CylinderMesh = CylinderMesh.new()
		pier_m.top_radius = 1.35
		pier_m.bottom_radius = 1.65
		pier_m.height = 8.0
		pier_m.radial_segments = 8
		var pier: MeshInstance3D = MeshInstance3D.new()
		pier.name = "ButtressPier_%d" % i
		pier.mesh = pier_m
		pier.material_override = stone_light
		pier.position = Vector3(pier_pos.x, 4.0, pier_pos.z)
		tower_root.add_child(pier)

		# Slate turret cap on each outer pier
		var cap_m: CylinderMesh = CylinderMesh.new()
		cap_m.top_radius = 0.20
		cap_m.bottom_radius = 1.55
		cap_m.height = 2.6
		cap_m.radial_segments = 8
		var cap: MeshInstance3D = MeshInstance3D.new()
		cap.mesh = cap_m
		cap.material_override = slate_mat
		cap.position = Vector3(pier_pos.x, 9.3, pier_pos.z)
		tower_root.add_child(cap)

		# Solid collider on each outer pier (leaving spacious arched bays between them!)
		var pier_col: CollisionShape3D = CollisionShape3D.new()
		var pier_cyl: CylinderShape3D = CylinderShape3D.new()
		pier_cyl.radius = 1.65
		pier_cyl.height = 8.0
		pier_col.shape = pier_cyl
		pier_col.position = Vector3(pier_pos.x, 4.0, pier_pos.z)
		tower_body.add_child(pier_col)

		# Sloped arched flying buttress rib connecting outer pier up into the keep
		var rib_m: BoxMesh = BoxMesh.new()
		rib_m.size = Vector3(7.2, 1.35, 1.15)
		var rib: MeshInstance3D = MeshInstance3D.new()
		rib.name = "FlyingButtress_%d" % i
		rib.mesh = rib_m
		rib.material_override = stone_dark
		rib.position = Vector3(dir.x * 11.4, 8.2, dir.z * 11.4)
		rib.rotation = Vector3(0.0, -angle, deg_to_rad(-24.0))
		tower_root.add_child(rib)

		# Glowing vertical cyan lancet window on lower keep face
		var win_angle: float = deg_to_rad(float(i) * 45.0)
		var wdir: Vector3 = Vector3(cos(win_angle), 0.0, sin(win_angle))
		var win_m: BoxMesh = BoxMesh.new()
		win_m.size = Vector3(0.95, 5.2, 0.22)
		var win_inst: MeshInstance3D = MeshInstance3D.new()
		win_inst.mesh = win_m
		win_inst.material_override = cyan_glow
		win_inst.position = Vector3(wdir.x * 8.15, 7.8, wdir.z * 8.15)
		win_inst.rotation.y = -win_angle + PI * 0.5
		tower_root.add_child(win_inst)

	# Tier 2: Soaring Upper Sanctum (y = 12.6..25.0 m, r = 5.6 m)
	var keep2_m: CylinderMesh = CylinderMesh.new()
	keep2_m.top_radius = 5.2
	keep2_m.bottom_radius = 5.8
	keep2_m.height = 12.6
	keep2_m.radial_segments = 8
	var keep2: MeshInstance3D = MeshInstance3D.new()
	keep2.name = "UpperSanctumDrum"
	keep2.mesh = keep2_m
	keep2.material_override = stone_light
	keep2.position = Vector3(0.0, 18.9, 0.0)
	tower_root.add_child(keep2)

	# 8 tall glowing gothic lancet windows + 8 stone crown spires cradling the Core
	for i in range(8):
		var a: float = deg_to_rad(float(i) * 45.0)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))

		var uwin_m: BoxMesh = BoxMesh.new()
		uwin_m.size = Vector3(0.85, 6.8, 0.20)
		var uwin: MeshInstance3D = MeshInstance3D.new()
		uwin.mesh = uwin_m
		uwin.material_override = cyan_glow
		uwin.position = Vector3(d.x * 5.45, 19.2, d.z * 5.45)
		uwin.rotation.y = -a + PI * 0.5
		tower_root.add_child(uwin)

		var sa: float = deg_to_rad(float(i) * 45.0 + 22.5)
		var sd: Vector3 = Vector3(cos(sa), 0.0, sin(sa))
		var spire_m: CylinderMesh = CylinderMesh.new()
		spire_m.top_radius = 0.08
		spire_m.bottom_radius = 0.72
		spire_m.height = 5.6
		spire_m.radial_segments = 6
		var spire: MeshInstance3D = MeshInstance3D.new()
		spire.name = "CrownSpire_%d" % i
		spire.mesh = spire_m
		spire.material_override = slate_mat
		spire.position = Vector3(sd.x * 5.15, 27.2, sd.z * 5.15)
		tower_root.add_child(spire)

	# Glowing crown halo collar at top of tower
	var crown_ring_m: TorusMesh = TorusMesh.new()
	crown_ring_m.inner_radius = 4.6
	crown_ring_m.outer_radius = 5.2
	crown_ring_m.rings = 24
	crown_ring_m.ring_segments = 8
	var crown_ring: MeshInstance3D = MeshInstance3D.new()
	crown_ring.mesh = crown_ring_m
	crown_ring.material_override = cyan_glow
	crown_ring.position = Vector3(0.0, 25.3, 0.0)
	tower_root.add_child(crown_ring)

	# Floating incandescent Núcleo Radiomanático crystal + counter-rotating rings
	_core_crystal_pivot = Node3D.new()
	_core_crystal_pivot.name = "NucleoRadiomanaticoCrystal"
	_core_crystal_pivot.position = Vector3(0.0, 28.8, 0.0)
	tower_root.add_child(_core_crystal_pivot)

	var crystal_outer: MeshInstance3D = MeshInstance3D.new()
	crystal_outer.name = "CoreCrystalFacet"
	crystal_outer.mesh = _build_octahedron_mesh(2.35, 3.85)
	crystal_outer.material_override = core_white_cyan
	crystal_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_crystal_pivot.add_child(crystal_outer)

	var outer_ring_m: TorusMesh = TorusMesh.new()
	outer_ring_m.inner_radius = 4.2
	outer_ring_m.outer_radius = 4.55
	outer_ring_m.rings = 32
	outer_ring_m.ring_segments = 8
	_core_ring_outer = MeshInstance3D.new()
	_core_ring_outer.name = "CoreOrbitalRingOuter"
	_core_ring_outer.mesh = outer_ring_m
	_core_ring_outer.material_override = cyan_glow
	_core_ring_outer.position = Vector3(0.0, 28.8, 0.0)
	_core_ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower_root.add_child(_core_ring_outer)

	var inner_ring_m: TorusMesh = TorusMesh.new()
	inner_ring_m.inner_radius = 3.1
	inner_ring_m.outer_radius = 3.38
	inner_ring_m.rings = 28
	inner_ring_m.ring_segments = 8
	_core_ring_inner = MeshInstance3D.new()
	_core_ring_inner.name = "CoreOrbitalRingInner"
	_core_ring_inner.mesh = inner_ring_m
	_core_ring_inner.material_override = core_white_cyan
	_core_ring_inner.position = Vector3(0.0, 28.8, 0.0)
	_core_ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower_root.add_child(_core_ring_inner)

	# Towering Skyward Cyan-White Beam (core_beam_3d.gdshader with animated fallback!)
	var beam_mat: Material = _create_core_beam_material()
	var beam_m: CylinderMesh = CylinderMesh.new()
	beam_m.top_radius = 2.6
	beam_m.bottom_radius = 1.65
	beam_m.height = 165.0
	beam_m.radial_segments = 20
	beam_m.cap_top = false
	beam_m.cap_bottom = false
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.name = "NucleoSkyBeam"
	beam.mesh = beam_m
	beam.material_override = beam_mat
	beam.position = Vector3(0.0, 108.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower_root.add_child(beam)

	# Inner razor-bright core column
	var inner_beam_m: CylinderMesh = CylinderMesh.new()
	inner_beam_m.top_radius = 0.85
	inner_beam_m.bottom_radius = 0.65
	inner_beam_m.height = 165.0
	inner_beam_m.radial_segments = 14
	inner_beam_m.cap_top = false
	inner_beam_m.cap_bottom = false
	var inner_beam_mat: StandardMaterial3D = StandardMaterial3D.new()
	inner_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inner_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	inner_beam_mat.albedo_color = Color(0.84, 0.99, 1.0, 0.58)
	var inner_beam: MeshInstance3D = MeshInstance3D.new()
	inner_beam.name = "NucleoSkyBeamCore"
	inner_beam.mesh = inner_beam_m
	inner_beam.material_override = inner_beam_mat
	inner_beam.position = Vector3(0.0, 108.0, 0.0)
	inner_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower_root.add_child(inner_beam)

	# Powerful Cyan OmniLight3D illuminating the tower crown & Plaza del Núcleo
	_core_omni_top = OmniLight3D.new()
	_core_omni_top.name = "NucleoCrownLight"
	_core_omni_top.position = Vector3(0.0, 29.0, 0.0)
	_core_omni_top.light_color = Color(0.32, 0.92, 1.0)
	_core_omni_top.light_energy = 8.0
	_core_omni_top.omni_range = 70.0
	_core_omni_top.omni_attenuation = 1.25
	_core_omni_top.shadow_enabled = false
	tower_root.add_child(_core_omni_top)

	_core_omni_plaza = OmniLight3D.new()
	_core_omni_plaza.name = "NucleoPlazaAmbientLight"
	_core_omni_plaza.position = Vector3(0.0, 7.5, 11.5)
	_core_omni_plaza.light_color = Color(0.28, 0.88, 1.0)
	_core_omni_plaza.light_energy = 2.2
	_core_omni_plaza.omni_range = 34.0
	_core_omni_plaza.omni_attenuation = 1.4
	_core_omni_plaza.shadow_enabled = false
	tower_root.add_child(_core_omni_plaza)

	# Orbital glowing cyan GPUParticles3D spiraling upward around the tower
	var core_particles: GPUParticles3D = _make_rising_particles(
		"NucleoOrbitalParticles",
		Vector3(0.0, 12.0, 0.0),
		48,
		4.4,
		6.2,
		1.8,
		Color(0.30, 0.96, 1.0, 0.95),
		Color(0.86, 0.99, 1.0, 0.0),
		0.36
	)
	tower_root.add_child(core_particles)

	# Floating district title on the south face of Torre del Núcleo
	_add_floating_sign(tower_root, "TORRE DEL NÚCLEO", Vector3(0.0, 14.5, 11.2), Color(0.55, 0.96, 1.0), 56)

	# Interactive Carved Runic Pedestal Plaque at South Apron of Torre del Núcleo (0, 0, 12.6)
	var plaque_ped: MeshInstance3D = MeshInstance3D.new()
	plaque_ped.name = "CoreInspectionPedestal"
	var ped_m: BoxMesh = BoxMesh.new()
	ped_m.size = Vector3(1.8, 1.25, 0.95)
	plaque_ped.mesh = ped_m
	plaque_ped.material_override = stone_dark
	plaque_ped.position = Vector3(0.0, 0.625, 12.6)
	tower_root.add_child(plaque_ped)

	var plaque_gem: MeshInstance3D = MeshInstance3D.new()
	var pgem_m: BoxMesh = BoxMesh.new()
	pgem_m.size = Vector3(1.15, 0.24, 0.42)
	plaque_gem.mesh = pgem_m
	plaque_gem.material_override = cyan_glow
	plaque_gem.position = Vector3(0.0, 1.32, 12.6)
	tower_root.add_child(plaque_gem)

	var core_interact: Node3D = _create_interactable(
		"CoreTowerInteractable",
		Vector3(0.0, 0.0, 12.6),
		"Inspeccionar Torre del Núcleo",
		2.8,
		2.5
	)
	tower_root.add_child(core_interact)
	core_interact.connect("interacted", func(player: Node) -> void:
		core_tower_inspected.emit(player)
	)

	# Teletransporte Central (El Núcleo) right on the south apron at (0, 0, 18.0)
	_build_central_teleport_obelisk(tower_root, Vector3(0.0, 0.0, 18.0))

	district_landmarks.append({
		"id": "torre_del_nucleo",
		"name": "Torre del Núcleo",
		"pos": Vector3.ZERO,
		"category": "core",
	})


func _build_central_teleport_obelisk(parent: Node3D, pos: Vector3) -> void:
	if ResourceLoader.exists(TELEPORT_OBELISK_SCRIPT_PATH):
		var script_res: Resource = ResourceLoader.load(TELEPORT_OBELISK_SCRIPT_PATH)
		if script_res is GDScript:
			var obelisk: Node = (script_res as GDScript).new()
			obelisk.name = "TeletransporteCentral"
			if obelisk is Node3D:
				(obelisk as Node3D).position = pos
			obelisk.set("teleport_id", "tp_central")
			obelisk.set("display_name", "Teletransporte Central (El Núcleo)")
			obelisk.set("target_scene", "res://scenes/world_a1/ciudad_central_a1.tscn")
			obelisk.set("is_exterior_beacon", false)
			obelisk.set("discovery_radius", 7.2)
			obelisk.set("auto_discover_on_proximity", true)
			parent.add_child(obelisk)
			central_obelisk = obelisk
			_add_floating_sign(parent, "TELETRANSPORTE CENTRAL", pos + Vector3(0.0, 4.9, 0.0), Color(0.45, 0.96, 1.0), 36)
			return

	# Safe procedural fallback if TeleportObelisk script were ever absent
	var fb: Node3D = _create_interactable("TeletransporteCentral", pos, "Teletransporte / Guardar", 2.8, 3.6)
	var ped_m: CylinderMesh = CylinderMesh.new()
	ped_m.top_radius = 1.2
	ped_m.bottom_radius = 1.5
	ped_m.height = 0.6
	ped_m.radial_segments = 8
	var ped: MeshInstance3D = MeshInstance3D.new()
	ped.mesh = ped_m
	ped.material_override = _get_mat("tp_fallback_stone", TEX_STONE_WALL, Color(0.50, 0.54, 0.64), 0.85)
	ped.position = Vector3(0.0, 0.3, 0.0)
	fb.add_child(ped)

	var crys: MeshInstance3D = MeshInstance3D.new()
	crys.mesh = _build_octahedron_mesh(0.42, 0.85)
	crys.material_override = _get_emissive_mat("tp_fallback_cyan", Color(0.28, 0.95, 1.0), 3.4)
	crys.position = Vector3(0.0, 2.2, 0.0)
	fb.add_child(crys)

	parent.add_child(fb)
	central_obelisk = fb
	_add_floating_sign(parent, "TELETRANSPORTE CENTRAL", pos + Vector3(0.0, 4.5, 0.0), Color(0.45, 0.96, 1.0), 36)


# ==============================================================================
# CIRCULAR STONE CURTAIN WALL (r = 108 m), 4 CARDINAL GATES & 4 CORNER BASTIONS
# ==============================================================================
func _build_curtain_wall_and_gates() -> void:
	var wall_root: Node3D = Node3D.new()
	wall_root.name = "CircularCurtainWall"
	add_child(wall_root)

	var wall_mat: StandardMaterial3D = _get_mat("curtain_wall_stone", TEX_STONE_WALL, Color(0.84, 0.82, 0.79), 0.90)
	var trim_mat: StandardMaterial3D = _get_mat("curtain_wall_dark", TEX_STONE_WALL, Color(0.60, 0.59, 0.58), 0.90)
	var slate_mat: StandardMaterial3D = _get_mat("tower_roof_slate", TEX_ROOF_SLATE, Color(0.45, 0.53, 0.66), 0.82)
	var iron_mat: StandardMaterial3D = _get_solid_color_mat("portcullis_iron", Color(0.18, 0.19, 0.22), 0.55, 0.45)

	var wall_body: StaticBody3D = StaticBody3D.new()
	wall_body.name = "CurtainWallColliders"
	wall_body.collision_layer = WORLD_COLLISION_LAYER
	wall_body.collision_mask = 0
	wall_root.add_child(wall_body)

	# 144 perimeter segments around r = 625.0 m (Ø = 1250 m, 2.5 deg each -> exact ±12.9 m openings at N/S/E/W)
	var seg_count: int = 144
	var step_rad: float = TAU / float(seg_count)
	var seg_len: float = 2.0 * WALL_CENTER_RADIUS_M * sin(step_rad * 0.5) + 1.4

	for i in range(seg_count):
		var a_deg: float = float(i) * (360.0 / float(seg_count))
		var near_gate: bool = false
		for g_deg in [0.0, 90.0, 180.0, 270.0]:
			var diff: float = absf(fposmod(a_deg - float(g_deg) + 180.0, 360.0) - 180.0)
			if diff < 1.8:
				near_gate = true
				break
		if near_gate:
			continue

		var rad: float = deg_to_rad(a_deg)
		var pos: Vector3 = Vector3(cos(rad) * WALL_CENTER_RADIUS_M, 0.0, sin(rad) * WALL_CENTER_RADIUS_M)

		var seg_node: Node3D = Node3D.new()
		seg_node.position = pos
		seg_node.rotation.y = -rad + PI * 0.5
		wall_root.add_child(seg_node)

		# Main curtain masonry block (thickness 4.8 m, height 13.0 m)
		var w_mesh: BoxMesh = BoxMesh.new()
		w_mesh.size = Vector3(seg_len, 13.0, 4.8)
		var w_inst: MeshInstance3D = MeshInstance3D.new()
		w_inst.mesh = w_mesh
		w_inst.material_override = wall_mat
		w_inst.position = Vector3(0.0, 6.5, 0.0)
		seg_node.add_child(w_inst)

		# Upper cornice ledge
		var corn_m: BoxMesh = BoxMesh.new()
		corn_m.size = Vector3(seg_len + 0.1, 0.65, 5.4)
		var corn: MeshInstance3D = MeshInstance3D.new()
		corn.mesh = corn_m
		corn.material_override = trim_mat
		corn.position = Vector3(0.0, 13.0, 0.0)
		seg_node.add_child(corn)

		# Outer & inner battlements (merlons)
		for m_idx in range(3):
			var mx: float = lerpf(-seg_len * 0.32, seg_len * 0.32, float(m_idx) / 2.0)
			var merl_m: BoxMesh = BoxMesh.new()
			merl_m.size = Vector3(2.4, 1.65, 0.95)
			var merl_out: MeshInstance3D = MeshInstance3D.new()
			merl_out.mesh = merl_m
			merl_out.material_override = wall_mat
			merl_out.position = Vector3(mx, 14.1, -1.95)
			seg_node.add_child(merl_out)

			var merl_in: MeshInstance3D = MeshInstance3D.new()
			merl_in.mesh = merl_m
			merl_in.material_override = wall_mat
			merl_in.position = Vector3(mx, 14.1, 1.95)
			seg_node.add_child(merl_in)

		# Solid wall collision box
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(seg_len + 0.5, 14.5, 5.2)
		col.shape = box
		col.position = Vector3(pos.x, 7.25, pos.z)
		col.rotation.y = -rad + PI * 0.5
		wall_body.add_child(col)

	# 8 Intercardinal & Perimeter Bastion Watchtowers along r = 625.5 m
	for c_deg in [30.0, 60.0, 120.0, 150.0, 210.0, 240.0, 300.0, 330.0]:
		var crad: float = deg_to_rad(float(c_deg))
		var cpos: Vector3 = Vector3(cos(crad) * (WALL_CENTER_RADIUS_M + 0.5), 0.0, sin(crad) * (WALL_CENTER_RADIUS_M + 0.5))
		_build_bastion_watchtower(wall_root, wall_body, cpos, wall_mat, trim_mat, slate_mat, "CornerBastion_%d" % int(c_deg))

	# 4 Cardinal Battlement Gates (N, S, E, W)
	var gate_specs: Array[Dictionary] = [
		{
			"id": "north",
			"title": "PUERTA NORTE",
			"pos": Vector3(0.0, 0.0, -WALL_CENTER_RADIUS_M),
			"yaw": 0.0,
			"overworld_spawn": "from_city_north",
			"facing": "up",
			"out_dir": Vector3(0.0, 0.0, -1.0),
		},
		{
			"id": "south",
			"title": "PUERTA SUR",
			"pos": Vector3(0.0, 0.0, WALL_CENTER_RADIUS_M),
			"yaw": PI,
			"overworld_spawn": "from_city_south",
			"facing": "down",
			"out_dir": Vector3(0.0, 0.0, 1.0),
		},
		{
			"id": "east",
			"title": "PUERTA ESTE",
			"pos": Vector3(WALL_CENTER_RADIUS_M, 0.0, 0.0),
			"yaw": -PI * 0.5,
			"overworld_spawn": "from_city_east",
			"facing": "right",
			"out_dir": Vector3(1.0, 0.0, 0.0),
		},
		{
			"id": "west",
			"title": "PUERTA OESTE",
			"pos": Vector3(-WALL_CENTER_RADIUS_M, 0.0, 0.0),
			"yaw": PI * 0.5,
			"overworld_spawn": "from_city_west",
			"facing": "left",
			"out_dir": Vector3(-1.0, 0.0, 0.0),
		},
	]
	for gspec in gate_specs:
		_build_cardinal_gate(wall_root, wall_body, gspec, wall_mat, trim_mat, slate_mat, iron_mat)


func _build_bastion_watchtower(
	parent: Node3D,
	wall_body: StaticBody3D,
	pos: Vector3,
	wall_mat: StandardMaterial3D,
	trim_mat: StandardMaterial3D,
	slate_mat: StandardMaterial3D,
	tower_name: String
) -> void:
	var t_root: Node3D = Node3D.new()
	t_root.name = tower_name
	t_root.position = pos
	parent.add_child(t_root)

	var drum_m: CylinderMesh = CylinderMesh.new()
	drum_m.top_radius = 4.4
	drum_m.bottom_radius = 4.9
	drum_m.height = 15.5
	drum_m.radial_segments = 8
	var drum: MeshInstance3D = MeshInstance3D.new()
	drum.mesh = drum_m
	drum.material_override = wall_mat
	drum.position = Vector3(0.0, 7.75, 0.0)
	t_root.add_child(drum)

	var ledge_m: CylinderMesh = CylinderMesh.new()
	ledge_m.top_radius = 5.1
	ledge_m.bottom_radius = 4.6
	ledge_m.height = 1.2
	ledge_m.radial_segments = 8
	var ledge: MeshInstance3D = MeshInstance3D.new()
	ledge.mesh = ledge_m
	ledge.material_override = trim_mat
	ledge.position = Vector3(0.0, 15.4, 0.0)
	t_root.add_child(ledge)

	var roof_m: CylinderMesh = CylinderMesh.new()
	roof_m.top_radius = 0.25
	roof_m.bottom_radius = 5.35
	roof_m.height = 5.2
	roof_m.radial_segments = 8
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.mesh = roof_m
	roof.material_override = slate_mat
	roof.position = Vector3(0.0, 18.6, 0.0)
	t_root.add_child(roof)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 4.95
	cyl.height = 16.0
	col.shape = cyl
	col.position = Vector3(pos.x, 8.0, pos.z)
	wall_body.add_child(col)


func _build_cardinal_gate(
	parent: Node3D,
	wall_body: StaticBody3D,
	spec: Dictionary,
	wall_mat: StandardMaterial3D,
	trim_mat: StandardMaterial3D,
	slate_mat: StandardMaterial3D,
	iron_mat: StandardMaterial3D
) -> void:
	var g_id: String = str(spec["id"])
	var g_pos: Vector3 = spec["pos"] as Vector3
	var g_yaw: float = float(spec["yaw"])
	var g_out: Vector3 = spec["out_dir"] as Vector3

	var gate_node: Node3D = Node3D.new()
	gate_node.name = "Gate_" + g_id.capitalize()
	gate_node.position = g_pos
	gate_node.rotation.y = g_yaw
	parent.add_child(gate_node)

	var glow_amber: StandardMaterial3D = _get_emissive_mat("gate_torch_amber", Color(1.0, 0.72, 0.28), 3.2)
	var banner_mat: StandardMaterial3D = _get_solid_color_mat("city_banner_blue", Color(0.14, 0.34, 0.66), 0.85)
	var gold_trim: StandardMaterial3D = _get_solid_color_mat("city_banner_gold", Color(0.88, 0.70, 0.24), 0.45, 0.35)
	var wood_door_mat: StandardMaterial3D = _get_mat("gate_oak_door", TEX_WOOD_PLANK, Color(0.62, 0.44, 0.28), 0.88)

	# Monumental twin flanking square watchtowers (tx = ±10.2 m, width 6.2 m -> outer edge ±13.3 m seals curtain wall at ±12.9 m!)
	# Inner clear arched passage = 14.2 m wide (matching CARDINAL_ROAD_HALF_W = 7.0 m cleanly)
	for side in [-1.0, 1.0]:
		var tx: float = side * 10.2
		var tower_m: BoxMesh = BoxMesh.new()
		tower_m.size = Vector3(6.2, 22.0, 7.6)
		var tower: MeshInstance3D = MeshInstance3D.new()
		tower.name = "GateTower_" + ("L" if side < 0.0 else "R")
		tower.mesh = tower_m
		tower.material_override = wall_mat
		tower.position = Vector3(tx, 11.0, 0.0)
		gate_node.add_child(tower)

		# Stone plinth base collar (zero Z-fighting, grounded cleanly at y=0)
		var plinth_m: BoxMesh = BoxMesh.new()
		plinth_m.size = Vector3(6.8, 1.8, 8.2)
		var plinth: MeshInstance3D = MeshInstance3D.new()
		plinth.mesh = plinth_m
		plinth.material_override = trim_mat
		plinth.position = Vector3(tx, 0.9, 0.0)
		gate_node.add_child(plinth)

		# Tower upper parapet & pitched slate roof
		var cap_box: BoxMesh = BoxMesh.new()
		cap_box.size = Vector3(7.0, 1.35, 8.4)
		var cap: MeshInstance3D = MeshInstance3D.new()
		cap.mesh = cap_box
		cap.material_override = trim_mat
		cap.position = Vector3(tx, 22.0, 0.0)
		gate_node.add_child(cap)

		var roof_inst: MeshInstance3D = MeshInstance3D.new()
		roof_inst.mesh = _build_hip_roof_mesh(6.6, 7.8, 4.8, 0.55)
		roof_inst.material_override = slate_mat
		roof_inst.position = Vector3(tx, 22.65, 0.0)
		gate_node.add_child(roof_inst)

		# Heavy open oak & iron gate leaf swung inward along each jamb
		var leaf_m: BoxMesh = BoxMesh.new()
		leaf_m.size = Vector3(0.42, 7.4, 5.4)
		var leaf: MeshInstance3D = MeshInstance3D.new()
		leaf.name = "OpenGateLeaf_" + ("L" if side < 0.0 else "R")
		leaf.mesh = leaf_m
		leaf.material_override = wood_door_mat
		leaf.position = Vector3(side * 6.85, 3.7, 2.35)
		leaf.rotation.y = side * deg_to_rad(10.0)
		gate_node.add_child(leaf)

		# Horizontal iron strap hinges on open gate leaf
		for hy in [1.6, 3.7, 5.8]:
			var strap_m: BoxMesh = BoxMesh.new()
			strap_m.size = Vector3(0.50, 0.28, 5.1)
			var strap: MeshInstance3D = MeshInstance3D.new()
			strap.mesh = strap_m
			strap.material_override = iron_mat
			strap.position = Vector3(side * 6.85, float(hy), 2.35)
			strap.rotation.y = side * deg_to_rad(10.0)
			gate_node.add_child(strap)

		# Warm jamb lantern sconce facing inward toward the city boulevard
		var torch_m: BoxMesh = BoxMesh.new()
		torch_m.size = Vector3(0.52, 0.88, 0.52)
		var torch: MeshInstance3D = MeshInstance3D.new()
		torch.mesh = torch_m
		torch.material_override = glow_amber
		torch.position = Vector3(tx - side * 2.1, 4.8, 3.98)
		gate_node.add_child(torch)

		# City heraldic banner hanging on inner tower face
		var ban_m: BoxMesh = BoxMesh.new()
		ban_m.size = Vector3(1.9, 6.2, 0.16)
		var ban: MeshInstance3D = MeshInstance3D.new()
		ban.mesh = ban_m
		ban.material_override = banner_mat
		ban.position = Vector3(tx, 12.6, 3.92)
		gate_node.add_child(ban)

		var btrim_m: BoxMesh = BoxMesh.new()
		btrim_m.size = Vector3(2.2, 0.30, 0.22)
		var btrim: MeshInstance3D = MeshInstance3D.new()
		btrim.mesh = btrim_m
		btrim.material_override = gold_trim
		btrim.position = Vector3(tx, 15.75, 3.96)
		gate_node.add_child(btrim)

		# Solid tower collider sealing gap cleanly from ±6.9 m to ±13.5 m
		var local_world: Vector3 = g_pos + Vector3(tx, 11.0, 0.0).rotated(Vector3.UP, g_yaw)
		var tcol: CollisionShape3D = CollisionShape3D.new()
		var tbox: BoxShape3D = BoxShape3D.new()
		tbox.size = Vector3(6.6, 22.0, 8.2)
		tcol.shape = tbox
		tcol.position = local_world
		tcol.rotation.y = g_yaw
		wall_body.add_child(tcol)

	# Monumental overhead stone gatehouse bridge lintel (y = 8.4..14.0 m — wide unobstructed 8.4 m archway!)
	var lintel_m: BoxMesh = BoxMesh.new()
	lintel_m.size = Vector3(15.0, 5.6, 6.2)
	var lintel: MeshInstance3D = MeshInstance3D.new()
	lintel.name = "GateArchLintel"
	lintel.mesh = lintel_m
	lintel.material_override = wall_mat
	lintel.position = Vector3(0.0, 11.2, 0.0)
	gate_node.add_child(lintel)

	# Upper bridge cornice & stone battlements
	var bridge_corn_m: BoxMesh = BoxMesh.new()
	bridge_corn_m.size = Vector3(15.2, 0.65, 6.8)
	var bridge_corn: MeshInstance3D = MeshInstance3D.new()
	bridge_corn.mesh = bridge_corn_m
	bridge_corn.material_override = trim_mat
	bridge_corn.position = Vector3(0.0, 14.2, 0.0)
	gate_node.add_child(bridge_corn)

	# Raised iron portcullis teeth & crossbar under the archway
	var bar_m: BoxMesh = BoxMesh.new()
	bar_m.size = Vector3(13.8, 0.34, 0.34)
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.mesh = bar_m
	bar.material_override = iron_mat
	bar.position = Vector3(0.0, 8.1, 0.0)
	gate_node.add_child(bar)

	for p_i in range(9):
		var px: float = lerpf(-6.0, 6.0, float(p_i) / 8.0)
		var spike_m: BoxMesh = BoxMesh.new()
		spike_m.size = Vector3(0.24, 1.45, 0.24)
		var spike: MeshInstance3D = MeshInstance3D.new()
		spike.mesh = spike_m
		spike.material_override = iron_mat
		spike.position = Vector3(px, 7.65, 0.0)
		gate_node.add_child(spike)

	# Warm gatehouse OmniLight3D
	var glight: OmniLight3D = OmniLight3D.new()
	glight.position = Vector3(0.0, 6.2, 4.2)
	glight.light_color = Color(1.0, 0.78, 0.42)
	glight.light_energy = 3.2
	glight.omni_range = 24.0
	glight.shadow_enabled = false
	glight.distance_fade_enabled = true
	glight.distance_fade_begin = 95.0
	glight.distance_fade_length = 35.0
	gate_node.add_child(glight)

	# Crisp floating Spanish gate signpost (Puerta Norte / Sur / Este / Oeste)
	_add_floating_sign(gate_node, str(spec["title"]), Vector3(0.0, 16.0, 3.6), Color(0.98, 0.94, 0.78), 54)

	# 1. Walk-through gate exit trigger Area3D cleanly inside the outer archway threshold
	var exit_area: Area3D = Area3D.new()
	exit_area.name = "ExitTrigger_" + g_id
	exit_area.collision_layer = 0
	exit_area.collision_mask = PLAYER_COLLISION_LAYER
	exit_area.monitoring = _gate_triggers_enabled
	exit_area.monitorable = false
	exit_area.position = g_pos + g_out * 1.4
	exit_area.rotation.y = g_yaw
	parent.add_child(exit_area)

	var exit_col: CollisionShape3D = CollisionShape3D.new()
	var exit_box: BoxShape3D = BoxShape3D.new()
	exit_box.size = Vector3(14.0, 5.5, 4.6)
	exit_col.shape = exit_box
	exit_col.position = Vector3(0.0, 2.75, 0.0)
	exit_area.add_child(exit_col)

	var ov_spawn: String = str(spec["overworld_spawn"])
	var ov_facing: String = str(spec["facing"])
	exit_area.body_entered.connect(func(body: Node3D) -> void:
		if not _gate_triggers_enabled:
			return
		if body != null and (body.is_in_group("player_25d") or body is CharacterBody3D):
			gate_triggered.emit(g_id, ov_spawn, ov_facing)
	)
	_gate_areas.append(exit_area)

	# 2. Optional [E] Interactable3D right at the inner threshold (for quick explicit exit!)
	var nice_title: String = "Puerta " + str(spec["title"]).substr(7).capitalize()
	var gate_inter: Node3D = _create_interactable(
		"GateInteractable_" + g_id,
		g_pos - g_out * 2.4,
		"Salir a Isla A1 (%s)" % nice_title,
		4.8,
		3.2
	)
	parent.add_child(gate_inter)
	gate_inter.connect("interacted", func(_player: Node) -> void:
		if _gate_triggers_enabled:
			gate_triggered.emit(g_id, ov_spawn, ov_facing)
	)

	# Invisible safety backstop wall just outside the exit trigger so player never walks off disc
	var stop_col: CollisionShape3D = CollisionShape3D.new()
	var stop_box: BoxShape3D = BoxShape3D.new()
	stop_box.size = Vector3(16.0, 9.0, 1.5)
	stop_col.shape = stop_box
	stop_col.position = g_pos + g_out * 5.2 + Vector3(0.0, 4.5, 0.0)
	stop_col.rotation.y = g_yaw
	wall_body.add_child(stop_col)


# ==============================================================================
# ALL 8 URBAN SECTORS (9 LANDMARKS + 4 LUSH GARDENS + VARIED RESIDENCES)
# ==============================================================================
func _build_all_districts() -> void:
	var dist_root: Node3D = Node3D.new()
	dist_root.name = "CityDistricts"
	add_child(dist_root)

	# 1. SSW — Jardín de la Fuente del Sur (inner) & Posada & Taberna "El Descanso del Viajero" (outer)
	_build_garden_plaza(dist_root, "JardinFuenteSur", Vector3(-19.5, 0.0, 46.0), Vector2(16.5, 14.5), true, "blossom", "Jardín de la Fuente del Sur")
	_build_flagship_inn(dist_root, Vector3(-33.0, 0.0, 79.5))

	# 2. WSW & WNW inner — Mercado Central (South & North Open Market Plazas)
	_build_mercado_central(dist_root)

	# 3. WNW outer — Gremio de Aventureros (Northwest)
	_build_adventurers_guild(dist_root, Vector3(-78.5, 0.0, -33.0))

	# 4. NNW — Jardín de los Cerezos (inner) & Biblioteca y Archivo Arcano (outer)
	_build_garden_plaza(dist_root, "JardinCerezos", Vector3(-19.5, 0.0, -46.0), Vector2(16.5, 14.5), true, "blossom", "Jardín de los Cerezos")
	_build_arcane_library(dist_root, Vector3(-33.0, 0.0, -79.5))

	# 5. NNE — Tienda de Pociones (inner) & Puesto de la Guardia (outer)
	_build_potion_shop(dist_root, Vector3(19.5, 0.0, -46.0))
	_build_guard_post(dist_root, Vector3(33.0, 0.0, -79.5))

	# 6. ENE — Forja & Creación de Armas (inner) & Jardín del Amanecer + Artisan Homes (outer)
	_build_blacksmith_forge(dist_root, Vector3(46.0, 0.0, -19.5))
	_build_garden_plaza(dist_root, "JardinAmanecer", Vector3(76.5, 0.0, -21.0), Vector2(13.0, 12.0), true, "oak", "")
	_build_residential_house(dist_root, "ArtisanHouse_NE1", Vector3(74.0, 0.0, -39.5), Vector3(10.5, 5.2, 8.2), 2.8, "terracotta", 120.0, true)
	_build_residential_house(dist_root, "ArtisanHouse_NE2", Vector3(66.5, 0.0, -52.5), Vector3(9.2, 4.6, 7.6), 2.4, "slate", 142.0, false)

	# 7. ESE — Taller de Mejoras (inner) & Barrio Residencial Este (outer)
	_build_upgrade_workshop(dist_root, Vector3(46.0, 0.0, 19.5))
	_build_residential_house(dist_root, "EastHouse_1", Vector3(79.0, 0.0, 21.5), Vector3(10.6, 5.6, 8.4), 3.0, "slate", 78.0, true)
	_build_residential_house(dist_root, "EastHouse_2", Vector3(75.5, 0.0, 38.0), Vector3(11.0, 4.9, 8.0), 2.6, "terracotta", 58.0, true)
	_build_residential_house(dist_root, "EastHouse_3", Vector3(67.5, 0.0, 51.5), Vector3(9.4, 4.4, 7.4), 2.3, "warm_ochre", 42.0, false)
	_add_pixel_tree(dist_root, Vector3(70.5, 0.0, 29.0), "pine")

	# 8. SSE — Armería Central (inner) & Alameda del Viento + Southern Residences (outer)
	_build_central_armory(dist_root, Vector3(19.5, 0.0, 46.0))
	_build_garden_plaza(dist_root, "AlamedaDelViento", Vector3(25.5, 0.0, 78.5), Vector2(15.5, 13.5), true, "oak", "Alameda del Viento")
	_build_residential_house(dist_root, "SouthHouse_1", Vector3(46.0, 0.0, 74.5), Vector3(10.2, 4.5, 7.8), 2.3, "terracotta", 25.0, true)
	_build_residential_house(dist_root, "SouthHouse_2", Vector3(57.5, 0.0, 64.0), Vector3(9.6, 5.0, 7.6), 2.5, "slate", 38.0, false)

	# 9. WSW outer — Barrio Residencial Oeste (varied rooflines & pocket greenery)
	_build_residential_house(dist_root, "WestHouse_1", Vector3(-79.0, 0.0, 21.5), Vector3(10.8, 5.2, 8.2), 2.8, "terracotta", -78.0, true)
	_build_residential_house(dist_root, "WestHouse_2", Vector3(-75.5, 0.0, 38.0), Vector3(11.2, 6.0, 8.6), 3.1, "slate", -58.0, true)
	_build_residential_house(dist_root, "WestHouse_3", Vector3(-67.5, 0.0, 51.5), Vector3(9.4, 4.5, 7.4), 2.4, "warm_ochre", -42.0, false)
	_add_pixel_tree(dist_root, Vector3(-70.5, 0.0, 29.0), "blossom")
	_add_pixel_tree(dist_root, Vector3(-51.5, 0.0, 69.5), "oak")


# ------------------------------------------------------------------------------
# FLAGSHIP INN: Posada & Taberna "El Descanso del Viajero" (ONE cozy inn!)
# ------------------------------------------------------------------------------
func _build_flagship_inn(parent: Node3D, pos: Vector3) -> void:
	var inn_root: Node3D = Node3D.new()
	inn_root.name = "PosadaElDescansoDelViajero"
	inn_root.position = pos
	inn_root.rotation.y = deg_to_rad(-22.0) # Faces North-Northeast directly toward Ronda & Plaza del Núcleo!
	parent.add_child(inn_root)

	_wood_rects.append({"center": Vector2(pos.x + 2.85, pos.z - 7.05), "radius": 7.5})

	var timber_mat: StandardMaterial3D = _get_mat("inn_timber", TEX_TIMBER_WALL, Color(1.0, 0.95, 0.87), 0.88)
	var stone_mat: StandardMaterial3D = _get_mat("inn_stone", TEX_STONE_WALL, Color(0.84, 0.78, 0.70), 0.90)
	var roof_mat: StandardMaterial3D = _get_mat("inn_terracotta", TEX_ROOF_TERRACOTTA, Color(1.04, 0.88, 0.76), 0.84)
	var wood_mat: StandardMaterial3D = _get_mat("inn_wood", TEX_WOOD_PLANK, Color(0.76, 0.56, 0.38), 0.88)
	var warm_glow: StandardMaterial3D = _get_emissive_mat("inn_amber_glow", Color(1.0, 0.76, 0.34), 2.5)

	_build_architectural_building(inn_root, {
		"size": Vector3(15.2, 5.8, 10.2),
		"roof_h": 3.4,
		"roof_style": "gable",
		"wall_mat": timber_mat,
		"foundation_mat": stone_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": warm_glow,
		"front_dir": -1.0, # Door faces -Z (toward Ronda del Núcleo & Plaza!)
		"has_chimney": true,
		"chimney_smoke": true,
		"smoke_color": Color(0.88, 0.84, 0.78, 0.55),
	})

	# Welcoming wooden porch deck & awning on front (-Z)
	var deck_m: BoxMesh = BoxMesh.new()
	deck_m.size = Vector3(15.6, 0.24, 5.2)
	var deck: MeshInstance3D = MeshInstance3D.new()
	deck.mesh = deck_m
	deck.material_override = wood_mat
	deck.position = Vector3(0.0, 0.12, -7.6)
	inn_root.add_child(deck)

	# Outdoor wooden tavern tables & benches with warm glowing table lanterns
	for tx in [-4.6, 4.6]:
		_add_tavern_table(inn_root, Vector3(float(tx), 0.24, -8.1), wood_mat, warm_glow)

	# Warm amber hanging entrance lanterns + inviting OmniLight3D
	for lx in [-3.4, 3.4]:
		var lant: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.42, 0.62, 0.42)
		lant.mesh = lm
		lant.material_override = warm_glow
		lant.position = Vector3(float(lx), 3.35, -5.65)
		inn_root.add_child(lant)

	var inn_light: OmniLight3D = OmniLight3D.new()
	inn_light.position = Vector3(0.0, 4.2, -7.5)
	inn_light.light_color = Color(1.0, 0.74, 0.36)
	inn_light.light_energy = 3.2
	inn_light.omni_range = 19.0
	inn_light.shadow_enabled = false
	inn_light.distance_fade_enabled = true
	inn_light.distance_fade_begin = 55.0
	inn_light.distance_fade_length = 22.0
	inn_root.add_child(inn_light)

	_add_floating_sign(inn_root, "POSADA & TABERNA\n«EL DESCANSO DEL VIAJERO»", Vector3(0.0, 10.6, -5.0), Color(1.0, 0.88, 0.58), 40)

	# Interactive Rest & Save doorway
	var inn_interact: Node3D = _create_interactable(
		"InnRestInteractable",
		Vector3(0.0, 0.0, -6.8),
		"Descansar y guardar partida",
		2.8,
		2.8
	)
	inn_root.add_child(inn_interact)
	inn_interact.connect("interacted", func(player: Node) -> void:
		inn_rest_requested.emit(player)
	)

	district_landmarks.append({
		"id": "posada_descanso_viajero",
		"name": "Posada \"El Descanso del Viajero\"",
		"pos": pos,
		"category": "inn",
	})


# ------------------------------------------------------------------------------
# MERCADO CENTRAL (West Inner Plaza — Striped Stalls, Crates, Open Sightlines)
# ------------------------------------------------------------------------------
func _build_mercado_central(parent: Node3D) -> void:
	var market_root: Node3D = Node3D.new()
	market_root.name = "MercadoCentral"
	parent.add_child(market_root)

	var wood_mat: StandardMaterial3D = _get_mat("market_wood", TEX_WOOD_PLANK, Color(0.84, 0.66, 0.46), 0.88)
	var stall_specs: Array[Dictionary] = [
		{"pos": Vector3(-43.0, 0.0, 14.5), "yaw": 12.0, "c1": Color(0.82, 0.22, 0.20), "c2": Color(0.96, 0.92, 0.82)},
		{"pos": Vector3(-49.5, 0.0, 19.5), "yaw": 48.0, "c1": Color(0.16, 0.58, 0.56), "c2": Color(0.96, 0.84, 0.42)},
		{"pos": Vector3(-42.0, 0.0, 24.0), "yaw": -28.0, "c1": Color(0.86, 0.52, 0.16), "c2": Color(0.96, 0.92, 0.84)},
		{"pos": Vector3(-43.0, 0.0, -14.5), "yaw": 168.0, "c1": Color(0.24, 0.36, 0.72), "c2": Color(0.95, 0.86, 0.52)},
		{"pos": Vector3(-49.5, 0.0, -19.5), "yaw": 132.0, "c1": Color(0.68, 0.22, 0.46), "c2": Color(0.96, 0.92, 0.84)},
		{"pos": Vector3(-42.0, 0.0, -24.0), "yaw": 208.0, "c1": Color(0.24, 0.58, 0.32), "c2": Color(0.96, 0.92, 0.80)},
	]
	for idx in range(stall_specs.size()):
		var st: Dictionary = stall_specs[idx]
		var sp: Vector3 = st["pos"] as Vector3
		_build_market_stall(market_root, "MarketStall_%d" % idx, sp, float(st["yaw"]), wood_mat, st["c1"] as Color, st["c2"] as Color)
		_wood_rects.append({"center": Vector2(sp.x, sp.z), "radius": 3.5})

	# Shade blossom trees & warm lantern poles softening the West market square
	_add_pixel_tree(market_root, Vector3(-52.5, 0.0, 12.0), "oak")
	_add_pixel_tree(market_root, Vector3(-52.5, 0.0, -12.0), "blossom")
	_add_street_lantern(market_root, Vector3(-46.0, 0.0, 18.5), false)
	_add_street_lantern(market_root, Vector3(-46.0, 0.0, -18.5), false)

	_add_floating_sign(market_root, "MERCADO CENTRAL", Vector3(-45.5, 6.2, 18.0), Color(1.0, 0.90, 0.56), 44)
	_add_floating_sign(market_root, "MERCADO CENTRAL", Vector3(-45.5, 6.2, -18.0), Color(1.0, 0.90, 0.56), 40)

	var market_interact: Node3D = _create_interactable(
		"MercadoInteractable",
		Vector3(-41.5, 0.0, 17.5),
		"Curiosear puestos del mercado",
		2.6,
		2.6
	)
	market_root.add_child(market_interact)
	market_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("mercado_central", player)
	)

	district_landmarks.append({
		"id": "mercado_central",
		"name": "Mercado Central",
		"pos": Vector3(-45.5, 0.0, 0.0),
		"category": "market",
	})


func _build_market_stall(
	parent: Node3D,
	stall_name: String,
	pos: Vector3,
	yaw_deg: float,
	wood_mat: StandardMaterial3D,
	stripe_a: Color,
	stripe_b: Color
) -> void:
	var s: Node3D = Node3D.new()
	s.name = stall_name
	s.position = pos
	s.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(s)

	# Counter table
	var counter_m: BoxMesh = BoxMesh.new()
	counter_m.size = Vector3(4.2, 1.05, 1.8)
	var counter: MeshInstance3D = MeshInstance3D.new()
	counter.mesh = counter_m
	counter.material_override = wood_mat
	counter.position = Vector3(0.0, 0.525, 0.0)
	s.add_child(counter)

	# 4 corner timber posts
	for px in [-1.95, 1.95]:
		for pz in [-0.78, 0.78]:
			var post_m: BoxMesh = BoxMesh.new()
			post_m.size = Vector3(0.18, 2.95, 0.18)
			var post: MeshInstance3D = MeshInstance3D.new()
			post.mesh = post_m
			post.material_override = wood_mat
			post.position = Vector3(float(px), 1.48, float(pz))
			s.add_child(post)

	# Striped pitched canvas awning (6 alternating crisp color strips)
	var mat_a: StandardMaterial3D = _get_solid_color_mat("awning_%s" % stripe_a.to_html(false), stripe_a, 0.90)
	var mat_b: StandardMaterial3D = _get_solid_color_mat("awning_%s" % stripe_b.to_html(false), stripe_b, 0.90)
	for i in range(6):
		var sx: float = lerpf(-1.85, 1.85, float(i) / 5.0)
		var strip_m: BoxMesh = BoxMesh.new()
		strip_m.size = Vector3(0.74, 0.14, 2.55)
		var strip: MeshInstance3D = MeshInstance3D.new()
		strip.mesh = strip_m
		strip.material_override = mat_a if i % 2 == 0 else mat_b
		strip.position = Vector3(sx, 2.98, 0.0)
		strip.rotation.x = deg_to_rad(10.0)
		s.add_child(strip)

	# Wooden crates & barrels flanking the stall
	var crate_m: BoxMesh = BoxMesh.new()
	crate_m.size = Vector3(0.85, 0.85, 0.85)
	var crate: MeshInstance3D = MeshInstance3D.new()
	crate.mesh = crate_m
	crate.material_override = wood_mat
	crate.position = Vector3(2.45, 0.425, 0.35)
	crate.rotation.y = 0.25
	s.add_child(crate)

	var barrel_m: CylinderMesh = CylinderMesh.new()
	barrel_m.top_radius = 0.36
	barrel_m.bottom_radius = 0.38
	barrel_m.height = 0.92
	barrel_m.radial_segments = 8
	var barrel: MeshInstance3D = MeshInstance3D.new()
	barrel.mesh = barrel_m
	barrel.material_override = wood_mat
	barrel.position = Vector3(-2.4, 0.46, 0.25)
	s.add_child(barrel)

	# Solid stall collider
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(4.5, 2.4, 2.0)
	cs.shape = bx
	cs.position = Vector3(0.0, 1.2, 0.0)
	sb.add_child(cs)
	s.add_child(sb)


# ------------------------------------------------------------------------------
# GREMIO DE AVENTUREROS (Northwest Outer — Grand Guildhall + Notice Board)
# ------------------------------------------------------------------------------
func _build_adventurers_guild(parent: Node3D, pos: Vector3) -> void:
	var guild: Node3D = Node3D.new()
	guild.name = "GremioDeAventureros"
	guild.position = pos
	guild.rotation.y = deg_to_rad(-112.0) # Faces East-Southeast directly toward Ronda del Núcleo!
	parent.add_child(guild)

	var wall_mat: StandardMaterial3D = _get_mat("guild_wall", TEX_TIMBER_WALL, Color(0.95, 0.92, 0.86), 0.88)
	var stone_mat: StandardMaterial3D = _get_mat("guild_stone", TEX_STONE_WALL, Color(0.80, 0.79, 0.76), 0.88)
	var roof_mat: StandardMaterial3D = _get_mat("guild_slate", TEX_ROOF_SLATE, Color(0.42, 0.56, 0.78), 0.80)
	var wood_mat: StandardMaterial3D = _get_mat("guild_wood", TEX_WOOD_PLANK, Color(0.68, 0.50, 0.34), 0.88)
	var glow_mat: StandardMaterial3D = _get_emissive_mat("guild_warm_glow", Color(1.0, 0.84, 0.46), 2.3)
	var crimson_mat: StandardMaterial3D = _get_solid_color_mat("guild_crimson", Color(0.72, 0.14, 0.18), 0.85)
	var gold_mat: StandardMaterial3D = _get_solid_color_mat("guild_gold", Color(0.92, 0.74, 0.24), 0.40, 0.40)

	_build_architectural_building(guild, {
		"size": Vector3(16.2, 6.8, 11.0),
		"roof_h": 3.8,
		"roof_style": "hip",
		"wall_mat": wall_mat,
		"foundation_mat": stone_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": glow_mat,
		"front_dir": -1.0,
		"has_chimney": false,
	})

	# Grand portico columns & crimson-gold guild banners
	for cx in [-4.0, 4.0]:
		var col_m: CylinderMesh = CylinderMesh.new()
		col_m.top_radius = 0.45
		col_m.bottom_radius = 0.52
		col_m.height = 5.4
		col_m.radial_segments = 8
		var col_inst: MeshInstance3D = MeshInstance3D.new()
		col_inst.mesh = col_m
		col_inst.material_override = stone_mat
		col_inst.position = Vector3(float(cx), 2.7, -6.5)
		guild.add_child(col_inst)

		var ban_m: BoxMesh = BoxMesh.new()
		ban_m.size = Vector3(1.15, 3.6, 0.12)
		var ban: MeshInstance3D = MeshInstance3D.new()
		ban.mesh = ban_m
		ban.material_override = crimson_mat
		ban.position = Vector3(float(cx), 4.2, -5.68)
		guild.add_child(ban)

	# Golden crest medallion above entrance
	var crest_m: CylinderMesh = CylinderMesh.new()
	crest_m.top_radius = 1.05
	crest_m.bottom_radius = 1.05
	crest_m.height = 0.24
	crest_m.radial_segments = 12
	var crest: MeshInstance3D = MeshInstance3D.new()
	crest.mesh = crest_m
	crest.material_override = gold_mat
	crest.rotation.x = PI * 0.5
	crest.position = Vector3(0.0, 5.4, -5.65)
	guild.add_child(crest)

	# Outdoor interactive Tablón de Encargos (Mission Notice Board)
	var board_root: Node3D = Node3D.new()
	board_root.name = "TablonDeEncargos"
	board_root.position = Vector3(5.6, 0.0, -7.2)
	guild.add_child(board_root)

	var board_m: BoxMesh = BoxMesh.new()
	board_m.size = Vector3(2.8, 1.9, 0.22)
	var board_inst: MeshInstance3D = MeshInstance3D.new()
	board_inst.mesh = board_m
	board_inst.material_override = wood_mat
	board_inst.position = Vector3(0.0, 1.85, 0.0)
	board_root.add_child(board_inst)

	var paper_mat: StandardMaterial3D = _get_solid_color_mat("parchment_note", Color(0.95, 0.90, 0.74), 0.95)
	for nx in [-0.75, 0.0, 0.72]:
		var note_m: BoxMesh = BoxMesh.new()
		note_m.size = Vector3(0.55, 0.72, 0.05)
		var note: MeshInstance3D = MeshInstance3D.new()
		note.mesh = note_m
		note.material_override = paper_mat
		note.position = Vector3(float(nx), 1.92, -0.13)
		board_root.add_child(note)

	var board_interact: Node3D = _create_interactable(
		"GuildNoticeBoardInteractable",
		Vector3(5.6, 0.0, -7.5),
		"Leer tablón del Gremio",
		2.6,
		3.0
	)
	guild.add_child(board_interact)
	board_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("gremio_aventureros", player)
	)

	_add_floating_sign(guild, "GREMIO DE AVENTUREROS", Vector3(0.0, 11.4, -5.2), Color(1.0, 0.86, 0.44), 44)

	district_landmarks.append({
		"id": "gremio_aventureros",
		"name": "Gremio de Aventureros",
		"pos": pos,
		"category": "guild",
	})


# ------------------------------------------------------------------------------
# BIBLIOTECA Y ARCHIVO ARCANO (North-Northwest Outer — Scholarly Lore Hall)
# ------------------------------------------------------------------------------
func _build_arcane_library(parent: Node3D, pos: Vector3) -> void:
	var lib: Node3D = Node3D.new()
	lib.name = "BibliotecaYArchivoArcano"
	lib.position = pos
	lib.rotation.y = deg_to_rad(-158.0) # Front faces South-Southeast toward Ronda & Avenida Norte!
	parent.add_child(lib)

	var stone_mat: StandardMaterial3D = _get_mat("lib_stone", TEX_STONE_WALL, Color(0.92, 0.92, 0.94), 0.84)
	var base_mat: StandardMaterial3D = _get_mat("lib_base", TEX_STONE_WALL, Color(0.72, 0.74, 0.80), 0.88)
	var roof_mat: StandardMaterial3D = _get_mat("lib_slate", TEX_ROOF_SLATE, Color(0.32, 0.48, 0.76), 0.76)
	var wood_mat: StandardMaterial3D = _get_mat("lib_wood", TEX_WOOD_PLANK, Color(0.46, 0.36, 0.28), 0.88)
	var cyan_win: StandardMaterial3D = _get_emissive_mat("lib_cyan_win", Color(0.38, 0.88, 1.0), 2.3)

	_build_architectural_building(lib, {
		"size": Vector3(16.4, 7.2, 10.8),
		"roof_h": 3.8,
		"roof_style": "hip",
		"wall_mat": stone_mat,
		"foundation_mat": base_mat,
		"roof_mat": roof_mat,
		"trim_mat": base_mat,
		"window_mat": cyan_win,
		"front_dir": -1.0,
		"has_chimney": false,
	})

	# Scholarly stone cupola lantern crowning the roof
	var cup_m: CylinderMesh = CylinderMesh.new()
	cup_m.top_radius = 1.4
	cup_m.bottom_radius = 1.6
	cup_m.height = 2.6
	cup_m.radial_segments = 8
	var cup: MeshInstance3D = MeshInstance3D.new()
	cup.mesh = cup_m
	cup.material_override = stone_mat
	cup.position = Vector3(0.0, 11.4, 0.0)
	lib.add_child(cup)

	var cup_glow_m: CylinderMesh = CylinderMesh.new()
	cup_glow_m.top_radius = 1.1
	cup_glow_m.bottom_radius = 1.1
	cup_glow_m.height = 1.2
	cup_glow_m.radial_segments = 8
	var cup_glow: MeshInstance3D = MeshInstance3D.new()
	cup_glow.mesh = cup_glow_m
	cup_glow.material_override = cyan_win
	cup_glow.position = Vector3(0.0, 11.4, 0.0)
	lib.add_child(cup_glow)

	# Outdoor carved stone scroll lectern & serene cyan entrance lights
	var lect_m: BoxMesh = BoxMesh.new()
	lect_m.size = Vector3(1.4, 1.3, 0.9)
	var lect: MeshInstance3D = MeshInstance3D.new()
	lect.mesh = lect_m
	lect.material_override = wood_mat
	lect.position = Vector3(0.0, 0.65, -7.2)
	lib.add_child(lect)

	var lib_light: OmniLight3D = OmniLight3D.new()
	lib_light.position = Vector3(0.0, 4.6, -7.2)
	lib_light.light_color = Color(0.42, 0.88, 1.0)
	lib_light.light_energy = 2.4
	lib_light.omni_range = 17.0
	lib_light.shadow_enabled = false
	lib_light.distance_fade_enabled = true
	lib_light.distance_fade_begin = 55.0
	lib_light.distance_fade_length = 22.0
	lib.add_child(lib_light)

	_add_floating_sign(lib, "BIBLIOTECA Y ARCHIVO ARCANO", Vector3(0.0, 13.4, -5.0), Color(0.62, 0.92, 1.0), 42)

	var lib_interact: Node3D = _create_interactable(
		"LibraryArchiveInteractable",
		Vector3(0.0, 0.0, -7.2),
		"Consultar archivos arcanos",
		2.8,
		2.7
	)
	lib.add_child(lib_interact)
	lib_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("biblioteca_arcana", player)
	)

	district_landmarks.append({
		"id": "biblioteca_arcana",
		"name": "Biblioteca y Archivo Arcano",
		"pos": pos,
		"category": "library",
	})


# ------------------------------------------------------------------------------
# PUESTO DE LA GUARDIA (North-Northeast Outer — Watch Plaza & Barracks)
# ------------------------------------------------------------------------------
func _build_guard_post(parent: Node3D, pos: Vector3) -> void:
	var gp: Node3D = Node3D.new()
	gp.name = "PuestoDeLaGuardia"
	gp.position = pos
	gp.rotation.y = deg_to_rad(158.0) # Front faces South-Southwest toward Avenida Norte!
	parent.add_child(gp)

	var stone_mat: StandardMaterial3D = _get_mat("guard_stone", TEX_STONE_WALL, Color(0.76, 0.78, 0.82), 0.90)
	var dark_mat: StandardMaterial3D = _get_mat("guard_dark", TEX_STONE_WALL, Color(0.54, 0.56, 0.62), 0.90)
	var slate_mat: StandardMaterial3D = _get_mat("guard_slate", TEX_ROOF_SLATE, Color(0.36, 0.44, 0.58), 0.84)
	var glow_mat: StandardMaterial3D = _get_emissive_mat("guard_warm_win", Color(1.0, 0.78, 0.36), 2.1)
	var blue_ban: StandardMaterial3D = _get_solid_color_mat("guard_banner", Color(0.16, 0.38, 0.72), 0.85)

	_build_architectural_building(gp, {
		"size": Vector3(14.0, 6.2, 9.6),
		"roof_h": 2.4,
		"roof_style": "hip",
		"wall_mat": stone_mat,
		"foundation_mat": dark_mat,
		"roof_mat": slate_mat,
		"trim_mat": dark_mat,
		"window_mat": glow_mat,
		"front_dir": -1.0,
		"has_chimney": false,
	})

	# Flanking stone watch turret on the east corner
	var tur_m: CylinderMesh = CylinderMesh.new()
	tur_m.top_radius = 2.1
	tur_m.bottom_radius = 2.3
	tur_m.height = 9.6
	tur_m.radial_segments = 8
	var tur: MeshInstance3D = MeshInstance3D.new()
	tur.mesh = tur_m
	tur.material_override = stone_mat
	tur.position = Vector3(-6.8, 4.8, -3.6)
	gp.add_child(tur)

	var tcap_m: CylinderMesh = CylinderMesh.new()
	tcap_m.top_radius = 0.2
	tcap_m.bottom_radius = 2.45
	tcap_m.height = 2.8
	tcap_m.radial_segments = 8
	var tcap: MeshInstance3D = MeshInstance3D.new()
	tcap.mesh = tcap_m
	tcap.material_override = slate_mat
	tcap.position = Vector3(-6.8, 10.9, -3.6)
	gp.add_child(tcap)

	# Blue-silver guard banners & warm outdoor watch brazier
	for bx in [-3.4, 3.4]:
		var b_m: BoxMesh = BoxMesh.new()
		b_m.size = Vector3(1.1, 3.2, 0.12)
		var b: MeshInstance3D = MeshInstance3D.new()
		b.mesh = b_m
		b.material_override = blue_ban
		b.position = Vector3(float(bx), 3.8, -4.95)
		gp.add_child(b)

	_add_brazier(gp, Vector3(3.8, 0.0, -6.5))

	_add_floating_sign(gp, "PUESTO DE LA GUARDIA", Vector3(0.0, 10.4, -4.8), Color(0.76, 0.88, 1.0), 42)

	var gp_interact: Node3D = _create_interactable(
		"GuardPostInteractable",
		Vector3(0.0, 0.0, -6.5),
		"Consultar parte de la Guardia",
		2.6,
		2.6
	)
	gp.add_child(gp_interact)
	gp_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("puesto_guardia", player)
	)

	district_landmarks.append({
		"id": "puesto_guardia",
		"name": "Puesto de la Guardia",
		"pos": pos,
		"category": "guard",
	})


# ------------------------------------------------------------------------------
# TIENDA DE POCIONES (Northeast Inner — Purple/Teal Awning + Alchemy Vapor)
# ------------------------------------------------------------------------------
func _build_potion_shop(parent: Node3D, pos: Vector3) -> void:
	var shop: Node3D = Node3D.new()
	shop.name = "TiendaDePociones"
	shop.position = pos
	shop.rotation.y = deg_to_rad(156.0) # Faces Southwest toward Plaza del Núcleo!
	parent.add_child(shop)

	var wall_mat: StandardMaterial3D = _get_mat("alch_wall", TEX_TIMBER_WALL, Color(0.90, 0.94, 0.92), 0.88)
	var stone_mat: StandardMaterial3D = _get_mat("alch_stone", TEX_STONE_WALL, Color(0.68, 0.72, 0.76), 0.88)
	var roof_mat: StandardMaterial3D = _get_mat("alch_teal_roof", TEX_ROOF_SLATE, Color(0.24, 0.72, 0.68), 0.80)
	var wood_mat: StandardMaterial3D = _get_mat("alch_wood", TEX_WOOD_PLANK, Color(0.52, 0.38, 0.48), 0.88)
	var em_glow: StandardMaterial3D = _get_emissive_mat("alch_emerald", Color(0.22, 0.98, 0.62), 3.0)
	var vio_glow: StandardMaterial3D = _get_emissive_mat("alch_violet", Color(0.76, 0.36, 1.0), 3.0)

	_build_architectural_building(shop, {
		"size": Vector3(11.4, 5.4, 8.8),
		"roof_h": 3.2,
		"roof_style": "gable",
		"wall_mat": wall_mat,
		"foundation_mat": stone_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": em_glow,
		"front_dir": -1.0,
		"has_chimney": true,
		"chimney_smoke": false,
	})

	# Purple & teal striped shop awning over the front display shelf
	var p_mat: StandardMaterial3D = _get_solid_color_mat("alch_awn_purple", Color(0.46, 0.20, 0.66), 0.88)
	var t_mat: StandardMaterial3D = _get_solid_color_mat("alch_awn_teal", Color(0.16, 0.62, 0.60), 0.88)
	for i in range(6):
		var ax: float = lerpf(-3.2, 3.2, float(i) / 5.0)
		var strip_m: BoxMesh = BoxMesh.new()
		strip_m.size = Vector3(1.25, 0.14, 2.4)
		var strip: MeshInstance3D = MeshInstance3D.new()
		strip.mesh = strip_m
		strip.material_override = p_mat if i % 2 == 0 else t_mat
		strip.position = Vector3(ax, 3.15, -5.55)
		strip.rotation.x = deg_to_rad(-14.0)
		shop.add_child(strip)

	# Glowing emerald & violet alchemy bottle display rack + bubbling cauldron
	var table_m: BoxMesh = BoxMesh.new()
	table_m.size = Vector3(3.6, 0.95, 1.1)
	var table: MeshInstance3D = MeshInstance3D.new()
	table.mesh = table_m
	table.material_override = wood_mat
	table.position = Vector3(-2.6, 0.475, -5.45)
	shop.add_child(table)

	for b_idx in range(5):
		var bx: float = lerpf(-3.9, -1.3, float(b_idx) / 4.0)
		var bottle_m: CylinderMesh = CylinderMesh.new()
		bottle_m.top_radius = 0.11
		bottle_m.bottom_radius = 0.19
		bottle_m.height = 0.46
		bottle_m.radial_segments = 8
		var bottle: MeshInstance3D = MeshInstance3D.new()
		bottle.mesh = bottle_m
		bottle.material_override = em_glow if b_idx % 2 == 0 else vio_glow
		bottle.position = Vector3(bx, 1.18, -5.45)
		shop.add_child(bottle)

	# Iron bubbling cauldron with rising violet-emerald alchemy smoke GPUParticles3D
	var iron_mat: StandardMaterial3D = _get_solid_color_mat("cauldron_iron", Color(0.18, 0.19, 0.22), 0.55, 0.45)
	var caul_m: CylinderMesh = CylinderMesh.new()
	caul_m.top_radius = 0.62
	caul_m.bottom_radius = 0.48
	caul_m.height = 0.85
	caul_m.radial_segments = 10
	var caul: MeshInstance3D = MeshInstance3D.new()
	caul.mesh = caul_m
	caul.material_override = iron_mat
	caul.position = Vector3(3.1, 0.425, -5.55)
	shop.add_child(caul)

	var brew_m: CylinderMesh = CylinderMesh.new()
	brew_m.top_radius = 0.54
	brew_m.bottom_radius = 0.54
	brew_m.height = 0.10
	brew_m.radial_segments = 10
	var brew: MeshInstance3D = MeshInstance3D.new()
	brew.mesh = brew_m
	brew.material_override = em_glow
	brew.position = Vector3(3.1, 0.82, -5.55)
	shop.add_child(brew)

	var alch_smoke: GPUParticles3D = _make_rising_particles(
		"AlchemyBubbleSmoke",
		Vector3(3.1, 0.95, -5.55),
		18,
		2.6,
		0.45,
		0.75,
		Color(0.32, 0.96, 0.68, 0.80),
		Color(0.76, 0.38, 1.0, 0.0),
		0.32
	)
	shop.add_child(alch_smoke)

	_alchemy_light = OmniLight3D.new()
	_alchemy_light.position = Vector3(0.6, 2.6, -6.0)
	_alchemy_light.light_color = Color(0.45, 0.96, 0.78)
	_alchemy_light.light_energy = 2.2
	_alchemy_light.omni_range = 14.0
	_alchemy_light.shadow_enabled = false
	_alchemy_light.distance_fade_enabled = true
	_alchemy_light.distance_fade_begin = 50.0
	_alchemy_light.distance_fade_length = 20.0
	shop.add_child(_alchemy_light)

	_add_floating_sign(shop, "TIENDA DE POCIONES", Vector3(0.0, 9.6, -4.6), Color(0.58, 1.0, 0.78), 42)

	var shop_interact: Node3D = _create_interactable(
		"PotionShopInteractable",
		Vector3(0.0, 0.0, -6.2),
		"Examinar frascos de alquimia",
		2.6,
		2.5
	)
	shop.add_child(shop_interact)
	shop_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("tienda_pociones", player)
	)

	district_landmarks.append({
		"id": "tienda_pociones",
		"name": "Tienda de Pociones",
		"pos": pos,
		"category": "alchemy",
	})


# ------------------------------------------------------------------------------
# FORJA & CREACIÓN DE ARMAS (East Inner — Glowing Furnace, Anvil, Chimney Smoke)
# ------------------------------------------------------------------------------
func _build_blacksmith_forge(parent: Node3D, pos: Vector3) -> void:
	var forge: Node3D = Node3D.new()
	forge.name = "ForjaYCreacionDeArmas"
	forge.position = pos
	forge.rotation.y = deg_to_rad(112.0) # Front forge bay faces West-Southwest toward Plaza & Avenida Este!
	parent.add_child(forge)

	var stone_mat: StandardMaterial3D = _get_mat("forge_stone", TEX_STONE_WALL, Color(0.56, 0.54, 0.54), 0.92)
	var dark_stone: StandardMaterial3D = _get_mat("forge_dark", TEX_STONE_WALL, Color(0.40, 0.40, 0.42), 0.92)
	var roof_mat: StandardMaterial3D = _get_mat("forge_roof", TEX_ROOF_SLATE, Color(0.32, 0.33, 0.38), 0.86)
	var wood_mat: StandardMaterial3D = _get_mat("forge_wood", TEX_WOOD_PLANK, Color(0.56, 0.40, 0.28), 0.90)
	var fire_glow: StandardMaterial3D = _get_emissive_mat("forge_ember_glow", Color(1.0, 0.42, 0.10), 4.2)
	var iron_mat: StandardMaterial3D = _get_solid_color_mat("forge_iron", Color(0.22, 0.23, 0.26), 0.42, 0.65)

	_build_architectural_building(forge, {
		"size": Vector3(11.8, 5.2, 9.2),
		"roof_h": 3.0,
		"roof_style": "gable",
		"wall_mat": stone_mat,
		"foundation_mat": dark_stone,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": fire_glow,
		"front_dir": -1.0,
		"has_chimney": true,
		"chimney_smoke": true,
		"smoke_color": Color(0.32, 0.29, 0.27, 0.72),
	})

	# Open covered forge bay with blazing orange furnace hearth
	var hearth_m: BoxMesh = BoxMesh.new()
	hearth_m.size = Vector3(2.8, 2.3, 1.8)
	var hearth: MeshInstance3D = MeshInstance3D.new()
	hearth.mesh = hearth_m
	hearth.material_override = dark_stone
	hearth.position = Vector3(-2.8, 1.15, -5.55)
	forge.add_child(hearth)

	var coals_m: BoxMesh = BoxMesh.new()
	coals_m.size = Vector3(1.8, 0.95, 0.85)
	var coals: MeshInstance3D = MeshInstance3D.new()
	coals.mesh = coals_m
	coals.material_override = fire_glow
	coals.position = Vector3(-2.8, 1.25, -6.15)
	forge.add_child(coals)

	# Heavy iron anvil + wooden block + water quench barrel
	var stump_m: CylinderMesh = CylinderMesh.new()
	stump_m.top_radius = 0.45
	stump_m.bottom_radius = 0.50
	stump_m.height = 0.62
	stump_m.radial_segments = 8
	var stump: MeshInstance3D = MeshInstance3D.new()
	stump.mesh = stump_m
	stump.material_override = wood_mat
	stump.position = Vector3(1.8, 0.31, -6.3)
	forge.add_child(stump)

	var anvil_m: BoxMesh = BoxMesh.new()
	anvil_m.size = Vector3(1.15, 0.42, 0.48)
	var anvil: MeshInstance3D = MeshInstance3D.new()
	anvil.mesh = anvil_m
	anvil.material_override = iron_mat
	anvil.position = Vector3(1.8, 0.82, -6.3)
	forge.add_child(anvil)

	var barrel_m: CylinderMesh = CylinderMesh.new()
	barrel_m.top_radius = 0.42
	barrel_m.bottom_radius = 0.44
	barrel_m.height = 0.95
	barrel_m.radial_segments = 8
	var barrel: MeshInstance3D = MeshInstance3D.new()
	barrel.mesh = barrel_m
	barrel.material_override = wood_mat
	barrel.position = Vector3(3.4, 0.475, -6.1)
	forge.add_child(barrel)

	# Blazing furnace OmniLight3D (animated flicker in _process!)
	_forge_fire_light = OmniLight3D.new()
	_forge_fire_light.name = "ForgeFurnaceLight"
	_forge_fire_light.position = Vector3(-2.4, 2.2, -7.2)
	_forge_fire_light.light_color = Color(1.0, 0.48, 0.14)
	_forge_fire_light.light_energy = 3.8
	_forge_fire_light.omni_range = 17.5
	_forge_fire_light.shadow_enabled = false
	_forge_fire_light.distance_fade_enabled = true
	_forge_fire_light.distance_fade_begin = 55.0
	_forge_fire_light.distance_fade_length = 22.0
	forge.add_child(_forge_fire_light)

	_add_floating_sign(forge, "FORJA & CREACIÓN DE ARMAS", Vector3(0.0, 9.6, -4.8), Color(1.0, 0.68, 0.36), 42)

	var forge_interact: Node3D = _create_interactable(
		"ForgeInteractable",
		Vector3(0.8, 0.0, -6.8),
		"Examinar la Forja",
		2.8,
		2.5
	)
	forge.add_child(forge_interact)
	forge_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("forja_armas", player)
	)

	district_landmarks.append({
		"id": "forja_armas",
		"name": "Forja & Creación de Armas",
		"pos": pos,
		"category": "forge",
	})


# ------------------------------------------------------------------------------
# TALLER DE MEJORAS (East-Southeast Inner — Arcane Crystals & Enchanting Table)
# ------------------------------------------------------------------------------
func _build_upgrade_workshop(parent: Node3D, pos: Vector3) -> void:
	var ws: Node3D = Node3D.new()
	ws.name = "TallerDeMejoras"
	ws.position = pos
	ws.rotation.y = deg_to_rad(68.0) # Faces West-Northwest toward Plaza del Núcleo!
	parent.add_child(ws)

	var stone_mat: StandardMaterial3D = _get_mat("upg_stone", TEX_STONE_WALL, Color(0.76, 0.74, 0.86), 0.86)
	var dark_mat: StandardMaterial3D = _get_mat("upg_dark", TEX_STONE_WALL, Color(0.50, 0.48, 0.62), 0.88)
	var roof_mat: StandardMaterial3D = _get_mat("upg_roof", TEX_ROOF_SLATE, Color(0.46, 0.36, 0.72), 0.78)
	var wood_mat: StandardMaterial3D = _get_mat("upg_wood", TEX_WOOD_PLANK, Color(0.48, 0.40, 0.56), 0.88)
	var cyan_mat: StandardMaterial3D = _get_emissive_mat("upg_cyan", Color(0.28, 0.92, 1.0), 3.4)
	var violet_mat: StandardMaterial3D = _get_emissive_mat("upg_violet", Color(0.72, 0.38, 1.0), 3.4)

	_build_architectural_building(ws, {
		"size": Vector3(11.2, 5.4, 8.6),
		"roof_h": 3.1,
		"roof_style": "hip",
		"wall_mat": stone_mat,
		"foundation_mat": dark_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": violet_mat,
		"front_dir": -1.0,
		"has_chimney": false,
	})

	# Outdoor Runic Enchanting Table with floating rotating cyan-violet crystals
	var ped_m: CylinderMesh = CylinderMesh.new()
	ped_m.top_radius = 1.05
	ped_m.bottom_radius = 1.25
	ped_m.height = 1.15
	ped_m.radial_segments = 8
	var ped: MeshInstance3D = MeshInstance3D.new()
	ped.mesh = ped_m
	ped.material_override = dark_mat
	ped.position = Vector3(0.0, 0.575, -6.4)
	ws.add_child(ped)

	_enchant_crystal_pivot = Node3D.new()
	_enchant_crystal_pivot.name = "EnchantingCrystalCluster"
	_enchant_crystal_pivot.position = Vector3(0.0, 2.05, -6.4)
	ws.add_child(_enchant_crystal_pivot)

	var main_c: MeshInstance3D = MeshInstance3D.new()
	main_c.mesh = _build_octahedron_mesh(0.32, 0.65)
	main_c.material_override = cyan_mat
	_enchant_crystal_pivot.add_child(main_c)

	for ci in range(3):
		var ca: float = float(ci) * (TAU / 3.0)
		var sub_c: MeshInstance3D = MeshInstance3D.new()
		sub_c.mesh = _build_octahedron_mesh(0.16, 0.34)
		sub_c.material_override = violet_mat
		sub_c.position = Vector3(cos(ca) * 0.58, -0.15, sin(ca) * 0.58)
		_enchant_crystal_pivot.add_child(sub_c)

	var upg_particles: GPUParticles3D = _make_rising_particles(
		"EnchantRuneMotes",
		Vector3(0.0, 1.3, -6.4),
		16,
		2.4,
		0.75,
		0.65,
		Color(0.34, 0.94, 1.0, 0.90),
		Color(0.76, 0.36, 1.0, 0.0),
		0.20
	)
	ws.add_child(upg_particles)

	var upg_light: OmniLight3D = OmniLight3D.new()
	upg_light.position = Vector3(0.0, 2.5, -6.6)
	upg_light.light_color = Color(0.56, 0.62, 1.0)
	upg_light.light_energy = 2.8
	upg_light.omni_range = 15.0
	upg_light.shadow_enabled = false
	upg_light.distance_fade_enabled = true
	upg_light.distance_fade_begin = 50.0
	upg_light.distance_fade_length = 20.0
	ws.add_child(upg_light)

	_add_floating_sign(ws, "TALLER DE MEJORAS", Vector3(0.0, 9.6, -4.6), Color(0.76, 0.72, 1.0), 42)

	var upg_interact: Node3D = _create_interactable(
		"UpgradeWorkshopInteractable",
		Vector3(0.0, 0.0, -6.5),
		"Examinar mesa de resonancia",
		2.6,
		2.7
	)
	ws.add_child(upg_interact)
	upg_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("taller_mejoras", player)
	)

	district_landmarks.append({
		"id": "taller_mejoras",
		"name": "Taller de Mejoras",
		"pos": pos,
		"category": "upgrade",
	})


# ------------------------------------------------------------------------------
# ARMERÍA CENTRAL (Southeast Inner — Shields, Banners, Armor Racks, Low Profile)
# ------------------------------------------------------------------------------
func _build_central_armory(parent: Node3D, pos: Vector3) -> void:
	var arm: Node3D = Node3D.new()
	arm.name = "ArmeriaCentral"
	arm.position = pos
	arm.rotation.y = deg_to_rad(22.0) # Faces North-Northwest toward Plaza del Núcleo!
	parent.add_child(arm)

	var stone_mat: StandardMaterial3D = _get_mat("armory_stone", TEX_STONE_WALL, Color(0.74, 0.72, 0.70), 0.90)
	var dark_mat: StandardMaterial3D = _get_mat("armory_dark", TEX_STONE_WALL, Color(0.50, 0.48, 0.48), 0.90)
	var roof_mat: StandardMaterial3D = _get_mat("armory_roof", TEX_ROOF_SLATE, Color(0.42, 0.42, 0.48), 0.84)
	var wood_mat: StandardMaterial3D = _get_mat("armory_wood", TEX_WOOD_PLANK, Color(0.62, 0.44, 0.30), 0.88)
	var glow_mat: StandardMaterial3D = _get_emissive_mat("armory_amber", Color(1.0, 0.74, 0.34), 2.0)
	var crimson_mat: StandardMaterial3D = _get_solid_color_mat("armory_crimson", Color(0.66, 0.16, 0.18), 0.85)
	var steel_mat: StandardMaterial3D = _get_solid_color_mat("armory_steel", Color(0.72, 0.76, 0.82), 0.32, 0.72)

	# Kept moderate height (4.8 m walls) for clean -35° southern camera sightlines!
	_build_architectural_building(arm, {
		"size": Vector3(11.4, 4.8, 8.4),
		"roof_h": 2.7,
		"roof_style": "gable",
		"wall_mat": stone_mat,
		"foundation_mat": dark_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": glow_mat,
		"front_dir": -1.0,
		"has_chimney": false,
	})

	# Heraldic shields mounted on front facade + crimson-steel banners
	for sx in [-3.4, 3.4]:
		var sh_m: CylinderMesh = CylinderMesh.new()
		sh_m.top_radius = 0.65
		sh_m.bottom_radius = 0.55
		sh_m.height = 0.18
		sh_m.radial_segments = 8
		var sh: MeshInstance3D = MeshInstance3D.new()
		sh.mesh = sh_m
		sh.material_override = steel_mat
		sh.rotation.x = PI * 0.5
		sh.position = Vector3(float(sx), 3.1, -4.38)
		arm.add_child(sh)

		var ban_m: BoxMesh = BoxMesh.new()
		ban_m.size = Vector3(0.95, 2.6, 0.12)
		var ban: MeshInstance3D = MeshInstance3D.new()
		ban.mesh = ban_m
		ban.material_override = crimson_mat
		ban.position = Vector3(float(sx) * 0.62, 3.0, -4.35)
		arm.add_child(ban)

	# Outdoor wooden armor & weapon rack + warm brazier
	var rack_m: BoxMesh = BoxMesh.new()
	rack_m.size = Vector3(2.8, 1.85, 0.65)
	var rack: MeshInstance3D = MeshInstance3D.new()
	rack.mesh = rack_m
	rack.material_override = wood_mat
	rack.position = Vector3(-2.6, 0.925, -5.8)
	arm.add_child(rack)

	for rx in [-3.3, -2.6, -1.9]:
		var armor_m: BoxMesh = BoxMesh.new()
		armor_m.size = Vector3(0.45, 0.78, 0.35)
		var armor: MeshInstance3D = MeshInstance3D.new()
		armor.mesh = armor_m
		armor.material_override = steel_mat
		armor.position = Vector3(float(rx), 1.35, -5.8)
		arm.add_child(armor)

	_add_brazier(arm, Vector3(3.1, 0.0, -5.8))

	_add_floating_sign(arm, "ARMERÍA CENTRAL", Vector3(0.0, 8.6, -4.4), Color(0.96, 0.86, 0.72), 42)

	var arm_interact: Node3D = _create_interactable(
		"ArmoryInteractable",
		Vector3(0.0, 0.0, -6.0),
		"Examinar la Armería",
		2.6,
		2.5
	)
	arm.add_child(arm_interact)
	arm_interact.connect("interacted", func(player: Node) -> void:
		landmark_interacted.emit("armeria_central", player)
	)

	district_landmarks.append({
		"id": "armeria_central",
		"name": "Armería Central",
		"pos": pos,
		"category": "armory",
	})


# ------------------------------------------------------------------------------
# JARDINES Y PLAZAS VERDES (Fountains, Blossom Trees, Benches, Flowerbeds!)
# ------------------------------------------------------------------------------
func _build_garden_plaza(
	parent: Node3D,
	garden_name: String,
	pos: Vector3,
	lawn_size: Vector2,
	has_fountain: bool,
	tree_style: String,
	sign_label: String
) -> void:
	var g: Node3D = Node3D.new()
	g.name = garden_name
	g.position = pos
	parent.add_child(g)

	_garden_rects.append({"center": Vector2(pos.x, pos.z), "radius": maxf(lawn_size.x, lawn_size.y) * 0.52})

	var curb_mat: StandardMaterial3D = _get_mat("garden_curb", TEX_STONE_WALL, Color(0.86, 0.84, 0.80), 0.88)
	var grass_mat: StandardMaterial3D = _get_mat("garden_flower_grass", TEX_GRASS_FLOWER, Color(0.98, 1.02, 0.94), 0.94)
	var wood_mat: StandardMaterial3D = _get_mat("bench_wood", TEX_WOOD_PLANK, Color(0.76, 0.56, 0.38), 0.88)

	# Low decorative carved stone planter curb framing the lush flower lawn
	var border_m: BoxMesh = BoxMesh.new()
	border_m.size = Vector3(lawn_size.x + 0.9, 0.14, lawn_size.y + 0.9)
	var border: MeshInstance3D = MeshInstance3D.new()
	border.mesh = border_m
	border.material_override = curb_mat
	border.position = Vector3(0.0, 0.04, 0.0)
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(border)

	var lawn_m: BoxMesh = BoxMesh.new()
	lawn_m.size = Vector3(lawn_size.x, 0.06, lawn_size.y)
	var lawn: MeshInstance3D = MeshInstance3D.new()
	lawn.mesh = lawn_m
	lawn.material_override = grass_mat
	lawn.position = Vector3(0.0, 0.095, 0.0)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(lawn)

	# Central tiered stone fountain with animated pixel-art water shader
	if has_fountain:
		_add_stone_fountain(g, Vector3.ZERO)

	# 4 corner pixel-art blossom/oak trees (with compact trunk colliders)
	var hx: float = lawn_size.x * 0.37
	var hz: float = lawn_size.y * 0.37
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_pixel_tree(g, Vector3(sx * hx, 0.12, sz * hz), tree_style)

	# Wooden garden benches along the N/S garden edges
	for bz in [-hz * 0.85, hz * 0.85]:
		_add_garden_bench(g, Vector3(0.0, 0.12, bz), wood_mat, 0.0)

	# Lush mossy flower-rockery accents (SA-11 prop_rocks.png at exact 20.0 texels/m)
	_add_pixel_rockery(g, Vector3(-hx * 0.56, 0.12, hz * 0.68))
	_add_pixel_rockery(g, Vector3(hx * 0.56, 0.12, -hz * 0.68))

	# Crystal garden lanterns (1 cyan, 1 warm amber)
	_add_street_lantern(g, Vector3(-hx * 0.95, 0.12, 0.0), true)
	_add_street_lantern(g, Vector3(hx * 0.95, 0.12, 0.0), false)

	if not sign_label.is_empty():
		_add_floating_sign(g, sign_label.to_upper(), Vector3(0.0, 5.2, 0.0), Color(0.76, 1.0, 0.82), 34)


func _add_stone_fountain(parent: Node3D, pos: Vector3) -> void:
	var f: Node3D = Node3D.new()
	f.name = "StoneFountain"
	f.position = pos
	parent.add_child(f)

	var stone_mat: StandardMaterial3D = _get_mat("fountain_stone", TEX_STONE_WALL, Color(0.90, 0.90, 0.88), 0.82)

	# Outer octagonal basin wall
	var basin_m: CylinderMesh = CylinderMesh.new()
	basin_m.top_radius = 2.65
	basin_m.bottom_radius = 2.85
	basin_m.height = 0.72
	basin_m.radial_segments = 8
	var basin: MeshInstance3D = MeshInstance3D.new()
	basin.mesh = basin_m
	basin.material_override = stone_mat
	basin.position = Vector3(0.0, 0.36, 0.0)
	f.add_child(basin)

	# Animated shimmering pixel-art water disc
	var water_m: CylinderMesh = CylinderMesh.new()
	water_m.top_radius = 2.32
	water_m.bottom_radius = 2.32
	water_m.height = 0.08
	water_m.radial_segments = 16
	var water: MeshInstance3D = MeshInstance3D.new()
	water.mesh = water_m
	water.material_override = _create_fountain_water_material()
	water.position = Vector3(0.0, 0.70, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(water)

	# Center sculpted stone spout pillar + upper water bowl
	var col_m: CylinderMesh = CylinderMesh.new()
	col_m.top_radius = 0.42
	col_m.bottom_radius = 0.56
	col_m.height = 2.05
	col_m.radial_segments = 8
	var col_inst: MeshInstance3D = MeshInstance3D.new()
	col_inst.mesh = col_m
	col_inst.material_override = stone_mat
	col_inst.position = Vector3(0.0, 1.32, 0.0)
	f.add_child(col_inst)

	var bowl_m: CylinderMesh = CylinderMesh.new()
	bowl_m.top_radius = 1.05
	bowl_m.bottom_radius = 0.48
	bowl_m.height = 0.38
	bowl_m.radial_segments = 8
	var bowl: MeshInstance3D = MeshInstance3D.new()
	bowl.mesh = bowl_m
	bowl.material_override = stone_mat
	bowl.position = Vector3(0.0, 2.25, 0.0)
	f.add_child(bowl)

	# Sparkling cyan-white water spray particles
	var spray: GPUParticles3D = _make_rising_particles(
		"FountainSpray",
		Vector3(0.0, 2.45, 0.0),
		12,
		1.15,
		0.32,
		0.40,
		Color(0.75, 0.96, 1.0, 0.85),
		Color(0.45, 0.88, 1.0, 0.0),
		0.14
	)
	f.add_child(spray)

	# Solid basin collider
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 2.75
	cyl.height = 1.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.8, 0.0)
	sb.add_child(cs)
	f.add_child(sb)


# ------------------------------------------------------------------------------
# VARIED RESIDENTIAL HOUSES (Alternating Terracotta, Slate & Ochre Roofs!)
# ------------------------------------------------------------------------------
func _build_residential_house(
	parent: Node3D,
	house_name: String,
	pos: Vector3,
	size: Vector3,
	roof_h: float,
	palette: String,
	yaw_deg: float,
	has_chimney: bool
) -> void:
	var h: Node3D = Node3D.new()
	h.name = house_name
	h.position = pos
	h.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(h)

	var wall_mat: StandardMaterial3D
	var roof_mat: StandardMaterial3D
	match palette:
		"slate":
			wall_mat = _get_mat("res_wall_cool", TEX_TIMBER_WALL, Color(0.92, 0.94, 0.96), 0.88)
			roof_mat = _get_mat("res_roof_slate", TEX_ROOF_SLATE, Color(0.48, 0.58, 0.76), 0.82)
		"warm_ochre":
			wall_mat = _get_mat("res_wall_ochre", TEX_TIMBER_WALL, Color(1.0, 0.94, 0.82), 0.88)
			roof_mat = _get_mat("res_roof_ochre", TEX_ROOF_TERRACOTTA, Color(0.96, 0.72, 0.50), 0.84)
		_:
			wall_mat = _get_mat("res_wall_cream", TEX_TIMBER_WALL, Color(0.98, 0.95, 0.88), 0.88)
			roof_mat = _get_mat("res_roof_terra", TEX_ROOF_TERRACOTTA, Color(1.0, 0.86, 0.76), 0.84)

	var stone_mat: StandardMaterial3D = _get_mat("res_found", TEX_STONE_WALL, Color(0.76, 0.74, 0.72), 0.90)
	var wood_mat: StandardMaterial3D = _get_mat("res_wood", TEX_WOOD_PLANK, Color(0.62, 0.46, 0.32), 0.88)
	var win_mat: StandardMaterial3D = _get_emissive_mat("res_win_glow", Color(1.0, 0.82, 0.46), 1.8)

	_build_architectural_building(h, {
		"size": size,
		"roof_h": roof_h,
		"roof_style": "gable" if palette != "slate" else "hip",
		"wall_mat": wall_mat,
		"foundation_mat": stone_mat,
		"roof_mat": roof_mat,
		"trim_mat": wood_mat,
		"window_mat": win_mat,
		"front_dir": -1.0,
		"has_chimney": has_chimney,
		"chimney_smoke": false,
	})


# ==============================================================================
# BOULEVARD CRYSTAL LANTERNS & BANNERS
# ==============================================================================
func _build_boulevard_lanterns_and_banners() -> void:
	var deco: Node3D = Node3D.new()
	deco.name = "BoulevardLanterns"
	add_child(deco)

	# Cardinal boulevard lamps flanking the 14 m wide roads (at ±7.4 m, zero road blockage!)
	var dists: Array[float] = [42.0, 58.0, 78.0, 94.0]
	for idx in range(dists.size()):
		var d: float = dists[idx]
		var is_cyan: bool = (idx % 2 == 0)
		for side in [-7.5, 7.5]:
			_add_street_lantern(deco, Vector3(side, 0.0, d), is_cyan)
			_add_street_lantern(deco, Vector3(side, 0.0, -d), is_cyan)
			_add_street_lantern(deco, Vector3(d, 0.0, side), is_cyan)
			_add_street_lantern(deco, Vector3(-d, 0.0, side), is_cyan)

	# Plaza del Núcleo perimeter crystal lanterns (8 symmetric points at r = 32.5 m)
	for i in range(8):
		var a: float = deg_to_rad(float(i) * 45.0 + 22.5)
		_add_street_lantern(deco, Vector3(cos(a) * 32.5, 0.0, sin(a) * 32.5), true)


func _add_street_lantern(parent: Node3D, pos: Vector3, cyan: bool) -> void:
	var l: Node3D = Node3D.new()
	l.position = pos
	parent.add_child(l)

	var iron_mat: StandardMaterial3D = _get_solid_color_mat("lamp_iron", Color(0.20, 0.22, 0.26), 0.55, 0.45)
	var stone_mat: StandardMaterial3D = _get_mat("lamp_base", TEX_STONE_WALL, Color(0.76, 0.76, 0.78), 0.88)
	var glow_mat: StandardMaterial3D = _get_emissive_mat(
		"lamp_cyan" if cyan else "lamp_amber",
		Color(0.32, 0.92, 1.0) if cyan else Color(1.0, 0.76, 0.34),
		3.2
	)

	var base_m: CylinderMesh = CylinderMesh.new()
	base_m.top_radius = 0.28
	base_m.bottom_radius = 0.36
	base_m.height = 0.55
	base_m.radial_segments = 6
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = base_m
	base.material_override = stone_mat
	base.position = Vector3(0.0, 0.275, 0.0)
	l.add_child(base)

	var pole_m: CylinderMesh = CylinderMesh.new()
	pole_m.top_radius = 0.09
	pole_m.bottom_radius = 0.12
	pole_m.height = 3.4
	pole_m.radial_segments = 6
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.mesh = pole_m
	pole.material_override = iron_mat
	pole.position = Vector3(0.0, 2.2, 0.0)
	l.add_child(pole)

	var head_m: BoxMesh = BoxMesh.new()
	head_m.size = Vector3(0.42, 0.56, 0.42)
	var head: MeshInstance3D = MeshInstance3D.new()
	head.mesh = head_m
	head.material_override = glow_mat
	head.position = Vector3(0.0, 4.05, 0.0)
	l.add_child(head)

	var cap_m: CylinderMesh = CylinderMesh.new()
	cap_m.top_radius = 0.06
	cap_m.bottom_radius = 0.38
	cap_m.height = 0.28
	cap_m.radial_segments = 4
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.mesh = cap_m
	cap.material_override = iron_mat
	cap.rotation_degrees.y = 45.0
	cap.position = Vector3(0.0, 4.46, 0.0)
	l.add_child(cap)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.34
	cyl.height = 3.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.8, 0.0)
	sb.add_child(cs)
	l.add_child(sb)


# ==============================================================================
# REUSABLE ARCHITECTURAL BUILDING & PROP CONSTRUCTORS
# ==============================================================================
func _build_architectural_building(parent: Node3D, cfg: Dictionary) -> void:
	var size: Vector3 = cfg["size"] as Vector3
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	var roof_h: float = float(cfg.get("roof_h", 2.8))
	var roof_style: String = str(cfg.get("roof_style", "gable"))
	var wall_mat: StandardMaterial3D = cfg["wall_mat"] as StandardMaterial3D
	var found_mat: StandardMaterial3D = cfg["foundation_mat"] as StandardMaterial3D
	var roof_mat: StandardMaterial3D = cfg["roof_mat"] as StandardMaterial3D
	var trim_mat: StandardMaterial3D = cfg["trim_mat"] as StandardMaterial3D
	var win_mat: StandardMaterial3D = cfg["window_mat"] as StandardMaterial3D
	var front_dir: float = float(cfg.get("front_dir", -1.0))

	# 1. Dressed stone foundation plinth
	var f_mesh: BoxMesh = BoxMesh.new()
	f_mesh.size = Vector3(w + 0.45, 0.72, d + 0.45)
	var found: MeshInstance3D = MeshInstance3D.new()
	found.mesh = f_mesh
	found.material_override = found_mat
	found.position = Vector3(0.0, 0.36, 0.0)
	parent.add_child(found)

	# 2. Main masonry/timber wall volume
	var body_h: float = maxf(h - 0.65, 2.5)
	var body_m: BoxMesh = BoxMesh.new()
	body_m.size = Vector3(w, body_h, d)
	var body_inst: MeshInstance3D = MeshInstance3D.new()
	body_inst.mesh = body_m
	body_inst.material_override = wall_mat
	body_inst.position = Vector3(0.0, 0.65 + body_h * 0.5, 0.0)
	parent.add_child(body_inst)

	# 3. Vertical corner pilasters & eaves cornice band
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pil_m: BoxMesh = BoxMesh.new()
			pil_m.size = Vector3(0.36, body_h + 0.1, 0.36)
			var pil: MeshInstance3D = MeshInstance3D.new()
			pil.mesh = pil_m
			pil.material_override = trim_mat
			pil.position = Vector3(sx * (w * 0.5 - 0.04), 0.65 + body_h * 0.5, sz * (d * 0.5 - 0.04))
			parent.add_child(pil)

	var eaves_m: BoxMesh = BoxMesh.new()
	eaves_m.size = Vector3(w + 0.35, 0.28, d + 0.35)
	var eaves: MeshInstance3D = MeshInstance3D.new()
	eaves.mesh = eaves_m
	eaves.material_override = trim_mat
	eaves.position = Vector3(0.0, h - 0.04, 0.0)
	parent.add_child(eaves)

	# 4. True Pitched Gable or Hipped Roof
	var roof_inst: MeshInstance3D = MeshInstance3D.new()
	if roof_style == "hip":
		roof_inst.mesh = _build_hip_roof_mesh(w, d, roof_h, 0.52)
	else:
		roof_inst.mesh = _build_gable_roof_mesh(w, d, roof_h, 0.52)
		# Add gable wall infill triangles on left/right ends
		var gable_end: MeshInstance3D = MeshInstance3D.new()
		gable_end.mesh = _build_gable_end_walls_mesh(w, d, roof_h)
		gable_end.material_override = wall_mat
		gable_end.position = Vector3(0.0, h, 0.0)
		parent.add_child(gable_end)
	roof_inst.material_override = roof_mat
	roof_inst.position = Vector3(0.0, h, 0.0)
	parent.add_child(roof_inst)

	# 5. Recessed Front Doorway with stone threshold
	var fz: float = front_dir * (d * 0.5 + 0.04)
	var door_frame_m: BoxMesh = BoxMesh.new()
	door_frame_m.size = Vector3(2.35, 2.95, 0.28)
	var door_frame: MeshInstance3D = MeshInstance3D.new()
	door_frame.mesh = door_frame_m
	door_frame.material_override = found_mat
	door_frame.position = Vector3(0.0, 1.52, fz)
	parent.add_child(door_frame)

	var door_leaf_m: BoxMesh = BoxMesh.new()
	door_leaf_m.size = Vector3(1.85, 2.65, 0.34)
	var door_leaf: MeshInstance3D = MeshInstance3D.new()
	door_leaf.mesh = door_leaf_m
	door_leaf.material_override = trim_mat
	door_leaf.position = Vector3(0.0, 1.42, fz)
	parent.add_child(door_leaf)

	# 6. Glowing Front & Side Windows with dark timber shutters/frames
	var win_y: float = minf(h * 0.62, 3.6)
	var front_offsets: Array[float] = [-w * 0.32, w * 0.32]
	if w >= 14.0:
		front_offsets = [-w * 0.36, -w * 0.18, w * 0.18, w * 0.36]
	for wx in front_offsets:
		_add_window(parent, Vector3(wx, win_y, front_dir * (d * 0.5 + 0.05)), Vector2(1.15, 1.45), 0.0, trim_mat, win_mat)
		_add_window(parent, Vector3(wx, win_y, -front_dir * (d * 0.5 + 0.05)), Vector2(1.15, 1.45), 0.0, trim_mat, win_mat)
	for sx in [-1.0, 1.0]:
		_add_window(parent, Vector3(sx * (w * 0.5 + 0.05), win_y, 0.0), Vector2(1.15, 1.45), PI * 0.5, trim_mat, win_mat)

	# 7. Optional Stone Chimney & Rising Pixel Smoke
	if bool(cfg.get("has_chimney", false)):
		var chim_h: float = roof_h + 2.4
		var chim_m: BoxMesh = BoxMesh.new()
		chim_m.size = Vector3(1.35, chim_h, 1.35)
		var chim: MeshInstance3D = MeshInstance3D.new()
		chim.mesh = chim_m
		chim.material_override = found_mat
		chim.position = Vector3(w * 0.30, h + chim_h * 0.5 - 0.5, d * 0.22)
		parent.add_child(chim)

		if bool(cfg.get("chimney_smoke", false)):
			var smoke_col: Color = cfg.get("smoke_color", Color(0.80, 0.78, 0.75, 0.65)) as Color
			var smoke: GPUParticles3D = _make_rising_particles(
				"ChimneySmoke",
				Vector3(w * 0.30, h + chim_h - 0.35, d * 0.22),
				16,
				3.4,
				0.35,
				1.05,
				smoke_col,
				Color(smoke_col.r, smoke_col.g, smoke_col.b, 0.0),
				0.65
			)
			parent.add_child(smoke)

	# 8. Solid Building StaticBody3D Collider
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "BuildingCollider"
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(w + 0.5, h + 1.0, d + 0.5)
	cs.shape = bx
	cs.position = Vector3(0.0, (h + 1.0) * 0.5, 0.0)
	sb.add_child(cs)
	parent.add_child(sb)


func _add_window(
	parent: Node3D,
	pos: Vector3,
	dims: Vector2,
	yaw: float,
	frame_mat: StandardMaterial3D,
	glass_mat: StandardMaterial3D
) -> void:
	var wnode: Node3D = Node3D.new()
	wnode.position = pos
	wnode.rotation.y = yaw
	parent.add_child(wnode)

	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(dims.x + 0.24, dims.y + 0.24, 0.14)
	var f_inst: MeshInstance3D = MeshInstance3D.new()
	f_inst.mesh = fm
	f_inst.material_override = frame_mat
	wnode.add_child(f_inst)

	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(dims.x, dims.y, 0.18)
	var g_inst: MeshInstance3D = MeshInstance3D.new()
	g_inst.mesh = gm
	g_inst.material_override = glass_mat
	wnode.add_child(g_inst)


func _add_tavern_table(parent: Node3D, pos: Vector3, wood_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var t: Node3D = Node3D.new()
	t.position = pos
	parent.add_child(t)

	var top_m: BoxMesh = BoxMesh.new()
	top_m.size = Vector3(2.4, 0.16, 1.15)
	var top: MeshInstance3D = MeshInstance3D.new()
	top.mesh = top_m
	top.material_override = wood_mat
	top.position = Vector3(0.0, 0.82, 0.0)
	t.add_child(top)

	for lx in [-0.95, 0.95]:
		var leg_m: BoxMesh = BoxMesh.new()
		leg_m.size = Vector3(0.18, 0.80, 0.95)
		var leg: MeshInstance3D = MeshInstance3D.new()
		leg.mesh = leg_m
		leg.material_override = wood_mat
		leg.position = Vector3(float(lx), 0.40, 0.0)
		t.add_child(leg)

	# Small warm lantern mug on the table
	var mug_m: CylinderMesh = CylinderMesh.new()
	mug_m.top_radius = 0.12
	mug_m.bottom_radius = 0.14
	mug_m.height = 0.26
	mug_m.radial_segments = 6
	var mug: MeshInstance3D = MeshInstance3D.new()
	mug.mesh = mug_m
	mug.material_override = glow_mat
	mug.position = Vector3(0.0, 1.03, 0.0)
	t.add_child(mug)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(2.5, 1.2, 1.4)
	cs.shape = bx
	cs.position = Vector3(0.0, 0.6, 0.0)
	sb.add_child(cs)
	t.add_child(sb)


func _add_garden_bench(parent: Node3D, pos: Vector3, wood_mat: StandardMaterial3D, yaw_deg: float) -> void:
	var b: Node3D = Node3D.new()
	b.position = pos
	b.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(b)

	var seat_m: BoxMesh = BoxMesh.new()
	seat_m.size = Vector3(2.4, 0.16, 0.62)
	var seat: MeshInstance3D = MeshInstance3D.new()
	seat.mesh = seat_m
	seat.material_override = wood_mat
	seat.position = Vector3(0.0, 0.52, 0.0)
	b.add_child(seat)

	var back_m: BoxMesh = BoxMesh.new()
	back_m.size = Vector3(2.4, 0.55, 0.12)
	var back: MeshInstance3D = MeshInstance3D.new()
	back.mesh = back_m
	back.material_override = wood_mat
	back.position = Vector3(0.0, 0.85, 0.25)
	b.add_child(back)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(2.5, 1.0, 0.75)
	cs.shape = bx
	cs.position = Vector3(0.0, 0.5, 0.0)
	sb.add_child(cs)
	b.add_child(sb)


func _add_brazier(parent: Node3D, pos: Vector3) -> void:
	var b: Node3D = Node3D.new()
	b.position = pos
	parent.add_child(b)

	var iron_mat: StandardMaterial3D = _get_solid_color_mat("brazier_iron", Color(0.20, 0.21, 0.24), 0.5, 0.5)
	var flame_mat: StandardMaterial3D = _get_emissive_mat("brazier_flame", Color(1.0, 0.54, 0.14), 3.6)

	var bowl_m: CylinderMesh = CylinderMesh.new()
	bowl_m.top_radius = 0.52
	bowl_m.bottom_radius = 0.26
	bowl_m.height = 1.05
	bowl_m.radial_segments = 8
	var bowl: MeshInstance3D = MeshInstance3D.new()
	bowl.mesh = bowl_m
	bowl.material_override = iron_mat
	bowl.position = Vector3(0.0, 0.525, 0.0)
	b.add_child(bowl)

	var fire_m: SphereMesh = SphereMesh.new()
	fire_m.radius = 0.32
	fire_m.height = 0.55
	var fire: MeshInstance3D = MeshInstance3D.new()
	fire.mesh = fire_m
	fire.material_override = flame_mat
	fire.position = Vector3(0.0, 1.18, 0.0)
	b.add_child(fire)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, 1.65, 0.0)
	light.light_color = Color(1.0, 0.58, 0.22)
	light.light_energy = 2.0
	light.omni_range = 11.5
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 18.0
	b.add_child(light)


func _add_pixel_tree(parent: Node3D, pos: Vector3, style: String) -> void:
	var t: Node3D = Node3D.new()
	t.position = pos
	parent.add_child(t)

	var tex: Texture2D = _get_tree_texture(style)
	var spr: Sprite3D = Sprite3D.new()
	spr.texture = tex
	var h_px: float = maxf(float(tex.get_height()), 1.0)
	# Strictly enforce unified 16.0 logical texels/m (0.03125 on 2x2-block 128x128 sprites -> 4.00 m tall)
	spr.pixel_size = 0.03125
	spr.centered = true
	# SA-11 128x128 props anchor base at y=122 (58 px below center); 48x64 fallback anchors at y=60 (28 px)
	var base_offset_y: float = (h_px * 0.5 - 6.0) if h_px >= 96.0 else (h_px * 0.5 - 4.0)
	spr.offset = Vector2(0.0, base_offset_y)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.shaded = true
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if style == "oak":
		spr.modulate = Color(0.90, 1.02, 0.88, 1.0)
	spr.position = Vector3.ZERO
	t.add_child(spr)

	# Ground contact shadow
	var sh_m: CylinderMesh = CylinderMesh.new()
	sh_m.top_radius = 1.15
	sh_m.bottom_radius = 1.15
	sh_m.height = 0.02
	sh_m.radial_segments = 12
	var sh_mat: StandardMaterial3D = _get_shadow_decal_mat()
	var sh: MeshInstance3D = MeshInstance3D.new()
	sh.mesh = sh_m
	sh.material_override = sh_mat
	sh.position = Vector3(0.0, 0.02, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(sh)

	# Compact trunk collider
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = WORLD_COLLISION_LAYER
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.48
	cyl.height = 2.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.3, 0.0)
	sb.add_child(cs)
	t.add_child(sb)


func _add_pixel_rockery(parent: Node3D, pos: Vector3) -> void:
	var tex: Texture2D = _load_texture_safe(PROP_BUSH)
	if tex == null:
		return
	var spr: Sprite3D = Sprite3D.new()
	spr.name = "GardenRockery"
	spr.texture = tex
	var h_px: float = maxf(float(tex.get_height()), 1.0)
	spr.pixel_size = 0.03125
	spr.centered = true
	spr.offset = Vector2(0.0, h_px * 0.5 - 6.0)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.shaded = true
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.position = pos
	parent.add_child(spr)


func _add_floating_sign(parent: Node3D, text: String, pos: Vector3, tint: Color, font_size: int = 42) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.name = "DistrictSign"
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.shaded = false
	lbl.no_depth_test = false
	lbl.pixel_size = 0.0115
	lbl.font_size = font_size
	lbl.outline_size = 14
	lbl.modulate = tint
	lbl.outline_modulate = Color(0.05, 0.06, 0.12, 0.96)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(lbl)


func _create_interactable(
	node_name: String,
	pos: Vector3,
	prompt_text: String,
	radius: float = 2.5,
	prompt_h: float = 2.4
) -> Node3D:
	if ResourceLoader.exists(INTERACTABLE_3D_SCRIPT_PATH):
		var script_res: Resource = ResourceLoader.load(INTERACTABLE_3D_SCRIPT_PATH)
		if script_res is GDScript:
			var inter: Node = (script_res as GDScript).new()
			inter.name = node_name
			if inter is Node3D:
				(inter as Node3D).position = pos
			inter.set("prompt_label", prompt_text)
			inter.set("interaction_radius", radius)
			inter.set("prompt_height_offset", prompt_h)
			return inter as Node3D

	var area: Area3D = Area3D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 4
	area.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = radius
	cs.shape = sph
	cs.position = Vector3(0.0, 1.0, 0.0)
	area.add_child(cs)
	return area


# ==============================================================================
# PROCEDURAL MESHES, PARTICLES, SHADERS & PIXEL-ART TEXTURES
# ==============================================================================
func _build_annulus_mesh(r_in: float, r_out: float, segments: int = 64) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0: float = float(i) / float(segments) * TAU
		var a1: float = float(i + 1) / float(segments) * TAU
		var p0_in: Vector3 = Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p0_out: Vector3 = Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p1_in: Vector3 = Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		var p1_out: Vector3 = Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0_in.x, p0_in.z) * WORLD_UV_SCALE)
		st.add_vertex(p0_in)
		st.set_uv(Vector2(p0_out.x, p0_out.z) * WORLD_UV_SCALE)
		st.add_vertex(p0_out)
		st.set_uv(Vector2(p1_out.x, p1_out.z) * WORLD_UV_SCALE)
		st.add_vertex(p1_out)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0_in.x, p0_in.z) * WORLD_UV_SCALE)
		st.add_vertex(p0_in)
		st.set_uv(Vector2(p1_out.x, p1_out.z) * WORLD_UV_SCALE)
		st.add_vertex(p1_out)
		st.set_uv(Vector2(p1_in.x, p1_in.z) * WORLD_UV_SCALE)
		st.add_vertex(p1_in)
	return st.commit()


func _build_gable_roof_mesh(w: float, d: float, ridge_h: float, overhang: float = 0.45) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5 + overhang
	var hd: float = d * 0.5 + overhang
	var fl: Vector3 = Vector3(-hw, -0.15, -hd)
	var fr: Vector3 = Vector3(hw, -0.15, -hd)
	var bl: Vector3 = Vector3(-hw, -0.15, hd)
	var br: Vector3 = Vector3(hw, -0.15, hd)
	var rl: Vector3 = Vector3(-hw, ridge_h, 0.0)
	var rr: Vector3 = Vector3(hw, ridge_h, 0.0)

	# Front slope (-Z)
	_add_quad(st, fl, fr, rr, rl)
	# Back slope (+Z)
	_add_quad(st, br, bl, rl, rr)
	# Underside soffits so camera angles never see hollow eaves
	_add_quad(st, bl, br, fr, fl)
	return st.commit()


func _build_gable_end_walls_mesh(w: float, d: float, ridge_h: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	# Left gable triangle (-X)
	_add_tri(st, Vector3(-hw, 0.0, hd), Vector3(-hw, 0.0, -hd), Vector3(-hw, ridge_h, 0.0))
	# Right gable triangle (+X)
	_add_tri(st, Vector3(hw, 0.0, -hd), Vector3(hw, 0.0, hd), Vector3(hw, ridge_h, 0.0))
	return st.commit()


func _build_hip_roof_mesh(w: float, d: float, ridge_h: float, overhang: float = 0.45) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5 + overhang
	var hd: float = d * 0.5 + overhang
	var rhw: float = maxf(hw - hd * 0.72, 0.35)
	var fl: Vector3 = Vector3(-hw, -0.15, -hd)
	var fr: Vector3 = Vector3(hw, -0.15, -hd)
	var bl: Vector3 = Vector3(-hw, -0.15, hd)
	var br: Vector3 = Vector3(hw, -0.15, hd)
	var rl: Vector3 = Vector3(-rhw, ridge_h, 0.0)
	var rr: Vector3 = Vector3(rhw, ridge_h, 0.0)

	_add_quad(st, fl, fr, rr, rl)
	_add_quad(st, br, bl, rl, rr)
	_add_tri(st, bl, fl, rl)
	_add_tri(st, fr, br, rr)
	_add_quad(st, bl, br, fr, fl)
	return st.commit()


func _build_octahedron_mesh(radius: float, half_height: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0.0, half_height, 0.0)
	var bot: Vector3 = Vector3(0.0, -half_height, 0.0)
	var ring: Array[Vector3] = [
		Vector3(radius, 0.0, 0.0),
		Vector3(0.0, 0.0, radius),
		Vector3(-radius, 0.0, 0.0),
		Vector3(0.0, 0.0, -radius),
	]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		_add_tri(st, top, b, a)
		_add_tri(st, bot, a, b)
	return st.commit()


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	st.set_normal(n)
	st.set_uv(Vector2(a.x + a.z, a.y) * WORLD_UV_SCALE)
	st.add_vertex(a)
	st.set_uv(Vector2(b.x + b.z, b.y) * WORLD_UV_SCALE)
	st.add_vertex(b)
	st.set_uv(Vector2(c.x + c.z, c.y) * WORLD_UV_SCALE)
	st.add_vertex(c)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_tri(st, a, b, c)
	_add_tri(st, a, c, d)


func _make_rising_particles(
	p_name: String,
	pos: Vector3,
	amount: int,
	lifetime: float,
	ring_radius: float,
	rise_speed: float,
	col_start: Color,
	col_end: Color,
	quad_size: float
) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = p_name
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime * 0.5
	p.visibility_aabb = AABB(Vector3(-ring_radius - 3.0, -2.0, -ring_radius - 3.0), Vector3((ring_radius + 3.0) * 2.0, 28.0, (ring_radius + 3.0) * 2.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 1.2
	pm.emission_ring_radius = ring_radius
	pm.emission_ring_inner_radius = ring_radius * 0.45
	pm.gravity = Vector3(0.0, rise_speed, 0.0)
	pm.tangential_accel_min = 0.4
	pm.tangential_accel_max = 1.1
	pm.scale_min = 0.65
	pm.scale_max = 1.35

	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(col_start.r, col_start.g, col_start.b, 0.0),
		col_start,
		col_end,
	])
	grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	var gtex: GradientTexture1D = GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	p.process_material = pm

	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(quad_size, quad_size)
	var qmat: StandardMaterial3D = StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.vertex_color_use_as_albedo = true
	qmat.albedo_color = Color.WHITE
	if col_start.r + col_start.g + col_start.b > 1.6:
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = qmat
	p.draw_pass_1 = q
	return p


func _create_core_beam_material() -> Material:
	if ResourceLoader.exists(CORE_BEAM_SHADER_PATH):
		var sh_res: Resource = ResourceLoader.load(CORE_BEAM_SHADER_PATH)
		if sh_res is Shader:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = sh_res as Shader
			smat.set_shader_parameter("emission_intensity", 2.85)
			smat.set_shader_parameter("overall_alpha", 0.92)
			return smat

	var fallback_shader: Shader = Shader.new()
	fallback_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(0.32, 0.94, 1.0, 0.62);
uniform vec4 hot_color : source_color = vec4(0.88, 0.99, 1.0, 0.85);

void fragment() {
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.35);
	float core_fade = 1.0 - fresnel * 0.72;
	float wave1 = sin(UV.y * 46.0 - TIME * 4.5) * 0.5 + 0.5;
	float wave2 = sin(UV.x * 18.8495 + UV.y * 22.0 - TIME * 2.8) * 0.5 + 0.5;
	float height_fade = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.12, UV.y);
	vec3 col = mix(core_color.rgb, hot_color.rgb, wave1 * 0.45 + (1.0 - fresnel) * 0.45);
	float alpha = core_color.a * core_fade * height_fade * (0.68 + wave2 * 0.32);
	ALBEDO = col * 1.45;
	ALPHA = clamp(alpha, 0.0, 0.92);
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = fallback_shader
	return mat


func _create_fountain_water_material() -> Material:
	if ResourceLoader.exists(WATER_SHADER_PATH):
		var sh_res: Resource = ResourceLoader.load(WATER_SHADER_PATH)
		if sh_res is Shader:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = sh_res as Shader
			var wtex: Texture2D = _load_texture_safe(TEX_WATER)
			if wtex != null:
				smat.set_shader_parameter("water_tex", wtex)
			smat.set_shader_parameter("wave_amplitude", 0.012)
			smat.set_shader_parameter("foam_width", 0.22)
			smat.set_shader_parameter("foam_ripple_width", 0.65)
			smat.set_shader_parameter("shallow_color", Color(0.36, 0.88, 0.96, 0.86))
			return smat
	return _get_mat("fountain_water_fb", TEX_WATER, Color(0.42, 0.88, 0.98), 0.25)


func _get_mat(cache_key: String, tex_path: String, tint: Color, roughness: float = 0.88) -> StandardMaterial3D:
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = 0.02
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var tex: Texture2D = _load_texture_safe(tex_path)
	if tex != null:
		mat.albedo_texture = tex
		var s: float = TEXELS_PER_METER / maxf(float(tex.get_width()), 16.0)
		mat.uv1_scale = Vector3(s, s, s)
	else:
		mat.albedo_texture = _make_procedural_tile(cache_key, tint)
		mat.albedo_color = Color.WHITE
		mat.uv1_scale = Vector3(WORLD_UV_SCALE, WORLD_UV_SCALE, WORLD_UV_SCALE)
	_mat_cache[cache_key] = mat
	return mat


func _get_solid_color_mat(cache_key: String, color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	_mat_cache[cache_key] = mat
	return mat


func _get_emissive_mat(cache_key: String, color: Color, energy: float = 2.4) -> StandardMaterial3D:
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	_mat_cache[cache_key] = mat
	return mat


func _get_shadow_decal_mat() -> StandardMaterial3D:
	if _mat_cache.has("contact_shadow_decal"):
		return _mat_cache["contact_shadow_decal"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.03, 0.04, 0.08, 0.36)
	_mat_cache["contact_shadow_decal"] = mat
	return mat


func _load_texture_safe(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_tex_cache[path] = res as Texture2D
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			_tex_cache[path] = itex
			return itex
	return null


func _make_procedural_tile(seed_key: String, base: Color) -> ImageTexture:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var s_hash: int = absi(seed_key.hash())
	for y in range(64):
		for x in range(64):
			var h: int = ((x * 73856093) ^ (y * 19349663) ^ s_hash) & 0xFF
			var jitter: float = (float(h) / 255.0 - 0.5) * 0.08
			var seam: bool = (y % 16 == 0) or ((x + (y / 16) * 8) % 16 == 0)
			var c: Color = base.darkened(0.22) if seam else Color(
				clampf(base.r + jitter, 0.04, 0.98),
				clampf(base.g + jitter, 0.04, 0.98),
				clampf(base.b + jitter, 0.04, 0.98),
				1.0
			)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _get_tree_texture(style: String) -> Texture2D:
	if _tree_tex_cache.has(style):
		return _tree_tex_cache[style] as Texture2D

	var candidate: String = PROP_TREE_OAK
	match style:
		"blossom":
			candidate = PROP_TREE_BLOSSOM
		"pine":
			candidate = PROP_TREE_PINE
		_:
			candidate = PROP_TREE_OAK
	var loaded: Texture2D = _load_texture_safe(candidate)
	if loaded != null:
		_tree_tex_cache[style] = loaded
		return loaded

	# Crisp procedural 48x64 pixel-art tree (2x2 logical pixel grid, ZERO interior holes!)
	var img: Image = Image.create(48, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var leaf_dark: Color = Color(0.14, 0.36, 0.20)
	var leaf_mid: Color = Color(0.24, 0.56, 0.28)
	var leaf_hi: Color = Color(0.42, 0.74, 0.36)
	var outline: Color = Color(0.08, 0.14, 0.10)
	if style == "blossom":
		leaf_dark = Color(0.72, 0.34, 0.48)
		leaf_mid = Color(0.92, 0.58, 0.72)
		leaf_hi = Color(1.0, 0.82, 0.88)
		outline = Color(0.32, 0.14, 0.22)
	elif style == "pine":
		leaf_dark = Color(0.10, 0.26, 0.20)
		leaf_mid = Color(0.18, 0.42, 0.30)
		leaf_hi = Color(0.30, 0.58, 0.42)
		outline = Color(0.06, 0.12, 0.10)

	var trunk_dark: Color = Color(0.32, 0.20, 0.12)
	var trunk_hi: Color = Color(0.48, 0.32, 0.20)

	# Draw on 24x32 logical grid, expanded 2x2 to 48x64
	for ly in range(32):
		for lx in range(24):
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)
			var dx: float = float(lx) - 11.5
			if style == "pine":
				if ly >= 25 and ly <= 30 and absf(dx) <= 1.8:
					col = trunk_hi if dx < 0.0 else trunk_dark
				elif ly >= 3 and ly <= 25:
					var half_w: float = float(ly - 2) * 0.42
					var tier_notch: float = fmod(float(ly), 6.0) * 0.22
					if absf(dx) <= maxf(half_w - tier_notch, 1.0):
						col = leaf_hi if (dx < -1.0 and ly < 16) else (leaf_dark if dx > 2.0 else leaf_mid)
			else:
				if ly >= 20 and ly <= 30 and absf(dx) <= (2.0 if ly < 28 else 2.8):
					col = trunk_hi if dx < 0.2 else trunk_dark
				var d1: float = Vector2(dx, float(ly) - 11.0).length()
				var d2: float = Vector2(dx + 4.2, float(ly) - 14.0).length()
				var d3: float = Vector2(dx - 4.2, float(ly) - 14.0).length()
				var in_canopy: bool = d1 <= 7.2 or d2 <= 5.2 or d3 <= 5.2
				if in_canopy:
					var edge: bool = d1 > 6.3 and d2 > 4.4 and d3 > 4.4
					if edge:
						col = outline
					elif float(ly) < 10.5 and dx < 2.5:
						col = leaf_hi
					elif float(ly) > 15.5 or dx > 3.5:
						col = leaf_dark
					else:
						col = leaf_mid
			if col.a > 0.5:
				for py in range(2):
					for px in range(2):
						img.set_pixel(lx * 2 + px, ly * 2 + py, col)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tree_tex_cache[style] = tex
	return tex
