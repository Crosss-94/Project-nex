class_name IslaA1Map
extends CanvasLayer

## Full-screen Horizon Zero Dawn inspired 3D Interactive Map & Fast Travel ([M] / [Tab] / [Esc]).
## Renders an isolated 3D relief diorama of Isla A1 (6.25 km x 7.50 km) inside a dedicated
## SubViewport (own_world_3d = true) with persistent obsidian Fog of War, grazing rim lighting,
## smooth inertial Pan/Zoom/Tilt/Orbit, center targeting crosshair, category filters [F],
## Center on Player [C], Custom Diamond Waypoint [X] synced to 3D HUD compass, and Fast Travel [Enter].
## Styled 100% with NexPanel / nex_ui_theme.tres (slate-blue, bronze corners, cyan accents).

signal map_opened
signal map_closed
signal fast_travel_triggered(teleport_id: String, target_scene: String)

const HEIGHTMAP_PATH: String = "res://assets/world_a1/a1_heightmap.png"
const SPLATMAP_PATH: String = "res://assets/world_a1/a1_biome_splatmap.png"
const RIVERS_PATH: String = "res://assets/world_a1/a1_rivers_mask.png"
const MAP_SHADER_PATH: String = "res://shaders/world_3d/map_3d_hzd.gdshader"
const LANDMARKS_JSON_PATH: String = "res://data/world_a1/a1_landmarks.json"
const OVERWORLD_SCENE_PATH: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const CIUDAD_CENTRAL_SCENE_PATH: String = "res://scenes/world_a1/ciudad_central_a1.tscn"

# Real 1:1 Isla A1 world dimensions (meters & km)
const ISLA_WIDTH_KM: float = 6.25
const ISLA_HEIGHT_KM: float = 7.50
const OVERWORLD_WIDTH_M: float = 6250.0
const OVERWORLD_HEIGHT_M: float = 7500.0
const CITY_WALL_RADIUS_OVERWORLD_M: float = 625.0
const CITY_INTERIOR_WALL_RADIUS_M: float = 625.0
const CITY_BASE_ALTITUDE_M: float = 65.0
const VISUAL_HEIGHT_SCALE: float = 0.38
const MAX_ALTITUDE_M: float = 1650.0

# 3D Map Diorama Scale: 1 diorama unit = 100 m real -> 62.5 x 75.0 units, well-proportioned relief
const DIORAMA_W: float = 62.5
const DIORAMA_H: float = 75.0
const DIORAMA_ELEV_MAX: float = 9.4
const MESH_SEG_X: int = 156
const MESH_SEG_Z: int = 188

const HEIGHT_BAND_BYTES: Array[float] = [0.0, 28.0, 32.0, 72.0, 108.0, 146.0, 192.0, 232.0, 255.0]
const HEIGHT_BAND_ALTS: Array[float] = [-120.0, -2.0, 0.0, 100.0, 250.0, 500.0, 1000.0, 1500.0, 1650.0]

const CARDINAL_GATES: Array[Dictionary] = [
	{"id": "gate_north", "short": "N", "label": "Puerta Norte", "u": 0.500, "v": 0.4147},
	{"id": "gate_south", "short": "S", "label": "Puerta Sur", "u": 0.500, "v": 0.5853},
	{"id": "gate_east", "short": "E", "label": "Puerta Este", "u": 0.6024, "v": 0.500},
	{"id": "gate_west", "short": "O", "label": "Puerta Oeste", "u": 0.3976, "v": 0.500},
]

const CAM_DIST_MIN: float = 16.0
const CAM_DIST_MAX: float = 108.0
const CAM_PITCH_MIN_DEG: float = -88.0
const CAM_PITCH_MAX_DEG: float = -34.0
const CAM_PITCH_DEFAULT_DEG: float = -54.0

const TELEPORT_ORDER: Array[String] = [
	"tp_central",
	"tp_noroeste",
	"tp_este",
	"tp_sur",
]

const HZD_TABS: Array[Dictionary] = [
	{"id": "skills", "label": "HABILIDADES", "active": false},
	{"id": "inventory", "label": "INVENTARIO", "active": false},
	{"id": "crafting", "label": "CREACIÓN", "active": false},
	{"id": "map", "label": "MAPA", "active": true},
	{"id": "quests", "label": "MISIONES", "active": false},
	{"id": "notebook", "label": "LIBRETA", "active": false},
]

const TELEPORT_DEFAULTS: Dictionary = {
	"tp_central": {
		"title": "El Núcleo [Central]",
		"subtitle": "Plaza del Núcleo · Ciudad Central",
		"u": 0.500,
		"v": 0.500,
		"world_x": 0.0,
		"world_y": 0.15,
		"world_z": 24.0,
		"target_scene": CIUDAD_CENTRAL_SCENE_PATH,
		"spawn_id": "tp_central",
	},
	"tp_noroeste": {
		"title": "Teletransporte Noroeste",
		"subtitle": "Costa Noroeste · Paso del Puerto",
		"u": 0.342,
		"v": 0.158,
		"world_x": -987.5,
		"world_y": 28.0,
		"world_z": -2565.0,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_noroeste",
	},
	"tp_este": {
		"title": "Teletransporte Este",
		"subtitle": "Vertiente Oriental · Puerto Este",
		"u": 0.822,
		"v": 0.438,
		"world_x": 2012.5,
		"world_y": 95.0,
		"world_z": -465.0,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_este",
	},
	"tp_sur": {
		"title": "Teletransporte Sur",
		"subtitle": "Cabo Meridional · Puerto Sur",
		"u": 0.418,
		"v": 0.922,
		"world_x": -512.5,
		"world_y": 60.0,
		"world_z": 3165.0,
		"target_scene": OVERWORLD_SCENE_PATH,
		"spawn_id": "tp_sur",
	},
}

const LANDMARK_CATALOG_ORDER: Array[Dictionary] = [
	{"id": "ciudad_central", "label": "Ciudad Central", "subtitle": "Muralla circular Ø 1,25 km · El Núcleo", "category": "city_ports", "icon": "◎", "color": Color(0.95, 0.78, 0.34), "u": 0.500, "v": 0.500},
	{"id": "cordillera_norte", "label": "Cordillera Norte", "subtitle": "Picos nevados hasta 2.150 m", "category": "regions", "icon": "▲", "color": Color(0.86, 0.77, 0.62), "u": 0.435, "v": 0.255},
	{"id": "cordillera_oriental", "label": "Cordillera Oriental", "subtitle": "Macizo rocoso del este", "category": "regions", "icon": "▲", "color": Color(0.86, 0.77, 0.62), "u": 0.725, "v": 0.675},
	{"id": "puerto_noroeste", "label": "Puerto Noroeste", "subtitle": "Embarcadero costero septentrional", "category": "city_ports", "icon": "⚓", "color": Color(0.45, 0.78, 1.0), "u": 0.232, "v": 0.192},
	{"id": "puerto_este", "label": "Puerto Este", "subtitle": "Muelle de la bahía oriental", "category": "city_ports", "icon": "⚓", "color": Color(0.45, 0.78, 1.0), "u": 0.888, "v": 0.440},
	{"id": "puerto_sur", "label": "Puerto Sur", "subtitle": "Muelle del cabo meridional", "category": "city_ports", "icon": "⚓", "color": Color(0.45, 0.78, 1.0), "u": 0.335, "v": 0.940},
	{"id": "civ_noroeste", "label": "Civilización NO", "subtitle": "Asentamiento fronterizo (por determinar)", "category": "special", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.318, "v": 0.200},
	{"id": "civ_este", "label": "Civilización E", "subtitle": "Asentamiento del valle oriental", "category": "special", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.854, "v": 0.412},
	{"id": "civ_sur", "label": "Civilización S", "subtitle": "Asentamiento costero del sur", "category": "special", "icon": "●", "color": Color(0.46, 0.92, 0.52), "u": 0.312, "v": 0.880},
	{"id": "casa_ser_misterioso", "label": "Casa del Ser Misterioso", "subtitle": "Cabaña aislada en la costa noreste", "category": "special", "icon": "⌂", "color": Color(0.44, 0.86, 1.0), "u": 0.608, "v": 0.152},
]

@export var toggle_enabled: bool = true
@export var is_city_interior_override: int = -1  # -1 = auto-detect, 0 = overworld, 1 = ciudad_central

@onready var _backdrop: Control = $Backdrop
@onready var _viewport_container: SubViewportContainer = $Backdrop/MapViewportContainer
@onready var _sub_viewport: SubViewport = $Backdrop/MapViewportContainer/MapSubViewport
@onready var _map_overlay: Control = $Backdrop/MapOverlay

# Isolated 3D diorama world nodes
var _world_root: Node3D = null
var _terrain_mesh_inst: MeshInstance3D = null
var _terrain_shader_mat: ShaderMaterial = null
var _cam_pivot: Node3D = null
var _cam_pitch_node: Node3D = null
var _map_camera: Camera3D = null
var _core_spire: MeshInstance3D = null
var _player_beacon: Node3D = null
var _waypoint_beacon: Node3D = null

# Data textures
var _height_img: Image = null
var _fog_tex: ImageTexture = null

# HUD overlay widgets (built procedurally with NexPanel / nex_ui_theme.tres)
var _top_bar: PanelContainer = null
var _close_btn: Button = null
var _filter_drawer: PanelContainer = null
var _filter_visible: bool = true
var _filter_checks: Dictionary = {}  # cat -> Button
var _filters: Dictionary = {
	"teleports": true,
	"city_ports": true,
	"regions": true,
	"special": true,
	"waypoint": true,
}
var _tp_counter_lbl: Label = null
var _explored_lbl: Label = null
var _teleport_list: VBoxContainer = null
var _teleport_buttons: Dictionary = {}
var _feedback_lbl: Label = null
var _crosshair_card: PanelContainer = null
var _ch_title_lbl: Label = null
var _ch_sub_lbl: Label = null
var _ch_meta_lbl: Label = null
var _ch_action_lbl: Label = null
var _bottom_bar: PanelContainer = null
var _btn_center: Button = null
var _btn_waypoint: Button = null
var _btn_travel: Button = null
var _btn_filter: Button = null
var _telemetry_lbl: Label = null

