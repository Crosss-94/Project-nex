class_name IslaA1Terrain
extends Node3D

## Exact 5:6 (6.25 km x 7.50 km) Chunked 2.5D HD-2D Terrain Builder for Isla A1 (NEX).
## Conforms strictly to docs/ISLA_A1_ARCHITECTURE.md:
##   - 5 x 6 = 30 terrain chunks (200 m x 200 m each -> 1000 m x 1200 m overworld at scale 0.16)
##   - Ciudad Central exact circular wall Ø = 200 m (r = 100 m) on flat 65 m plateau
##   - Unified 20.0 logical texels/meter pixel-art density (WORLD_UV_SCALE = 0.3125 for 64x64 tiles)
##   - Stepped HD-2D terraced cliffs + seamless triplanar pixel-art terrain shader
##   - Animated pixel-art ocean, inland river ribbons, coastal/mountain waterfalls
##   - Exterior Ciudad Central battlement walls, Torre del Núcleo, blazing cyan Core beam & 4 Gate Triggers
##   - High-FPS MultiMeshInstance3D pine forests, blossom groves, mossy boulders & swaying grass tufts

signal terrain_built
signal gate_entered(gate_id: String, target_spawn: String)

const ISLA_WIDTH_KM: float = 6.25
const ISLA_HEIGHT_KM: float = 7.50
const CITY_DIAMETER_KM: float = 1.25
const CITY_RADIUS_KM: float = 0.625
const CHUNKS_X: int = 5
const CHUNKS_Z: int = 6
const MAX_REAL_ALTITUDE_M: float = 1650.0
const VISUAL_HEIGHT_SCALE: float = 0.055
const TEXELS_PER_METER: float = 20.0
const WORLD_UV_SCALE: float = TEXELS_PER_METER / 64.0  # 0.3125 exact

const HEIGHTMAP_PATH: String = "res://assets/world_a1/a1_heightmap.png"
const SPLATMAP_PATH: String = "res://assets/world_a1/a1_biome_splatmap.png"
const RIVERS_MASK_PATH: String = "res://assets/world_a1/a1_rivers_mask.png"
const LANDMARKS_JSON_PATH: String = "res://data/world_a1/a1_landmarks.json"

const TERRAIN_SHADER_PATH: String = "res://shaders/world_3d/terrain_pixel_triplanar.gdshader"
const WATER_SHADER_PATH: String = "res://shaders/world_3d/water_pixel_25d.gdshader"
const WATERFALL_SHADER_PATH: String = "res://shaders/world_3d/waterfall_pixel_25d.gdshader"
const FOLIAGE_SHADER_PATH: String = "res://shaders/world_3d/foliage_sway_25d.gdshader"
const CORE_BEAM_SHADER_PATH: String = "res://shaders/world_3d/core_beam_3d.gdshader"

const CIUDAD_CENTRAL_SCENE: String = "res://scenes/world_a1/ciudad_central_a1.tscn"
const Interactable3DClass = preload("res://src/world_a1/interactable_3d.gd")

const HEIGHT_BAND_BYTES: Array = [
	0.0, 28.0, 32.0, 72.0, 108.0, 146.0, 192.0, 232.0, 255.0
]
const HEIGHT_BAND_ALTS: Array = [
	-120.0, -2.0, 0.0, 100.0, 250.0, 500.0, 1000.0, 1500.0, 1650.0
]

@export var world_scale_factor: float = 0.16
@export var chunk_subdivisions: int = 36
@export var terrace_step_m: float = 2.8
@export var terrace_strength: float = 0.76
@export var water_level_y: float = 0.0
@export var auto_build_on_ready: bool = true
@export var build_vegetation: bool = true

var overworld_width_m: float = 1000.0
var overworld_height_m: float = 1200.0
var city_wall_radius_m: float = 100.0
var is_built: bool = false

var _hm_w: int = 0
var _hm_h: int = 0
var _hm_bytes: PackedByteArray = PackedByteArray()
var _splat_rgba: PackedByteArray = PackedByteArray()
var _rivers_bytes: PackedByteArray = PackedByteArray()
var _landmarks_data: Dictionary = {}
var _flat_pad_zones: Array[Vector3] = []  # (world_x, world_z, suppress_radius_m)

var _terrain_material: Material = null
var _water_material: Material = null
var _waterfall_material: Material = null

var _chunks_root: Node3D = null
var _water_root: Node3D = null
var _city_root: Node3D = null
var _flora_root: Node3D = null
var _core_crystal_pivot: Node3D = null
var _core_anim_time: float = 0.0
var _gate_cooldown: float = 0.0
var _gate_triggers_enabled: bool = true
var _gate_areas: Array[Area3D] = []


func _ready() -> void:
	_recompute_dimensions()
	if auto_build_on_ready and not is_built:
		build_world()


func _process(delta: float) -> void:
	if _gate_cooldown > 0.0:
		_gate_cooldown = maxf(0.0, _gate_cooldown - delta)
	if _core_crystal_pivot != null:
		_core_anim_time += delta
		_core_crystal_pivot.rotation.y += delta * 0.65
		_core_crystal_pivot.position.y = 63.0 + sin(_core_anim_time * 1.6) * 0.9


func _recompute_dimensions() -> void:
	overworld_width_m = ISLA_WIDTH_KM * 1000.0 * world_scale_factor
	overworld_height_m = ISLA_HEIGHT_KM * 1000.0 * world_scale_factor
	city_wall_radius_m = CITY_RADIUS_KM * 1000.0 * world_scale_factor


# ==============================================================================
# PUBLIC API (ISLA_A1_ARCHITECTURE.md & SA-07 Contract)
# ==============================================================================

func build_world() -> void:
	_recompute_dimensions()
	_clear_generated_nodes()

	_load_raster_maps()
	_load_landmarks_json()
	_cache_flat_pad_zones()

	_terrain_material = _create_terrain_material()
	_water_material = _create_water_material()
	_waterfall_material = _create_waterfall_material()

	_build_terrain_chunks()
	_build_ocean_and_rivers()
	_build_waterfalls()
	_build_ciudad_central_exterior()
	if build_vegetation:
		_build_multimesh_flora()

	is_built = true
	terrain_built.emit()


func get_water_level() -> float:
	return water_level_y


func get_overworld_size() -> Vector2:
	return Vector2(overworld_width_m, overworld_height_m)


func get_landmarks_data() -> Dictionary:
	return _landmarks_data


func world_to_uv(world_x: float, world_z: float) -> Vector2:
	return Vector2(
		(world_x + overworld_width_m * 0.5) / maxf(overworld_width_m, 1.0),
		(world_z + overworld_height_m * 0.5) / maxf(overworld_height_m, 1.0)
	)


func world_to_km(pos: Vector3) -> Vector2:
	var uv: Vector2 = world_to_uv(pos.x, pos.z)
	return Vector2(
		clampf(uv.x, 0.0, 1.0) * ISLA_WIDTH_KM,
		clampf(uv.y, 0.0, 1.0) * ISLA_HEIGHT_KM
	)


func uv_to_world(u: float, v: float) -> Vector3:
	var wx: float = (u - 0.5) * overworld_width_m
	var wz: float = (v - 0.5) * overworld_height_m
	return Vector3(wx, get_height_at(wx, wz), wz)


func get_real_altitude_m(world_x: float, world_z: float) -> float:
	var uv: Vector2 = world_to_uv(world_x, world_z)
	var b: float = _sample_gray_bilinear(_hm_bytes, uv.x, uv.y)
	return byte_to_real_altitude_m(b)


func get_real_altitude_at(world_x: float, world_z: float) -> float:
	return get_real_altitude_m(world_x, world_z)


func set_gate_triggers_enabled(enabled: bool) -> void:
	_gate_triggers_enabled = enabled
	for area in _gate_areas:
		if is_instance_valid(area):
			area.set_deferred("monitoring", enabled)


