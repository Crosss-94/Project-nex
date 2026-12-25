class_name A1LandmarksBuilder
extends Node3D

## Builds all exterior architectural & narrative landmarks of Isla A1 (HD-2D 2.5D):
##  1. Three Coastal Ports (Puerto Noroeste, Puerto Este, Puerto Sur)
##  2. Three Neutral Frontier Clearings ("Civilización (Por determinar)" — NO invented lore/races)
##  3. Three Exterior TeleportObelisks (tp_noroeste, tp_este, tp_sur)
##  4. Casa del Ser Misterioso (Northeast Cape, u=0.620, v=0.085)
##
## Every mesh conforms to NEX's unified 20.0 logical texels/meter pixel-art density
## (WORLD_UV_SCALE = 20.0/64.0 = 0.3125 for 64x64 tiles, 0.625 for 32x32 tiles, Nearest filter).

signal fast_travel_requested(teleport_id: String)
signal obelisk_discovered(teleport_id: String, display_name: String)
signal landmarks_built(summary: Dictionary)

const LANDMARKS_JSON_PATH: String = "res://data/world_a1/a1_landmarks.json"
const Interactable3DClass = preload("res://src/world_a1/interactable_3d.gd")
const TeleportObeliskClass = preload("res://src/world_a1/teleport_obelisk.gd")
const OVERWORLD_SCENE_PATH: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const OVERWORLD_WIDTH_M: float = 6250.0
const OVERWORLD_HEIGHT_M: float = 7500.0
const DEFAULT_WATER_LEVEL_Y: float = 0.0
const WORLD_UV_SCALE_64: float = 16.0 / 64.0
const WORLD_UV_SCALE_32: float = 16.0 / 32.0
const WORLD_COLLISION_LAYER: int = 1

const PROP_SAILBOAT_PATH: String = "res://assets/sprites/props_a1/prop_sailboat.png"
const PROP_SIGNPOST_PATH: String = "res://assets/sprites/props_a1/prop_signpost.png"
const PROP_LANTERN_PATH: String = "res://assets/sprites/props_a1/prop_lantern.png"
const PROP_ROCKS_PATH: String = "res://assets/sprites/props_a1/prop_rocks.png"
const PROP_PINE_PATH: String = "res://assets/sprites/props_a1/prop_pine.png"
const PROP_BLOSSOM_PATH: String = "res://assets/sprites/props_a1/prop_blossom.png"
const NPC_25D_SCRIPT_PATH: String = "res://src/world_a1/npc_25d.gd"
const PORT_SAILOR_VARIANTS: Dictionary = {
	"puerto_noroeste": 7,
	"puerto_este": 3,
	"puerto_sur": 6,
}
const NPC_SAILOR_CANDIDATES: Array[String] = [
	"res://assets/sprites/npcs_a1/npc_a1_07.png",
	"res://assets/sprites/npcs_a1/npc_a1_03.png",
	"res://assets/sprites/npcs_a1/npc_a1_06.png",
]

## Canonical normalized (u, v) coordinates from docs/ISLA_A1_ARCHITECTURE.md
const FALLBACK_LANDMARKS: Dictionary = {
	"ciudad_central": {"u": 0.500, "v": 0.500, "name": "Ciudad Central"},
	"tp_central": {"u": 0.500, "v": 0.500, "name": "El Núcleo (Ciudad Central)"},
	"puerto_noroeste": {"u": 0.225, "v": 0.145, "name": "Puerto Noroeste"},
	"civ_noroeste": {"u": 0.315, "v": 0.135, "name": "Civilización Noroeste (Por determinar)"},
	"tp_noroeste": {"u": 0.345, "v": 0.105, "name": "Obelisco del Noroeste"},
	"casa_ser_misterioso": {"u": 0.620, "v": 0.085, "name": "Casa del Ser Misterioso"},
	"puerto_este": {"u": 0.880, "v": 0.435, "name": "Puerto Este"},
	"civ_este": {"u": 0.815, "v": 0.390, "name": "Civilización Este (Por determinar)"},
	"tp_este": {"u": 0.805, "v": 0.425, "name": "Obelisco del Este"},
	"puerto_sur": {"u": 0.320, "v": 0.945, "name": "Puerto Sur"},
	"civ_sur": {"u": 0.310, "v": 0.875, "name": "Civilización Sur (Por determinar)"},
	"tp_sur": {"u": 0.425, "v": 0.910, "name": "Obelisco del Sur"},
}

var obelisks: Dictionary = {}
var landmark_positions: Dictionary = {}
var spawn_points: Dictionary = {}

var _water_level_y: float = DEFAULT_WATER_LEVEL_Y
var _overworld_w: float = OVERWORLD_WIDTH_M
var _overworld_h: float = OVERWORLD_HEIGHT_M
var _map_ui_ref: Node = null
var _materials: Dictionary = {}
var _bobbing_boats: Array[Dictionary] = []
var _flicker_lights: Array[Dictionary] = []
var _swaying_props: Array[Dictionary] = []
var _anim_time: float = 0.0
var _mysterious_sigil_mat: StandardMaterial3D = null


func build_all_landmarks(terrain: Node, map_ui: Node = null) -> void:
	_clear_existing_landmarks()
	_map_ui_ref = map_ui
	_water_level_y = _resolve_water_level(terrain)
	if terrain != null and terrain.has_method("get_overworld_size"):
		var sz: Vector2 = terrain.call("get_overworld_size") as Vector2
		if sz.x > 100.0 and sz.y > 100.0:
			_overworld_w = sz.x
			_overworld_h = sz.y
	_ensure_shared_materials()

	var catalog: Dictionary = _load_landmarks_catalog()

	# 1. Three Coastal Ports
	_build_port(
		terrain,
		"puerto_noroeste",
		"Puerto Noroeste",
		"noroeste",
		_extract_world_xz(catalog, "puerto_noroeste"),
		_extract_facing_dir(catalog, "puerto_noroeste", Vector2(-0.88, -0.47))
	)
	_build_port(
		terrain,
		"puerto_este",
		"Puerto Este",
		"este",
		_extract_world_xz(catalog, "puerto_este"),
		_extract_facing_dir(catalog, "puerto_este", Vector2(0.95, 0.30))
	)
	_build_port(
		terrain,
		"puerto_sur",
		"Puerto Sur",
		"sur",
		_extract_world_xz(catalog, "puerto_sur"),
		_extract_facing_dir(catalog, "puerto_sur", Vector2(-0.20, 0.98))
	)

	# 2. Three Neutral "Civilización (Por determinar)" Frontier Clearings
	_build_civilization_frontier(
		terrain,
		"civ_noroeste",
		"Noroeste",
		_extract_world_xz(catalog, "civ_noroeste")
	)
	_build_civilization_frontier(
		terrain,
		"civ_este",
		"Este",
		_extract_world_xz(catalog, "civ_este")
	)
	_build_civilization_frontier(
		terrain,
		"civ_sur",
		"Sur",
		_extract_world_xz(catalog, "civ_sur")
	)

	# 3. Three Exterior Teleport Obelisks (tp_noroeste, tp_este, tp_sur)
	_build_exterior_obelisk(
		terrain,
		"tp_noroeste",
		"Obelisco del Noroeste",
		_extract_world_xz(catalog, "tp_noroeste")
	)
	_build_exterior_obelisk(
		terrain,
		"tp_este",
		"Obelisco del Este",
		_extract_world_xz(catalog, "tp_este")
	)
	_build_exterior_obelisk(
		terrain,
		"tp_sur",
		"Obelisco del Sur",
		_extract_world_xz(catalog, "tp_sur")
	)

	# 4. Casa del Ser Misterioso (Northeast Cape, u=0.620, v=0.085)
	_build_mysterious_house(
		terrain,
		_extract_world_xz(catalog, "casa_ser_misterioso")
	)

	set_process(true)
	landmarks_built.emit(get_all_landmarks_summary())


func set_map_ui(map_ui: Node) -> void:
	_map_ui_ref = map_ui
	for tp_id in obelisks.keys():
		var ob: Variant = obelisks[tp_id]
		if ob is TeleportObeliskClass:
			(ob as TeleportObeliskClass).set_map_ui(map_ui)


func get_obelisk(teleport_id: String) -> TeleportObeliskClass:
	if obelisks.has(teleport_id) and obelisks[teleport_id] is TeleportObeliskClass:
		return obelisks[teleport_id] as TeleportObeliskClass
	return null


func get_landmark_position(landmark_id: String) -> Vector3:
	if landmark_positions.has(landmark_id):
		return landmark_positions[landmark_id] as Vector3
	return Vector3.ZERO


func get_spawn_position(landmark_id: String) -> Vector3:
	if spawn_points.has(landmark_id):
		return spawn_points[landmark_id] as Vector3
	return get_landmark_position(landmark_id)


func get_all_landmarks_summary() -> Dictionary:
	return {
		"ports": ["puerto_noroeste", "puerto_este", "puerto_sur"],
		"civilizations": ["civ_noroeste", "civ_este", "civ_sur"],
		"obelisks": obelisks.keys(),
		"special": ["casa_ser_misterioso"],
		"positions": landmark_positions.duplicate(),
		"spawn_points": spawn_points.duplicate(),
	}


func _clear_existing_landmarks() -> void:
	for child in get_children():
		child.queue_free()
	obelisks.clear()
	landmark_positions.clear()
	spawn_points.clear()
	_bobbing_boats.clear()
	_flicker_lights.clear()
	_swaying_props.clear()
	_mysterious_sigil_mat = null


func _process(delta: float) -> void:
	_anim_time += delta

	# Gently rock moored sailboats on coastal waves
	for entry in _bobbing_boats:
		var boat_node: Node3D = entry.get("node", null) as Node3D
		if not is_instance_valid(boat_node):
			continue
		var base_y: float = float(entry.get("base_y", _water_level_y))
		var base_rot_y: float = float(entry.get("base_rot_y", 0.0))
		var phase: float = float(entry.get("phase", 0.0))
		boat_node.position.y = base_y + sin(_anim_time * 1.55 + phase) * 0.13
		boat_node.rotation = Vector3(
			sin(_anim_time * 1.05 + phase * 1.3) * 0.038,
			base_rot_y + sin(_anim_time * 0.45 + phase) * 0.04,
			cos(_anim_time * 1.25 + phase) * 0.048
		)

	# Organic lantern flicker and arcane cyan breathing
	for light_entry in _flicker_lights:
		var light_node: OmniLight3D = light_entry.get("node", null) as OmniLight3D
		if not is_instance_valid(light_node):
			continue
		var base_e: float = float(light_entry.get("base_energy", 2.0))
		var amp: float = float(light_entry.get("amplitude", 0.25))
		var speed: float = float(light_entry.get("speed", 4.0))
		var phase: float = float(light_entry.get("phase", 0.0))
		var wave: float = sin(_anim_time * speed + phase) * 0.65 + sin(_anim_time * speed * 2.13 + phase) * 0.35
		light_node.light_energy = maxf(0.25, base_e + wave * amp)

	# Sway frontier cloth pennants & mysterious porch wind chimes in coastal wind
	for sway_entry in _swaying_props:
		var prop_node: Node3D = sway_entry.get("node", null) as Node3D
		if not is_instance_valid(prop_node):
			continue
		var phase: float = float(sway_entry.get("phase", 0.0))
		var amp: float = float(sway_entry.get("amp", 0.10))
		var base_rot: Vector3 = sway_entry.get("base_rot", Vector3.ZERO) as Vector3
		prop_node.rotation = Vector3(
			base_rot.x + sin(_anim_time * 2.1 + phase) * amp,
			base_rot.y,
			base_rot.z + cos(_anim_time * 1.65 + phase * 1.2) * amp * 0.75
		)


# ==============================================================================
# DATA LOADING & TERRAIN SAMPLING
# ==============================================================================