# State & camera inertia
var _is_open: bool = false
var _fast_travel_source_id: String = ""
var _player_ref: Node3D = null
var _previous_player_locked: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _anim_time: float = 0.0
var _open_tween: Tween = null
var _feedback_timer: float = 0.0

var _landmarks_data: Dictionary = {}
var _teleports_data: Dictionary = {}
var _player_u: float = 0.500
var _player_v: float = 0.500
var _player_altitude_m: float = CITY_BASE_ALTITUDE_M
var _player_zone_name: String = "Ciudad Central"

var _cam_target_xz: Vector2 = Vector2.ZERO
var _cam_goal_xz: Vector2 = Vector2.ZERO
var _cam_dist: float = 54.0
var _cam_goal_dist: float = 54.0
var _cam_yaw_deg: float = 0.0
var _cam_goal_yaw_deg: float = 0.0
var _cam_pitch_deg: float = CAM_PITCH_DEFAULT_DEG
var _cam_goal_pitch_deg: float = CAM_PITCH_DEFAULT_DEG
var _pan_drag: bool = false
var _orbit_drag: bool = false
var _drag_moved: bool = false

# Crosshair targeting state
var _crosshair_u: float = 0.500
var _crosshair_v: float = 0.500
var _crosshair_alt_m: float = CITY_BASE_ALTITUDE_M
var _targeted_poi_id: String = ""
var _targeted_poi_is_tp: bool = false
var _screen_poi_rects: Array[Dictionary] = []  # [{id, is_tp, pos, radius}]


func _ready() -> void:
	layer = 50
	add_to_group("isla_a1_map")
	process_mode = Node.PROCESS_MODE_ALWAYS

	_load_landmarks_catalog()
	_build_3d_diorama_world()
	_build_hzd_hud()

	if _map_overlay != null:
		_map_overlay.draw.connect(_on_map_overlay_draw)
	if _viewport_container != null:
		_viewport_container.gui_input.connect(_on_viewport_gui_input)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("fog_updated"):
		gs.connect("fog_updated", _refresh_fog_texture)

	if _backdrop != null:
		_backdrop.visible = false
	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_is_open = false
	set_process(false)


func _exit_tree() -> void:
	set_process(false)
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null
	if _is_open:
		_is_open = false
		_lock_player_controls(false)


# =============================================================================
# 3D ISOLATED SUBVIEWPORT DIORAMA CONSTRUCTION
# =============================================================================

func _build_3d_diorama_world() -> void:
	if _sub_viewport == null:
		return
	_world_root = Node3D.new()
	_world_root.name = "MapDioramaWorld"
	_sub_viewport.add_child(_world_root)

	# 1. Obsidian HZD WorldEnvironment (linear tonemap & NO bloom so explored pixel-art map NEVER blows out to white!)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.018, 0.031, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.34, 0.46, 1.0)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "MapWorldEnv"
	we.environment = env
	_world_root.add_child(we)

	# 2. Controlled directional lights for any shaded 3D beacons (terrain itself uses unshaded pixel-art hillshade)
	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.name = "GrazingKeyLight"
	key_light.light_color = Color(0.95, 0.90, 0.82, 1.0)
	key_light.light_energy = 1.0
	key_light.rotation_degrees = Vector3(-31.0, 42.0, 0.0)
	key_light.shadow_enabled = false
	_world_root.add_child(key_light)

	var rim_light: DirectionalLight3D = DirectionalLight3D.new()
	rim_light.name = "CyanRimLight"
	rim_light.light_color = Color(0.35, 0.72, 0.98, 1.0)
	rim_light.light_energy = 0.25
	rim_light.rotation_degrees = Vector3(-22.0, -135.0, 0.0)
	rim_light.shadow_enabled = false
	_world_root.add_child(rim_light)

	# 3. Load raw lossless PNG rasters directly so splatmap RGBA (A = road) is NEVER altered by import settings!
	var h_tex: Texture2D = _load_raw_data_tex(HEIGHTMAP_PATH)
	var s_tex: Texture2D = _load_raw_data_tex(SPLATMAP_PATH)
	var r_tex: Texture2D = _load_raw_data_tex(RIVERS_PATH)
	if h_tex != null:
		_height_img = h_tex.get_image()
	else:
		var abs_h: String = ProjectSettings.globalize_path(HEIGHTMAP_PATH)
		if FileAccess.file_exists(abs_h):
			_height_img = Image.load_from_file(abs_h)

	_terrain_mesh_inst = MeshInstance3D.new()
	_terrain_mesh_inst.name = "IslaA1ReliefMesh"
	_terrain_mesh_inst.mesh = _generate_relief_mesh()

	var shader_res: Resource = ResourceLoader.load(MAP_SHADER_PATH) if ResourceLoader.exists(MAP_SHADER_PATH) else null
	if shader_res is Shader:
		_terrain_shader_mat = ShaderMaterial.new()
		_terrain_shader_mat.shader = shader_res as Shader
		if h_tex != null:
			_terrain_shader_mat.set_shader_parameter("heightmap_tex", h_tex)
		if s_tex != null:
			_terrain_shader_mat.set_shader_parameter("splatmap_tex", s_tex)
		if r_tex != null:
			_terrain_shader_mat.set_shader_parameter("rivers_tex", r_tex)
		_refresh_fog_texture()
		_terrain_mesh_inst.material_override = _terrain_shader_mat
	_world_root.add_child(_terrain_mesh_inst)

	# 4. 3D Holographic Beacons (Core Spire, Player Pin, Custom Waypoint)
	_build_3d_beacons()

	# 5. Orbital 3D Camera Rig
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "MapCamPivot"
	_world_root.add_child(_cam_pivot)

	_cam_pitch_node = Node3D.new()
	_cam_pitch_node.name = "MapCamPitch"
	_cam_pivot.add_child(_cam_pitch_node)

	_map_camera = Camera3D.new()
	_map_camera.name = "MapCamera3D"
	_map_camera.fov = 40.0
	_map_camera.near = 0.5
	_map_camera.far = 360.0
	_map_camera.current = true
	_cam_pitch_node.add_child(_map_camera)

	_apply_camera_rig()


func _generate_relief_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols: int = MESH_SEG_X
	var rows: int = MESH_SEG_Z
	var stride: int = cols + 1
	var verts: PackedVector3Array = PackedVector3Array()
	verts.resize((cols + 1) * (rows + 1))
	var uvs: PackedVector2Array = PackedVector2Array()
	uvs.resize((cols + 1) * (rows + 1))

	for gz in range(rows + 1):
		var v: float = float(gz) / float(rows)
		var wz: float = (v - 0.5) * DIORAMA_H
		for gx in range(cols + 1):
			var u: float = float(gx) / float(cols)
			var wx: float = (u - 0.5) * DIORAMA_W
			var h_norm: float = _sample_height_norm(u, v)
			var wy: float = h_norm * DIORAMA_ELEV_MAX
			var idx: int = gz * stride + gx
			verts[idx] = Vector3(wx, wy, wz)
			uvs[idx] = Vector2(u, v)

	for gz in range(rows):
		for gx in range(cols):
			var i00: int = gz * stride + gx
			var i10: int = i00 + 1
			var i01: int = i00 + stride
			var i11: int = i01 + 1

			st.set_uv(uvs[i00])
			st.add_vertex(verts[i00])
			st.set_uv(uvs[i10])
			st.add_vertex(verts[i10])
			st.set_uv(uvs[i01])
			st.add_vertex(verts[i01])

			st.set_uv(uvs[i10])
			st.add_vertex(verts[i10])
			st.set_uv(uvs[i11])
			st.add_vertex(verts[i11])
			st.set_uv(uvs[i01])
			st.add_vertex(verts[i01])

	st.generate_normals()
	return st.commit()


func _build_3d_beacons() -> void:
	# Ciudad Central Core Spire Beam
	var core_mat: StandardMaterial3D = StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.albedo_color = Color(0.28, 0.94, 1.0, 0.72)
	var beam: CylinderMesh = CylinderMesh.new()
	beam.top_radius = 0.08
	beam.bottom_radius = 0.34
	beam.height = 9.0
	beam.radial_segments = 10
	_core_spire = MeshInstance3D.new()
	_core_spire.name = "CoreSkyBeacon"
	_core_spire.mesh = beam
	_core_spire.material_override = core_mat
	_core_spire.position = _uv_to_diorama_pos(0.5, 0.5) + Vector3(0.0, 4.5, 0.0)
	_world_root.add_child(_core_spire)

	# Player 3D Beacon (gold pin)
	_player_beacon = Node3D.new()
	_player_beacon.name = "Player3DBeacon"
	var p_mat: StandardMaterial3D = StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_color = Color(1.0, 0.88, 0.28, 1.0)
	var p_cyl: CylinderMesh = CylinderMesh.new()
	p_cyl.top_radius = 0.45
	p_cyl.bottom_radius = 0.04
	p_cyl.height = 2.2
	p_cyl.radial_segments = 6
	var p_mesh: MeshInstance3D = MeshInstance3D.new()
	p_mesh.mesh = p_cyl
	p_mesh.material_override = p_mat
	p_mesh.position = Vector3(0.0, 1.4, 0.0)
	_player_beacon.add_child(p_mesh)
	_world_root.add_child(_player_beacon)

	# Custom Waypoint 3D Beacon (cyan-gold diamond pillar)
	_waypoint_beacon = Node3D.new()
	_waypoint_beacon.name = "CustomWaypoint3DBeacon"
	var w_mat: StandardMaterial3D = StandardMaterial3D.new()
	w_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	w_mat.albedo_color = Color(0.36, 0.96, 1.0, 0.82)
	var w_cyl: CylinderMesh = CylinderMesh.new()
	w_cyl.top_radius = 0.14
	w_cyl.bottom_radius = 0.36
	w_cyl.height = 6.5
	w_cyl.radial_segments = 4
	var w_mesh: MeshInstance3D = MeshInstance3D.new()
	w_mesh.mesh = w_cyl
	w_mesh.material_override = w_mat
	w_mesh.position = Vector3(0.0, 3.25, 0.0)
	_waypoint_beacon.add_child(w_mesh)
	_waypoint_beacon.visible = false
	_world_root.add_child(_waypoint_beacon)