func get_height_at(world_x: float, world_z: float) -> float:
	var uv: Vector2 = world_to_uv(world_x, world_z)
	var raw_alt_m: float = byte_to_real_altitude_m(_sample_gray_bilinear(_hm_bytes, uv.x, uv.y))
	var raw_y: float = raw_alt_m * VISUAL_HEIGHT_SCALE

	if raw_y <= water_level_y + 1.15:
		return raw_y

	var splat: Color = _sample_rgba_bilinear(_splat_rgba, uv.x, uv.y)
	var road_w: float = splat.a
	var t_mask: float = _compute_terrace_mask(world_x, world_z, raw_y, road_w)
	if t_mask <= 0.001:
		return raw_y

	var step_idx: float = floor(raw_y / terrace_step_m)
	var frac: float = (raw_y / terrace_step_m) - step_idx
	# Crisp flat grassy terrace across 68% of band, steep stepped rock cliff across top 28% (Ref #2!)
	var stepped_frac: float = smoothstep(0.66, 0.96, frac)
	var terraced_y: float = (step_idx + stepped_frac) * terrace_step_m
	return lerpf(raw_y, terraced_y, terrace_strength * t_mask)


func get_surface_type(world_x: float, world_z: float) -> String:
	var alt_m: float = get_real_altitude_m(world_x, world_z)
	if alt_m <= 0.5:
		return "water"
	var r_city: float = sqrt(world_x * world_x + world_z * world_z)
	if r_city <= city_wall_radius_m + 10.5:
		return "stone"
	var uv: Vector2 = world_to_uv(world_x, world_z)
	var splat: Color = _sample_rgba_bilinear(_splat_rgba, uv.x, uv.y)
	if splat.a >= 0.35:
		return "stone"
	var river_v: float = _sample_gray_bilinear(_rivers_bytes, uv.x, uv.y) / 255.0
	if river_v >= 0.45:
		return "water"
	if splat.b >= 0.42 and alt_m < 60.0:
		return "sand"
	if splat.r >= 0.55 or alt_m >= 520.0:
		return "stone"
	return "grass"


static func byte_to_real_altitude_m(b: float) -> float:
	var clamped: float = clampf(b, 0.0, 255.0)
	for i in range(HEIGHT_BAND_BYTES.size() - 1):
		var b0: float = float(HEIGHT_BAND_BYTES[i])
		var b1: float = float(HEIGHT_BAND_BYTES[i + 1])
		if clamped <= b1:
			var t: float = (clamped - b0) / maxf(b1 - b0, 0.0001)
			return lerpf(float(HEIGHT_BAND_ALTS[i]), float(HEIGHT_BAND_ALTS[i + 1]), t)
	return MAX_REAL_ALTITUDE_M


# ==============================================================================
# DATA LOADING & SAMPLING
# ==============================================================================

func _load_image_safe(res_path: String) -> Image:
	# Prefer raw lossless PNG bytes on disk first so data maps (especially RGBA biome splatmap
	# where road alpha == 0) are never modified by CompressedTexture2D fix_alpha_border import flags.
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img_disk: Image = Image.load_from_file(abs_path)
		if img_disk != null and not img_disk.is_empty():
			return img_disk
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			var img: Image = (res as Texture2D).get_image()
			if img != null and not img.is_empty():
				return img
		elif res is Image:
			return res as Image
	return null


func _load_texture_safe(res_path: String) -> Texture2D:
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


func _load_raster_maps() -> void:
	var hm_img: Image = _load_image_safe(HEIGHTMAP_PATH)
	if hm_img == null:
		push_error("[IslaA1Terrain] Missing heightmap: " + HEIGHTMAP_PATH)
		_hm_w = 250
		_hm_h = 300
		_hm_bytes.resize(_hm_w * _hm_h)
		_hm_bytes.fill(58)
	else:
		_hm_w = hm_img.get_width()
		_hm_h = hm_img.get_height()
		if hm_img.is_compressed():
			hm_img.decompress()
		hm_img.convert(Image.FORMAT_L8)
		_hm_bytes = hm_img.get_data()

	var sp_img: Image = _load_image_safe(SPLATMAP_PATH)
	if sp_img == null:
		_splat_rgba.resize(_hm_w * _hm_h * 4)
		for i in range(_hm_w * _hm_h):
			_splat_rgba[i * 4] = 0
			_splat_rgba[i * 4 + 1] = 255
			_splat_rgba[i * 4 + 2] = 0
			_splat_rgba[i * 4 + 3] = 0
	else:
		if sp_img.is_compressed():
			sp_img.decompress()
		if sp_img.get_width() != _hm_w or sp_img.get_height() != _hm_h:
			sp_img.resize(_hm_w, _hm_h, Image.INTERPOLATE_BILINEAR)
		sp_img.convert(Image.FORMAT_RGBA8)
		_splat_rgba = sp_img.get_data()

	var rv_img: Image = _load_image_safe(RIVERS_MASK_PATH)
	if rv_img == null:
		_rivers_bytes.resize(_hm_w * _hm_h)
		_rivers_bytes.fill(0)
	else:
		if rv_img.is_compressed():
			rv_img.decompress()
		if rv_img.get_width() != _hm_w or rv_img.get_height() != _hm_h:
			rv_img.resize(_hm_w, _hm_h, Image.INTERPOLATE_BILINEAR)
		rv_img.convert(Image.FORMAT_L8)
		_rivers_bytes = rv_img.get_data()