func _load_landmarks_catalog() -> Dictionary:
	var merged: Dictionary = {}
	for key in FALLBACK_LANDMARKS.keys():
		merged[key] = (FALLBACK_LANDMARKS[key] as Dictionary).duplicate(true)

	if not FileAccess.file_exists(LANDMARKS_JSON_PATH):
		return merged

	var raw: String = FileAccess.get_file_as_string(LANDMARKS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var root_dict: Dictionary = parsed as Dictionary
		if root_dict.has("landmarks"):
			_merge_landmarks_variant(merged, root_dict["landmarks"])
		else:
			_merge_landmarks_variant(merged, root_dict)
	elif parsed is Array:
		_merge_landmarks_variant(merged, parsed)

	return merged


func _merge_landmarks_variant(target: Dictionary, source: Variant) -> void:
	if source is Dictionary:
		var src_dict: Dictionary = source as Dictionary
		for key in src_dict.keys():
			var item: Variant = src_dict[key]
			if item is Dictionary:
				var entry: Dictionary = target.get(key, {}).duplicate(true)
				for field in (item as Dictionary).keys():
					entry[field] = (item as Dictionary)[field]
				target[key] = entry
	elif source is Array:
		for item in (source as Array):
			if item is Dictionary:
				var item_dict: Dictionary = item as Dictionary
				var item_id: String = str(item_dict.get("id", ""))
				if not item_id.is_empty():
					var entry: Dictionary = target.get(item_id, {}).duplicate(true)
					for field in item_dict.keys():
						entry[field] = item_dict[field]
					target[item_id] = entry


func _extract_world_xz(catalog: Dictionary, landmark_id: String) -> Vector2:
	var entry: Dictionary = catalog.get(landmark_id, FALLBACK_LANDMARKS.get(landmark_id, {}))
	if entry.has("world_x") and entry.has("world_z"):
		return Vector2(float(entry["world_x"]), float(entry["world_z"]))
	if entry.has("x") and entry.has("z"):
		return Vector2(float(entry["x"]), float(entry["z"]))
	var u: float = float(entry.get("u", 0.5))
	var v: float = float(entry.get("v", 0.5))
	return _uv_to_world_xz(u, v)


func _extract_facing_dir(catalog: Dictionary, landmark_id: String, fallback_dir: Vector2) -> Vector2:
	var entry: Dictionary = catalog.get(landmark_id, {})
	if entry.has("facing_deg"):
		var rad: float = deg_to_rad(float(entry["facing_deg"]))
		# Compass bearing: 0=North(-Z), 90=East(+X), 180=South(+Z), -90=West(-X)
		return Vector2(sin(rad), -cos(rad)).normalized()
	return fallback_dir.normalized()


func _uv_to_world_xz(u: float, v: float) -> Vector2:
	return Vector2(
		u * _overworld_w - _overworld_w * 0.5,
		v * _overworld_h - _overworld_h * 0.5
	)


func _resolve_water_level(terrain: Node) -> float:
	if terrain != null and terrain.has_method("get_water_level"):
		return float(terrain.call("get_water_level"))
	return DEFAULT_WATER_LEVEL_Y


func _local_to_world(node: Node3D, local_pos: Vector3) -> Vector3:
	if is_inside_tree() and node.is_inside_tree():
		return node.to_global(local_pos)
	return transform * (node.transform * local_pos)


func _sample_height(terrain: Node, wx: float, wz: float) -> float:
	if terrain != null and terrain.has_method("get_height_at"):
		return float(terrain.call("get_height_at", wx, wz))
	return 0.0


func _find_seaward_direction(terrain: Node, wx: float, wz: float, fallback_dir: Vector2) -> Vector2:
	if terrain == null or not terrain.has_method("get_height_at"):
		return fallback_dir.normalized()

	var accum: Vector2 = Vector2.ZERO
	var sample_radii: Array[float] = [10.0, 20.0, 34.0]
	var center_h: float = _sample_height(terrain, wx, wz)
	var any_relief: bool = false

	for step in range(16):
		var ang: float = float(step) * (TAU / 16.0)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var water_score: float = 0.0
		for rad in sample_radii:
			var h: float = _sample_height(terrain, wx + dir.x * rad, wz + dir.y * rad)
			if absf(h - center_h) > 0.08:
				any_relief = true
			if h <= _water_level_y + 0.15:
				water_score += (1.8 + clampf(_water_level_y - h, 0.0, 6.0) * 0.35)
			else:
				water_score -= clampf(h - _water_level_y, 0.0, 8.0) * 0.20
		if water_score > 0.0:
			accum += dir * water_score

	if not any_relief or accum.length_squared() < 0.04:
		return fallback_dir.normalized()

	var blended: Vector2 = (accum.normalized() * 0.78 + fallback_dir.normalized() * 0.22)
	if blended.length_squared() < 0.01:
		return fallback_dir.normalized()
	return blended.normalized()


func _find_shoreline_anchor(terrain: Node, origin_xz: Vector2, sea_dir: Vector2) -> Vector2:
	if terrain == null or not terrain.has_method("get_height_at"):
		return origin_xz

	var target_shore_h: float = _water_level_y + 0.45
	var best_xz: Vector2 = origin_xz
	var best_score: float = INF
	var has_water: bool = false
	var has_land: bool = false

	for step_i in range(-12, 13):
		var offset: float = float(step_i) * 2.0
		var pos: Vector2 = origin_xz + sea_dir * offset
		var h_here: float = _sample_height(terrain, pos.x, pos.y)
		var h_ahead: float = _sample_height(terrain, pos.x + sea_dir.x * 8.0, pos.y + sea_dir.y * 8.0)
		if h_here <= _water_level_y + 0.1:
			has_water = true
		if h_here >= target_shore_h:
			has_land = true
		if h_here >= _water_level_y + 0.20 and h_ahead < h_here:
			var err: float = absf(h_here - target_shore_h) + absf(offset) * 0.06
			if h_ahead <= _water_level_y + 0.15:
				err -= 1.25
			if err < best_score:
				best_score = err
				best_xz = pos

	if not has_water or not has_land:
		return origin_xz
	return best_xz


# ==============================================================================
# 1. THREE COASTAL PORTS (Puerto Noroeste, Puerto Este, Puerto Sur)
# ==============================================================================

func _build_port(
	terrain: Node,
	port_id: String,
	port_name: String,
	sector_label: String,
	base_xz: Vector2,
	fallback_sea_dir: Vector2
) -> void:
	var sea_dir: Vector2 = _find_seaward_direction(terrain, base_xz.x, base_xz.y, fallback_sea_dir)
	var anchor_xz: Vector2 = _find_shoreline_anchor(terrain, base_xz, sea_dir)
	var shore_h: float = _sample_height(terrain, anchor_xz.x, anchor_xz.y)
	var deck_y: float = clampf(maxf(shore_h + 0.25, _water_level_y + 1.35), _water_level_y + 1.25, _water_level_y + 2.65)

	var root: Node3D = Node3D.new()
	root.name = port_id.to_pascal_case()
	root.position = Vector3(anchor_xz.x, deck_y, anchor_xz.y)
	root.rotation.y = atan2(sea_dir.x, sea_dir.y)
	add_child(root)

	landmark_positions[port_id] = root.position
	spawn_points[port_id] = _local_to_world(root, Vector3(0.0, 0.25, -3.2))

	var stone_mat: StandardMaterial3D = _materials["quay_stone"] as StandardMaterial3D
	var plank_mat: StandardMaterial3D = _materials["pier_planks"] as StandardMaterial3D
	var dark_wood_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
	var wet_wood_mat: StandardMaterial3D = _materials["wet_piling"] as StandardMaterial3D
	var rope_mat: StandardMaterial3D = _materials["hemp_rope"] as StandardMaterial3D
	var crate_mat: StandardMaterial3D = _materials["cargo_crate"] as StandardMaterial3D
	var iron_mat: StandardMaterial3D = _materials["wrought_iron"] as StandardMaterial3D

	var stone_colliders: StaticBody3D = StaticBody3D.new()
	stone_colliders.name = "PortQuayStoneBody"
	stone_colliders.collision_layer = WORLD_COLLISION_LAYER
	stone_colliders.collision_mask = 0
	stone_colliders.set_meta("surface_type", "stone")
	stone_colliders.add_to_group("surface_stone")
	root.add_child(stone_colliders)

	var colliders: StaticBody3D = StaticBody3D.new()
	colliders.name = "PortPierWoodBody"
	colliders.collision_layer = WORLD_COLLISION_LAYER
	colliders.collision_mask = 0
	colliders.set_meta("surface_type", "wood")
	colliders.add_to_group("surface_wood")
	root.add_child(colliders)

	# Shoreline stone quay foundation (extends deep into terrain so slopes never reveal gaps)
	_add_box_mesh(root, "StoneQuay", Vector3(8.6, 5.4, 6.2), Vector3(0.0, -2.72, -1.6), stone_mat)
	_add_box_collider(stone_colliders, "QuayDeckCol", Vector3(8.6, 0.6, 6.2), Vector3(0.0, -0.32, -1.6))

	# Landward approach ramp sloping cleanly to the shore terrain
	var ramp_len: float = 4.4
	var ramp_end_global: Vector3 = _local_to_world(root, Vector3(0.0, 0.0, -4.65 - ramp_len))
	var ramp_end_h: float = _sample_height(terrain, ramp_end_global.x, ramp_end_global.z)
	var ramp_drop: float = clampf(deck_y - ramp_end_h, -0.4, 2.2)
	var ramp_pitch: float = atan2(ramp_drop, ramp_len)
	var ramp_pivot: Node3D = Node3D.new()
	ramp_pivot.name = "ShoreApproachRamp"
	ramp_pivot.position = Vector3(0.0, -0.04, -4.65)
	ramp_pivot.rotation.x = -ramp_pitch
	root.add_child(ramp_pivot)
	_add_box_mesh(ramp_pivot, "RampDeck", Vector3(4.6, 0.28, ramp_len), Vector3(0.0, -0.14, -ramp_len * 0.5), plank_mat)
	var ramp_body: StaticBody3D = StaticBody3D.new()
	ramp_body.name = "RampWoodCollider"
	ramp_body.collision_layer = WORLD_COLLISION_LAYER
	ramp_body.collision_mask = 0
	ramp_body.set_meta("surface_type", "wood")
	ramp_body.add_to_group("surface_wood")
	ramp_pivot.add_child(ramp_body)
	_add_box_collider(ramp_body, "RampColShape", Vector3(4.6, 0.4, ramp_len + 0.5), Vector3(0.0, -0.20, -ramp_len * 0.5))

	# Main wooden pier extending out over coastal water (z = 1.5 .. 16.5)
	var pier_w: float = 4.6
	var pier_len: float = 15.0
	var pier_center_z: float = 1.5 + pier_len * 0.5
	_add_box_mesh(root, "MainPierDeck", Vector3(pier_w, 0.26, pier_len), Vector3(0.0, -0.13, pier_center_z), plank_mat)
	_add_box_collider(colliders, "MainPierCol", Vector3(pier_w, 0.5, pier_len), Vector3(0.0, -0.25, pier_center_z))

	# Longitudinal pier under-beams
	_add_box_mesh(root, "PierBeamL", Vector3(0.28, 0.34, pier_len), Vector3(-pier_w * 0.40, -0.42, pier_center_z), dark_wood_mat)
	_add_box_mesh(root, "PierBeamR", Vector3(0.28, 0.34, pier_len), Vector3(pier_w * 0.40, -0.42, pier_center_z), dark_wood_mat)

	# T-head cross-wharf overlooking the bay (z = 16.5 .. 20.9, width = 11.4 m)
	var thead_w: float = 11.4
	var thead_d: float = 4.4
	var thead_z: float = 18.7
	_add_box_mesh(root, "THeadWharfDeck", Vector3(thead_w, 0.28, thead_d), Vector3(0.0, -0.14, thead_z), plank_mat)
	_add_box_collider(colliders, "THeadWharfCol", Vector3(thead_w, 0.5, thead_d), Vector3(0.0, -0.25, thead_z))
	_add_box_mesh(root, "THeadBeamFront", Vector3(thead_w - 0.5, 0.34, 0.30), Vector3(0.0, -0.44, thead_z + thead_d * 0.40), dark_wood_mat)
	_add_box_mesh(root, "THeadBeamBack", Vector3(thead_w - 0.5, 0.34, 0.30), Vector3(0.0, -0.44, thead_z - thead_d * 0.40), dark_wood_mat)

	# Sturdy timber pilings reaching solidly into seabed + wet-wood waterline collars
	var piling_coords: Array[Vector2] = [
		Vector2(-2.05, 2.2), Vector2(2.05, 2.2),
		Vector2(-2.05, 5.8), Vector2(2.05, 5.8),
		Vector2(-2.05, 9.4), Vector2(2.05, 9.4),
		Vector2(-2.05, 13.0), Vector2(2.05, 13.0),
		Vector2(-2.05, 16.6), Vector2(2.05, 16.6),
		Vector2(-5.25, 16.9), Vector2(5.25, 16.9),
		Vector2(-5.25, 20.5), Vector2(5.25, 20.5),
		Vector2(-1.80, 20.5), Vector2(1.80, 20.5),
	]
	var local_water_y: float = _water_level_y - deck_y
	for p_idx in range(piling_coords.size()):
		var pc: Vector2 = piling_coords[p_idx]
		var piling_h: float = 6.2
		_add_cylinder_mesh(root, "Piling_%d" % p_idx, 0.22, 0.25, piling_h, Vector3(pc.x, 0.48 - piling_h * 0.5, pc.y), dark_wood_mat, 8)
		_add_cylinder_mesh(root, "PilingWet_%d" % p_idx, 0.245, 0.255, 0.95, Vector3(pc.x, local_water_y, pc.y), wet_wood_mat, 8)

	# Rope-and-post safety railings + continuous invisible waist-high perimeter barriers
	# Prevents player from ever walking off the wooden pier into deep ocean!
	var rail_h: float = 0.88
	# Main pier side ropes + safety colliders
	_add_box_mesh(root, "MainRailRopeL", Vector3(0.08, 0.08, pier_len), Vector3(-2.15, rail_h, pier_center_z), rope_mat)
	_add_box_mesh(root, "MainRailRopeR", Vector3(0.08, 0.08, pier_len), Vector3(2.15, rail_h, pier_center_z), rope_mat)
	_add_box_mesh(root, "MainRailMidL", Vector3(0.06, 0.06, pier_len), Vector3(-2.15, rail_h * 0.52, pier_center_z), dark_wood_mat)
	_add_box_mesh(root, "MainRailMidR", Vector3(0.06, 0.06, pier_len), Vector3(2.15, rail_h * 0.52, pier_center_z), dark_wood_mat)
	_add_box_collider(colliders, "SafeRailPierL", Vector3(0.35, 1.5, pier_len + 0.4), Vector3(-2.35, 0.75, pier_center_z))
	_add_box_collider(colliders, "SafeRailPierR", Vector3(0.35, 1.5, pier_len + 0.4), Vector3(2.35, 0.75, pier_center_z))

	# T-head front, left, right, and inner back railings + safety colliders
	_add_box_mesh(root, "THeadRailFront", Vector3(thead_w - 0.4, 0.09, 0.09), Vector3(0.0, rail_h, 20.75), rope_mat)
	_add_box_mesh(root, "THeadRailLeft", Vector3(0.09, 0.09, thead_d - 0.3), Vector3(-5.55, rail_h, thead_z), rope_mat)
	_add_box_mesh(root, "THeadRailRight", Vector3(0.09, 0.09, thead_d - 0.3), Vector3(5.55, rail_h, thead_z), rope_mat)
	_add_box_mesh(root, "THeadRailBackL", Vector3(3.4, 0.09, 0.09), Vector3(-3.85, rail_h, 16.65), rope_mat)
	_add_box_mesh(root, "THeadRailBackR", Vector3(3.4, 0.09, 0.09), Vector3(3.85, rail_h, 16.65), rope_mat)

	_add_box_collider(colliders, "SafeRailTFront", Vector3(thead_w + 0.4, 1.5, 0.35), Vector3(0.0, 0.75, 20.95))
	_add_box_collider(colliders, "SafeRailTLeft", Vector3(0.35, 1.5, thead_d + 0.4), Vector3(-5.75, 0.75, thead_z))
	_add_box_collider(colliders, "SafeRailTRight", Vector3(0.35, 1.5, thead_d + 0.4), Vector3(5.75, 0.75, thead_z))
	_add_box_collider(colliders, "SafeRailTBackL", Vector3(3.6, 1.5, 0.35), Vector3(-4.05, 0.75, 16.45))
	_add_box_collider(colliders, "SafeRailTBackR", Vector3(3.6, 1.5, 0.35), Vector3(4.05, 0.75, 16.45))

	# Quay side safety guard rails (visible posts/ropes + solid colliders, rear open for shore approach ramp!)
	_add_box_mesh(root, "QuayRailL", Vector3(0.10, 0.09, 6.0), Vector3(-4.20, rail_h, -1.6), rope_mat)
	_add_box_mesh(root, "QuayRailR", Vector3(0.10, 0.09, 6.0), Vector3(4.20, rail_h, -1.6), rope_mat)
	_add_box_mesh(root, "QuayRailFrontL", Vector3(2.05, 0.09, 0.09), Vector3(-3.20, rail_h, 1.45), rope_mat)
	_add_box_mesh(root, "QuayRailFrontR", Vector3(2.05, 0.09, 0.09), Vector3(3.20, rail_h, 1.45), rope_mat)
	_add_cylinder_mesh(root, "QuayPostFL", 0.12, 0.14, 1.05, Vector3(-4.20, 0.52, 1.45), dark_wood_mat, 6)
	_add_cylinder_mesh(root, "QuayPostFR", 0.12, 0.14, 1.05, Vector3(4.20, 0.52, 1.45), dark_wood_mat, 6)
	_add_cylinder_mesh(root, "QuayPostBL", 0.12, 0.14, 1.05, Vector3(-4.20, 0.52, -4.55), dark_wood_mat, 6)
	_add_cylinder_mesh(root, "QuayPostBR", 0.12, 0.14, 1.05, Vector3(4.20, 0.52, -4.55), dark_wood_mat, 6)
	_add_box_collider(colliders, "SafeRailQuayL", Vector3(0.35, 1.5, 6.2), Vector3(-4.35, 0.75, -1.6))
	_add_box_collider(colliders, "SafeRailQuayR", Vector3(0.35, 1.5, 6.2), Vector3(4.35, 0.75, -1.6))
	_add_box_collider(colliders, "SafeRailQuayFrontL", Vector3(2.2, 1.5, 0.35), Vector3(-3.30, 0.75, 1.5))
	_add_box_collider(colliders, "SafeRailQuayFrontR", Vector3(2.2, 1.5, 0.35), Vector3(3.30, 0.75, 1.5))

	# Rope mooring bollards on the wharf corners
	var bollard_spots: Array[Vector3] = [
		Vector3(-5.15, 0.0, 20.35),
		Vector3(5.15, 0.0, 20.35),
		Vector3(-5.15, 0.0, 17.05),
		Vector3(5.15, 0.0, 17.05),
		Vector3(-3.65, 0.0, 0.95),
		Vector3(3.65, 0.0, 0.95),
	]
	for b_idx in range(bollard_spots.size()):
		var bp: Vector3 = bollard_spots[b_idx]
		_add_cylinder_mesh(root, "Bollard_%d" % b_idx, 0.18, 0.22, 0.72, bp + Vector3(0.0, 0.36, 0.0), dark_wood_mat, 8)
		_add_cylinder_mesh(root, "BollardCap_%d" % b_idx, 0.22, 0.20, 0.10, bp + Vector3(0.0, 0.74, 0.0), iron_mat, 8)
		var coil_mesh: TorusMesh = TorusMesh.new()
		coil_mesh.inner_radius = 0.18
		coil_mesh.outer_radius = 0.27
		coil_mesh.rings = 12
		coil_mesh.ring_segments = 6
		var coil: MeshInstance3D = MeshInstance3D.new()
		coil.name = "BollardRope_%d" % b_idx
		coil.mesh = coil_mesh
		coil.material_override = rope_mat
		coil.position = bp + Vector3(0.0, 0.26, 0.0)
		root.add_child(coil)

	# Stacked harbor cargo crates & barrels near the stone quay
	_add_box_mesh(root, "CrateStackA", Vector3(1.05, 1.05, 1.05), Vector3(-3.15, 0.525, -1.65), crate_mat)
	_add_box_mesh(root, "CrateStackB", Vector3(0.92, 0.92, 0.92), Vector3(-3.05, 1.50, -1.55), crate_mat, Vector3(0.0, 0.28, 0.0))
	_add_box_mesh(root, "CrateStackC", Vector3(1.10, 0.85, 0.95), Vector3(-2.65, 0.425, -0.45), crate_mat, Vector3(0.0, -0.18, 0.0))
	_add_box_collider(colliders, "CrateClusterCol", Vector3(1.9, 1.9, 2.5), Vector3(-3.0, 0.95, -1.15))

	_add_cylinder_mesh(root, "BarrelA", 0.38, 0.36, 0.92, Vector3(3.15, 0.46, -0.95), dark_wood_mat, 10)
	_add_cylinder_mesh(root, "BarrelB", 0.38, 0.36, 0.92, Vector3(3.45, 0.46, -1.85), dark_wood_mat, 10)
	_add_box_collider(colliders, "BarrelClusterCol", Vector3(1.2, 1.1, 1.8), Vector3(3.3, 0.55, -1.4))

	# Warm harbor lantern posts with OmniLight3D
	_build_lantern_post(root, "HarborLanternQuay", Vector3(3.35, 0.0, 0.65), Color(1.0, 0.77, 0.40), 2.5, 11.0, 0.0)
	_build_lantern_post(root, "HarborLanternPierL", Vector3(-4.85, 0.0, 17.55), Color(1.0, 0.78, 0.42), 2.6, 11.5, 1.7)
	_build_lantern_post(root, "HarborLanternPierR", Vector3(4.85, 0.0, 20.10), Color(1.0, 0.78, 0.42), 2.6, 11.5, 3.3)

	# Moored bobbing wooden sailboats alongside the T-head wharf
	_build_moored_sailboat(root, "SailboatPortside", Vector3(-7.6, local_water_y + 0.05, 19.0), 0.18, float(port_id.hash() % 100) * 0.07)
	_build_moored_sailboat(root, "SailboatStarboard", Vector3(7.9, local_water_y + 0.05, 18.2), -2.85, float(port_id.hash() % 100) * 0.07 + 2.4)

	# Coastal mossy rock accents framing the shoreward flanks of the stone quay
	var shore_flank_y: float = clampf(shore_h - deck_y, -1.6, 0.15)
	_add_prop_billboard(root, "CoastalRocksL", PROP_ROCKS_PATH, Vector3(-5.6, shore_flank_y, -4.4), 6.0)
	_add_prop_billboard(root, "CoastalRocksR", PROP_ROCKS_PATH, Vector3(5.6, shore_flank_y, -4.2), 6.0)

	# Harbor sailor NPC25D (harbor_sailor pool from data/dialogue/isla_a1_npcs.json) + scenic pier lookout (a1_port_inspect)
	_build_port_sailor_npc(root, port_id, port_name, Vector3(-1.85, 0.0, 0.65))
	_build_port_interactable(root, port_name, sector_label, Vector3(2.25, 0.0, 19.25))


func _build_moored_sailboat(parent: Node3D, boat_name: String, local_pos: Vector3, yaw: float, phase: float) -> void:
	var boat: Node3D = Node3D.new()
	boat.name = boat_name
	boat.position = local_pos
	boat.rotation.y = yaw
	parent.add_child(boat)

	var used_sprite: bool = false
	if ResourceLoader.exists(PROP_SAILBOAT_PATH):
		var res: Resource = ResourceLoader.load(PROP_SAILBOAT_PATH)
		if res is Texture2D:
			used_sprite = true
			var tex: Texture2D = res as Texture2D
			var spr: Sprite3D = Sprite3D.new()
			spr.name = "SailboatBillboard"
			spr.texture = tex
			var tex_h: float = maxf(float(tex.get_height()), 1.0)
			var px_size: float = 0.03125
			var world_h: float = tex_h * px_size
			if world_h < 2.2 or world_h > 4.8:
				px_size = 3.4 / tex_h
			spr.pixel_size = px_size
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			spr.alpha_scissor_threshold = 0.5
			spr.shaded = true
			spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			spr.position = Vector3(0.0, (tex_h * px_size) * 0.43, 0.0)
			boat.add_child(spr)

	if not used_sprite:
		var hull_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
		var deck_mat: StandardMaterial3D = _materials["pier_planks"] as StandardMaterial3D
		var sail_mat: StandardMaterial3D = _materials["sail_cloth"] as StandardMaterial3D
		var stripe_mat: StandardMaterial3D = _materials["banner_teal"] as StandardMaterial3D

		# Tapered pixel-art wooden sloop hull
		_add_box_mesh(boat, "HullCenter", Vector3(1.85, 0.72, 3.6), Vector3(0.0, 0.24, 0.0), hull_mat)
		_add_box_mesh(boat, "HullDeck", Vector3(1.55, 0.14, 3.2), Vector3(0.0, 0.56, 0.0), deck_mat)
		# Bow prow prism
		var prow_mesh: PrismMesh = PrismMesh.new()
		prow_mesh.size = Vector3(1.80, 1.35, 0.70)
		var prow: MeshInstance3D = MeshInstance3D.new()
		prow.name = "HullBow"
		prow.mesh = prow_mesh
		prow.material_override = hull_mat
		prow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		prow.position = Vector3(0.0, 0.24, 2.45)
		boat.add_child(prow)
		# Mast & yardarm
		_add_cylinder_mesh(boat, "Mast", 0.08, 0.11, 4.1, Vector3(0.0, 2.35, 0.15), hull_mat, 8)
		_add_cylinder_mesh(boat, "Boom", 0.06, 0.06, 2.6, Vector3(0.0, 1.28, -0.75), hull_mat, 6, Vector3(PI * 0.5, 0.0, 0.0))
		# Billowing triangular cloth sail
		var sail_mesh: PrismMesh = PrismMesh.new()
		sail_mesh.size = Vector3(2.35, 2.85, 0.08)
		sail_mesh.left_to_right = 0.15
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "MainSail"
		sail.mesh = sail_mesh
		sail.material_override = sail_mat
		sail.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		sail.position = Vector3(0.04, 2.72, -0.45)
		boat.add_child(sail)
		# Small harbor pennant atop mast
		_add_box_mesh(boat, "MastPennant", Vector3(0.04, 0.22, 0.65), Vector3(0.0, 4.28, -0.28), stripe_mat)

	# Subtle sea-foam wake ring around waterline
	var foam_mesh: TorusMesh = TorusMesh.new()
	foam_mesh.inner_radius = 1.65
	foam_mesh.outer_radius = 1.92
	foam_mesh.rings = 16
	foam_mesh.ring_segments = 6
	var foam: MeshInstance3D = MeshInstance3D.new()
	foam.name = "WaterlineFoam"
	foam.mesh = foam_mesh
	foam.material_override = _materials["water_foam"] as StandardMaterial3D
	foam.scale = Vector3(0.75, 0.18, 1.35)
	foam.position = Vector3(0.0, 0.02, 0.15)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boat.add_child(foam)

	_bobbing_boats.append({
		"node": boat,
		"base_y": local_pos.y,
		"base_rot_y": yaw,
		"phase": phase,
	})


func _build_port_sailor_npc(parent: Node3D, port_id: String, port_name: String, local_pos: Vector3) -> void:
	var variant_id: int = int(PORT_SAILOR_VARIANTS.get(port_id, 7))
	if ResourceLoader.exists(NPC_25D_SCRIPT_PATH):
		var res: Resource = ResourceLoader.load(NPC_25D_SCRIPT_PATH)
		if res is GDScript:
			var npc: Node = (res as GDScript).new()
			npc.name = "HarborSailorNPC"
			if npc is Node3D:
				(npc as Node3D).position = local_pos
			if npc.has_method("configure"):
				npc.call("configure", "harbor_sailor", variant_id, "Marinero de " + port_name, false)
			else:
				npc.set("dialogue_pool_id", "harbor_sailor")
				npc.set("npc_variant", variant_id)
				npc.set("display_name", "Marinero de " + port_name)
			parent.add_child(npc)
			return

	# Graceful fallback if NPC25D is unavailable
	var fallback_npc: Interactable3DClass = Interactable3DClass.new()
	fallback_npc.name = "HarborSailorFallback"
	fallback_npc.position = local_pos
	fallback_npc.prompt_label = "Hablar con el marinero"
	fallback_npc.prompt_height_offset = 1.95
	fallback_npc.interaction_radius = 2.2
	for path in NPC_SAILOR_CANDIDATES:
		if ResourceLoader.exists(path):
			var tex_res: Resource = ResourceLoader.load(path)
			if tex_res is Texture2D:
				var tex: Texture2D = tex_res as Texture2D
				var spr: Sprite3D = Sprite3D.new()
				spr.name = "SailorBillboard"
				spr.texture = tex
				spr.pixel_size = 0.03125
				spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				spr.alpha_scissor_threshold = 0.5
				spr.shaded = true
				spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				spr.position = Vector3(0.0, (float(tex.get_height()) * 0.03125) * 0.5 - 0.10, 0.0)
				fallback_npc.add_child(spr)
				break
	fallback_npc.fallback_dialogue_lines = [
		{
			"speaker": "Marinero de " + port_name,
			"text": "¡Ah del muelle! Las rutas hacia las otras islas siguen cerradas por el maná inestable, pero pronto volveremos a zarpar.",
			"voice": "npc",
		},
	]
	parent.add_child(fallback_npc)


func _build_port_interactable(parent: Node3D, port_name: String, sector_label: String, local_pos: Vector3) -> void:
	var interactable: Interactable3DClass = Interactable3DClass.new()
	interactable.name = "PortInteractable"
	interactable.position = local_pos
	interactable.dialogue_id = "a1_port_inspect"
	interactable.interaction_radius = 2.6
	interactable.prompt_height_offset = 2.35
	interactable.prompt_label = "Inspeccionar " + port_name
	_build_wooden_signpost_mesh(interactable, port_name + "\nRutas marítimas cerradas")
	interactable.fallback_dialogue_lines = [
		{
			"speaker": "{player_name}",
			"text": "Estás en %s, uno de los tres muelles costeros que comunican el sector %s de Isla A1 con el mar abierto." % [port_name, sector_label],
			"voice": "player",
		},
		{
			"speaker": "{player_name}",
			"text": "Las barcas se mecen esperando permiso para zarpar hacia las islas lejanas cuando remita el maná inestable del horizonte.",
			"voice": "player",
		},
	]
	parent.add_child(interactable)


# ==============================================================================
# 2. THREE "CIVILIZACIÓN (POR DETERMINAR)" FRONTIER CLEARINGS
# ==============================================================================

func _build_civilization_frontier(
	terrain: Node,
	civ_id: String,
	sector_name: String,
	world_xz: Vector2
) -> void:
	var ground_y: float = _sample_height(terrain, world_xz.x, world_xz.y)
	# Orient boundary arch facing inward toward Ciudad Central (0, 0)
	var to_center: Vector2 = (-world_xz).normalized()
	if to_center.length_squared() < 0.01:
		to_center = Vector2(0.0, 1.0)

	var root: Node3D = Node3D.new()
	root.name = civ_id.to_pascal_case()
	root.position = Vector3(world_xz.x, ground_y, world_xz.y)
	root.rotation.y = atan2(to_center.x, to_center.y)
	add_child(root)

	landmark_positions[civ_id] = root.position
	spawn_points[civ_id] = _local_to_world(root, Vector3(0.0, 0.35, 7.6))

	var flagstone_mat: StandardMaterial3D = _materials["frontier_stone"] as StandardMaterial3D
	var stone_trim_mat: StandardMaterial3D = _materials["quay_stone"] as StandardMaterial3D
	var dark_wood_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
	var slate_mat: StandardMaterial3D = _materials["roof_slate"] as StandardMaterial3D
	var banner_mat: StandardMaterial3D = _materials["banner_teal"] as StandardMaterial3D

	var colliders: StaticBody3D = StaticBody3D.new()
	colliders.name = "FrontierColliders"
	colliders.collision_layer = WORLD_COLLISION_LAYER
	colliders.collision_mask = 0
	colliders.set_meta("surface_type", "stone")
	colliders.add_to_group("surface_stone")
	root.add_child(colliders)

	# 1. Paved octagonal stone plaza clearing (with deep slope-hugging stone skirt + approach step)
	_add_cylinder_mesh(root, "PlazaFoundationSkirt", 6.5, 7.0, 4.2, Vector3(0.0, -2.06, 0.0), stone_trim_mat, 8)
	_add_cylinder_mesh(root, "PlazaPaving", 6.1, 6.4, 0.24, Vector3(0.0, 0.12, 0.0), flagstone_mat, 8)
	_add_cylinder_mesh(root, "PlazaInnerMedallion", 2.3, 2.45, 0.08, Vector3(0.0, 0.27, 0.0), stone_trim_mat, 8)
	_add_box_mesh(root, "PlazaApproachStep", Vector3(4.2, 0.14, 1.35), Vector3(0.0, 0.07, 6.45), stone_trim_mat)
	_add_box_collider(colliders, "PlazaApproachStepCol", Vector3(4.2, 0.14, 1.35), Vector3(0.0, 0.07, 6.45))

	var plaza_col: CollisionShape3D = CollisionShape3D.new()
	plaza_col.name = "PlazaFloorCol"
	var plaza_cyl: CylinderShape3D = CylinderShape3D.new()
	plaza_cyl.radius = 6.3
	plaza_cyl.height = 0.48
	plaza_col.shape = plaza_cyl
	plaza_col.position = Vector3(0.0, 0.0, 0.0)
	colliders.add_child(plaza_col)

	# 2. Wooden boundary arch framing the approach edge (z = +5.2)
	var arch_z: float = 5.1
	var arch_half_w: float = 2.25
	_add_cylinder_mesh(root, "ArchPillarL", 0.24, 0.30, 4.3, Vector3(-arch_half_w, 2.15, arch_z), dark_wood_mat, 8)
	_add_cylinder_mesh(root, "ArchPillarR", 0.24, 0.30, 4.3, Vector3(arch_half_w, 2.15, arch_z), dark_wood_mat, 8)
	_add_box_mesh(root, "ArchPlinthL", Vector3(0.85, 0.45, 0.85), Vector3(-arch_half_w, 0.22, arch_z), stone_trim_mat)
	_add_box_mesh(root, "ArchPlinthR", Vector3(0.85, 0.45, 0.85), Vector3(arch_half_w, 0.22, arch_z), stone_trim_mat)
	_add_box_mesh(root, "ArchLowerBeam", Vector3(5.4, 0.28, 0.36), Vector3(0.0, 3.45, arch_z), dark_wood_mat)
	_add_box_mesh(root, "ArchTopLintel", Vector3(6.2, 0.36, 0.56), Vector3(0.0, 4.25, arch_z), dark_wood_mat)
	# Weather-cap roof along the lintel
	var cap_mesh: PrismMesh = PrismMesh.new()
	cap_mesh.size = Vector3(0.96, 0.45, 6.5)
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.name = "ArchRoofCap"
	cap.mesh = cap_mesh
	cap.material_override = slate_mat
	cap.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	cap.position = Vector3(0.0, 4.65, arch_z)
	root.add_child(cap)

	_add_box_collider(colliders, "ArchPillarLCol", Vector3(0.9, 4.4, 0.9), Vector3(-arch_half_w, 2.2, arch_z))
	_add_box_collider(colliders, "ArchPillarRCol", Vector3(0.9, 4.4, 0.9), Vector3(arch_half_w, 2.2, arch_z))

	# Hanging neutral cloth frontier banners (gently swaying in wind)
	for side_sign in [-1.0, 1.0]:
		var banner_pivot: Node3D = Node3D.new()
		banner_pivot.name = "FrontierBanner_%s" % ("L" if side_sign < 0.0 else "R")
		banner_pivot.position = Vector3(side_sign * 1.45, 3.30, arch_z)
		root.add_child(banner_pivot)
		_add_box_mesh(banner_pivot, "Cloth", Vector3(0.46, 1.15, 0.05), Vector3(0.0, -0.58, 0.0), banner_mat)
		_swaying_props.append({
			"node": banner_pivot,
			"phase": float(civ_id.hash() % 50) * 0.13 + side_sign * 1.1,
			"amp": 0.11,
			"base_rot": Vector3.ZERO,
		})

	# 3. Four weathered stacked stone cairns marking the neutral perimeter
	var cairn_angles: Array[float] = [-2.45, -0.95, 0.95, 2.45]
	for c_idx in range(cairn_angles.size()):
		var ang: float = cairn_angles[c_idx]
		var cx: float = sin(ang) * 5.25
		var cz: float = cos(ang) * 5.25
		var cairn_pos: Vector3 = Vector3(cx, 0.24, cz)
		_build_stone_cairn(root, "StoneCairn_%d" % c_idx, cairn_pos, stone_trim_mat)
		_add_box_collider(colliders, "CairnCol_%d" % c_idx, Vector3(1.0, 1.3, 1.0), cairn_pos + Vector3(0.0, 0.65, 0.0))

	# 4. Warm lantern / torch posts flanking the frontier clearing
	_build_lantern_post(root, "FrontierTorchL", Vector3(-3.65, 0.24, 3.65), Color(1.0, 0.72, 0.34), 2.4, 10.5, 0.5)
	_build_lantern_post(root, "FrontierTorchR", Vector3(3.65, 0.24, 3.65), Color(1.0, 0.72, 0.34), 2.4, 10.5, 2.2)
	_build_lantern_post(root, "FrontierTorchRear", Vector3(0.0, 0.24, -4.65), Color(1.0, 0.72, 0.34), 2.2, 9.5, 4.1)

	# 5. Grounded perimeter flora/rock accents framing the neutral frontier clearing
	var tree_prop_path: String = PROP_BLOSSOM_PATH if civ_id == "civ_sur" else PROP_PINE_PATH
	_add_prop_billboard(root, "FrontierTreeL", tree_prop_path, Vector3(-7.4, 0.0, -3.2), 6.0)
	_add_prop_billboard(root, "FrontierTreeR", tree_prop_path, Vector3(7.4, 0.0, -2.8), 6.0)
	_add_prop_billboard(root, "FrontierRocksL", PROP_ROCKS_PATH, Vector3(-6.4, 0.0, 4.2), 6.0)
	_add_prop_billboard(root, "FrontierRocksR", PROP_ROCKS_PATH, Vector3(6.4, 0.0, 4.0), 6.0)

	# 6. Readable carved wooden signpost (a1_civilization_placeholder — strictly non-canon frontier)
	var sign_interactable: Interactable3DClass = Interactable3DClass.new()
	sign_interactable.name = "FrontierSignpost"
	sign_interactable.position = Vector3(0.0, 0.28, -1.65)
	sign_interactable.prompt_label = "Leer cartel fronterizo"
	sign_interactable.prompt_height_offset = 2.4
	sign_interactable.interaction_radius = 2.5
	sign_interactable.dialogue_id = "a1_civilization_placeholder"
	sign_interactable.fallback_dialogue_lines = [
		{
			"speaker": "Cartel fronterizo (" + sector_name + ")",
			"text": "Territorio fronterizo en exploración. Los caminos hacia esta civilización abrirán pronto.",
			"voice": "npc",
		},
		{
			"speaker": "Cartel fronterizo (" + sector_name + ")",
			"text": "Los mojones de piedra señalan los límites de una zona todavía sin cartografiar en el sector %s de Isla A1." % sector_name,
			"voice": "npc",
		},
	]
	_build_wooden_signpost_mesh(sign_interactable, "Civilización (Por determinar)\nTerritorio fronterizo (Próximamente)")
	root.add_child(sign_interactable)


func _build_stone_cairn(parent: Node3D, cairn_name: String, local_pos: Vector3, stone_mat: StandardMaterial3D) -> void:
	var cairn: Node3D = Node3D.new()
	cairn.name = cairn_name
	cairn.position = local_pos
	parent.add_child(cairn)

	_add_cylinder_mesh(cairn, "Stone0", 0.44, 0.56, 0.34, Vector3(0.0, 0.17, 0.0), stone_mat, 7)
	_add_cylinder_mesh(cairn, "Stone1", 0.34, 0.42, 0.28, Vector3(0.03, 0.47, -0.02), stone_mat, 7)
	_add_cylinder_mesh(cairn, "Stone2", 0.23, 0.30, 0.24, Vector3(-0.02, 0.72, 0.03), stone_mat, 7)
	_add_cylinder_mesh(cairn, "Stone3", 0.13, 0.19, 0.20, Vector3(0.01, 0.93, 0.0), stone_mat, 6)


# ==============================================================================
# 3. THREE EXTERIOR TELEPORT OBELISKS (tp_noroeste, tp_este, tp_sur)
# ==============================================================================

func _build_exterior_obelisk(
	terrain: Node,
	tp_id: String,
	tp_display_name: String,
	world_xz: Vector2
) -> void:
	var ground_y: float = _sample_height(terrain, world_xz.x, world_xz.y)
	var to_center: Vector2 = (-world_xz).normalized()
	if to_center.length_squared() < 0.01:
		to_center = Vector2(0.0, 1.0)

	var anchor: Node3D = Node3D.new()
	anchor.name = "ObeliskSite_" + tp_id.to_pascal_case()
	anchor.position = Vector3(world_xz.x, ground_y, world_xz.y)
	anchor.rotation.y = atan2(to_center.x, to_center.y)
	add_child(anchor)

	# Small circular paved stone clearing beneath the obelisk with deep slope skirt + stone floor collider
	var flagstone_mat: StandardMaterial3D = _materials["frontier_stone"] as StandardMaterial3D
	var trim_mat: StandardMaterial3D = _materials["quay_stone"] as StandardMaterial3D
	_add_cylinder_mesh(anchor, "ObeliskGroundSkirt", 3.35, 3.85, 3.6, Vector3(0.0, -1.80, 0.0), trim_mat, 8)
	_add_cylinder_mesh(anchor, "ObeliskApron", 3.25, 3.40, 0.18, Vector3(0.0, 0.09, 0.0), flagstone_mat, 8)

	var apron_body: StaticBody3D = StaticBody3D.new()
	apron_body.name = "ObeliskApronStoneBody"
	apron_body.collision_layer = WORLD_COLLISION_LAYER
	apron_body.collision_mask = 0
	apron_body.set_meta("surface_type", "stone")
	apron_body.add_to_group("surface_stone")
	var apron_col: CollisionShape3D = CollisionShape3D.new()
	apron_col.name = "ObeliskApronCol"
	var apron_cyl: CylinderShape3D = CylinderShape3D.new()
	apron_cyl.radius = 3.35
	apron_cyl.height = 0.24
	apron_col.shape = apron_cyl
	apron_col.position = Vector3(0.0, 0.06, 0.0)
	apron_body.add_child(apron_col)
	anchor.add_child(apron_body)

	_add_prop_billboard(anchor, "ObeliskRocksL", PROP_ROCKS_PATH, Vector3(-4.4, 0.0, -2.2), 6.0)
	_add_prop_billboard(anchor, "ObeliskRocksR", PROP_ROCKS_PATH, Vector3(4.4, 0.0, -2.0), 6.0)

	var obelisk: TeleportObeliskClass = TeleportObeliskClass.new()
	obelisk.name = tp_id.to_pascal_case()
	obelisk.position = Vector3(0.0, 0.16, 0.0)
	obelisk.teleport_id = tp_id
	obelisk.display_name = tp_display_name
	obelisk.target_scene = OVERWORLD_SCENE_PATH
	obelisk.is_exterior_beacon = true
	obelisk.map_ui_node = _map_ui_ref
	obelisk.fast_travel_requested.connect(_on_obelisk_fast_travel_requested)
	obelisk.obelisk_discovered.connect(_on_obelisk_discovered)
	anchor.add_child(obelisk)

	obelisks[tp_id] = obelisk
	landmark_positions[tp_id] = anchor.position

	var spawn_world: Vector3 = _local_to_world(anchor, Vector3(0.0, 0.0, 3.1))
	spawn_world.y = _sample_height(terrain, spawn_world.x, spawn_world.z) + 0.25
	spawn_points[tp_id] = spawn_world


func _on_obelisk_fast_travel_requested(teleport_id: String) -> void:
	fast_travel_requested.emit(teleport_id)


func _on_obelisk_discovered(teleport_id: String, obelisk_display_name: String) -> void:
	obelisk_discovered.emit(teleport_id, obelisk_display_name)


# ==============================================================================
# 4. CASA DEL SER MISTERIOSO (Northeast Cape, u = 0.620, v = 0.085)
# ==============================================================================

func _build_mysterious_house(terrain: Node, world_xz: Vector2) -> void:
	var ground_y: float = _sample_height(terrain, world_xz.x, world_xz.y)
	# Face the cabin inland (south-southwest toward the cape trail) while backing toward the northern sea!
	var sea_dir: Vector2 = _find_seaward_direction(terrain, world_xz.x, world_xz.y, Vector2(0.18, -0.98).normalized())
	var approach_dir: Vector2 = (-sea_dir).normalized()

	var root: Node3D = Node3D.new()
	root.name = "CasaDelSerMisterioso"
	root.position = Vector3(world_xz.x, ground_y, world_xz.y)
	root.rotation.y = atan2(approach_dir.x, approach_dir.y)
	add_child(root)

	landmark_positions["casa_ser_misterioso"] = root.position
	spawn_points["casa_ser_misterioso"] = _local_to_world(root, Vector3(0.0, 0.35, 6.2))

	var stone_mat: StandardMaterial3D = _materials["quay_stone"] as StandardMaterial3D
	var dark_stone_mat: StandardMaterial3D = _materials["dark_basalt"] as StandardMaterial3D
	var timber_mat: StandardMaterial3D = _materials["charred_timber"] as StandardMaterial3D
	var plank_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
	var slate_mat: StandardMaterial3D = _materials["roof_slate"] as StandardMaterial3D
	var iron_mat: StandardMaterial3D = _materials["wrought_iron"] as StandardMaterial3D
	var window_amber_mat: StandardMaterial3D = _materials["window_amber_glow"] as StandardMaterial3D
	var window_cyan_mat: StandardMaterial3D = _materials["window_cyan_glow"] as StandardMaterial3D

	var colliders: StaticBody3D = StaticBody3D.new()
	colliders.name = "MysteriousHouseStoneBody"
	colliders.collision_layer = WORLD_COLLISION_LAYER
	colliders.collision_mask = 0
	colliders.set_meta("surface_type", "stone")
	colliders.add_to_group("surface_stone")
	root.add_child(colliders)

	var porch_wood_body: StaticBody3D = StaticBody3D.new()
	porch_wood_body.name = "MysteriousPorchWoodBody"
	porch_wood_body.collision_layer = WORLD_COLLISION_LAYER
	porch_wood_body.collision_mask = 0
	porch_wood_body.set_meta("surface_type", "wood")
	porch_wood_body.add_to_group("surface_wood")
	root.add_child(porch_wood_body)

	# 1. Cliff-hugging stone terrace & approach stepping stones
	_add_box_mesh(root, "CapeTerraceFoundation", Vector3(11.4, 6.0, 9.6), Vector3(0.0, -2.98, 0.4), dark_stone_mat)
	_add_box_mesh(root, "CapeTerraceTop", Vector3(11.0, 0.24, 9.2), Vector3(0.0, 0.12, 0.4), stone_mat)
	_add_box_collider(colliders, "TerraceFloorCol", Vector3(11.0, 0.5, 9.2), Vector3(0.0, -0.02, 0.4))
	_add_box_mesh(root, "TerraceEntryStep", Vector3(3.6, 0.14, 1.15), Vector3(0.0, 0.07, 5.45), stone_mat)
	_add_box_collider(colliders, "TerraceEntryStepCol", Vector3(3.6, 0.14, 1.15), Vector3(0.0, 0.07, 5.45))

	# Low weathered perimeter parapet blocks along the cliffside edges
	_add_box_mesh(root, "CliffWallBack", Vector3(10.8, 0.78, 0.55), Vector3(0.0, 0.58, -3.95), dark_stone_mat)
	_add_box_mesh(root, "CliffWallL", Vector3(0.55, 0.72, 8.6), Vector3(-5.25, 0.54, 0.35), dark_stone_mat)
	_add_box_mesh(root, "CliffWallR", Vector3(0.55, 0.72, 8.6), Vector3(5.25, 0.54, 0.35), dark_stone_mat)
	_add_box_collider(colliders, "ParapetBackCol", Vector3(11.0, 1.4, 0.7), Vector3(0.0, 0.8, -3.95))
	_add_box_collider(colliders, "ParapetLCol", Vector3(0.7, 1.4, 8.8), Vector3(-5.25, 0.8, 0.35))
	_add_box_collider(colliders, "ParapetRCol", Vector3(0.7, 1.4, 8.8), Vector3(5.25, 0.8, 0.35))

	# 2. Solitary Dark-Timber & Slate Cabin Body
	var cabin_w: float = 6.6
	var cabin_h: float = 3.35
	var cabin_d: float = 5.2
	var cabin_z: float = -0.65

	# Stone wainscoting base + charred dark-timber upper walls
	_add_box_mesh(root, "CabinStoneBase", Vector3(cabin_w + 0.18, 0.92, cabin_d + 0.18), Vector3(0.0, 0.68, cabin_z), dark_stone_mat)
	_add_box_mesh(root, "CabinTimberBody", Vector3(cabin_w, cabin_h, cabin_d), Vector3(0.0, 0.24 + cabin_h * 0.5, cabin_z), timber_mat)
	_add_box_collider(colliders, "CabinBodyCol", Vector3(cabin_w + 0.25, 4.4, cabin_d + 0.25), Vector3(0.0, 2.2, cabin_z))

	# Corner timber pilaster beams
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box_mesh(
				root,
				"CabinBeam_%d_%d" % [int(sx), int(sz)],
				Vector3(0.32, cabin_h + 0.12, 0.32),
				Vector3(sx * (cabin_w * 0.5), 0.24 + cabin_h * 0.5, cabin_z + sz * (cabin_d * 0.5)),
				plank_mat
			)

	# Steep pitched dark-slate gable roof
	var roof_mesh: PrismMesh = PrismMesh.new()
	roof_mesh.size = Vector3(cabin_w + 1.45, 2.65, cabin_d + 1.50)
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.name = "CabinSlateRoof"
	roof.mesh = roof_mesh
	roof.material_override = slate_mat
	roof.position = Vector3(0.0, 0.24 + cabin_h + 1.24, cabin_z)
	root.add_child(roof)

	# Ridge beam & decorative arcane gable finial
	_add_box_mesh(root, "RoofRidgeBeam", Vector3(0.24, 0.26, cabin_d + 1.72), Vector3(0.0, 0.24 + cabin_h + 2.52, cabin_z), plank_mat)

	# Tall weathered stone chimney (right-rear slope)
	_add_box_mesh(root, "StoneChimney", Vector3(0.95, 5.8, 0.95), Vector3(2.35, 3.15, cabin_z - 1.35), dark_stone_mat)
	_add_box_mesh(root, "ChimneyCap", Vector3(1.18, 0.22, 1.18), Vector3(2.35, 6.12, cabin_z - 1.35), slate_mat)
	_add_box_collider(colliders, "ChimneyCol", Vector3(1.1, 3.2, 1.1), Vector3(2.35, 1.6, cabin_z - 1.35))

	# 3. Covered Wooden Front Porch (z = +1.95 .. +3.75)
	_add_box_mesh(root, "PorchDeck", Vector3(4.2, 0.24, 1.95), Vector3(0.0, 0.34, 2.85), plank_mat)
	_add_box_mesh(root, "PorchStep", Vector3(2.8, 0.16, 0.65), Vector3(0.0, 0.20, 4.05), stone_mat)
	_add_box_collider(porch_wood_body, "PorchDeckCol", Vector3(4.2, 0.24, 1.95), Vector3(0.0, 0.34, 2.85))
	_add_box_collider(colliders, "PorchStepCol", Vector3(2.8, 0.16, 0.65), Vector3(0.0, 0.20, 4.05))
	_add_cylinder_mesh(root, "PorchPostL", 0.13, 0.15, 2.75, Vector3(-1.85, 1.80, 3.55), plank_mat, 8)
	_add_cylinder_mesh(root, "PorchPostR", 0.13, 0.15, 2.75, Vector3(1.85, 1.80, 3.55), plank_mat, 8)
	_add_box_collider(colliders, "PorchPostLCol", Vector3(0.42, 2.8, 0.42), Vector3(-1.85, 1.6, 3.55))
	_add_box_collider(colliders, "PorchPostRCol", Vector3(0.42, 2.8, 0.42), Vector3(1.85, 1.6, 3.55))

	# Slanted porch eave canopy
	var porch_roof: MeshInstance3D = MeshInstance3D.new()
	porch_roof.name = "PorchCanopy"
	var porch_roof_mesh: BoxMesh = BoxMesh.new()
	porch_roof_mesh.size = Vector3(4.7, 0.20, 2.35)
	porch_roof.mesh = porch_roof_mesh
	porch_roof.material_override = slate_mat
	porch_roof.position = Vector3(0.0, 3.28, 2.85)
	porch_roof.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	root.add_child(porch_roof)

	# 4. Iron-bound enigmatic locked front door + faintly glowing cyan lintel sigil
	var door_z: float = cabin_z + cabin_d * 0.5 + 0.06
	_add_box_mesh(root, "DoorFrame", Vector3(1.52, 2.38, 0.22), Vector3(0.0, 1.60, door_z), plank_mat)
	_add_box_mesh(root, "LockedDoorLeaf", Vector3(1.22, 2.18, 0.12), Vector3(0.0, 1.52, door_z + 0.06), timber_mat)
	_add_box_mesh(root, "DoorIronBandTop", Vector3(1.18, 0.10, 0.15), Vector3(0.0, 2.10, door_z + 0.08), iron_mat)
	_add_box_mesh(root, "DoorIronBandBot", Vector3(1.18, 0.10, 0.15), Vector3(0.0, 0.96, door_z + 0.08), iron_mat)
	_add_cylinder_mesh(root, "DoorKnocker", 0.10, 0.10, 0.06, Vector3(0.36, 1.48, door_z + 0.14), iron_mat, 10, Vector3(PI * 0.5, 0.0, 0.0))

	# Pulsing cyan arcane seal carved into the door lintel
	_mysterious_sigil_mat = StandardMaterial3D.new()
	_mysterious_sigil_mat.albedo_color = Color(0.28, 0.90, 1.0)
	_mysterious_sigil_mat.emission_enabled = true
	_mysterious_sigil_mat.emission = Color(0.22, 0.88, 1.0)
	_mysterious_sigil_mat.emission_energy_multiplier = 2.2
	_add_box_mesh(root, "ArcaneLintelSigil", Vector3(0.36, 0.36, 0.08), Vector3(0.0, 2.86, door_z + 0.08), _mysterious_sigil_mat, Vector3(0.0, 0.0, PI * 0.25))

	# 5. Eerily lit mullioned windows (amber + faint cyan glow from within)
	_build_cabin_window(root, "WindowFrontL", Vector3(-2.10, 1.92, door_z + 0.04), Vector3.ZERO, window_amber_mat, plank_mat)
	_build_cabin_window(root, "WindowFrontR", Vector3(2.10, 1.92, door_z + 0.04), Vector3.ZERO, window_cyan_mat, plank_mat)
	_build_cabin_window(root, "WindowSideL", Vector3(-cabin_w * 0.5 - 0.04, 1.92, cabin_z), Vector3(0.0, -PI * 0.5, 0.0), window_amber_mat, plank_mat)
	_build_cabin_window(root, "WindowSideR", Vector3(cabin_w * 0.5 + 0.04, 1.92, cabin_z), Vector3(0.0, PI * 0.5, 0.0), window_cyan_mat, plank_mat)

	# 6. Flickering Cyan & Amber Lanterns around the cabin and cape terrace
	_build_lantern_post(root, "MysteriousAmberLanternL", Vector3(-3.85, 0.24, 3.65), Color(1.0, 0.72, 0.32), 2.5, 10.5, 0.8)
	_build_lantern_post(root, "MysteriousAmberLanternR", Vector3(3.85, 0.24, 3.65), Color(1.0, 0.72, 0.32), 2.5, 10.5, 2.7)
	_build_arcane_cyan_pillar_lantern(root, "MysteriousCyanLanternL", Vector3(-4.35, 0.24, -2.95), 1.4)
	_build_arcane_cyan_pillar_lantern(root, "MysteriousCyanLanternR", Vector3(4.35, 0.24, -2.95), 3.9)

	# 7. Swaying Arcane Wind Chime hanging from porch eave + drifting arcane particles + windswept headland foliage
	_build_arcane_wind_chime(root, Vector3(-1.35, 2.95, 3.45))
	_build_mysterious_house_particles(root)
	_add_prop_billboard(root, "CapePineL", PROP_PINE_PATH, Vector3(-6.8, 0.0, -2.4), 6.0)
	_add_prop_billboard(root, "CapePineR", PROP_PINE_PATH, Vector3(6.8, 0.0, -1.6), 6.0)
	_add_prop_billboard(root, "CapeRocksL", PROP_ROCKS_PATH, Vector3(-6.6, 0.0, 3.8), 6.0)
	_add_prop_billboard(root, "CapeRocksR", PROP_ROCKS_PATH, Vector3(6.6, 0.0, 3.6), 6.0)

	# 8. Enigmatic Locked Front Door Interactable ([E] Puerta misteriosa -> a1_mysterious_house_door)
	var door_interactable: Interactable3DClass = Interactable3DClass.new()
	door_interactable.name = "MysteriousDoorInteractable"
	door_interactable.position = Vector3(0.0, 0.46, 2.95)
	door_interactable.prompt_label = "Puerta misteriosa"
	door_interactable.prompt_height_offset = 2.45
	door_interactable.interaction_radius = 2.4
	door_interactable.dialogue_id = "a1_mysterious_house_door"
	door_interactable.fallback_dialogue_lines = [
		{
			"speaker": "Puerta misteriosa",
			"text": "La pesada puerta de madera oscura está cerrada a cal y canto. Un leve resplandor cian late bajo el dintel.",
			"voice": "spectral",
		},
		{
			"speaker": "{player_name}",
			"text": "Nadie responde... pero al otro lado se siente una presencia observando en completo silencio.",
			"voice": "player",
		},
	]
	door_interactable.interacted.connect(_on_mysterious_door_interacted)
	root.add_child(door_interactable)


func _on_mysterious_door_interacted(_player: Node) -> void:
	var audio_mgr: Node = get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_door_knock"):
		audio_mgr.call("play_door_knock")
	if _mysterious_sigil_mat != null and is_inside_tree():
		var tw: Tween = create_tween()
		tw.tween_property(_mysterious_sigil_mat, "emission_energy_multiplier", 7.5, 0.14)
		tw.tween_property(_mysterious_sigil_mat, "emission_energy_multiplier", 2.2, 0.85)


func _build_cabin_window(
	parent: Node3D,
	win_name: String,
	local_pos: Vector3,
	local_rot: Vector3,
	glass_mat: StandardMaterial3D,
	frame_mat: StandardMaterial3D
) -> void:
	var win: Node3D = Node3D.new()
	win.name = win_name
	win.position = local_pos
	win.rotation = local_rot
	parent.add_child(win)

	_add_box_mesh(win, "Frame", Vector3(1.06, 1.18, 0.12), Vector3.ZERO, frame_mat)
	_add_box_mesh(win, "Glass", Vector3(0.84, 0.94, 0.14), Vector3.ZERO, glass_mat)
	_add_box_mesh(win, "MullionV", Vector3(0.07, 0.96, 0.16), Vector3.ZERO, frame_mat)
	_add_box_mesh(win, "MullionH", Vector3(0.86, 0.07, 0.16), Vector3.ZERO, frame_mat)
	_add_box_mesh(win, "Sill", Vector3(1.18, 0.12, 0.24), Vector3(0.0, -0.62, 0.06), frame_mat)


func _build_arcane_cyan_pillar_lantern(parent: Node3D, node_name: String, local_pos: Vector3, phase: float) -> void:
	var pillar: Node3D = Node3D.new()
	pillar.name = node_name
	pillar.position = local_pos
	parent.add_child(pillar)

	var dark_stone: StandardMaterial3D = _materials["dark_basalt"] as StandardMaterial3D
	var cyan_glass: StandardMaterial3D = _materials["cyan_lantern_glow"] as StandardMaterial3D
	var iron_mat: StandardMaterial3D = _materials["wrought_iron"] as StandardMaterial3D

	_add_cylinder_mesh(pillar, "StonePedestal", 0.26, 0.34, 1.35, Vector3(0.0, 0.675, 0.0), dark_stone, 6)
	_add_box_mesh(pillar, "ArcaneCage", Vector3(0.36, 0.44, 0.36), Vector3(0.0, 1.58, 0.0), cyan_glass)
	_add_box_mesh(pillar, "Cap", Vector3(0.46, 0.10, 0.46), Vector3(0.0, 1.84, 0.0), iron_mat)

	var light: OmniLight3D = OmniLight3D.new()
	light.name = "CyanLanternLight"
	light.position = Vector3(0.0, 1.62, 0.0)
	light.light_color = Color(0.24, 0.90, 1.0)
	light.light_energy = 2.4
	light.omni_range = 10.5
	light.omni_attenuation = 1.45
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 65.0
	light.distance_fade_length = 24.0
	pillar.add_child(light)

	_flicker_lights.append({
		"node": light,
		"base_energy": 2.35,
		"amplitude": 0.55,
		"speed": 2.2,
		"phase": phase,
	})


func _build_arcane_wind_chime(parent: Node3D, local_pos: Vector3) -> void:
	var chime: Node3D = Node3D.new()
	chime.name = "ArcaneWindChime"
	chime.position = local_pos
	parent.add_child(chime)

	var iron_mat: StandardMaterial3D = _materials["wrought_iron"] as StandardMaterial3D
	var cyan_glow: StandardMaterial3D = _materials["cyan_lantern_glow"] as StandardMaterial3D

	_add_cylinder_mesh(chime, "TopRing", 0.16, 0.16, 0.05, Vector3(0.0, -0.05, 0.0), iron_mat, 8)
	var tube_offsets: Array[Vector3] = [
		Vector3(-0.10, -0.34, 0.0),
		Vector3(0.10, -0.38, 0.0),
		Vector3(0.0, -0.36, -0.10),
		Vector3(0.0, -0.44, 0.10),
	]
	for idx in range(tube_offsets.size()):
		var off: Vector3 = tube_offsets[idx]
		_add_cylinder_mesh(chime, "ChimeTube_%d" % idx, 0.022, 0.022, 0.42 + float(idx) * 0.06, off, cyan_glow if idx == 3 else iron_mat, 6)

	_swaying_props.append({
		"node": chime,
		"phase": 0.9,
		"amp": 0.16,
		"base_rot": Vector3.ZERO,
	})


func _build_mysterious_house_particles(parent: Node3D) -> void:
	# Ethereal cyan & pale-amber wind-chime motes drifting around the headland cabin
	var motes: GPUParticles3D = GPUParticles3D.new()
	motes.name = "ArcaneWindChimeParticles"
	motes.position = Vector3(0.0, 2.4, 0.6)
	motes.amount = 24
	motes.lifetime = 4.2
	motes.preprocess = 2.0
	motes.visibility_aabb = AABB(Vector3(-8.0, -3.0, -8.0), Vector3(16.0, 9.0, 16.0))
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proc_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc_mat.emission_box_extents = Vector3(5.2, 2.0, 4.4)
	proc_mat.gravity = Vector3(0.35, 0.18, 0.20)
	proc_mat.initial_velocity_min = 0.25
	proc_mat.initial_velocity_max = 0.65
	proc_mat.direction = Vector3(0.7, 0.35, 0.45)
	proc_mat.spread = 35.0
	proc_mat.scale_min = 0.6
	proc_mat.scale_max = 1.35

	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.28, 0.92, 1.0, 0.0),
		Color(0.32, 0.95, 1.0, 0.85),
		Color(1.0, 0.84, 0.48, 0.70),
		Color(0.45, 0.72, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.70, 1.0])
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	proc_mat.color_ramp = grad_tex
	motes.process_material = proc_mat

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var quad_mat: StandardMaterial3D = StandardMaterial3D.new()
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad_mat.vertex_color_use_as_albedo = true
	quad.material = quad_mat
	motes.draw_pass_1 = quad
	parent.add_child(motes)

	# Subtle chimney wisp rising from the stone hearth
	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.name = "ChimneyWispParticles"
	smoke.position = Vector3(2.35, 6.28, -2.0)
	smoke.amount = 10
	smoke.lifetime = 3.6
	smoke.preprocess = 1.5
	smoke.visibility_aabb = AABB(Vector3(-3.0, -1.0, -3.0), Vector3(6.0, 8.0, 6.0))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var smoke_proc: ParticleProcessMaterial = ParticleProcessMaterial.new()
	smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smoke_proc.emission_sphere_radius = 0.22
	smoke_proc.gravity = Vector3(0.45, 0.85, 0.25)
	smoke_proc.scale_min = 0.7
	smoke_proc.scale_max = 1.9
	var s_grad: Gradient = Gradient.new()
	s_grad.colors = PackedColorArray([
		Color(0.72, 0.86, 0.96, 0.0),
		Color(0.68, 0.84, 0.96, 0.30),
		Color(0.55, 0.70, 0.88, 0.0),
	])
	s_grad.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	var s_tex: GradientTexture1D = GradientTexture1D.new()
	s_tex.gradient = s_grad
	smoke_proc.color_ramp = s_tex
	smoke.process_material = smoke_proc

	var s_quad: QuadMesh = QuadMesh.new()
	s_quad.size = Vector2(0.48, 0.48)
	var s_mat: StandardMaterial3D = StandardMaterial3D.new()
	s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.vertex_color_use_as_albedo = true
	s_quad.material = s_mat
	smoke.draw_pass_1 = s_quad
	parent.add_child(smoke)