func _refresh_fog_texture() -> void:
	if _terrain_shader_mat == null:
		return
	var gs: Node = get_node_or_null("/root/GameState")
	var img: Image = null
	if gs != null and gs.has_method("get_a1_fog_image"):
		var res: Variant = gs.call("get_a1_fog_image")
		if res is Image:
			img = res as Image
	if img == null:
		img = Image.create(256, 308, false, Image.FORMAT_L8)
		img.fill(Color(0.0, 0.0, 0.0, 1.0))

	if _fog_tex == null:
		_fog_tex = ImageTexture.create_from_image(img)
	else:
		_fog_tex.update(img)
	_terrain_shader_mat.set_shader_parameter("fog_mask_tex", _fog_tex)


# =============================================================================
# HORIZON ZERO DAWN HUD (100% NexPanel / nex_ui_theme.tres)
# =============================================================================

func _build_hzd_hud() -> void:
	if _backdrop == null:
		return
	var ui_theme: Theme = NexPanel.get_ui_theme()

	# 1. Top HZD Navigation Tab Bar (HABILIDADES | INVENTARIO | CREACIÓN | MAPA | MISIONES | LIBRETA)
	_top_bar = PanelContainer.new()
	_top_bar.name = "HZDTopTabBar"
	_top_bar.theme = ui_theme
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 24.0
	_top_bar.offset_top = 16.0
	_top_bar.offset_right = -24.0
	_top_bar.offset_bottom = 82.0
	NexPanel.apply_to_panel(_top_bar, true, 22.0, 10.0, false)
	_backdrop.add_child(_top_bar)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	_top_bar.add_child(top_row)

	var brand_lbl: Label = Label.new()
	brand_lbl.text = "✦ ISLA A1 · 6,25 × 7,50 km"
	brand_lbl.add_theme_font_size_override("font_size", 16)
	brand_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	brand_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(brand_lbl)

	var tabs_center: HBoxContainer = HBoxContainer.new()
	tabs_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_center.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_center.add_theme_constant_override("separation", 26)
	top_row.add_child(tabs_center)

	for tab in HZD_TABS:
		var is_act: bool = bool(tab["active"])
		var t_lbl: Label = Label.new()
		t_lbl.text = ("✦  %s  ✦" % str(tab["label"])) if is_act else str(tab["label"])
		t_lbl.add_theme_font_size_override("font_size", 22 if is_act else 17)
		t_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if is_act else Color(0.45, 0.53, 0.62, 0.65))
		t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		t_lbl.tooltip_text = "Mapa táctico 3D de Isla A1" if is_act else "Próximamente"
		tabs_center.add_child(t_lbl)

	_close_btn = Button.new()
	_close_btn.name = "CloseButton"
	_close_btn.text = "✕  Cerrar  [M / Esc]"
	_close_btn.add_theme_font_size_override("font_size", 16)
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	NexPanel.apply_to_button(_close_btn, 16.0, 6.0)
	_close_btn.pressed.connect(close_map)
	top_row.add_child(_close_btn)

	# 2. Collapsible Left Filter & Fast Travel Drawer ([F])
	_filter_drawer = PanelContainer.new()
	_filter_drawer.name = "FilterAndFastTravelPanel"
	_filter_drawer.theme = ui_theme
	_filter_drawer.anchor_left = 0.0
	_filter_drawer.anchor_top = 0.0
	_filter_drawer.anchor_right = 0.0
	_filter_drawer.anchor_bottom = 0.0
	_filter_drawer.offset_left = 24.0
	_filter_drawer.offset_top = 98.0
	_filter_drawer.offset_right = 428.0
	_filter_drawer.offset_bottom = 964.0
	NexPanel.apply_to_panel(_filter_drawer, false, 20.0, 16.0, true)
	_backdrop.add_child(_filter_drawer)

	var drawer_vb: VBoxContainer = VBoxContainer.new()
	drawer_vb.add_theme_constant_override("separation", 10)
	_filter_drawer.add_child(drawer_vb)

	# Exploration progress header
	var exp_row: HBoxContainer = HBoxContainer.new()
	drawer_vb.add_child(exp_row)
	var exp_title: Label = Label.new()
	exp_title.text = "✦ CARTÓGRAFO NEX"
	exp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_title.add_theme_font_size_override("font_size", 17)
	exp_title.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	exp_row.add_child(exp_title)

	_explored_lbl = Label.new()
	_explored_lbl.text = "Explorado: 0%"
	_explored_lbl.add_theme_font_size_override("font_size", 15)
	_explored_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	exp_row.add_child(_explored_lbl)

	# Filters section
	var f_hdr: Label = Label.new()
	f_hdr.text = "FILTROS DE ICONOS  [F]"
	f_hdr.add_theme_font_size_override("font_size", 14)
	f_hdr.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	drawer_vb.add_child(f_hdr)

	var filter_defs: Array[Dictionary] = [
		{"key": "teleports", "label": "◆  Teletransportes"},
		{"key": "city_ports", "label": "◎  Ciudad y Puertos"},
		{"key": "regions", "label": "▲  Regiones y Cordilleras"},
		{"key": "special", "label": "⌂  Lugares especiales"},
		{"key": "waypoint", "label": "◆  Marcador propio"},
	]
	for fd in filter_defs:
		var key: String = str(fd["key"])
		var fbtn: Button = Button.new()
		fbtn.toggle_mode = true
		fbtn.button_pressed = true
		fbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fbtn.custom_minimum_size = Vector2(0.0, 34.0)
		fbtn.add_theme_font_size_override("font_size", 15)
		fbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		NexPanel.apply_to_button(fbtn, 12.0, 4.0)
		fbtn.toggled.connect(_on_filter_toggled.bind(key, str(fd["label"]), fbtn))
		fbtn.text = "☑  " + str(fd["label"])
		drawer_vb.add_child(fbtn)
		_filter_checks[key] = fbtn

	var sep1: HSeparator = HSeparator.new()
	drawer_vb.add_child(sep1)

	# Fast travel section
	var ft_row: HBoxContainer = HBoxContainer.new()
	drawer_vb.add_child(ft_row)
	var ft_hdr: Label = Label.new()
	ft_hdr.text = "◆ VIAJE RÁPIDO (OBELISCOS)"
	ft_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ft_hdr.add_theme_font_size_override("font_size", 15)
	ft_hdr.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	ft_row.add_child(ft_hdr)

	_tp_counter_lbl = Label.new()
	_tp_counter_lbl.text = "[1/4]"
	_tp_counter_lbl.add_theme_font_size_override("font_size", 15)
	_tp_counter_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	ft_row.add_child(_tp_counter_lbl)

	_teleport_list = VBoxContainer.new()
	_teleport_list.add_theme_constant_override("separation", 7)
	drawer_vb.add_child(_teleport_list)
	_build_teleport_buttons()

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_vb.add_child(spacer)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Arrastra para explorar el relieve 3D. Rueda para zoom y clic derecho para inclinar."
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	_feedback_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	drawer_vb.add_child(_feedback_lbl)

	# 3. Right-side Crosshair Inspection Card (Horizon Zero Dawn tooltip card)
	_crosshair_card = PanelContainer.new()
	_crosshair_card.name = "CrosshairInspectCard"
	_crosshair_card.theme = ui_theme
	_crosshair_card.anchor_left = 1.0
	_crosshair_card.anchor_top = 0.0
	_crosshair_card.anchor_right = 1.0
	_crosshair_card.anchor_bottom = 0.0
	_crosshair_card.offset_left = -410.0
	_crosshair_card.offset_top = 98.0
	_crosshair_card.offset_right = -24.0
	_crosshair_card.offset_bottom = 264.0
	_crosshair_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NexPanel.apply_to_panel(_crosshair_card, false, 20.0, 14.0, true)
	_backdrop.add_child(_crosshair_card)

	var ch_vb: VBoxContainer = VBoxContainer.new()
	ch_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch_vb.add_theme_constant_override("separation", 5)
	_crosshair_card.add_child(ch_vb)

	_ch_title_lbl = Label.new()
	_ch_title_lbl.text = "TERRITORIO INEXPLORADO"
	_ch_title_lbl.add_theme_font_size_override("font_size", 19)
	_ch_title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	ch_vb.add_child(_ch_title_lbl)

	_ch_sub_lbl = Label.new()
	_ch_sub_lbl.text = "Despeja la niebla explorando Isla A1"
	_ch_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ch_sub_lbl.add_theme_font_size_override("font_size", 14)
	_ch_sub_lbl.add_theme_color_override("font_color", NexPanel.COLOR_WHITE)
	ch_vb.add_child(_ch_sub_lbl)

	_ch_meta_lbl = Label.new()
	_ch_meta_lbl.text = "3,13 km E · 3,75 km S · Alt: 65 m"
	_ch_meta_lbl.add_theme_font_size_override("font_size", 14)
	_ch_meta_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	ch_vb.add_child(_ch_meta_lbl)

	_ch_action_lbl = Label.new()
	_ch_action_lbl.text = "[X] Colocar marcador aquí"
	_ch_action_lbl.add_theme_font_size_override("font_size", 13)
	_ch_action_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	ch_vb.add_child(_ch_action_lbl)

	# 4. Bottom Horizon Zero Dawn Control Bar
	_bottom_bar = PanelContainer.new()
	_bottom_bar.name = "HZDBottomControlBar"
	_bottom_bar.theme = ui_theme
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.offset_left = 24.0
	_bottom_bar.offset_top = -84.0
	_bottom_bar.offset_right = -24.0
	_bottom_bar.offset_bottom = -18.0
	NexPanel.apply_to_panel(_bottom_bar, true, 18.0, 8.0, false)
	_backdrop.add_child(_bottom_bar)

	var bot_row: HBoxContainer = HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 12)
	_bottom_bar.add_child(bot_row)

	var hints_lbl: Label = Label.new()
	hints_lbl.text = "[Arrastrar izq. / WASD] Desplazar   ·   [Rueda / +/-] Zoom   ·   [Arrastrar der. / Q·E] Inclinar"
	hints_lbl.add_theme_font_size_override("font_size", 14)
	hints_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	hints_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot_row.add_child(hints_lbl)

	var mid_sp: Control = Control.new()
	mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(mid_sp)

	_btn_filter = _make_action_btn("[F] Filtro", _toggle_filter_drawer)
	bot_row.add_child(_btn_filter)

	_btn_center = _make_action_btn("[C] Centrar", _center_on_player)
	bot_row.add_child(_btn_center)

	_btn_waypoint = _make_action_btn("[X] Marcador", _toggle_waypoint_at_crosshair)
	bot_row.add_child(_btn_waypoint)

	_btn_travel = _make_action_btn("[Enter] Viajar", _travel_to_targeted)
	bot_row.add_child(_btn_travel)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.text = "Ciudad Central · 65 m"
	_telemetry_lbl.add_theme_font_size_override("font_size", 14)
	_telemetry_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	_telemetry_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot_row.add_child(_telemetry_lbl)