func _load_landmarks_json() -> void:
	_landmarks_data = {}
	if not FileAccess.file_exists(LANDMARKS_JSON_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(LANDMARKS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_landmarks_data = parsed as Dictionary


func _cache_flat_pad_zones() -> void:
	_flat_pad_zones.clear()
	var lms: Variant = _landmarks_data.get("landmarks", {})
	if not (lms is Dictionary):
		return
	for lid in (lms as Dictionary).keys():
		var item: Variant = (lms as Dictionary)[lid]
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var ltype: String = str(d.get("type", ""))
		var rad: float = 0.0
		match ltype:
			"civilization":
				rad = 36.0
			"port":
				rad = 24.0
			"teleport":
				if str(lid) != "tp_central":
					rad = 20.0
			"mystery":
				rad = 24.0
			"spawn":
				rad = 22.0
		if rad > 0.0:
			var wx: float = (float(d.get("u", 0.5)) - 0.5) * overworld_width_m
			var wz: float = (float(d.get("v", 0.5)) - 0.5) * overworld_height_m
			_flat_pad_zones.append(Vector3(wx, wz, rad))


func _sample_gray_bilinear(buf: PackedByteArray, u: float, v: float) -> float:
	if buf.is_empty() or _hm_w <= 1 or _hm_h <= 1:
		return 0.0
	if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0:
		return 4.0
	var fx: float = clampf(u * float(_hm_w - 1), 0.0, float(_hm_w - 1))
	var fy: float = clampf(v * float(_hm_h - 1), 0.0, float(_hm_h - 1))
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var x1: int = mini(x0 + 1, _hm_w - 1)
	var y1: int = mini(y0 + 1, _hm_h - 1)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var v00: float = float(buf[y0 * _hm_w + x0])
	var v10: float = float(buf[y0 * _hm_w + x1])
	var v01: float = float(buf[y1 * _hm_w + x0])
	var v11: float = float(buf[y1 * _hm_w + x1])
	return lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)


func _sample_rgba_bilinear(buf: PackedByteArray, u: float, v: float) -> Color:
	if buf.is_empty() or _hm_w <= 1 or _hm_h <= 1:
		return Color(0.0, 1.0, 0.0, 0.0)
	var fx: float = clampf(u * float(_hm_w - 1), 0.0, float(_hm_w - 1))
	var fy: float = clampf(v * float(_hm_h - 1), 0.0, float(_hm_h - 1))
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var x1: int = mini(x0 + 1, _hm_w - 1)
	var y1: int = mini(y0 + 1, _hm_h - 1)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var i00: int = (y0 * _hm_w + x0) * 4
	var i10: int = (y0 * _hm_w + x1) * 4
	var i01: int = (y1 * _hm_w + x0) * 4
	var i11: int = (y1 * _hm_w + x1) * 4
	var inv255: float = 1.0 / 255.0
	var r: float = lerpf(lerpf(float(buf[i00]), float(buf[i10]), tx), lerpf(float(buf[i01]), float(buf[i11]), tx), ty) * inv255
	var g: float = lerpf(lerpf(float(buf[i00 + 1]), float(buf[i10 + 1]), tx), lerpf(float(buf[i01 + 1]), float(buf[i11 + 1]), tx), ty) * inv255
	var b: float = lerpf(lerpf(float(buf[i00 + 2]), float(buf[i10 + 2]), tx), lerpf(float(buf[i01 + 2]), float(buf[i11 + 2]), tx), ty) * inv255
	var a: float = lerpf(lerpf(float(buf[i00 + 3]), float(buf[i10 + 3]), tx), lerpf(float(buf[i01 + 3]), float(buf[i11 + 3]), tx), ty) * inv255
	return Color(r, g, b, a)


func _compute_terrace_mask(wx: float, wz: float, raw_y: float, road_w: float) -> float:
	# Smooth fade-in above coastal beaches
	var mask: float = smoothstep(1.2, 3.6, raw_y)
	# Suppress terracing on walkable roads & mountain passes so ramps stay smooth
	mask *= (1.0 - smoothstep(0.08, 0.42, road_w))
	# Suppress terracing across Ciudad Central circular plateau & outer ring promenade
	var r_city: float = sqrt(wx * wx + wz * wz)
	if r_city < city_wall_radius_m + 34.0:
		mask *= smoothstep(city_wall_radius_m + 14.0, city_wall_radius_m + 34.0, r_city)
	# Suppress terracing across settlement, port, teleport & arrival clearings
	for pad in _flat_pad_zones:
		var dx: float = wx - pad.x
		var dz: float = wz - pad.y
		var d2: float = dx * dx + dz * dz
		var rad: float = pad.z
		if d2 < rad * rad:
			var d: float = sqrt(d2)
			mask *= smoothstep(rad * 0.55, rad, d)
	return clampf(mask, 0.0, 1.0)


func _clear_generated_nodes() -> void:
	for child_name in ["TerrainChunks", "WaterSystem", "CiudadCentralExterior", "FloraMultiMeshes"]:
		var existing: Node = get_node_or_null(child_name)
		if existing != null:
			existing.queue_free()
	_chunks_root = null
	_water_root = null
	_city_root = null
	_flora_root = null
	_core_crystal_pivot = null
	_gate_areas.clear()


# ==============================================================================
# MATERIALS (STRICT 20.0 TEXELS/M PIXEL-ART SHADERS + GRACEFUL FALLBACKS)
# ==============================================================================

func _create_terrain_material() -> Material:
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(TERRAIN_SHADER_PATH)
		if sh is Shader:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = sh as Shader
			mat.set_shader_parameter("world_uv_scale", WORLD_UV_SCALE)
			mat.set_shader_parameter("cliff_uv_scale", WORLD_UV_SCALE)
			mat.set_shader_parameter("texels_per_meter", TEXELS_PER_METER)
			mat.set_shader_parameter("use_vertex_splat", true)
			mat.set_shader_parameter("cliff_slope_threshold", 0.72)
			mat.set_shader_parameter("cliff_slope_softness", 0.13)
			mat.set_shader_parameter("dither_strength", 0.85)
			mat.set_shader_parameter("flower_patch_density", 0.38)
			mat.set_shader_parameter("snow_min_height", 62.0)

			var tex_map: Dictionary = {
				"grass_tex": "res://assets/textures_a1/grass.png",
				"grass_flower_tex": "res://assets/textures_a1/grass_flower.png",
				"sand_tex": "res://assets/textures_a1/sand_beach.png",
				"road_tex": "res://assets/textures_a1/dirt_road.png",
				"cliff_tex": "res://assets/textures_a1/cliff_rock.png",
				"snow_tex": "res://assets/textures_a1/snow_peak.png",
			}
			for param_name in tex_map.keys():
				var tex: Texture2D = _load_texture_safe(str(tex_map[param_name]))
				if tex != null:
					mat.set_shader_parameter(param_name, tex)
			return mat

	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.vertex_color_use_as_albedo = true
	fallback.roughness = 0.92
	fallback.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return fallback


func _create_water_material() -> Material:
	if ResourceLoader.exists(WATER_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(WATER_SHADER_PATH)
		if sh is Shader:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = sh as Shader
			mat.set_shader_parameter("world_uv_scale", WORLD_UV_SCALE)
			mat.set_shader_parameter("texels_per_meter", TEXELS_PER_METER)
			var wtex: Texture2D = _load_texture_safe("res://assets/textures_a1/water_tile.png")
			if wtex != null:
				mat.set_shader_parameter("water_tex", wtex)
			return mat

	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.14, 0.56, 0.74, 0.86)
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.roughness = 0.25
	return fallback


func _create_waterfall_material() -> Material:
	if ResourceLoader.exists(WATERFALL_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(WATERFALL_SHADER_PATH)
		if sh is Shader:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = sh as Shader
			var wtex: Texture2D = _load_texture_safe("res://assets/textures_a1/water_tile.png")
			if wtex != null:
				mat.set_shader_parameter("water_tex", wtex)
			return mat

	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.75, 0.95, 1.0, 0.90)
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.emission_enabled = true
	fallback.emission = Color(0.50, 0.90, 1.0)
	fallback.emission_energy_multiplier = 0.65
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	return fallback


func _create_pixel_building_mat(tex_path: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _load_texture_safe(tex_path)
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(WORLD_UV_SCALE, WORLD_UV_SCALE, WORLD_UV_SCALE)
	mat.uv1_triplanar_sharpness = 28.0
	mat.roughness = 0.88
	mat.metallic = 0.02
	return mat


# ==============================================================================
# 1. 5 x 6 = 30 CHUNKED STEPPED HD-2D TERRAIN MESHES + SOLID TRIMESH COLLIDERS
# ==============================================================================

func _build_terrain_chunks() -> void:
	_chunks_root = Node3D.new()
	_chunks_root.name = "TerrainChunks"
	add_child(_chunks_root)

	var chunk_w: float = overworld_width_m / float(CHUNKS_X)   # 200.0 m
	var chunk_d: float = overworld_height_m / float(CHUNKS_Z)  # 200.0 m
	var origin_x: float = -overworld_width_m * 0.5             # -500.0 m
	var origin_z: float = -overworld_height_m * 0.5            # -600.0 m

	for cz in range(CHUNKS_Z):
		for cx in range(CHUNKS_X):
			var wx0: float = origin_x + float(cx) * chunk_w
			var wz0: float = origin_z + float(cz) * chunk_d
			var chunk_node: Node3D = _build_single_chunk(cx, cz, wx0, wz0, chunk_w, chunk_d)
			_chunks_root.add_child(chunk_node)


func _build_single_chunk(cx: int, cz: int, wx0: float, wz0: float, chunk_w: float, chunk_d: float) -> Node3D:
	var n: int = maxi(chunk_subdivisions, 8)
	var verts_per_side: int = n + 1
	var vert_count: int = verts_per_side * verts_per_side
	var step_x: float = chunk_w / float(n)
	var step_z: float = chunk_d / float(n)

	var positions: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	positions.resize(vert_count)
	normals.resize(vert_count)
	colors.resize(vert_count)
	uvs.resize(vert_count)

	var eps_x: float = step_x * 0.5
	var eps_z: float = step_z * 0.5

	for gz in range(verts_per_side):
		var local_z: float = float(gz) * step_z
		var wz: float = wz0 + local_z
		var row_off: int = gz * verts_per_side
		for gx in range(verts_per_side):
			var local_x: float = float(gx) * step_x
			var wx: float = wx0 + local_x
			var idx: int = row_off + gx

			var h_c: float = get_height_at(wx, wz)
			positions[idx] = Vector3(local_x, h_c, local_z)

			# Seamless global central-difference normal (ZERO seams between adjacent chunks!)
			var h_l: float = get_height_at(wx - eps_x, wz)
			var h_r: float = get_height_at(wx + eps_x, wz)
			var h_u: float = get_height_at(wx, wz - eps_z)
			var h_d: float = get_height_at(wx, wz + eps_z)
			var nrm: Vector3 = Vector3(h_l - h_r, 2.0 * eps_x, h_u - h_d).normalized()
			normals[idx] = nrm

			var uv_map: Vector2 = world_to_uv(wx, wz)
			uvs[idx] = uv_map

			# Encode vertex color strictly matching shaders/world_3d/terrain_pixel_triplanar.gdshader:
			#   COLOR.r = Sand/Beach, COLOR.g = Grass/Meadow, COLOR.b = Dirt Road, COLOR.a = Alpine Snow
			#   (Steep rock cliffs are driven automatically by world normal wn.y in the triplanar shader!)
			var splat: Color = _sample_rgba_bilinear(_splat_rgba, uv_map.x, uv_map.y)
			var w_sand: float = splat.b
			var w_grass: float = splat.g
			var w_road: float = splat.a
			var w_snow: float = smoothstep(58.0, 74.0, h_c)
			if h_c <= water_level_y + 0.65:
				w_sand = maxf(w_sand, 0.85)
				w_grass *= 0.15
				w_road = 0.0
			# Keep city interior paved/flat stone-road tone
			var r_city: float = sqrt(wx * wx + wz * wz)
			if r_city < city_wall_radius_m + 3.0:
				w_road = 0.92
				w_grass = 0.08
				w_sand = 0.0
			# Normalize strictly so sum == 1.0 (never triggers shader unpainted_white fallback!)
			var w_sum: float = w_sand + w_grass + w_road + w_snow
			if w_sum < 0.001:
				colors[idx] = Color(0.0, 1.0, 0.0, 0.0)
			else:
				var inv_s: float = 1.0 / w_sum
				colors[idx] = Color(w_sand * inv_s, w_grass * inv_s, w_road * inv_s, w_snow * inv_s)

	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(n * n * 6)
	var ii: int = 0
	for gz in range(n):
		var r0: int = gz * verts_per_side
		var r1: int = (gz + 1) * verts_per_side
		for gx in range(n):
			var a: int = r0 + gx
			var b: int = r0 + gx + 1
			var c: int = r1 + gx
			var d: int = r1 + gx + 1
			indices[ii] = a
			indices[ii + 1] = b
			indices[ii + 2] = c
			indices[ii + 3] = b
			indices[ii + 4] = d
			indices[ii + 5] = c
			ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _terrain_material)

	var chunk_root: Node3D = Node3D.new()
	chunk_root.name = "Chunk_%d_%d" % [cx, cz]
	chunk_root.position = Vector3(wx0, 0.0, wz0)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	chunk_root.add_child(mi)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	chunk_root.add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "TrimeshShape"
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)

	return chunk_root