# ==============================================================================
# SHARED PROPS (LANTERN POSTS, SIGNPOSTS, PRIMITIVE BUILDERS)
# ==============================================================================

func _build_lantern_post(
	parent: Node3D,
	post_name: String,
	local_pos: Vector3,
	light_color: Color,
	energy: float,
	omni_range: float,
	phase: float
) -> void:
	var post: Node3D = Node3D.new()
	post.name = post_name
	post.position = local_pos
	parent.add_child(post)

	var used_sprite: bool = false
	if ResourceLoader.exists(PROP_LANTERN_PATH):
		var res: Resource = ResourceLoader.load(PROP_LANTERN_PATH)
		if res is Texture2D:
			used_sprite = true
			var tex: Texture2D = res as Texture2D
			var spr: Sprite3D = Sprite3D.new()
			spr.name = "LanternBillboard"
			spr.texture = tex
			var tex_h: float = maxf(float(tex.get_height()), 1.0)
			var px_size: float = 0.03125
			if tex_h * px_size < 1.8 or tex_h * px_size > 4.2:
				px_size = 2.95 / tex_h
			spr.pixel_size = px_size
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			spr.alpha_scissor_threshold = 0.5
			spr.shaded = true
			spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			# 128x128 prop_lantern.png has 6px (0.15 m) transparent bottom margin; anchor cleanly flush on ground
			spr.position = Vector3(0.0, (tex_h * px_size) * 0.5 - 0.16, 0.0)
			post.add_child(spr)

	if not used_sprite:
		var wood_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
		var iron_mat: StandardMaterial3D = _materials["wrought_iron"] as StandardMaterial3D
		var glow_mat: StandardMaterial3D = _materials["amber_lantern_glow"] as StandardMaterial3D
		_add_cylinder_mesh(post, "Post", 0.09, 0.12, 2.75, Vector3(0.0, 1.375, 0.0), wood_mat, 6)
		_add_box_mesh(post, "BracketArm", Vector3(0.10, 0.10, 0.62), Vector3(0.0, 2.64, 0.24), iron_mat)
		_add_box_mesh(post, "LanternBox", Vector3(0.28, 0.38, 0.28), Vector3(0.0, 2.34, 0.48), glow_mat)
		_add_box_mesh(post, "LanternCap", Vector3(0.36, 0.08, 0.36), Vector3(0.0, 2.56, 0.48), iron_mat)

	var light: OmniLight3D = OmniLight3D.new()
	light.name = "LanternOmniLight"
	light.position = Vector3(0.0, 2.30 if used_sprite else 2.38, 0.0 if used_sprite else 0.38)
	light.light_color = light_color
	light.light_energy = energy
	light.omni_range = omni_range
	light.omni_attenuation = 1.45
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 65.0
	light.distance_fade_length = 25.0
	post.add_child(light)

	_flicker_lights.append({
		"node": light,
		"base_energy": energy,
		"amplitude": 0.28,
		"speed": 4.4,
		"phase": phase,
	})