func _make_action_btn(lbl: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = lbl
	b.add_theme_font_size_override("font_size", 14)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	NexPanel.apply_to_button(b, 12.0, 5.0)
	b.pressed.connect(cb)
	return b


func _build_teleport_buttons() -> void:
	if _teleport_list == null:
		return
	for child in _teleport_list.get_children():
		child.queue_free()
	_teleport_buttons.clear()

	for tp_id in TELEPORT_ORDER:
		var info: Dictionary = _teleports_data.get(tp_id, {})
		var btn: Button = Button.new()
		btn.name = "Btn_" + tp_id
		btn.custom_minimum_size = Vector2(0.0, 54.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		NexPanel.apply_to_button(btn, 12.0, 6.0)

		var row: HBoxContainer = HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		var m: MarginContainer = MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_right", 12)
		m.add_theme_constant_override("margin_top", 6)
		m.add_theme_constant_override("margin_bottom", 6)
		btn.add_child(m)
		m.add_child(row)

		var icon_lbl: Label = Label.new()
		icon_lbl.text = "◆"
		icon_lbl.add_theme_font_size_override("font_size", 18)
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_lbl)

		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 1)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)

		var t_lbl: Label = Label.new()
		t_lbl.text = str(info.get("title", tp_id))
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(t_lbl)

		var s_lbl: Label = Label.new()
		s_lbl.text = str(info.get("subtitle", ""))
		s_lbl.add_theme_font_size_override("font_size", 12)
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(s_lbl)

		var b_lbl: Label = Label.new()
		b_lbl.text = "VIAJAR"
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_lbl.add_theme_font_size_override("font_size", 12)
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(b_lbl)

		btn.pressed.connect(request_fast_travel.bind(tp_id))
		btn.mouse_entered.connect(_focus_camera_on_tp.bind(tp_id))
		_teleport_list.add_child(btn)
		_teleport_buttons[tp_id] = {
			"button": btn,
			"icon": icon_lbl,
			"title": t_lbl,
			"subtitle": s_lbl,
			"badge": b_lbl,
		}


func _on_filter_toggled(pressed: bool, key: String, base_label: String, btn: Button) -> void:
	_filters[key] = pressed
	btn.text = ("☑  " if pressed else "☐  ") + base_label
	_play_sfx("play_ui_hover")
	if _map_overlay != null:
		_map_overlay.queue_redraw()


func _toggle_filter_drawer() -> void:
	_filter_visible = not _filter_visible
	if _filter_drawer != null:
		_filter_drawer.visible = _filter_visible
	_play_sfx("play_ui_hover")


func _focus_camera_on_tp(tp_id: String) -> void:
	if not _is_teleport_unlocked(tp_id) or not _teleports_data.has(tp_id):
		return
	var info: Dictionary = _teleports_data[tp_id] as Dictionary
	var p3: Vector3 = _uv_to_diorama_pos(float(info.get("u", 0.5)), float(info.get("v", 0.5)))
	_cam_goal_xz = Vector2(p3.x, p3.z)


# =============================================================================
# PUBLIC API (100% backward compatible with existing callers)
# =============================================================================

func set_player_node(player: Node3D) -> void:
	_player_ref = player


func set_is_city_interior(inside_city: bool) -> void:
	is_city_interior_override = 1 if inside_city else 0


func is_open() -> bool:
	return _is_open


func is_map_open() -> bool:
	return _is_open


func get_player_telemetry() -> Dictionary:
	_update_player_telemetry()
	return {
		"u": _player_u,
		"v": _player_v,
		"x_km": _player_u * ISLA_WIDTH_KM,
		"z_km": _player_v * ISLA_HEIGHT_KM,
		"altitude_m": _player_altitude_m,
		"zone": _player_zone_name,
	}


func open_fast_travel(from_teleport_id: String = "") -> void:
	_fast_travel_source_id = from_teleport_id
	open_map(true)


func open_for_fast_travel(from_teleport_id: String = "") -> void:
	open_fast_travel(from_teleport_id)


func show_map(fast_travel_mode: bool = false) -> void:
	open_map(fast_travel_mode)


func toggle_map() -> void:
	if _is_open:
		close_map()
	else:
		_fast_travel_source_id = ""
		open_map(false)