# ==============================================================================
# 2. ANIMATED PIXEL-ART OCEAN, CARVED RIVER RIBBONS & WATERFALLS
# ==============================================================================

func _build_ocean_and_rivers() -> void:
	_water_root = Node3D.new()
	_water_root.name = "WaterSystem"
	add_child(_water_root)

	# Expansive pixel-art ocean plane extending smoothly to horizon fog around the 1000x1200m island
	var ocean_mesh: PlaneMesh = PlaneMesh.new()
	ocean_mesh.size = Vector2(overworld_width_m + 1800.0, overworld_height_m + 1800.0)
	ocean_mesh.subdivide_width = 56
	ocean_mesh.subdivide_depth = 64
	var ocean_mi: MeshInstance3D = MeshInstance3D.new()
	ocean_mi.name = "OceanPlane"
	ocean_mi.mesh = ocean_mesh
	ocean_mi.material_override = _water_material
	ocean_mi.position = Vector3(0.0, water_level_y, 0.0)
	ocean_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_root.add_child(ocean_mi)

	# Inland river channel surface mesh generated from a1_rivers_mask.png
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell_w: float = overworld_width_m / float(maxi(_hm_w, 1))
	var cell_d: float = overworld_height_m / float(maxi(_hm_h, 1))
	var river_quads: int = 0

	for gy in range(1, _hm_h - 1):
		var v0: float = float(gy) / float(_hm_h)
		var v1: float = float(gy + 1) / float(_hm_h)
		var wz0: float = (v0 - 0.5) * overworld_height_m
		var wz1: float = (v1 - 0.5) * overworld_height_m
		var wz_mid: float = (wz0 + wz1) * 0.5
		for gx in range(1, _hm_w - 1):
			var rv: float = float(_rivers_bytes[gy * _hm_w + gx]) / 255.0
			if rv < 0.25:
				continue
			var u0: float = float(gx) / float(_hm_w)
			var u1: float = float(gx + 1) / float(_hm_w)
			var wx0: float = (u0 - 0.5) * overworld_width_m
			var wx1: float = (u1 - 0.5) * overworld_width_m
			var wx_mid: float = (wx0 + wx1) * 0.5
			if sqrt(wx_mid * wx_mid + wz_mid * wz_mid) <= city_wall_radius_m + 12.0:
				continue
			if get_real_altitude_m(wx_mid, wz_mid) <= 1.5:
				continue
			var pad_x: float = cell_w * 0.35
			var pad_z: float = cell_d * 0.35
			var y00: float = get_height_at(wx0 - pad_x, wz0 - pad_z) + 0.36
			var y10: float = get_height_at(wx1 + pad_x, wz0 - pad_z) + 0.36
			var y01: float = get_height_at(wx0 - pad_x, wz1 + pad_z) + 0.36
			var y11: float = get_height_at(wx1 + pad_x, wz1 + pad_z) + 0.36
			var p00: Vector3 = Vector3(wx0 - pad_x, y00, wz0 - pad_z)
			var p10: Vector3 = Vector3(wx1 + pad_x, y10, wz0 - pad_z)
			var p01: Vector3 = Vector3(wx0 - pad_x, y01, wz1 + pad_z)
			var p11: Vector3 = Vector3(wx1 + pad_x, y11, wz1 + pad_z)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(p00)
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(p10)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(p01)
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(p10)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(p11)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(p01)
			river_quads += 1

	if river_quads > 0:
		st.generate_normals()
		var river_mesh: ArrayMesh = st.commit()
		var river_mi: MeshInstance3D = MeshInstance3D.new()
		river_mi.name = "InlandRiversMesh"
		river_mi.mesh = river_mesh
		river_mi.material_override = _water_material
		river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water_root.add_child(river_mi)


func _build_waterfalls() -> void:
	if _water_root == null:
		return
	var wf_root: Node3D = Node3D.new()
	wf_root.name = "Waterfalls"
	_water_root.add_child(wf_root)

	var wf_list: Variant = _landmarks_data.get("waterfalls", [])
	if not (wf_list is Array):
		return

	var foam_mat: StandardMaterial3D = StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.84, 0.98, 1.0, 0.84)
	foam_mat.emission_enabled = true
	foam_mat.emission = Color(0.55, 0.94, 1.0)
	foam_mat.emission_energy_multiplier = 0.85
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for wf_var in (wf_list as Array):
		if not (wf_var is Dictionary):
			continue
		var wf: Dictionary = wf_var as Dictionary
		var wx: float = float(wf.get("world_x", 0.0))
		var wz: float = float(wf.get("world_z", 0.0))
		var yaw_deg: float = float(wf.get("facing_yaw_deg", 0.0))
		var yaw_rad: float = deg_to_rad(yaw_deg)
		var fwd: Vector3 = Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()

		var top_y: float = get_height_at(wx, wz) + 0.55
		var bot_pos_xz: Vector2 = Vector2(wx + fwd.x * 9.5, wz + fwd.z * 9.5)
		var bot_y: float = maxf(get_height_at(bot_pos_xz.x, bot_pos_xz.y), water_level_y + 0.05)
		var drop_h: float = clampf(top_y - bot_y, 4.5, 24.0)
		var width_m: float = clampf(drop_h * 0.42, 3.8, 7.6)

		var wf_node: Node3D = Node3D.new()
		wf_node.name = str(wf.get("id", "waterfall")).to_pascal_case()
		wf_node.position = Vector3(wx + fwd.x * 4.2, bot_y + drop_h * 0.5, wz + fwd.z * 4.2)
		wf_node.rotation = Vector3(deg_to_rad(-16.0), yaw_rad, 0.0)
		wf_root.add_child(wf_node)

		var curtain_mesh: QuadMesh = QuadMesh.new()
		curtain_mesh.size = Vector2(width_m, drop_h * 1.08)
		curtain_mesh.subdivide_width = 4
		curtain_mesh.subdivide_depth = 8
		var curtain: MeshInstance3D = MeshInstance3D.new()
		curtain.name = "WaterfallCurtain"
		curtain.mesh = curtain_mesh
		curtain.material_override = _waterfall_material
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_node.add_child(curtain)

		# Glowing foamy splash pool at the foot of the waterfall (Ref #2!)
		var splash_mesh: TorusMesh = TorusMesh.new()
		splash_mesh.inner_radius = width_m * 0.25
		splash_mesh.outer_radius = width_m * 0.62
		splash_mesh.rings = 14
		splash_mesh.ring_segments = 6
		var splash: MeshInstance3D = MeshInstance3D.new()
		splash.name = "SplashFoamPool"
		splash.mesh = splash_mesh
		splash.material_override = foam_mat
		splash.position = Vector3(wx + fwd.x * 7.6, bot_y + 0.16, wz + fwd.z * 7.6)
		splash.scale = Vector3(1.0, 0.22, 1.0)
		splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(splash)