func _build_wooden_signpost_mesh(parent: Node3D, plaque_caption: String) -> void:
	var used_sprite: bool = false
	if ResourceLoader.exists(PROP_SIGNPOST_PATH):
		var res: Resource = ResourceLoader.load(PROP_SIGNPOST_PATH)
		if res is Texture2D:
			used_sprite = true
			var tex: Texture2D = res as Texture2D
			var spr: Sprite3D = Sprite3D.new()
			spr.name = "SignpostBillboard"
			spr.texture = tex
			var tex_h: float = maxf(float(tex.get_height()), 1.0)
			var px_size: float = 0.03125
			if tex_h * px_size < 1.3 or tex_h * px_size > 2.6:
				px_size = 1.95 / tex_h
			spr.pixel_size = px_size
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			spr.shaded = true
			spr.position = Vector3(0.0, (tex_h * px_size) * 0.5, 0.0)
			parent.add_child(spr)

	if not used_sprite:
		var wood_mat: StandardMaterial3D = _materials["dark_timber"] as StandardMaterial3D
		var board_mat: StandardMaterial3D = _materials["pier_planks"] as StandardMaterial3D
		var slate_mat: StandardMaterial3D = _materials["roof_slate"] as StandardMaterial3D
		_add_cylinder_mesh(parent, "SignPost", 0.09, 0.11, 1.55, Vector3(0.0, 0.775, 0.0), wood_mat, 6)
		_add_box_mesh(parent, "SignBoard", Vector3(1.45, 0.76, 0.12), Vector3(0.0, 1.38, 0.04), board_mat)
		_add_box_mesh(parent, "SignWeatherCap", Vector3(1.60, 0.10, 0.30), Vector3(0.0, 1.80, 0.04), slate_mat)

	# Crisp carved wooden plaque label mounted cleanly on the board face
	var plaque: Label3D = Label3D.new()
	plaque.name = "SignPlaqueLabel"
	plaque.text = plaque_caption
	plaque.pixel_size = 0.0042
	plaque.font_size = 24
	plaque.outline_size = 6
	plaque.modulate = Color(0.96, 0.93, 0.84, 0.96)
	plaque.outline_modulate = Color(0.09, 0.06, 0.04, 0.95)
	plaque.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if used_sprite else BaseMaterial3D.BILLBOARD_DISABLED
	plaque.position = Vector3(0.0, 1.38 if not used_sprite else 1.58, 0.12)
	parent.add_child(plaque)