func open_map(fast_travel_mode: bool = false) -> void:
	if _is_open:
		_refresh_all_ui()
		return
	var dm: Node = get_node_or_null("/root/DialogueManager")
	var sm: Node = get_node_or_null("/root/SceneManager")
	if (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
		return
	if _has_blocking_modal_open():
		return

	_is_open = true
	_anim_time = 0.0
	_pan_drag = false
	_orbit_drag = false

	# Release captured mouse cleanly for interactive 3D map navigation
	if DisplayServer.get_name() != "headless":
		_previous_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_lock_player_controls(true)
	_update_player_telemetry()
	_ensure_player_area_revealed()
	_refresh_fog_texture()

	# Start centered smoothly over the player
	var p3: Vector3 = _uv_to_diorama_pos(_player_u, _player_v)
	_cam_target_xz = Vector2(p3.x, p3.z)
	_cam_goal_xz = _cam_target_xz
	_cam_goal_dist = 46.0 if not fast_travel_mode else 62.0
	_cam_dist = _cam_goal_dist
	_cam_goal_pitch_deg = CAM_PITCH_DEFAULT_DEG
	_cam_pitch_deg = _cam_goal_pitch_deg
	_apply_camera_rig()

	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	_refresh_all_ui()

	if fast_travel_mode:
		_filter_visible = true
		if _filter_drawer != null:
			_filter_drawer.visible = true
		_set_feedback("Obelisco sintonizado — Elige un teletransporte activo o pulsa [Enter] sobre uno en el mapa.", NexPanel.COLOR_CYAN)
	else:
		_set_feedback("Arrastra izq. para desplazar · Rueda para zoom · Arrastra der. para inclinar · [X] marcador.", NexPanel.COLOR_SUBTLE)

	if _backdrop != null:
		_backdrop.visible = true
		_backdrop.modulate.a = 0.0
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		_open_tween = create_tween()
		_open_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	set_process(true)
	_play_sfx("play_ui_confirm")
	map_opened.emit()


func close_map() -> void:
	if not _is_open:
		return
	_is_open = false
	_fast_travel_source_id = ""
	_pan_drag = false
	_orbit_drag = false
	_lock_player_controls(false)
	set_process(false)

	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	if DisplayServer.get_name() != "headless" and _previous_mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _backdrop != null:
		if _open_tween != null and _open_tween.is_running():
			_open_tween.kill()
		_open_tween = create_tween()
		_open_tween.tween_property(_backdrop, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_open_tween.tween_callback(func() -> void:
			if not _is_open and _backdrop != null:
				_backdrop.visible = false
		)

	_play_sfx("play_ui_cancel")
	map_closed.emit()


# =============================================================================
# INTERACTIVE 3D CAMERA CONTROLS & SHORTCUTS
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not toggle_enabled:
		return
	if not (event is InputEventKey):
		return
	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	var code: Key = key_ev.keycode
	var phys: Key = key_ev.physical_keycode
	var is_map_key: bool = (code == KEY_M or phys == KEY_M or code == KEY_TAB or phys == KEY_TAB)
	if is_map_key:
		toggle_map()
		get_viewport().set_input_as_handled()
		return

	if not _is_open:
		return

	if code == KEY_ESCAPE or phys == KEY_ESCAPE or event.is_action_pressed("cancel"):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_F or phys == KEY_F:
		_toggle_filter_drawer()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_C or phys == KEY_C:
		_center_on_player()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_X or phys == KEY_X:
		_toggle_waypoint_at_crosshair()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_ENTER or code == KEY_KP_ENTER:
		_travel_to_targeted()
		get_viewport().set_input_as_handled()
		return
	if code == KEY_EQUAL or code == KEY_KP_ADD:
		_cam_goal_dist = clampf(_cam_goal_dist * 0.84, CAM_DIST_MIN, CAM_DIST_MAX)
		get_viewport().set_input_as_handled()
		return
	if code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		_cam_goal_dist = clampf(_cam_goal_dist * 1.18, CAM_DIST_MIN, CAM_DIST_MAX)
		get_viewport().set_input_as_handled()
		return


func _on_viewport_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_goal_dist = clampf(_cam_goal_dist * 0.88, CAM_DIST_MIN, CAM_DIST_MAX)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_goal_dist = clampf(_cam_goal_dist * 1.14, CAM_DIST_MIN, CAM_DIST_MAX)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pan_drag = true
				_drag_moved = false
			else:
				var was_click: bool = _pan_drag and not _drag_moved
				_pan_drag = false
				if was_click:
					_handle_map_click(mb.position, mb.double_click)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_drag = mb.pressed
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _pan_drag:
			if mm.relative.length_squared() > 2.0:
				_drag_moved = true
			var pan_scale: float = _cam_dist * 0.00145
			var yaw_rad: float = deg_to_rad(_cam_yaw_deg)
			var right_xz: Vector2 = Vector2(cos(yaw_rad), -sin(yaw_rad))
			var fwd_xz: Vector2 = Vector2(sin(yaw_rad), cos(yaw_rad))
			_cam_goal_xz -= right_xz * (mm.relative.x * pan_scale)
			_cam_goal_xz -= fwd_xz * (mm.relative.y * pan_scale)
			_clamp_cam_goal()
		elif _orbit_drag:
			_cam_goal_yaw_deg -= mm.relative.x * 0.28
			_cam_goal_pitch_deg = clampf(_cam_goal_pitch_deg - mm.relative.y * 0.22, CAM_PITCH_MIN_DEG, CAM_PITCH_MAX_DEG)


func _handle_map_click(click_pos: Vector2, is_double: bool) -> void:
	# Check if user clicked on a projected POI / teleport pin
	for item in _screen_poi_rects:
		var p: Vector2 = item["pos"] as Vector2
		var r: float = float(item["radius"]) + 10.0
		if click_pos.distance_to(p) <= r:
			var poi_id: String = str(item["id"])
			var is_tp: bool = bool(item["is_tp"])
			var u: float = float(item["u"])
			var v: float = float(item["v"])
			var d3: Vector3 = _uv_to_diorama_pos(u, v)
			_cam_goal_xz = Vector2(d3.x, d3.z)
			if is_tp and is_double and _is_teleport_unlocked(poi_id):
				request_fast_travel(poi_id)
			else:
				_play_sfx("play_ui_hover")
			return


func _center_on_player() -> void:
	var p3: Vector3 = _uv_to_diorama_pos(_player_u, _player_v)
	_cam_goal_xz = Vector2(p3.x, p3.z)
	_cam_goal_dist = 42.0
	_play_sfx("play_ui_hover")


func _toggle_waypoint_at_crosshair() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	var wx: float = (_crosshair_u - 0.5) * OVERWORLD_WIDTH_M
	var wz: float = (_crosshair_v - 0.5) * OVERWORLD_HEIGHT_M

	# If clicking [X] right on top of existing waypoint (< 220 m), clear it; otherwise place/move it!
	if bool(gs.get("has_custom_waypoint")):
		var cur_wp: Variant = gs.get("custom_waypoint_world")
		if cur_wp is Vector2 and (cur_wp as Vector2).distance_to(Vector2(wx, wz)) < 240.0:
			if gs.has_method("clear_custom_waypoint"):
				gs.call("clear_custom_waypoint")
			_set_feedback("Marcador personalizado retirado.", NexPanel.COLOR_SUBTLE)
			_feedback_timer = 2.4
			_play_sfx("play_ui_cancel")
			return

	if gs.has_method("set_custom_waypoint"):
		gs.call("set_custom_waypoint", wx, wz)
	_set_feedback(
		"Marcador colocado en %s km E, %s km S (visible en la brújula 3D)." % [
			_fmt_km(_crosshair_u * ISLA_WIDTH_KM),
			_fmt_km(_crosshair_v * ISLA_HEIGHT_KM),
		],
		NexPanel.COLOR_GOLD
	)
	_feedback_timer = 3.2
	_play_sfx("play_ui_confirm")


func _travel_to_targeted() -> void:
	if _targeted_poi_is_tp and not _targeted_poi_id.is_empty():
		request_fast_travel(_targeted_poi_id)
		return
	_set_feedback("Apunta con la retícula central a un Obelisco de Teletransporte desbloqueado para viajar.", Color(0.98, 0.72, 0.36))
	_feedback_timer = 2.6
	_play_sfx("play_ui_cancel")


# =============================================================================
# FRAME LOOP
# =============================================================================

func _process(delta: float) -> void:
	if not _is_open:
		set_process(false)
		return
	_anim_time += delta
	_process_keyboard_pan_orbit(delta)

	var smooth: float = clampf(delta * 10.0, 0.0, 1.0)
	_cam_target_xz = _cam_target_xz.lerp(_cam_goal_xz, smooth)
	_cam_dist = lerpf(_cam_dist, _cam_goal_dist, smooth)
	_cam_yaw_deg = lerpf(_cam_yaw_deg, _cam_goal_yaw_deg, smooth)
	_cam_pitch_deg = lerpf(_cam_pitch_deg, _cam_goal_pitch_deg, smooth)
	_apply_camera_rig()

	_update_player_telemetry()
	_update_3d_beacons()
	_update_crosshair_sample()

	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("u_time", _anim_time)
		_terrain_shader_mat.set_shader_parameter("u_crosshair_uv", Vector2(_crosshair_u, _crosshair_v))

	if _feedback_timer > 0.0:
		_feedback_timer -= delta
		if _feedback_timer <= 0.0:
			_set_feedback("Arrastra izq. para desplazar · Rueda para zoom · Arrastra der. para inclinar · [X] marcador.", NexPanel.COLOR_SUBTLE)

	if _map_overlay != null:
		_map_overlay.queue_redraw()


func _process_keyboard_pan_orbit(delta: float) -> void:
	var pan_x: float = 0.0
	var pan_y: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan_x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan_x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan_y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan_y += 1.0
	if pan_x != 0.0 or pan_y != 0.0:
		var dir: Vector2 = Vector2(pan_x, pan_y).normalized()
		var speed: float = _cam_dist * 0.65 * delta
		var yaw_rad: float = deg_to_rad(_cam_yaw_deg)
		var right_xz: Vector2 = Vector2(cos(yaw_rad), -sin(yaw_rad))
		var fwd_xz: Vector2 = Vector2(sin(yaw_rad), cos(yaw_rad))
		_cam_goal_xz += (right_xz * dir.x + fwd_xz * dir.y) * speed
		_clamp_cam_goal()

	if Input.is_key_pressed(KEY_Q):
		_cam_goal_yaw_deg += 58.0 * delta
	if Input.is_key_pressed(KEY_E):
		_cam_goal_yaw_deg -= 58.0 * delta
	if Input.is_key_pressed(KEY_PAGEUP):
		_cam_goal_pitch_deg = clampf(_cam_goal_pitch_deg + 42.0 * delta, CAM_PITCH_MIN_DEG, CAM_PITCH_MAX_DEG)
	if Input.is_key_pressed(KEY_PAGEDOWN):
		_cam_goal_pitch_deg = clampf(_cam_goal_pitch_deg - 42.0 * delta, CAM_PITCH_MIN_DEG, CAM_PITCH_MAX_DEG)


func _clamp_cam_goal() -> void:
	_cam_goal_xz.x = clampf(_cam_goal_xz.x, -DIORAMA_W * 0.50, DIORAMA_W * 0.50)
	_cam_goal_xz.y = clampf(_cam_goal_xz.y, -DIORAMA_H * 0.50, DIORAMA_H * 0.50)


func _apply_camera_rig() -> void:
	if _cam_pivot == null or _cam_pitch_node == null or _map_camera == null:
		return
	var u: float = clampf((_cam_target_xz.x / DIORAMA_W) + 0.5, 0.0, 1.0)
	var v: float = clampf((_cam_target_xz.y / DIORAMA_H) + 0.5, 0.0, 1.0)
	var ground_y: float = _sample_height_norm(u, v) * DIORAMA_ELEV_MAX
	_cam_pivot.position = Vector3(_cam_target_xz.x, ground_y * 0.55, _cam_target_xz.y)
	_cam_pivot.rotation_degrees = Vector3(0.0, _cam_yaw_deg, 0.0)
	_cam_pitch_node.rotation_degrees = Vector3(_cam_pitch_deg, 0.0, 0.0)
	_map_camera.position = Vector3(0.0, 0.0, _cam_dist)


func _update_3d_beacons() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.8)
	if _core_spire != null:
		_core_spire.visible = _is_uv_revealed(0.5, 0.5)
		_core_spire.scale = Vector3(1.0 + pulse * 0.20, 1.0, 1.0 + pulse * 0.20)
	if _player_beacon != null:
		var p3: Vector3 = _uv_to_diorama_pos(_player_u, _player_v)
		_player_beacon.position = p3 + Vector3(0.0, 0.35 + sin(_anim_time * 4.5) * 0.25, 0.0)
		_player_beacon.rotation.y = _anim_time * 2.2
	if _waypoint_beacon != null:
		var gs: Node = get_node_or_null("/root/GameState")
		var active_wp: bool = gs != null and bool(gs.get("has_custom_waypoint")) and bool(_filters.get("waypoint", true))
		_waypoint_beacon.visible = active_wp
		if active_wp:
			var wp: Vector2 = gs.get("custom_waypoint_world") as Vector2
			var wu: float = clampf((wp.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
			var wv: float = clampf((wp.y + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
			_waypoint_beacon.position = _uv_to_diorama_pos(wu, wv)
			_waypoint_beacon.rotation.y = -_anim_time * 1.8


func _update_crosshair_sample() -> void:
	_crosshair_u = clampf((_cam_target_xz.x / DIORAMA_W) + 0.5, 0.0, 1.0)
	_crosshair_v = clampf((_cam_target_xz.y / DIORAMA_H) + 0.5, 0.0, 1.0)
	_crosshair_alt_m = maxf(0.0, _sample_altitude_m(_crosshair_u, _crosshair_v))

	# Check proximity of screen center crosshair to any visible projected POI
	var vp_center: Vector2 = _map_overlay.size * 0.5 if _map_overlay != null else Vector2(960.0, 540.0)
	_targeted_poi_id = ""
	_targeted_poi_is_tp = false
	var best_d: float = 34.0
	for item in _screen_poi_rects:
		var d: float = vp_center.distance_to(item["pos"] as Vector2)
		if d < best_d:
			best_d = d
			_targeted_poi_id = str(item["id"])
			_targeted_poi_is_tp = bool(item["is_tp"])

	_refresh_crosshair_card()


func _refresh_crosshair_card() -> void:
	if _ch_title_lbl == null:
		return
	var x_km: String = _fmt_km(_crosshair_u * ISLA_WIDTH_KM)
	var z_km: String = _fmt_km(_crosshair_v * ISLA_HEIGHT_KM)

	if not _targeted_poi_id.is_empty():
		if _targeted_poi_is_tp and _teleports_data.has(_targeted_poi_id):
			var tp: Dictionary = _teleports_data[_targeted_poi_id] as Dictionary
			var unlocked: bool = _is_teleport_unlocked(_targeted_poi_id)
			_ch_title_lbl.text = "◆ " + str(tp.get("title", _targeted_poi_id)).to_upper()
			_ch_title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN if unlocked else NexPanel.COLOR_SUBTLE)
			_ch_sub_lbl.text = str(tp.get("subtitle", ""))
			_ch_meta_lbl.text = "%s km E · %s km S · Obelisco NEX" % [x_km, z_km]
			_ch_action_lbl.text = "[Enter] Viaje rápido instantáneo" if unlocked else "🔒 Obelisco aún no sintonizado"
			_ch_action_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if unlocked else NexPanel.COLOR_SUBTLE)
			if _btn_travel != null:
				_btn_travel.disabled = not unlocked
			return
		elif _landmarks_data.has(_targeted_poi_id):
			var lm: Dictionary = _landmarks_data[_targeted_poi_id] as Dictionary
			_ch_title_lbl.text = "%s  %s" % [str(lm.get("icon", "✦")), str(lm.get("label", _targeted_poi_id)).to_upper()]
			_ch_title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
			_ch_sub_lbl.text = str(lm.get("subtitle", "Punto de interés de Isla A1"))
			_ch_meta_lbl.text = "%s km E · %s km S · Alt: %d m" % [x_km, z_km, int(round(_crosshair_alt_m))]
			_ch_action_lbl.text = "[X] Colocar marcador de brújula aquí"
			_ch_action_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
			if _btn_travel != null:
				_btn_travel.disabled = true
			return

	if _btn_travel != null:
		_btn_travel.disabled = true

	var revealed: bool = _is_uv_revealed(_crosshair_u, _crosshair_v)
	if not revealed:
		_ch_title_lbl.text = "ZONA INEXPLORADA"
		_ch_title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
		_ch_sub_lbl.text = "Cubierta por la niebla cartográfica. Explora a pie o activa un obelisco cercano."
		_ch_meta_lbl.text = "%s km E · %s km S · Alt: ???" % [x_km, z_km]
		_ch_action_lbl.text = "[X] Fijar marcador de exploración"
		_ch_action_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	else:
		var region: String = _classify_overworld_region(_crosshair_u, _crosshair_v, Vector3((_crosshair_u - 0.5) * OVERWORLD_WIDTH_M, 0.0, (_crosshair_v - 0.5) * OVERWORLD_HEIGHT_M))
		_ch_title_lbl.text = region.to_upper()
		_ch_title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
		_ch_sub_lbl.text = "Terreno cartografiado de Isla A1."
		_ch_meta_lbl.text = "%s km E · %s km S · Alt: %d m" % [x_km, z_km, int(round(_crosshair_alt_m))]
		_ch_action_lbl.text = "[X] Colocar / quitar marcador personalizado"
		_ch_action_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)


# =============================================================================
# 2D TACTICAL PROJECTION OVERLAY (Projected directly from 3D Camera)
# =============================================================================

func _on_map_overlay_draw() -> void:
	if _map_overlay == null or _map_camera == null:
		return
	_screen_poi_rects.clear()
	var vp_sz: Vector2 = _map_overlay.size
	var center: Vector2 = vp_sz * 0.5
	var font: Font = ThemeDB.fallback_font
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.2)
	var zoom_t: float = clampf(inverse_lerp(CAM_DIST_MAX, CAM_DIST_MIN, _cam_dist), 0.0, 1.0)
	var icon_scale: float = lerpf(0.78, 1.22, zoom_t)

	# 1. Projected Landmarks (strictly gated by Fog of War + active category filter!)
	for entry in LANDMARK_CATALOG_ORDER:
		var lm_id: String = str(entry["id"])
		var cat: String = str(entry.get("category", "special"))
		if not bool(_filters.get(cat, true)):
			continue
		var lm: Dictionary = _landmarks_data.get(lm_id, entry)
		var u: float = float(lm.get("u", 0.5))
		var v: float = float(lm.get("v", 0.5))
		if not _is_uv_revealed(u, v):
			continue
		# Declutter minor region labels when zoomed way out
		if cat == "special" and zoom_t < 0.14:
			continue

		var pos3: Vector3 = _uv_to_diorama_pos(u, v) + Vector3(0.0, 0.5, 0.0)
		if _map_camera.is_position_behind(pos3):
			continue
		var sp: Vector2 = _map_camera.unproject_position(pos3)
		if sp.x < 10.0 or sp.x > vp_sz.x - 10.0 or sp.y < 84.0 or sp.y > vp_sz.y - 88.0:
			continue

		var col: Color = entry["color"] as Color
		var is_target: bool = (_targeted_poi_id == lm_id and not _targeted_poi_is_tp)
		var rad: float = (13.0 if is_target else 9.5) * icon_scale

		if is_target:
			_map_overlay.draw_arc(sp, rad + 6.0 + pulse * 3.0, 0.0, TAU, 28, col, 2.0, true)
		_map_overlay.draw_rect(Rect2(sp - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), Color(0.05, 0.08, 0.13, 0.92), true)
		_map_overlay.draw_rect(Rect2(sp - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0)), col, false, 1.8)
		if font != null:
			var ic: String = str(entry["icon"])
			var iw: float = font.get_string_size(ic, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * icon_scale)).x
			_map_overlay.draw_string(font, sp + Vector2(-iw * 0.5, 5.0 * icon_scale), ic, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * icon_scale), col)
			if zoom_t > 0.35 or lm_id == "ciudad_central" or is_target:
				var lbl: String = str(lm.get("label", lm_id))
				var lw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var tag_r: Rect2 = Rect2(sp + Vector2(-lw * 0.5 - 6.0, rad + 4.0), Vector2(lw + 12.0, 20.0))
				_map_overlay.draw_rect(tag_r, Color(0.05, 0.08, 0.13, 0.88), true)
				_map_overlay.draw_rect(tag_r, Color(col.r, col.g, col.b, 0.65), false, 1.0)
				_map_overlay.draw_string(font, tag_r.position + Vector2(6.0, 14.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.97, 1.0))

		_screen_poi_rects.append({"id": lm_id, "is_tp": false, "pos": sp, "radius": rad, "u": u, "v": v})

	# 1b. Projected 4 Cardinal Gates of Ciudad Central (N, S, E, O) when Ciudad Central is discovered!
	if bool(_filters.get("city_ports", true)) and _is_uv_revealed(0.5, 0.5):
		for g in CARDINAL_GATES:
			var gu: float = float(g["u"])
			var gv: float = float(g["v"])
			var gpos3: Vector3 = _uv_to_diorama_pos(gu, gv) + Vector3(0.0, 0.55, 0.0)
			if _map_camera.is_position_behind(gpos3):
				continue
			var gsp: Vector2 = _map_camera.unproject_position(gpos3)
			if gsp.x < 14.0 or gsp.x > vp_sz.x - 14.0 or gsp.y < 86.0 or gsp.y > vp_sz.y - 90.0:
				continue
			var gr: float = 8.0 * icon_scale
			_map_overlay.draw_rect(Rect2(gsp - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), Color(0.05, 0.08, 0.13, 0.94), true)
			_map_overlay.draw_rect(Rect2(gsp - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), NexPanel.COLOR_GOLD, false, 1.6)
			if font != null:
				var gl: String = str(g["short"])
				var gfs: int = maxi(10, int(round(11.5 * icon_scale)))
				var gw: float = font.get_string_size(gl, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs).x
				_map_overlay.draw_string(font, gsp + Vector2(-gw * 0.5, float(gfs) * 0.36), gl, HORIZONTAL_ALIGNMENT_LEFT, -1, gfs, NexPanel.COLOR_GOLD)

	# 2. Projected Teleport Obelisks (strictly hidden under unexplored fog until revealed or unlocked!)
	if bool(_filters.get("teleports", true)):
		for tp_id in TELEPORT_ORDER:
			var info: Dictionary = _teleports_data.get(tp_id, {})
			var u: float = float(info.get("u", 0.5))
			var v: float = float(info.get("v", 0.5))
			var unlocked: bool = _is_teleport_unlocked(tp_id)
			if not unlocked and not _is_uv_revealed(u, v):
				continue

			var pos3: Vector3 = _uv_to_diorama_pos(u, v) + Vector3(0.0, 0.8, 0.0)
			if _map_camera.is_position_behind(pos3):
				continue
			var sp: Vector2 = _map_camera.unproject_position(pos3)
			if sp.x < 10.0 or sp.x > vp_sz.x - 10.0 or sp.y < 84.0 or sp.y > vp_sz.y - 88.0:
				continue

			var is_target: bool = (_targeted_poi_id == tp_id and _targeted_poi_is_tp)
			var r_tp: float = (13.0 if is_target else 10.0) * icon_scale
			if unlocked:
				var ripple_t: float = fmod(_anim_time * 0.72 + float(TELEPORT_ORDER.find(tp_id)) * 0.25, 1.0)
				_map_overlay.draw_arc(sp, lerpf(r_tp, r_tp + 20.0, ripple_t), 0.0, TAU, 28, Color(0.26, 0.94, 1.0, (1.0 - ripple_t) * 0.78), 2.0, true)
				_draw_diamond(_map_overlay, sp, r_tp, Color(0.04, 0.09, 0.15, 0.96))
				_draw_diamond(_map_overlay, sp, r_tp - 2.4, NexPanel.COLOR_CYAN)
				_draw_diamond(_map_overlay, sp, r_tp * 0.35, Color(0.95, 1.0, 1.0))
			else:
				_draw_diamond(_map_overlay, sp, r_tp, Color(0.07, 0.09, 0.13, 0.95))
				_draw_diamond(_map_overlay, sp, r_tp - 2.2, Color(0.46, 0.50, 0.58, 0.90))

			_screen_poi_rects.append({"id": tp_id, "is_tp": true, "pos": sp, "radius": r_tp + 3.0, "u": u, "v": v})

	# 3. Custom Waypoint Marker (◆)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and bool(gs.get("has_custom_waypoint")) and bool(_filters.get("waypoint", true)):
		var wp: Vector2 = gs.get("custom_waypoint_world") as Vector2
		var wu: float = clampf((wp.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
		var wv: float = clampf((wp.y + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
		var wpos3: Vector3 = _uv_to_diorama_pos(wu, wv) + Vector3(0.0, 1.2, 0.0)
		if not _map_camera.is_position_behind(wpos3):
			var wsp: Vector2 = _map_camera.unproject_position(wpos3)
			_draw_diamond(_map_overlay, wsp, 12.0 + pulse * 2.0, Color(0.04, 0.08, 0.12, 0.95))
			_draw_diamond(_map_overlay, wsp, 9.0, NexPanel.COLOR_GOLD)
			_draw_diamond(_map_overlay, wsp, 4.0, NexPanel.COLOR_CYAN)
			if font != null:
				_map_overlay.draw_string(font, wsp + Vector2(14.0, 5.0), "MARCADOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, NexPanel.COLOR_GOLD)

	# 4. Live Pulsing Player Position Marker
	var ppos3: Vector3 = _uv_to_diorama_pos(_player_u, _player_v) + Vector3(0.0, 1.1, 0.0)
	if not _map_camera.is_position_behind(ppos3):
		var psp: Vector2 = _map_camera.unproject_position(ppos3)
		var pw: float = fmod(_anim_time * 0.9, 1.0)
		_map_overlay.draw_arc(psp, lerpf(10.0, 28.0, pw), 0.0, TAU, 32, Color(1.0, 0.86, 0.28, (1.0 - pw) * 0.85), 2.2, true)
		_map_overlay.draw_circle(psp, 8.2, Color(0.06, 0.05, 0.02, 0.96))
		_map_overlay.draw_circle(psp, 6.0, NexPanel.COLOR_GOLD)
		if font != null:
			var pname: String = str(gs.get("player_name")) if gs != null else "TÚ"
			var tw: float = font.get_string_size(pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var pr: Rect2 = Rect2(psp + Vector2(12.0, -11.0), Vector2(tw + 12.0, 22.0))
			_map_overlay.draw_rect(pr, Color(0.06, 0.09, 0.14, 0.94), true)
			_map_overlay.draw_rect(pr, NexPanel.COLOR_GOLD, false, 1.6)
			_map_overlay.draw_string(font, pr.position + Vector2(6.0, 15.5), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, NexPanel.COLOR_GOLD)

	# 5. Horizon Zero Dawn Center Targeting Reticle (Crosshair)
	var ch_col: Color = NexPanel.COLOR_CYAN if not _targeted_poi_id.is_empty() else Color(0.86, 0.92, 0.98, 0.82)
	var r_ch: float = 19.0 if _targeted_poi_id.is_empty() else 23.0 + pulse * 2.5
	_map_overlay.draw_arc(center, r_ch, 0.0, TAU, 36, ch_col, 1.6, true)
	# Crisp 4 tactical reticle ticks
	_map_overlay.draw_line(center + Vector2(-r_ch - 8.0, 0.0), center + Vector2(-r_ch + 4.0, 0.0), ch_col, 2.0)
	_map_overlay.draw_line(center + Vector2(r_ch - 4.0, 0.0), center + Vector2(r_ch + 8.0, 0.0), ch_col, 2.0)
	_map_overlay.draw_line(center + Vector2(0.0, -r_ch - 8.0), center + Vector2(0.0, -r_ch + 4.0), ch_col, 2.0)
	_map_overlay.draw_line(center + Vector2(0.0, r_ch - 4.0), center + Vector2(0.0, r_ch + 8.0), ch_col, 2.0)
	_map_overlay.draw_circle(center, 2.2, NexPanel.COLOR_GOLD)


func _draw_diamond(canvas: Control, center: Vector2, radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(pts, color)


# =============================================================================
# UI REFRESH & FAST TRAVEL
# =============================================================================

func _refresh_all_ui() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var pname: String = str(gs.get("player_name")) if gs != null else "Marcos"
	if _btn_center != null:
		_btn_center.text = "[C] Centrar en %s" % pname
	if _explored_lbl != null and gs != null and gs.has_method("get_a1_fog_explored_ratio"):
		var pct: int = int(round(float(gs.call("get_a1_fog_explored_ratio")) * 100.0))
		_explored_lbl.text = "Explorado: %d%%" % pct

	var unlocked_count: int = 0
	for tp_id in TELEPORT_ORDER:
		var unlocked: bool = _is_teleport_unlocked(tp_id)
		if unlocked:
			unlocked_count += 1
		var w_var: Variant = _teleport_buttons.get(tp_id, null)
		if not (w_var is Dictionary):
			continue
		var w: Dictionary = w_var as Dictionary
		var btn: Button = w["button"] as Button
		var icon_lbl: Label = w["icon"] as Label
		var title_lbl: Label = w["title"] as Label
		var sub_lbl: Label = w["subtitle"] as Label
		var badge_lbl: Label = w["badge"] as Label

		if unlocked:
			icon_lbl.text = "◆"
			icon_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
			title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_WHITE)
			sub_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
			var is_here: bool = (tp_id == _fast_travel_source_id) or (tp_id == "tp_central" and _detect_is_city_interior())
			badge_lbl.text = "AQUÍ" if is_here else "VIAJAR"
			badge_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if is_here else NexPanel.COLOR_CYAN)
			btn.disabled = false
		else:
			icon_lbl.text = "🔒"
			icon_lbl.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58))
			title_lbl.text = "Obelisco sin descubrir" if not _is_uv_revealed(float((_teleports_data[tp_id] as Dictionary).get("u", 0.5)), float((_teleports_data[tp_id] as Dictionary).get("v", 0.5))) else str((_teleports_data[tp_id] as Dictionary).get("title", tp_id))
			title_lbl.add_theme_color_override("font_color", Color(0.50, 0.54, 0.62))
			sub_lbl.add_theme_color_override("font_color", Color(0.38, 0.42, 0.50))
			badge_lbl.text = "BLOQUEADO"
			badge_lbl.add_theme_color_override("font_color", Color(0.48, 0.50, 0.58))
			btn.disabled = false  # Keep clickable for helpful feedback message

	if _tp_counter_lbl != null:
		_tp_counter_lbl.text = "[%d/%d]" % [unlocked_count, TELEPORT_ORDER.size()]

	if _map_overlay != null:
		_map_overlay.queue_redraw()


func request_fast_travel(teleport_id: String) -> void:
	if not _teleports_data.has(teleport_id):
		return
	if not _is_teleport_unlocked(teleport_id):
		_play_sfx("play_ui_cancel")
		_set_feedback("Obelisco bloqueado. Explora Isla A1 y sintonízalo primero.", Color(0.98, 0.68, 0.36))
		_feedback_timer = 3.2
		return

	var sm: Node = get_node_or_null("/root/SceneManager")
	if sm != null and bool(sm.get("is_transitioning")):
		return

	var info: Dictionary = _teleports_data[teleport_id] as Dictionary
	var target_scene: String = str(info.get("target_scene", OVERWORLD_SCENE_PATH))
	var spawn_id: String = str(info.get("spawn_id", teleport_id))
	var fallback_pos: Vector3 = Vector3(
		float(info.get("world_x", 0.0)),
		float(info.get("world_y", 0.5)),
		float(info.get("world_z", 0.0))
	)

	_play_warp_sfx()
	fast_travel_triggered.emit(teleport_id, target_scene)

	_is_open = false
	_fast_travel_source_id = ""
	set_process(false)
	if _sub_viewport != null:
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _backdrop != null:
		_backdrop.visible = false
	_lock_player_controls(false)

	if sm == null:
		return

	var style_dict_var: Variant = sm.get("TransitionStyle")
	var style_cyan: int = 6
	if style_dict_var is Dictionary:
		var style_dict: Dictionary = style_dict_var as Dictionary
		if style_dict.has("TELEPORT_CYAN"):
			style_cyan = int(style_dict["TELEPORT_CYAN"])
		elif style_dict.has("ARCANE"):
			style_cyan = int(style_dict["ARCANE"])

	if sm.has_method("change_scene_3d"):
		sm.call("change_scene_3d", target_scene, spawn_id, fallback_pos, false, style_cyan, "down")
	elif sm.has_method("change_scene"):
		sm.call("change_scene", target_scene, spawn_id, style_cyan, "down")


# =============================================================================
# DATA & TELEMETRY HELPERS
# =============================================================================

func _load_landmarks_catalog() -> void:
	_teleports_data = TELEPORT_DEFAULTS.duplicate(true)
	_landmarks_data.clear()
	for entry in LANDMARK_CATALOG_ORDER:
		_landmarks_data[str(entry["id"])] = entry.duplicate(true)

	if not FileAccess.file_exists(LANDMARKS_JSON_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(LANDMARKS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var lm_var: Variant = (parsed as Dictionary).get("landmarks", {})
	if not (lm_var is Dictionary):
		return
	var lm_dict: Dictionary = lm_var as Dictionary

	for key in _landmarks_data.keys():
		if lm_dict.has(key) and lm_dict[key] is Dictionary:
			var src_lm: Dictionary = lm_dict[key] as Dictionary
			var dst_lm: Dictionary = _landmarks_data[key] as Dictionary
			dst_lm["u"] = float(src_lm.get("u", dst_lm["u"]))
			dst_lm["v"] = float(src_lm.get("v", dst_lm["v"]))
			dst_lm["altitude_m"] = float(src_lm.get("altitude_m", 0.0))

	for tp_id in TELEPORT_ORDER:
		if lm_dict.has(tp_id) and lm_dict[tp_id] is Dictionary:
			var src_tp: Dictionary = lm_dict[tp_id] as Dictionary
			var dst_tp: Dictionary = _teleports_data[tp_id] as Dictionary
			dst_tp["u"] = float(src_tp.get("u", dst_tp["u"]))
			dst_tp["v"] = float(src_tp.get("v", dst_tp["v"]))
			if tp_id != "tp_central":
				dst_tp["world_x"] = float(src_tp.get("world_x", dst_tp["world_x"]))
				dst_tp["world_y"] = float(src_tp.get("world_y", dst_tp["world_y"]))
				dst_tp["world_z"] = float(src_tp.get("world_z", dst_tp["world_z"]))
			dst_tp["target_scene"] = str(src_tp.get("target_scene", dst_tp["target_scene"]))


func _ensure_player_area_revealed() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or not gs.has_method("reveal_a1_fog_world"):
		return
	var wx: float = (_player_u - 0.5) * OVERWORLD_WIDTH_M
	var wz: float = (_player_v - 0.5) * OVERWORLD_HEIGHT_M
	gs.call("reveal_a1_fog_world", wx, wz, 520.0)
	# Also ensure every unlocked teleport reveals its surrounding region
	for tp_id in TELEPORT_ORDER:
		if _is_teleport_unlocked(tp_id) and _teleports_data.has(tp_id):
			var info: Dictionary = _teleports_data[tp_id] as Dictionary
			var tu: float = float(info.get("u", 0.5))
			var tv: float = float(info.get("v", 0.5))
			gs.call("reveal_a1_fog_world", (tu - 0.5) * OVERWORLD_WIDTH_M, (tv - 0.5) * OVERWORLD_HEIGHT_M, 1450.0)


func _sample_height_norm(u: float, v: float) -> float:
	if _height_img == null:
		return 0.05
	var px: int = clampi(int(round(clampf(u, 0.0, 1.0) * float(_height_img.get_width() - 1))), 0, _height_img.get_width() - 1)
	var py: int = clampi(int(round(clampf(v, 0.0, 1.0) * float(_height_img.get_height() - 1))), 0, _height_img.get_height() - 1)
	return _height_img.get_pixel(px, py).r


func _sample_altitude_m(u: float, v: float) -> float:
	var b: float = clampf(_sample_height_norm(u, v) * 255.0, 0.0, 255.0)
	for i in range(HEIGHT_BAND_BYTES.size() - 1):
		var b0: float = HEIGHT_BAND_BYTES[i]
		var b1: float = HEIGHT_BAND_BYTES[i + 1]
		if b <= b1 or i == HEIGHT_BAND_BYTES.size() - 2:
			var t: float = clampf((b - b0) / maxf(b1 - b0, 0.001), 0.0, 1.0)
			return lerpf(HEIGHT_BAND_ALTS[i], HEIGHT_BAND_ALTS[i + 1], t)
	return 0.0


func _load_raw_data_tex(path: String) -> Texture2D:
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return _load_tex_safe(path)


func _uv_to_diorama_pos(u: float, v: float) -> Vector3:
	return Vector3(
		(clampf(u, 0.0, 1.0) - 0.5) * DIORAMA_W,
		_sample_height_norm(u, v) * DIORAMA_ELEV_MAX,
		(clampf(v, 0.0, 1.0) - 0.5) * DIORAMA_H
	)


func _is_uv_revealed(u: float, v: float) -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("is_a1_fog_revealed_uv"):
		return bool(gs.call("is_a1_fog_revealed_uv", u, v, 44))
	return true


func _update_player_telemetry() -> void:
	var player: Node3D = _resolve_player()
	var in_city: bool = _detect_is_city_interior()
	var has_pos: bool = false
	var p: Vector3 = Vector3.ZERO

	if player != null:
		p = player.global_position
		has_pos = true
	else:
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null:
			var gs_pos: Variant = gs.get("current_position_3d")
			if gs_pos is Vector3 and (gs_pos as Vector3) != Vector3.ZERO:
				p = gs_pos as Vector3
				has_pos = true

	if has_pos:
		if in_city:
			var ow_x: float = clampf((p.x / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
			var ow_z: float = clampf((p.z / CITY_INTERIOR_WALL_RADIUS_M) * CITY_WALL_RADIUS_OVERWORLD_M, -CITY_WALL_RADIUS_OVERWORLD_M, CITY_WALL_RADIUS_OVERWORLD_M)
			_player_u = clampf((ow_x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
			_player_v = clampf((ow_z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
			_player_altitude_m = CITY_BASE_ALTITUDE_M + (p.y / VISUAL_HEIGHT_SCALE)
			_player_zone_name = _classify_city_district(p)
		else:
			_player_u = clampf((p.x + OVERWORLD_WIDTH_M * 0.5) / OVERWORLD_WIDTH_M, 0.0, 1.0)
			_player_v = clampf((p.z + OVERWORLD_HEIGHT_M * 0.5) / OVERWORLD_HEIGHT_M, 0.0, 1.0)
			_player_altitude_m = _sample_overworld_altitude(p)
			_player_zone_name = _classify_overworld_region(_player_u, _player_v, p)
	else:
		_player_u = 0.500
		_player_v = 0.500
		_player_altitude_m = CITY_BASE_ALTITUDE_M
		_player_zone_name = "Ciudad Central" if in_city else "Isla A1"

	if _telemetry_lbl != null:
		_telemetry_lbl.text = "%s · %d m" % [_player_zone_name, int(round(_player_altitude_m))]


func _sample_overworld_altitude(p: Vector3) -> float:
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		if tree.current_scene.has_method("get_real_altitude_at"):
			return float(tree.current_scene.call("get_real_altitude_at", p.x, p.z))
		var terrain: Node = tree.current_scene.find_child("IslaA1Terrain", true, false)
		if terrain != null and terrain.has_method("get_real_altitude_at"):
			return float(terrain.call("get_real_altitude_at", p.x, p.z))
	return p.y / VISUAL_HEIGHT_SCALE


func _classify_city_district(p: Vector3) -> String:
	var r: float = Vector2(p.x, p.z).length()
	if r <= 48.0:
		return "Ciudad Central · Plaza del Núcleo"
	if r >= 560.0:
		if absf(p.z) >= absf(p.x):
			return "Ciudad Central · Puerta Norte" if p.z < 0.0 else "Ciudad Central · Puerta Sur"
		return "Ciudad Central · Puerta Este" if p.x > 0.0 else "Ciudad Central · Puerta Oeste"
	var ang: float = rad_to_deg(atan2(p.z, p.x))
	if ang >= 90.0 and ang < 135.0:
		return "Ciudad Central · Posada"
	if ang >= 135.0 or ang < -135.0:
		return "Ciudad Central · Mercado"
	if ang >= -135.0 and ang < -90.0:
		return "Ciudad Central · Biblioteca"
	if ang >= -90.0 and ang < -45.0:
		return "Ciudad Central · Guardia"
	if ang >= -45.0 and ang < 45.0:
		return "Ciudad Central · Barrio Artesano"
	return "Ciudad Central · Armería"


func _classify_overworld_region(u: float, v: float, p: Vector3) -> String:
	if Vector2(p.x, p.z).length() <= 760.0:
		return "Murallas de Ciudad Central"
	var uv: Vector2 = Vector2(u, v)
	if uv.distance_to(Vector2(0.608, 0.152)) < 0.075:
		return "Casa del Ser Misterioso"
	if uv.distance_to(Vector2(0.232, 0.192)) < 0.085 or uv.distance_to(Vector2(0.342, 0.158)) < 0.085:
		return "Costa y Puerto Noroeste"
	if uv.distance_to(Vector2(0.888, 0.440)) < 0.095 or uv.distance_to(Vector2(0.822, 0.438)) < 0.085:
		return "Costa y Puerto Este"
	if uv.distance_to(Vector2(0.335, 0.940)) < 0.095 or uv.distance_to(Vector2(0.418, 0.922)) < 0.085:
		return "Costa y Puerto Sur"
	if v < 0.34 and u > 0.20 and u < 0.62:
		return "Cordillera Norte"
	if u > 0.62 and v > 0.42 and v < 0.88:
		return "Cordillera Oriental"
	return "Llanuras de Isla A1"


func _is_teleport_unlocked(teleport_id: String) -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_method("is_teleport_unlocked"):
			return bool(gs.call("is_teleport_unlocked", teleport_id))
		var arr_var: Variant = gs.get("unlocked_teleports")
		if arr_var is Array:
			return (arr_var as Array).has(teleport_id)
	return teleport_id == "tp_central"


func _resolve_player() -> Node3D:
	if is_instance_valid(_player_ref):
		return _player_ref
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Node = tree.get_first_node_in_group("player_25d")
	if grouped is Node3D:
		_player_ref = grouped as Node3D
		return _player_ref
	if tree.current_scene != null:
		var found: Node = tree.current_scene.find_child("Player25D", true, false)
		if found is Node3D:
			_player_ref = found as Node3D
			return _player_ref
	return null


func _detect_is_city_interior() -> bool:
	if is_city_interior_override >= 0:
		return is_city_interior_override == 1
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var sp: String = tree.current_scene.scene_file_path.to_lower()
		var sn: String = tree.current_scene.name.to_lower()
		if sp.contains("ciudad_central") or sn.contains("ciudadcentral") or sn.contains("ciudad_central"):
			return true
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and str(gs.get("current_scene_path")).to_lower().contains("ciudad_central"):
		return true
	return false


func _lock_player_controls(lock: bool) -> void:
	var player: Node3D = _resolve_player()
	if player == null:
		return
	if lock:
		var prev_var: Variant = player.get("controls_locked")
		_previous_player_locked = bool(prev_var) if prev_var != null else false
		player.set("controls_locked", true)
	else:
		var dm: Node = get_node_or_null("/root/DialogueManager")
		var sm: Node = get_node_or_null("/root/SceneManager")
		if (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
			return
		player.set("controls_locked", _previous_player_locked)


func _set_feedback(msg: String, color: Color) -> void:
	if _feedback_lbl == null:
		return
	_feedback_lbl.text = msg
	_feedback_lbl.add_theme_color_override("font_color", color)


func _load_tex_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var r: Resource = ResourceLoader.load(path)
		if r is Texture2D:
			return r as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _play_sfx(method_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method(method_name):
		am.call(method_name)


func _play_warp_sfx() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_teleport_warp"):
		am.call("play_teleport_warp")
		return
	if am.has_method("play_arcane_swell"):
		am.call("play_arcane_swell")
	if am.has_method("play_ui_confirm"):
		am.call("play_ui_confirm")


func _fmt_km(val: float) -> String:
	return ("%.2f" % val).replace(".", ",")


func _has_blocking_modal_open() -> bool:
	var dbg: Node = get_node_or_null("/root/DebugMenu")
	if dbg != null and bool(dbg.get("is_open")):
		return true
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return false
	if tree.current_scene.find_child("OptionsMenuLayer", true, false) != null:
		return true
	if tree.current_scene.find_child("FallbackTeleportModal", true, false) != null:
		return true
	return false