# ==============================================================================
# 3. CIUDAD CENTRAL EXTERIOR (Ø = 200 m, r = 100 m), TORRE DEL NÚCLEO & 4 GATES
# ==============================================================================

func _build_ciudad_central_exterior() -> void:
	_city_root = Node3D.new()
	_city_root.name = "CiudadCentralExterior"
	var city_y: float = get_height_at(0.0, 0.0)
	_city_root.position = Vector3(0.0, city_y, 0.0)
	add_child(_city_root)

	var wall_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/stone_wall.png", Color(0.95, 0.94, 0.90))
	var dark_stone_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/cliff_rock.png", Color(0.76, 0.78, 0.84))
	var cobble_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/cobblestone.png", Color.WHITE)
	var slate_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/roof_slate.png", Color.WHITE)
	var terra_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/roof_terracotta.png", Color.WHITE)
	var timber_mat: StandardMaterial3D = _create_pixel_building_mat("res://assets/textures_a1/timber_wall.png", Color.WHITE)

	var wall_body: StaticBody3D = StaticBody3D.new()
	wall_body.name = "CityWallColliders"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	_city_root.add_child(wall_body)

	# Circular paved apron & city base platform (exact r = 100 m + outer stone promenade)
	var plaza_disc: CylinderMesh = CylinderMesh.new()
	plaza_disc.top_radius = city_wall_radius_m + 5.5
	plaza_disc.bottom_radius = city_wall_radius_m + 8.0
	plaza_disc.height = 1.6
	plaza_disc.radial_segments = 48
	var plaza_mi: MeshInstance3D = MeshInstance3D.new()
	plaza_mi.name = "CityBaseApron"
	plaza_mi.mesh = plaza_disc
	plaza_mi.material_override = cobble_mat
	plaza_mi.position = Vector3(0.0, -0.72, 0.0)
	_city_root.add_child(plaza_mi)

	# 48-segment circular battlement wall at exact r = 100.0 m (leaving 4 cardinal gateways!)
	var seg_count: int = 48
	var wall_h: float = 14.2
	var wall_thick: float = 5.4
	var seg_arc: float = (TAU * city_wall_radius_m) / float(seg_count) + 1.05
	var gate_angles: Array[float] = [0.0, PI * 0.5, PI, PI * 1.5]  # E, S, W, N in atan2(z, x)

	for i in range(seg_count):
		var ang: float = (float(i) + 0.5) * (TAU / float(seg_count))
		# Leave clean 16m gateway opening at the 4 exact cardinal directions
		var is_gate_opening: bool = false
		for ga in gate_angles:
			var diff: float = absf(wrapf(ang - ga, -PI, PI))
			if diff < 0.085:
				is_gate_opening = true
				break
		if is_gate_opening:
			continue

		var px: float = cos(ang) * city_wall_radius_m
		var pz: float = sin(ang) * city_wall_radius_m
		var rot_y: float = -ang + PI * 0.5

		var seg_mesh: BoxMesh = BoxMesh.new()
		seg_mesh.size = Vector3(seg_arc, wall_h, wall_thick)
		var seg_mi: MeshInstance3D = MeshInstance3D.new()
		seg_mi.name = "WallSeg_%02d" % i
		seg_mi.mesh = seg_mesh
		seg_mi.material_override = wall_mat
		seg_mi.position = Vector3(px, wall_h * 0.5, pz)
		seg_mi.rotation.y = rot_y
		_city_root.add_child(seg_mi)

		# Crenellated battlement merlons atop every wall segment
		for m_idx in range(-1, 2):
			var merlon: MeshInstance3D = MeshInstance3D.new()
			var mm: BoxMesh = BoxMesh.new()
			mm.size = Vector3(2.4, 2.2, 1.4)
			merlon.mesh = mm
			merlon.material_override = dark_stone_mat
			var tang: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
			var rad_out: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			merlon.position = Vector3(px, wall_h + 1.1, pz) + tang * (float(m_idx) * 4.2) + rad_out * (wall_thick * 0.36)
			merlon.rotation.y = rot_y
			_city_root.add_child(merlon)

		# Solid wall collider blocking player from clipping into the exterior diorama city
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(seg_arc, wall_h + 4.0, wall_thick + 0.6)
		col.shape = box
		col.position = Vector3(px, (wall_h + 4.0) * 0.5, pz)
		col.rotation.y = rot_y
		wall_body.add_child(col)

	# 16 Perimeter Watchtowers around the circular battlements
	for t_idx in range(16):
		var ang: float = float(t_idx) * (TAU / 16.0)
		# Skip exact cardinal axes (gatehouse twin towers replace them!)
		if t_idx % 4 == 0:
			continue
		_build_watchtower(
			_city_root,
			"Watchtower_%02d" % t_idx,
			Vector3(cos(ang) * (city_wall_radius_m + 1.2), 0.0, sin(ang) * (city_wall_radius_m + 1.2)),
			5.4,
			20.5,
			wall_mat,
			slate_mat
		)

	# Concentric exterior diorama skyline rooftops inside Ciudad Central (breathtaking from Overlook & peaks!)
	_build_city_skyline_diorama(timber_mat, wall_mat, terra_mat, slate_mat)

	# Towering Torre del Núcleo + Blazing Spiraling Cyan Core Beam (group "a1_core"!)
	_build_torre_del_nucleo(dark_stone_mat, wall_mat, slate_mat)

	# 4 Monumental Cardinal Gatehouses + Walk-through & [E] Triggers into ciudad_central_a1.tscn
	var gate_specs: Array[Dictionary] = [
		{"id": "gate_north", "label": "PUERTA NORTE · CIUDAD CENTRAL", "dir": Vector3(0.0, 0.0, -1.0), "spawn": "from_overworld_north"},
		{"id": "gate_south", "label": "PUERTA SUR · CIUDAD CENTRAL", "dir": Vector3(0.0, 0.0, 1.0), "spawn": "from_overworld_south"},
		{"id": "gate_east", "label": "PUERTA ESTE · CIUDAD CENTRAL", "dir": Vector3(1.0, 0.0, 0.0), "spawn": "from_overworld_east"},
		{"id": "gate_west", "label": "PUERTA OESTE · CIUDAD CENTRAL", "dir": Vector3(-1.0, 0.0, 0.0), "spawn": "from_overworld_west"},
	]
	for gs in gate_specs:
		_build_cardinal_gate(
			str(gs["id"]),
			str(gs["label"]),
			gs["dir"] as Vector3,
			str(gs["spawn"]),
			wall_mat,
			dark_stone_mat,
			slate_mat,
			wall_body
		)