func _add_prop_billboard(
	parent: Node3D,
	prop_name: String,
	texture_path: String,
	local_pos: Vector3,
	bottom_margin_px: float = 6.0
) -> Sprite3D:
	if not ResourceLoader.exists(texture_path):
		return null
	var res: Resource = ResourceLoader.load(texture_path)
	if not (res is Texture2D):
		return null
	var tex: Texture2D = res as Texture2D
	var spr: Sprite3D = Sprite3D.new()
	spr.name = prop_name
	spr.texture = tex
	const UNIFIED_PIXEL_SIZE: float = 0.03125
	var tex_h: float = maxf(float(tex.get_height()), 1.0)
	spr.pixel_size = UNIFIED_PIXEL_SIZE
	spr.centered = true
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.alpha_scissor_threshold = 0.5
	spr.shaded = true
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.position = local_pos + Vector3(0.0, (tex_h * 0.5 - bottom_margin_px) * UNIFIED_PIXEL_SIZE - 0.02, 0.0)
	parent.add_child(spr)
	return spr


func _add_box_mesh(
	parent: Node3D,
	mesh_name: String,
	size: Vector3,
	local_pos: Vector3,
	mat: Material,
	local_rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = local_pos
	mi.rotation = local_rot
	parent.add_child(mi)
	return mi


func _add_cylinder_mesh(
	parent: Node3D,
	mesh_name: String,
	top_r: float,
	bottom_r: float,
	height: float,
	local_pos: Vector3,
	mat: Material,
	segments: int = 8,
	local_rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bottom_r
	cyl.height = height
	cyl.radial_segments = segments
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = local_pos
	mi.rotation = local_rot
	parent.add_child(mi)
	return mi


func _add_box_collider(parent: StaticBody3D, col_name: String, size: Vector3, local_pos: Vector3) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = col_name
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = local_pos
	parent.add_child(col)


# ==============================================================================
# SHARED UNIFIED-TEXEL PIXEL-ART MATERIALS (20.0 texels/m, Filter=Nearest)
# ==============================================================================

func _ensure_shared_materials() -> void:
	if not _materials.is_empty():
		return

	_materials["pier_planks"] = _make_textured_material(
		["res://assets/textures_a1/wood_plank.png", "res://assets/textures_a1/wood_planks.png"],
		_gen_plank_texture(Color(0.49, 0.35, 0.22), Color(0.32, 0.22, 0.14), 101),
		Color(0.95, 0.90, 0.84),
		0.88
	)
	_materials["dark_timber"] = _make_textured_material(
		["res://assets/textures_a1/wood_plank.png", "res://assets/textures_a1/dark_wood.png"],
		_gen_plank_texture(Color(0.28, 0.20, 0.14), Color(0.16, 0.11, 0.08), 202),
		Color(0.62, 0.55, 0.48),
		0.90
	)
	_materials["charred_timber"] = _make_textured_material(
		["res://assets/textures_a1/timber_wall.png"],
		_gen_plank_texture(Color(0.17, 0.15, 0.17), Color(0.09, 0.08, 0.11), 303),
		Color(0.56, 0.54, 0.62),
		0.92
	)
	_materials["wet_piling"] = _make_textured_material(
		[],
		_gen_plank_texture(Color(0.15, 0.17, 0.14), Color(0.08, 0.10, 0.08), 404),
		Color.WHITE,
		0.55
	)
	_materials["cargo_crate"] = _make_textured_material(
		[],
		_gen_crate_texture(),
		Color.WHITE,
		0.86
	)
	_materials["quay_stone"] = _make_textured_material(
		["res://assets/textures_a1/stone_wall.png", "res://assets/textures_a1/cobblestone.png"],
		_gen_stone_texture(Color(0.42, 0.43, 0.46), 505, false),
		Color(0.90, 0.90, 0.92),
		0.92
	)
	_materials["frontier_stone"] = _make_textured_material(
		["res://assets/textures_a1/cobblestone.png", "res://assets/textures_a1/stone_wall.png"],
		_gen_stone_texture(Color(0.48, 0.49, 0.46), 606, true),
		Color(0.95, 0.95, 0.92),
		0.90
	)
	_materials["dark_basalt"] = _make_textured_material(
		["res://assets/textures_a1/cliff_rock.png", "res://assets/textures_a1/stone_wall.png"],
		_gen_stone_texture(Color(0.20, 0.22, 0.28), 707, false),
		Color(0.68, 0.72, 0.80),
		0.92
	)
	_materials["roof_slate"] = _make_textured_material(
		["res://assets/textures_a1/roof_slate.png"],
		_gen_slate_shingle_texture(),
		Color(0.84, 0.88, 0.96),
		0.82
	)

	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.02, 0.03, 0.06, 0.56)
	_materials["contact_shadow"] = shadow_mat

	var rope_mat: StandardMaterial3D = StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.72, 0.60, 0.38)
	rope_mat.roughness = 0.95
	_materials["hemp_rope"] = rope_mat

	var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.18, 0.20, 0.24)
	iron_mat.metallic = 0.62
	iron_mat.roughness = 0.48
	_materials["wrought_iron"] = iron_mat

	var sail_mat: StandardMaterial3D = StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.94, 0.91, 0.83)
	sail_mat.roughness = 0.90
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["sail_cloth"] = sail_mat

	var banner_mat: StandardMaterial3D = StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.20, 0.44, 0.54)
	banner_mat.roughness = 0.88
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["banner_teal"] = banner_mat

	var foam_mat: StandardMaterial3D = StandardMaterial3D.new()
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.albedo_color = Color(0.85, 0.96, 1.0, 0.45)
	_materials["water_foam"] = foam_mat

	_materials["amber_lantern_glow"] = _make_emissive_material(Color(1.0, 0.82, 0.46), 3.4)
	_materials["cyan_lantern_glow"] = _make_emissive_material(Color(0.26, 0.92, 1.0), 3.4)
	_materials["window_amber_glow"] = _make_emissive_material(Color(0.98, 0.74, 0.34), 2.1)
	_materials["window_cyan_glow"] = _make_emissive_material(Color(0.24, 0.82, 0.96), 2.0)


func _make_textured_material(
	candidate_paths: Array[String],
	fallback_tex: ImageTexture,
	tint: Color,
	roughness_val: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = roughness_val
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var loaded_tex: Texture2D = null
	for path in candidate_paths:
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is Texture2D:
				loaded_tex = res as Texture2D
				break

	if loaded_tex != null:
		mat.albedo_texture = loaded_tex
		var uv_s: float = WORLD_UV_SCALE_64 if loaded_tex.get_width() >= 64 else WORLD_UV_SCALE_32
		mat.uv1_scale = Vector3(uv_s, uv_s, uv_s)
		mat.albedo_color = tint
	else:
		mat.albedo_texture = fallback_tex
		mat.uv1_scale = Vector3(WORLD_UV_SCALE_32, WORLD_UV_SCALE_32, WORLD_UV_SCALE_32)
		mat.albedo_color = Color.WHITE
	return mat


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	return mat


func _gen_plank_texture(base: Color, seam: Color, seed_val: int) -> ImageTexture:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		var plank_row: int = y / 8
		var is_seam: bool = (y % 8 == 0)
		for x in range(32):
			var end_seam: bool = ((x + plank_row * 11) % 32 == 0)
			if is_seam or end_seam:
				img.set_pixel(x, y, seam)
			else:
				var h: int = ((x * 374761393) ^ (y * 668265263) ^ (seed_val * 1442695041)) & 0xFF
				var grain: float = (float(h) / 255.0 - 0.5) * 0.08 + (float((plank_row * 37) % 11) - 5.0) * 0.008
				var c: Color = Color(
					clampf(base.r + grain, 0.03, 0.96),
					clampf(base.g + grain * 0.9, 0.03, 0.96),
					clampf(base.b + grain * 0.8, 0.03, 0.96),
					1.0
				)
				if y % 8 == 1:
					c = c.lightened(0.10)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _gen_stone_texture(base: Color, seed_val: int, mossy: bool) -> ImageTexture:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		var row: int = y / 8
		for x in range(32):
			var mortar_h: bool = (y % 8 == 0)
			var mortar_v: bool = ((x + (row % 2) * 8) % 16 == 0)
			var h: int = ((x * 73856093) ^ (y * 19349663) ^ seed_val) & 0xFF
			var c: Color = base
			if mortar_h or mortar_v:
				c = Color(0.24, 0.34, 0.22) if (mossy and (h % 3 == 0)) else base.darkened(0.34)
			else:
				var jitter: float = (float(h) / 255.0 - 0.5) * 0.10
				c = Color(
					clampf(base.r + jitter, 0.05, 0.95),
					clampf(base.g + jitter, 0.05, 0.95),
					clampf(base.b + jitter, 0.05, 0.95),
					1.0
				)
				if y % 8 == 1:
					c = c.lightened(0.11)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _gen_slate_shingle_texture() -> ImageTexture:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var base: Color = Color(0.16, 0.19, 0.27)
	for y in range(32):
		var row: int = y / 6
		for x in range(32):
			var ridge: bool = (y % 6 == 0)
			var split: bool = ((x + (row % 2) * 4) % 8 == 0)
			var h: int = ((x * 2654435761) ^ (y * 40503)) & 0xFF
			var c: Color = base
			if ridge:
				c = base.darkened(0.38)
			elif split:
				c = base.darkened(0.24)
			else:
				var jitter: float = (float(h) / 255.0 - 0.5) * 0.07
				c = Color(
					clampf(base.r + jitter, 0.05, 0.90),
					clampf(base.g + jitter, 0.06, 0.92),
					clampf(base.b + jitter * 1.2, 0.10, 0.96),
					1.0
				)
				if y % 6 == 1:
					c = c.lightened(0.14)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _gen_crate_texture() -> ImageTexture:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var wood: Color = Color(0.56, 0.40, 0.23)
	var frame: Color = Color(0.38, 0.25, 0.13)
	var dark: Color = Color(0.22, 0.14, 0.08)
	for y in range(32):
		for x in range(32):
			var border: bool = (x < 4 or x >= 28 or y < 4 or y >= 28)
			var diag: bool = absi(x - y) <= 2
			if x == 0 or y == 0 or x == 31 or y == 31:
				img.set_pixel(x, y, dark)
			elif border or diag:
				img.set_pixel(x, y, frame)
			elif y % 6 == 0:
				img.set_pixel(x, y, wood.darkened(0.18))
			else:
				img.set_pixel(x, y, wood)
	return ImageTexture.create_from_image(img)