func _build_watchtower(
	parent: Node3D,
	t_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	wall_mat: Material,
	roof_mat: Material
) -> void:
	var shaft_m: CylinderMesh = CylinderMesh.new()
	shaft_m.top_radius = radius * 0.92
	shaft_m.bottom_radius = radius
	shaft_m.height = height
	shaft_m.radial_segments = 10
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.name = t_name
	shaft.mesh = shaft_m
	shaft.material_override = wall_mat
	shaft.position = pos + Vector3(0.0, height * 0.5, 0.0)
	parent.add_child(shaft)

	var roof_m: CylinderMesh = CylinderMesh.new()
	roof_m.top_radius = 0.25
	roof_m.bottom_radius = radius * 1.18
	roof_m.height = radius * 1.65
	roof_m.radial_segments = 10
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.name = t_name + "_Spire"
	roof.mesh = roof_m
	roof.material_override = roof_mat
	roof.position = pos + Vector3(0.0, height + roof_m.height * 0.5 - 0.2, 0.0)
	parent.add_child(roof)


func _build_city_skyline_diorama(
	timber_mat: Material,
	stone_mat: Material,
	terra_mat: Material,
	slate_mat: Material
) -> void:
	var skyline: Node3D = Node3D.new()
	skyline.name = "CitySkylineDiorama"
	_city_root.add_child(skyline)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260701

	# Two concentric rings of fantasy townhouses & district guild halls (r=44m & r=72m)
	var rings: Array[Dictionary] = [
		{"r": 44.0, "count": 18, "min_h": 11.0, "max_h": 17.0, "roof": slate_mat},
		{"r": 74.0, "count": 28, "min_h": 8.5, "max_h": 14.0, "roof": terra_mat},
	]
	for r_spec in rings:
		var radius: float = float(r_spec["r"])
		var cnt: int = int(r_spec["count"])
		var min_h: float = float(r_spec["min_h"])
		var max_h: float = float(r_spec["max_h"])
		var roof_m: Material = r_spec["roof"] as Material
		for i in range(cnt):
			var ang: float = (float(i) + 0.5) * (TAU / float(cnt))
			# Keep the 4 grand cardinal avenues open straight to El Núcleo!
			var near_avenue: bool = false
			for ga in [0.0, PI * 0.5, PI, PI * 1.5]:
				if absf(wrapf(ang - ga, -PI, PI)) < 0.14:
					near_avenue = true
					break
			if near_avenue:
				continue

			var bh: float = rng.randf_range(min_h, max_h)
			var bw: float = rng.randf_range(9.5, 13.5)
			var bd: float = rng.randf_range(9.5, 13.0)
			var bpos: Vector3 = Vector3(cos(ang) * radius, bh * 0.5, sin(ang) * radius)

			var house_mesh: BoxMesh = BoxMesh.new()
			house_mesh.size = Vector3(bw, bh, bd)
			var house: MeshInstance3D = MeshInstance3D.new()
			house.mesh = house_mesh
			house.material_override = timber_mat if (i % 2 == 0) else stone_mat
			house.position = bpos
			house.rotation.y = -ang + PI * 0.5
			skyline.add_child(house)

			var gable_mesh: PrismMesh = PrismMesh.new()
			gable_mesh.size = Vector3(bw + 1.2, 4.8, bd + 1.2)
			var gable: MeshInstance3D = MeshInstance3D.new()
			gable.mesh = gable_mesh
			gable.material_override = roof_m if (i % 3 != 0) else (slate_mat if roof_m == terra_mat else terra_mat)
			gable.position = Vector3(bpos.x, bh + 2.4, bpos.z)
			gable.rotation.y = -ang + PI * 0.5
			skyline.add_child(gable)


func _build_torre_del_nucleo(dark_stone_mat: Material, wall_mat: Material, slate_mat: Material) -> void:
	var core_node: Node3D = Node3D.new()
	core_node.name = "TorreDelNucleo"
	core_node.add_to_group("a1_core")
	_city_root.add_child(core_node)

	# Stepped grand arcane plinth & octagonal spire rising 58 m into the sky
	var tiers: Array[Dictionary] = [
		{"r_top": 19.0, "r_bot": 22.0, "h": 10.0, "y": 5.0, "mat": dark_stone_mat},
		{"r_top": 13.5, "r_bot": 16.5, "h": 16.0, "y": 18.0, "mat": wall_mat},
		{"r_top": 8.5, "r_bot": 11.2, "h": 18.0, "y": 35.0, "mat": dark_stone_mat},
		{"r_top": 5.6, "r_bot": 7.6, "h": 14.0, "y": 51.0, "mat": slate_mat},
	]
	for t_idx in range(tiers.size()):
		var t: Dictionary = tiers[t_idx]
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = float(t["r_top"])
		cm.bottom_radius = float(t["r_bot"])
		cm.height = float(t["h"])
		cm.radial_segments = 8
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "CoreTier_%d" % t_idx
		mi.mesh = cm
		mi.material_override = t["mat"] as Material
		mi.position = Vector3(0.0, float(t["y"]), 0.0)
		core_node.add_child(mi)

	# Four tall arcane crystal buttress spires flanking the tower crown
	var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.28, 0.94, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.24, 0.90, 1.0)
	glow_mat.emission_energy_multiplier = 3.2
	glow_mat.roughness = 0.2

	for b_idx in range(4):
		var ang: float = float(b_idx) * (PI * 0.5) + PI * 0.25
		var fin_m: BoxMesh = BoxMesh.new()
		fin_m.size = Vector3(2.4, 34.0, 5.2)
		var fin: MeshInstance3D = MeshInstance3D.new()
		fin.mesh = fin_m
		fin.material_override = dark_stone_mat
		fin.position = Vector3(cos(ang) * 11.5, 39.0, sin(ang) * 11.5)
		fin.rotation.y = -ang
		core_node.add_child(fin)

		var rune_m: BoxMesh = BoxMesh.new()
		rune_m.size = Vector3(0.65, 28.0, 0.65)
		var rune: MeshInstance3D = MeshInstance3D.new()
		rune.mesh = rune_m
		rune.material_override = glow_mat
		rune.position = Vector3(cos(ang) * 14.1, 39.5, sin(ang) * 14.1)
		core_node.add_child(rune)

	# Hovering rotating arcane ring & crystal at summit (y = 63 m)
	_core_crystal_pivot = Node3D.new()
	_core_crystal_pivot.name = "CoreCrystalSummit"
	_core_crystal_pivot.position = Vector3(0.0, 63.0, 0.0)
	core_node.add_child(_core_crystal_pivot)

	var ring_m: TorusMesh = TorusMesh.new()
	ring_m.inner_radius = 7.6
	ring_m.outer_radius = 8.8
	ring_m.rings = 24
	ring_m.ring_segments = 8
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = ring_m
	ring.material_override = glow_mat
	ring.rotation_degrees = Vector3(18.0, 0.0, 12.0)
	_core_crystal_pivot.add_child(ring)

	# Blazing 280-meter-tall cyan-violet spiraling Core Beam rising into the sky!
	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 5.4
	beam_mesh.bottom_radius = 3.8
	beam_mesh.height = 280.0
	beam_mesh.radial_segments = 20
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false

	var beam_mi: MeshInstance3D = MeshInstance3D.new()
	beam_mi.name = "CoreSkyBeam"
	beam_mi.mesh = beam_mesh
	beam_mi.position = Vector3(0.0, 185.0, 0.0)
	beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if ResourceLoader.exists(CORE_BEAM_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(CORE_BEAM_SHADER_PATH)
		if sh is Shader:
			var bmat: ShaderMaterial = ShaderMaterial.new()
			bmat.shader = sh as Shader
			bmat.set_shader_parameter("emission_intensity", 3.4)
			bmat.set_shader_parameter("overall_alpha", 0.94)
			beam_mi.material_override = bmat
	if beam_mi.material_override == null:
		var fb_beam: StandardMaterial3D = StandardMaterial3D.new()
		fb_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb_beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fb_beam.cull_mode = BaseMaterial3D.CULL_DISABLED
		fb_beam.albedo_color = Color(0.28, 0.94, 1.0, 0.65)
		beam_mi.material_override = fb_beam
	core_node.add_child(beam_mi)

	# Radiant cyan core omni light illuminating the central spire
	var core_light: OmniLight3D = OmniLight3D.new()
	core_light.name = "CoreSummitLight"
	core_light.position = Vector3(0.0, 66.0, 0.0)
	core_light.light_color = Color(0.28, 0.92, 1.0)
	core_light.light_energy = 8.0
	core_light.omni_range = 120.0
	core_light.omni_attenuation = 1.2
	core_light.shadow_enabled = false
	core_node.add_child(core_light)


func _build_cardinal_gate(
	gate_id: String,
	banner_text: String,
	outward_dir: Vector3,
	target_spawn: String,
	wall_mat: Material,
	dark_stone_mat: Material,
	slate_mat: Material,
	wall_body: StaticBody3D
) -> void:
	var gate_root: Node3D = Node3D.new()
	gate_root.name = gate_id.to_pascal_case()
	gate_root.position = outward_dir * city_wall_radius_m
	gate_root.rotation.y = atan2(outward_dir.x, outward_dir.z)
	_city_root.add_child(gate_root)

	# Twin monumental gatehouse towers flanking the 14 m wide arched entry
	_build_watchtower(gate_root, "GateTowerL", Vector3(-9.2, 0.0, 0.6), 4.6, 24.5, wall_mat, slate_mat)
	_build_watchtower(gate_root, "GateTowerR", Vector3(9.2, 0.0, 0.6), 4.6, 24.5, wall_mat, slate_mat)

	# Overhead gatehouse bridge lintel & crest
	var lintel_m: BoxMesh = BoxMesh.new()
	lintel_m.size = Vector3(16.0, 6.2, 6.4)
	var lintel: MeshInstance3D = MeshInstance3D.new()
	lintel.name = "GateArchLintel"
	lintel.mesh = lintel_m
	lintel.material_override = dark_stone_mat
	lintel.position = Vector3(0.0, 12.8, 0.0)
	gate_root.add_child(lintel)

	# Glowing cyan entry threshold portal ribbon inside the open archway
	var portal_mat: StandardMaterial3D = StandardMaterial3D.new()
	portal_mat.albedo_color = Color(0.26, 0.90, 1.0, 0.34)
	portal_mat.emission_enabled = true
	portal_mat.emission = Color(0.24, 0.90, 1.0)
	portal_mat.emission_energy_multiplier = 1.8
	portal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	portal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	portal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var arch_glow_m: QuadMesh = QuadMesh.new()
	arch_glow_m.size = Vector2(11.6, 9.2)
	var arch_glow: MeshInstance3D = MeshInstance3D.new()
	arch_glow.name = "GateThresholdGlow"
	arch_glow.mesh = arch_glow_m
	arch_glow.material_override = portal_mat
	arch_glow.position = Vector3(0.0, 4.6, -1.6)
	arch_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate_root.add_child(arch_glow)

	# Crisp Spanish gate banner above archway
	var lbl: Label3D = Label3D.new()
	lbl.name = "GateBannerLabel"
	lbl.text = banner_text
	lbl.position = Vector3(0.0, 13.0, 3.45)
	lbl.pixel_size = 0.016
	lbl.font_size = 42
	lbl.outline_size = 12
	lbl.modulate = Color(0.96, 0.92, 0.78, 1.0)
	lbl.outline_modulate = Color(0.04, 0.06, 0.12, 0.95)
	gate_root.add_child(lbl)

	# Solid colliders for the twin gatehouse towers + rear interior blocker
	for side_x in [-9.2, 9.2]:
		var t_col: CollisionShape3D = CollisionShape3D.new()
		var t_cyl: CylinderShape3D = CylinderShape3D.new()
		t_cyl.radius = 4.6
		t_cyl.height = 24.0
		t_col.shape = t_cyl
		t_col.position = gate_root.position + gate_root.basis * Vector3(side_x, 12.0, 0.6)
		wall_body.add_child(t_col)

	var back_col: CollisionShape3D = CollisionShape3D.new()
	var back_box: BoxShape3D = BoxShape3D.new()
	back_box.size = Vector3(15.0, 14.0, 2.0)
	back_col.shape = back_box
	back_col.position = gate_root.position + gate_root.basis * Vector3(0.0, 7.0, -3.5)
	back_col.rotation.y = gate_root.rotation.y
	wall_body.add_child(back_col)

	# 1. Walk-through Area3D gate trigger (detects Player25D entering the archway!)
	var trigger: Area3D = Area3D.new()
	trigger.name = "WalkTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 2
	trigger.monitoring = _gate_triggers_enabled
	trigger.monitorable = false
	trigger.position = Vector3(0.0, 2.5, -0.4)
	gate_root.add_child(trigger)
	_gate_areas.append(trigger)

	var trig_col: CollisionShape3D = CollisionShape3D.new()
	var trig_box: BoxShape3D = BoxShape3D.new()
	trig_box.size = Vector3(11.0, 5.0, 4.2)
	trig_col.shape = trig_box
	trigger.add_child(trig_col)
	trigger.body_entered.connect(func(body: Node3D) -> void:
		if not _gate_triggers_enabled:
			return
		if body != null and (body.is_in_group("player_25d") or body is CharacterBody3D):
			_trigger_city_gate(gate_id, target_spawn)
	)

	# 2. Interactable3D ([E] Entrar a Ciudad Central) right in front of the archway!
	var inter: Interactable3DClass = Interactable3DClass.new()
	inter.name = "GateInteractable"
	inter.position = Vector3(0.0, 0.0, 3.6)
	inter.prompt_label = "Entrar a Ciudad Central"
	inter.prompt_height_offset = 2.6
	inter.interaction_radius = 4.2
	gate_root.add_child(inter)
	inter.interacted.connect(func(_player: Node) -> void:
		_trigger_city_gate(gate_id, target_spawn)
	)


func _trigger_city_gate(gate_id: String, target_spawn: String) -> void:
	if _gate_cooldown > 0.0:
		return
	var sm: Node = get_node_or_null("/root/SceneManager")
	if sm != null and bool(sm.get("is_transitioning")):
		return
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.get("is_active")):
		return
	_gate_cooldown = 1.5
	gate_entered.emit(gate_id, target_spawn)


# ==============================================================================
# 4. LUSH PIXEL-ART MULTIMESH FLORA & ROCKS (60 FPS ACROSS ALL 30 CHUNKS!)
# ==============================================================================

func _build_multimesh_flora() -> void:
	_flora_root = Node3D.new()
	_flora_root.name = "FloraMultiMeshes"
	add_child(_flora_root)

	var pine_tex: Texture2D = _load_texture_safe("res://assets/sprites/props_a1/prop_pine.png")
	var blossom_tex: Texture2D = _load_texture_safe("res://assets/sprites/props_a1/prop_blossom.png")
	var rock_tex: Texture2D = _load_texture_safe("res://assets/sprites/props_a1/prop_rocks.png")
	var grass_tuft_tex: Texture2D = _create_pixel_grass_tuft_texture()

	var pine_xforms: Array[Transform3D] = []
	var blossom_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var grass_xforms: Array[Transform3D] = []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 94107001

	var half_w: float = overworld_width_m * 0.49
	var half_h: float = overworld_height_m * 0.49

	# 1. Pines (midlands, valleys & mountain foothills)
	for _i in range(7200):
		if pine_xforms.size() >= 2100:
			break
		var wx: float = rng.randf_range(-half_w, half_w)
		var wz: float = rng.randf_range(-half_h, half_h)
		if not _is_valid_flora_spot(wx, wz, 22.0, 680.0, 0.34, true):
			continue
		var y: float = get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.92, 1.16)
		var t: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(wx, y - 0.16, wz))
		pine_xforms.append(t)

	# 2. Cherry Blossom & Flowering Groves (sunlit lowlands, riverbanks, arrival vista!)
	for _i in range(3400):
		if blossom_xforms.size() >= 680:
			break
		var wx: float = rng.randf_range(-half_w, half_w)
		var wz: float = rng.randf_range(-half_h, half_h)
		if not _is_valid_flora_spot(wx, wz, 14.0, 240.0, 0.28, true):
			continue
		var y: float = get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.92, 1.14)
		var t: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(wx, y - 0.16, wz))
		blossom_xforms.append(t)

	# 3. Mossy Rocks & Boulders (coastal shores, hill slopes, alpine talus)
	for _i in range(3600):
		if rock_xforms.size() >= 920:
			break
		var wx: float = rng.randf_range(-half_w, half_w)
		var wz: float = rng.randf_range(-half_h, half_h)
		if not _is_valid_flora_spot(wx, wz, 4.0, 1180.0, 0.52, false):
			continue
		var y: float = get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.84, 1.10)
		var t: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(wx, y - 0.18, wz))
		rock_xforms.append(t)

	# 4. Swaying Pixel-Art Grass & Wildflower Tufts (lush meadows & scenic arrival overlook!)
	for _i in range(9500):
		if grass_xforms.size() >= 4400:
			break
		var wx: float = rng.randf_range(-half_w, half_w)
		var wz: float = rng.randf_range(-half_h, half_h)
		if not _is_valid_flora_spot(wx, wz, 12.0, 420.0, 0.30, true):
			continue
		var y: float = get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.88, 1.14)
		var t: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), Vector3(wx, y - 0.04, wz))
		grass_xforms.append(t)

	# Add extra hand-framed blossom trees & lush grass tufts framing the Arrival Clearing overlook!
	for _i in range(220):
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(12.5, 42.0)
		var wx: float = cos(ang) * dist
		var wz: float = 148.0 + sin(ang) * dist
		# Keep the sightline straight north to South Gate wide open!
		if absf(wx) < 11.0 and wz < 152.0:
			continue
		if _is_valid_flora_spot(wx, wz, 12.0, 260.0, 0.30, true):
			var y: float = get_height_at(wx, wz)
			if rng.randf() < 0.14:
				var sc_b: float = rng.randf_range(0.95, 1.20)
				blossom_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc_b, sc_b, sc_b)), Vector3(wx, y - 0.16, wz)))
			else:
				var sc_g: float = rng.randf_range(0.85, 1.20)
				grass_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc_g, sc_g, sc_g)), Vector3(wx, y - 0.04, wz)))

	# Build the 4 MultiMeshInstance3D layers (exact 20.0 texels/m quads: 128px*0.025 = 3.2m!)
	if pine_tex != null and not pine_xforms.is_empty():
		_spawn_foliage_multimesh("PineTreesMultiMesh", pine_tex, Vector2(3.2, 3.2), pine_xforms, 0.10, 1.8, true)
	if blossom_tex != null and not blossom_xforms.is_empty():
		_spawn_foliage_multimesh("BlossomTreesMultiMesh", blossom_tex, Vector2(3.2, 3.2), blossom_xforms, 0.13, 2.0, true)
	if rock_tex != null and not rock_xforms.is_empty():
		_spawn_foliage_multimesh("MossyRocksMultiMesh", rock_tex, Vector2(3.2, 3.2), rock_xforms, 0.0, 0.0, false)
	if grass_tuft_tex != null and not grass_xforms.is_empty():
		_spawn_foliage_multimesh("GrassTuftsMultiMesh", grass_tuft_tex, Vector2(1.6, 1.0), grass_xforms, 0.18, 2.6, false)


func _is_valid_flora_spot(
	wx: float,
	wz: float,
	min_alt_m: float,
	max_alt_m: float,
	max_slope: float,
	require_grass: bool
) -> bool:
	var r_city: float = sqrt(wx * wx + wz * wz)
	if r_city < city_wall_radius_m + 18.0:
		return false
	var alt_m: float = get_real_altitude_m(wx, wz)
	if alt_m < min_alt_m or alt_m > max_alt_m:
		return false
	var uv: Vector2 = world_to_uv(wx, wz)
	var splat: Color = _sample_rgba_bilinear(_splat_rgba, uv.x, uv.y)
	if splat.a > 0.12:
		return false
	if require_grass and splat.g < 0.35:
		return false
	var river_v: float = _sample_gray_bilinear(_rivers_bytes, uv.x, uv.y) / 255.0
	if river_v > 0.18:
		return false
	for pad in _flat_pad_zones:
		var dx: float = wx - pad.x
		var dz: float = wz - pad.y
		var clear_r: float = pad.z * 0.72
		if dx * dx + dz * dz < clear_r * clear_r:
			return false
	# Check local slope so trees never jut out of sheer vertical cliff faces
	var h0: float = get_height_at(wx, wz)
	var hx: float = get_height_at(wx + 2.0, wz)
	var hz: float = get_height_at(wx, wz + 2.0)
	var slope: float = sqrt((hx - h0) * (hx - h0) + (hz - h0) * (hz - h0)) * 0.5
	return slope <= max_slope


func _spawn_foliage_multimesh(
	node_name: String,
	tex: Texture2D,
	quad_size: Vector2,
	xforms: Array[Transform3D],
	wind_strength: float,
	wind_speed: float,
	cast_shadows: bool
) -> void:
	# Root-anchored quad (y from 0.0 to quad_size.y, UV.y=1 at bottom roots -> 0 sway at base!)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = quad_size
	quad.center_offset = Vector3(0.0, quad_size.y * 0.5, 0.0)

	var mat: Material = null
	if ResourceLoader.exists(FOLIAGE_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(FOLIAGE_SHADER_PATH)
		if sh is Shader:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = sh as Shader
			smat.set_shader_parameter("albedo_tex", tex)
			smat.set_shader_parameter("billboard_y", true)
			smat.set_shader_parameter("alpha_scissor_threshold", 0.5)
			smat.set_shader_parameter("wind_strength", wind_strength)
			smat.set_shader_parameter("wind_speed", wind_speed)
			smat.set_shader_parameter("sun_translucency", 0.14 if wind_strength > 0.0 else 0.0)
			mat = smat

	if mat == null:
		var fb: StandardMaterial3D = StandardMaterial3D.new()
		fb.albedo_texture = tex
		fb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fb.alpha_scissor_threshold = 0.5
		fb.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		fb.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = fb

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = xforms.size()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(node_name.hash())
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		var v_tint: float = rng.randf_range(0.88, 1.08)
		mm.set_instance_color(i, Color(v_tint, clampf(v_tint * 1.02, 0.0, 1.1), v_tint * 0.96, 1.0))

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_flora_root.add_child(mmi)


func _create_pixel_grass_tuft_texture() -> ImageTexture:
	# Crisp 32x20 logical pixel-art grass & wildflower tuft (at 1.6x1.0 m -> EXACT 20.0 texels/m!)
	var w: int = 32
	var h: int = 20
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var dark_g: Color = Color("#2c5f2d")
	var mid_g: Color = Color("#4a8e38")
	var light_g: Color = Color("#82c248")
	var flower_y: Color = Color("#ffe56e")
	var flower_w: Color = Color("#fff8ee")

	var blades: Array[Vector4] = [
		# (base_x, height, lean, color_idx)
		Vector4(4, 9, -2, 0), Vector4(7, 13, -1, 1), Vector4(10, 16, -2, 2),
		Vector4(13, 12, 0, 0), Vector4(16, 18, 1, 2), Vector4(19, 14, 1, 1),
		Vector4(22, 15, 2, 2), Vector4(25, 11, 2, 1), Vector4(27, 8, 2, 0),
	]
	for b in blades:
		var bx: float = b.x
		var bh: int = int(b.y)
		var lean: float = b.z
		var c_idx: int = int(b.w)
		for step in range(bh):
			var t: float = float(step) / maxf(float(bh - 1), 1.0)
			var px: int = clampi(int(round(bx + lean * t * t)), 0, w - 1)
			var py: int = clampi(h - 1 - step, 0, h - 1)
			var col: Color = dark_g if t < 0.35 else (mid_g if (t < 0.72 or c_idx == 0) else light_g)
			img.set_pixel(px, py, col)
			if t < 0.55 and px + 1 < w:
				img.set_pixel(px + 1, py, dark_g if t < 0.25 else mid_g)

	# Tiny 2x2 pixel-art wildflowers on two tall stems
	for fpt in [[10, 4, flower_y], [22, 5, flower_w]]:
		var fx: int = int(fpt[0])
		var fy: int = int(fpt[1])
		var fcol: Color = fpt[2] as Color
		for dy in range(2):
			for dx in range(2):
				if fx + dx < w and fy + dy < h:
					img.set_pixel(fx + dx, fy + dy, fcol)

	return ImageTexture.create_from_image(img)
