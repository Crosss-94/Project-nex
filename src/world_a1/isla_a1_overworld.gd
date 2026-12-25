extends Node3D

## Main 2.5D HD-2D Overworld Scene Controller for Isla A1 (6.25 km x 7.50 km, 5x6 chunks).
## Orchestrates:
##   - IslaA1Terrain (30 chunks, stepped cliffs, ocean, rivers, waterfalls, Ciudad Central exterior & 4 gates, flora)
##   - HD2DEnvironment (Preset.OVERWORLD_SUNLIT / dynamic MOUNTAIN_HIGHLAND above 550 m)
##   - A1LandmarksBuilder (3 ports, 3 neutral frontier civilizations, 3 exterior TeleportObelisks, Casa del Ser Misterioso)
##   - Player25D spawning (arrival_clearing, from_city_<dir>, tp_<id>, or SceneManager.use_pending_position_3d)
##   - First-entry IslaA1ArrivalCutscene when not GameState.a1_arrival_played
##   - ObjectiveCard, IslaA1Map ([M]/[Tab]), optional IslaA1Minimap, OptionsMenu ([Esc]), region HUD & ambient audio

const OVERWORLD_SCENE_PATH: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const CIUDAD_CENTRAL_SCENE_PATH: String = "res://scenes/world_a1/ciudad_central_a1.tscn"
const PLAYER_25D_SCENE_PATH: String = "res://src/player_3d/player_25d.tscn"
const HD2D_ENV_SCRIPT_PATH: String = "res://src/world_a1/hd2d_environment.gd"
const LANDMARKS_BUILDER_SCRIPT_PATH: String = "res://src/world_a1/a1_landmarks_builder.gd"
const ARRIVAL_CUTSCENE_SCRIPT_PATH: String = "res://src/cutscenes/isla_a1_arrival_cutscene.gd"
const OBJECTIVE_CARD_SCENE_PATH: String = "res://src/ui/objective_card.tscn"
const OBJECTIVE_HINT_FALLBACK_PATH: String = "res://src/ui/objective_hint.tscn"
const ISLA_MAP_SCENE_PATH: String = "res://src/ui/isla_a1_map.tscn"
const ISLA_MINIMAP_SCENE_PATH: String = "res://src/ui/isla_a1_minimap.tscn"
const OPTIONS_MENU_SCENE_PATH: String = "res://src/ui/options_menu.tscn"

const ARRIVAL_OVERLOOK_XZ: Vector2 = Vector2(0.0, 720.0)
const CITY_GATE_SPAWN_OFFSET_M: float = 650.0
const MOUNTAIN_PRESET_ENTER_ALT_M: float = 550.0
const MOUNTAIN_PRESET_EXIT_ALT_M: float = 480.0
const OCEAN_GUARD_MIN_ALT_M: float = -3.2

@onready var terrain: IslaA1Terrain = $IslaA1Terrain
@onready var landmarks_root: Node3D = $LandmarksRoot
@onready var player_root: Node3D = $PlayerRoot
@onready var cutscenes_root: Node = $CutscenesRoot

var hd2d_env: Node = null
var landmarks_builder: Node = null
var player: Node3D = null
var objective_card: Node = null
var map_ui: Node = null
var minimap_ui: Node = null
var options_menu: Node = null

var _hud_layer: CanvasLayer = null
var _region_hud_label: Label = null
var _coords_hud_label: Label = null
var _controls_hint_label: Label = null
var _fallback_tp_layer: CanvasLayer = null

var _entering_city: bool = false
var _arrival_running: bool = false
var _gate_unlock_timer: float = 1.25
var _in_highland_preset: bool = false
var _last_region_name: String = ""
var _last_dry_pos: Vector3 = Vector3(0.0, 32.0, 720.0)
var _hud_refresh_accum: float = 0.0


func _ready() -> void:
	_sync_game_state_on_enter()
	_setup_hd2d_environment()
	_build_terrain()
	_setup_hud_and_menus()
	_build_landmarks()
	_spawn_player()

	_set_ambient_audio("isla_wind")

	var gs: Node = _get_game_state()
	var arrival_done: bool = bool(gs.get("a1_arrival_played")) if gs != null else true
	if not arrival_done:
		_arrival_running = true
		_set_player_controls_locked(true)
		if terrain != null:
			terrain.set_gate_triggers_enabled(false)
		call_deferred("_run_first_arrival_cutscene")
	else:
		if terrain != null:
			terrain.set_gate_triggers_enabled(false)
		_gate_unlock_timer = 1.25
		var init_region: String = _classify_region_name(player.global_position if player != null else Vector3(0.0, 4.0, 148.0))
		_last_region_name = init_region
		_show_zone_banner("ISLA A1", init_region)


func _process(delta: float) -> void:
	if not _arrival_running and _gate_unlock_timer > 0.0:
		_gate_unlock_timer -= delta
		if _gate_unlock_timer <= 0.0 and terrain != null and not _entering_city:
			terrain.set_gate_triggers_enabled(true)

	if player == null or not is_instance_valid(player):
		return

	var pos: Vector3 = player.global_position
	var gs: Node = _get_game_state()
	if gs != null:
		gs.set("current_position_3d", pos)

	if terrain != null and terrain.is_built:
		_enforce_island_bounds_and_shore(pos)
		pos = player.global_position
		if gs != null:
			gs.set("current_position_3d", pos)
		_sync_player_surface_and_atmosphere(pos)
		terrain.update_near_player_flora(pos)

		# Progressive Fog-of-War reveal around player in GameState (radius ~420 m on 6.25x7.5 km map)
		if gs != null and gs.has_method("reveal_a1_fog_world"):
			gs.call("reveal_a1_fog_world", pos.x, pos.z, 420.0)

		_hud_refresh_accum += delta
		if _hud_refresh_accum >= 0.12:
			_hud_refresh_accum = 0.0
			_update_overworld_hud(pos)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		if _fallback_tp_layer != null and is_instance_valid(_fallback_tp_layer):
			_close_fallback_teleport_modal()
			get_viewport().set_input_as_handled()
			return
		var dm: Node = _get_dialogue_manager()
		var sm: Node = _get_scene_manager()
		if _arrival_running or (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
			return
		if map_ui != null and bool(map_ui.get("_is_open")):
			return
		_toggle_options_menu()
		get_viewport().set_input_as_handled()


# ==============================================================================
# SAFE AUTOLOAD ACCESSORS
# ==============================================================================
func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _get_audio_manager() -> Node:
	return get_node_or_null("/root/AudioManager")


func _get_scene_manager() -> Node:
	return get_node_or_null("/root/SceneManager")


func _get_dialogue_manager() -> Node:
	return get_node_or_null("/root/DialogueManager")


func _set_ambient_audio(ambient_id: String) -> void:
	var am: Node = _get_audio_manager()
	if am != null and am.has_method("set_ambient"):
		am.call("set_ambient", ambient_id)


# ==============================================================================
# PUBLIC TERRAIN DELEGATION API (FOR IslaA1Map, Minimap & QA)
# ==============================================================================
func get_height_at(wx: float, wz: float) -> float:
	if terrain != null:
		return terrain.get_height_at(wx, wz)
	return 0.0


func get_real_altitude_m(wx: float, wz: float) -> float:
	if terrain != null:
		return terrain.get_real_altitude_m(wx, wz)
	return 0.0


func get_real_altitude_at(wx: float, wz: float) -> float:
	return get_real_altitude_m(wx, wz)


func get_surface_type(wx: float, wz: float) -> String:
	if terrain != null:
		return terrain.get_surface_type(wx, wz)
	return "grass"


func world_to_km(pos: Vector3) -> Vector2:
	if terrain != null:
		return terrain.world_to_km(pos)
	return Vector2(3.125, 3.75)


func get_terrain() -> IslaA1Terrain:
	return terrain


# ==============================================================================
# INITIALIZATION PIPELINE
# ==============================================================================
func _sync_game_state_on_enter() -> void:
	var gs: Node = _get_game_state()
	if gs == null:
		return
	var sm: Node = _get_scene_manager()
	gs.set("is_in_isla_a1", true)
	gs.set("current_scene_path", OVERWORLD_SCENE_PATH)
	var pending_id: String = str(sm.get("pending_spawn_id")) if sm != null else ""
	if not pending_id.is_empty():
		gs.set("last_spawn_id", pending_id)
	elif str(gs.get("last_spawn_id")).is_empty():
		gs.set("last_spawn_id", "arrival_clearing")
	if gs.has_method("emit_state_changed"):
		gs.call("emit_state_changed")


func _setup_hd2d_environment() -> void:
	if ResourceLoader.exists(HD2D_ENV_SCRIPT_PATH):
		var env_script: Resource = ResourceLoader.load(HD2D_ENV_SCRIPT_PATH)
		if env_script is GDScript:
			var env_node: Node = (env_script as GDScript).new()
			env_node.name = "HD2DEnvironment"
			add_child(env_node)
			if env_node.has_method("setup"):
				env_node.call("setup")
			# Preset.OVERWORLD_SUNLIT = 0
			if env_node.has_method("set_preset"):
				env_node.call("set_preset", 0)
			env_node.add_to_group("hd2d_environment")
			hd2d_env = env_node
			return

	# Graceful fallback lighting if HD2DEnvironment script were ever absent
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "FallbackSunLight"
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun.light_color = Color("#fff0d2")
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	add_child(sun)

	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "FallbackWorldEnvironment"
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.glow_enabled = true
	we.environment = env
	add_child(we)


func _build_terrain() -> void:
	if terrain == null:
		terrain = IslaA1Terrain.new()
		terrain.name = "IslaA1Terrain"
		terrain.auto_build_on_ready = false
		add_child(terrain)

	if not terrain.is_built:
		terrain.build_world()

	if not terrain.gate_entered.is_connected(_on_city_gate_entered):
		terrain.gate_entered.connect(_on_city_gate_entered)


func _setup_hud_and_menus() -> void:
	# 1. ObjectiveCard (preferred) or ObjectiveHint fallback
	if ResourceLoader.exists(OBJECTIVE_CARD_SCENE_PATH):
		var oc_res: Resource = ResourceLoader.load(OBJECTIVE_CARD_SCENE_PATH)
		if oc_res is PackedScene:
			objective_card = (oc_res as PackedScene).instantiate()
			objective_card.name = "ObjectiveCard"
			add_child(objective_card)
	elif ResourceLoader.exists(OBJECTIVE_HINT_FALLBACK_PATH):
		var oh_res: Resource = ResourceLoader.load(OBJECTIVE_HINT_FALLBACK_PATH)
		if oh_res is PackedScene:
			objective_card = (oh_res as PackedScene).instantiate()
			objective_card.name = "ObjectiveHint"
			add_child(objective_card)

	# 2. Isla A1 Interactive Map & Fast Travel modal ([M] / [Tab])
	if ResourceLoader.exists(ISLA_MAP_SCENE_PATH):
		var map_res: Resource = ResourceLoader.load(ISLA_MAP_SCENE_PATH)
		if map_res is PackedScene:
			map_ui = (map_res as PackedScene).instantiate()
			map_ui.name = "IslaA1Map"
			map_ui.set("is_city_interior_override", 0)
			add_child(map_ui)
			map_ui.add_to_group("isla_a1_map")

	# 3. Isla A1 Minimap (bottom-right HD-2D radar)
	if ResourceLoader.exists(ISLA_MINIMAP_SCENE_PATH):
		var mm_res: Resource = ResourceLoader.load(ISLA_MINIMAP_SCENE_PATH)
		if mm_res is PackedScene:
			minimap_ui = (mm_res as PackedScene).instantiate()
			minimap_ui.name = "IslaA1Minimap"
			add_child(minimap_ui)
			minimap_ui.add_to_group("a1_minimap")
			if minimap_ui.has_method("set_is_city_interior"):
				minimap_ui.call("set_is_city_interior", false)

	# 4. Crisp Overworld region telemetry & controls strip (in group "a1_hud" for arrival cutscene hiding)
	_build_overworld_hud_overlay()


func _build_landmarks() -> void:
	if not ResourceLoader.exists(LANDMARKS_BUILDER_SCRIPT_PATH):
		return
	var lb_res: Resource = ResourceLoader.load(LANDMARKS_BUILDER_SCRIPT_PATH)
	if not (lb_res is GDScript):
		return

	var lb_node: Node = (lb_res as GDScript).new()
	lb_node.name = "A1LandmarksBuilder"
	if landmarks_root != null:
		landmarks_root.add_child(lb_node)
	else:
		add_child(lb_node)

	if lb_node.has_method("build_all_landmarks"):
		lb_node.call("build_all_landmarks", terrain, map_ui)
	if lb_node.has_signal("obelisk_discovered"):
		lb_node.connect("obelisk_discovered", Callable(self, "_on_obelisk_discovered"))
	if lb_node.has_signal("fast_travel_requested"):
		lb_node.connect("fast_travel_requested", Callable(self, "_on_obelisk_fast_travel_requested"))

	landmarks_builder = lb_node


func _spawn_player() -> void:
	var sm: Node = _get_scene_manager()
	var gs: Node = _get_game_state()

	var spawn_id: String = str(sm.get("pending_spawn_id")) if sm != null else ""
	if spawn_id.is_empty() and gs != null:
		spawn_id = str(gs.get("last_spawn_id"))
	if spawn_id.is_empty():
		spawn_id = "arrival_clearing"
	if sm != null:
		sm.set("pending_spawn_id", "")

	var resolved: Dictionary = _resolve_spawn_transform(spawn_id)
	var spawn_pos: Vector3 = resolved["pos"] as Vector3
	var spawn_facing: String = str(resolved["facing"])

	if sm != null:
		var pend_facing: String = str(sm.get("pending_facing"))
		if not pend_facing.is_empty():
			spawn_facing = pend_facing
			sm.set("pending_facing", "")

		if bool(sm.get("use_pending_position_3d")):
			var cand_var: Variant = sm.get("pending_position_3d")
			sm.set("use_pending_position_3d", false)
			if cand_var is Vector3:
				var cand: Vector3 = cand_var as Vector3
				if cand != Vector3.ZERO:
					var clamped_x: float = clampf(cand.x, -3095.0, 3095.0)
					var clamped_z: float = clampf(cand.z, -3720.0, 3720.0)
					var safe_alt: float = get_real_altitude_m(clamped_x, clamped_z)
					if safe_alt > 1.0:
						var ground_y: float = get_height_at(clamped_x, clamped_z)
						spawn_pos = Vector3(clamped_x, maxf(cand.y, ground_y + 0.08), clamped_z)

	_last_dry_pos = spawn_pos

	if ResourceLoader.exists(PLAYER_25D_SCENE_PATH):
		var ps: Resource = ResourceLoader.load(PLAYER_25D_SCENE_PATH)
		if ps is PackedScene:
			var inst: Node = (ps as PackedScene).instantiate()
			if inst is Node3D:
				player = inst as Node3D
				player.name = "Player25D"
				player.set("default_surface", get_surface_type(spawn_pos.x, spawn_pos.z))
				player.position = spawn_pos
				if player_root != null:
					player_root.add_child(player)
				else:
					add_child(player)
				if player.has_method("refresh_character"):
					player.call("refresh_character")
				if player.has_method("set_facing_direction"):
					player.call("set_facing_direction", spawn_facing)
				if player.has_method("snap_camera_to_player"):
					player.call("snap_camera_to_player")

				if hd2d_env != null:
					if hd2d_env.has_method("set_follow_target"):
						hd2d_env.call("set_follow_target", player)
					var cam_var: Variant = player.get("camera")
					if cam_var is Camera3D and hd2d_env.has_method("apply_to_camera"):
						hd2d_env.call("apply_to_camera", cam_var as Camera3D)

				if map_ui != null and map_ui.has_method("set_player_node"):
					map_ui.call("set_player_node", player)
				if minimap_ui != null and minimap_ui.has_method("set_player_node"):
					minimap_ui.call("set_player_node", player)

				if gs != null:
					gs.set("current_position_3d", player.global_position)
				_update_overworld_hud(player.global_position)
				return

	# Graceful fallback camera anchor if Player25D were ever missing
	var fallback_rig: Node3D = Node3D.new()
	fallback_rig.name = "FallbackPlayerAnchor"
	fallback_rig.position = spawn_pos
	add_child(fallback_rig)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 9.0, 12.5)
	cam.rotation_degrees = Vector3(-35.0, 0.0, 0.0)
	cam.fov = 36.0
	cam.far = 2600.0
	cam.current = true
	fallback_rig.add_child(cam)
	player = fallback_rig
	if gs != null:
		gs.set("current_position_3d", player.global_position)


func _resolve_spawn_transform(spawn_id: String) -> Dictionary:
	var wx: float = ARRIVAL_OVERLOOK_XZ.x
	var wz: float = ARRIVAL_OVERLOOK_XZ.y
	var facing: String = "up"

	match spawn_id:
		"arrival_clearing", "default", "from_portal", "":
			wx = ARRIVAL_OVERLOOK_XZ.x
			wz = ARRIVAL_OVERLOOK_XZ.y
			facing = "up"
		"from_city_north":
			wx = 0.0
			wz = -CITY_GATE_SPAWN_OFFSET_M
			facing = "up"
		"from_city_south":
			wx = 0.0
			wz = CITY_GATE_SPAWN_OFFSET_M
			facing = "down"
		"from_city_east":
			wx = CITY_GATE_SPAWN_OFFSET_M
			wz = 0.0
			facing = "right"
		"from_city_west":
			wx = -CITY_GATE_SPAWN_OFFSET_M
			wz = 0.0
			facing = "left"
		_:
			# Check A1LandmarksBuilder registered spawn anchors first (tp_noroeste, tp_este, tp_sur, ports, etc.)
			if landmarks_builder != null and landmarks_builder.has_method("get_spawn_position"):
				var cand_pos: Variant = landmarks_builder.call("get_spawn_position", spawn_id)
				if cand_pos is Vector3 and (cand_pos as Vector3) != Vector3.ZERO:
					var sp_v: Vector3 = cand_pos as Vector3
					var ground_y: float = get_height_at(sp_v.x, sp_v.z)
					return {
						"pos": Vector3(sp_v.x, maxf(sp_v.y, ground_y + 0.10), sp_v.z),
						"facing": "down",
					}
			# Fall back to landmarks JSON coordinates when available
			if terrain != null:
				var lm_root: Dictionary = terrain.get_landmarks_data()
				var lms: Variant = lm_root.get("landmarks", {})
				if lms is Dictionary and (lms as Dictionary).has(spawn_id):
					var entry: Variant = (lms as Dictionary)[spawn_id]
					if entry is Dictionary:
						var d: Dictionary = entry as Dictionary
						wx = float(d.get("world_x", ARRIVAL_OVERLOOK_XZ.x))
						wz = float(d.get("world_z", ARRIVAL_OVERLOOK_XZ.y)) + 3.6
						facing = "down"

	var wy: float = get_height_at(wx, wz) + 0.12
	return {"pos": Vector3(wx, wy, wz), "facing": facing}


# ==============================================================================
# FIRST-ARRIVAL CUTSCENE
# ==============================================================================
func _run_first_arrival_cutscene() -> void:
	if not is_inside_tree():
		return

	var gs: Node = _get_game_state()
	if not ResourceLoader.exists(ARRIVAL_CUTSCENE_SCRIPT_PATH):
		if gs != null and gs.has_method("set_flag"):
			gs.call("set_flag", "a1_arrival_played", true)
		_arrival_running = false
		_set_player_controls_locked(false)
		_gate_unlock_timer = 0.5
		_set_ambient_audio("isla_wind")
		return

	var cs_res: Resource = ResourceLoader.load(ARRIVAL_CUTSCENE_SCRIPT_PATH)
	if not (cs_res is GDScript):
		if gs != null and gs.has_method("set_flag"):
			gs.call("set_flag", "a1_arrival_played", true)
		_arrival_running = false
		_set_player_controls_locked(false)
		_gate_unlock_timer = 0.5
		_set_ambient_audio("isla_wind")
		return

	var cs: Node = (cs_res as GDScript).new()
	cs.name = "IslaA1ArrivalCutscene"
	if cutscenes_root != null:
		cutscenes_root.add_child(cs)
	else:
		add_child(cs)

	if cs.has_method("play"):
		await cs.call("play", self, player, objective_card)

	if is_instance_valid(cs):
		cs.queue_free()

	_arrival_running = false
	_gate_unlock_timer = 0.45
	_set_ambient_audio("isla_wind")
	_set_player_controls_locked(false)


# ==============================================================================
# GATE TRANSITIONS TO CIUDAD CENTRAL & OBELISK CALLBACKS
# ==============================================================================
func _on_city_gate_entered(gate_id: String, target_spawn: String) -> void:
	var sm: Node = _get_scene_manager()
	var dm: Node = _get_dialogue_manager()
	if _entering_city or _arrival_running:
		return
	if sm != null and bool(sm.get("is_transitioning")):
		return
	if dm != null and bool(dm.get("is_active")):
		return

	var resolved_spawn: String = target_spawn
	var entry_facing: String = "up"
	match gate_id:
		"gate_north":
			resolved_spawn = "from_overworld_north"
			entry_facing = "down"
		"gate_south":
			resolved_spawn = "from_overworld_south"
			entry_facing = "up"
		"gate_east":
			resolved_spawn = "from_overworld_east"
			entry_facing = "left"
		"gate_west":
			resolved_spawn = "from_overworld_west"
			entry_facing = "right"

	if not ResourceLoader.exists(CIUDAD_CENTRAL_SCENE_PATH):
		if dm != null and dm.has_method("start_custom_lines"):
			dm.call("start_custom_lines", [
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Las puertas monumentales de Ciudad Central están casi abiertas... Toca esperar a que despejen el paso interior.",
				},
			], "city_gate_missing")
		return

	_entering_city = true
	if terrain != null:
		terrain.set_gate_triggers_enabled(false)
	_set_player_controls_locked(true)

	var am: Node = _get_audio_manager()
	if am != null and am.has_method("play_door_open"):
		am.call("play_door_open")

	if sm != null and sm.has_method("change_scene_3d"):
		var fade_style: int = 5
		var styles_var: Variant = sm.get("TransitionStyle")
		if styles_var is Dictionary and (styles_var as Dictionary).has("FADE"):
			fade_style = int((styles_var as Dictionary)["FADE"])
		sm.call(
			"change_scene_3d",
			CIUDAD_CENTRAL_SCENE_PATH,
			resolved_spawn,
			Vector3.ZERO,
			false,
			fade_style,
			entry_facing
		)


func _on_obelisk_discovered(teleport_id: String, display_name: String) -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null:
		if obj_mgr.has_method("advance_subtask"):
			obj_mgr.call("advance_subtask", "isla_a1_core", "explore_isla_a1")
		if obj_mgr.has_method("sync_from_game_state"):
			obj_mgr.call("sync_from_game_state")

	_show_zone_banner("OBELISCO SINTONIZADO", "%s añadido a tu red de viaje rápido" % display_name)
	_save_game_via_manager(teleport_id)


func _on_obelisk_fast_travel_requested(_teleport_id: String) -> void:
	if map_ui != null and is_instance_valid(map_ui):
		# TeleportObelisk already triggers map_ui.open_fast_travel(...) automatically
		return
	_open_fallback_teleport_modal()


# ==============================================================================
# SURFACE SYNC, ATMOSPHERE PRESET & SHORE GUARD
# ==============================================================================
func _enforce_island_bounds_and_shore(pos: Vector3) -> void:
	if player != null and bool(player.get("debug_fly_enabled")):
		return
	var half_w: float = 3105.0
	var half_h: float = 3730.0
	var alt_m: float = get_real_altitude_m(pos.x, pos.z)

	if absf(pos.x) <= half_w and absf(pos.z) <= half_h and alt_m >= 1.2:
		_last_dry_pos = pos
		return

	if absf(pos.x) > half_w or absf(pos.z) > half_h or alt_m < OCEAN_GUARD_MIN_ALT_M:
		player.global_position = _last_dry_pos + Vector3(0.0, 0.15, 0.0)
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO


func _sync_player_surface_and_atmosphere(pos: Vector3) -> void:
	var surf: String = get_surface_type(pos.x, pos.z)
	if player.get("default_surface") != surf:
		player.set("default_surface", surf)

	if hd2d_env != null and hd2d_env.has_method("set_preset"):
		var alt_m: float = get_real_altitude_m(pos.x, pos.z)
		if not _in_highland_preset and alt_m >= MOUNTAIN_PRESET_ENTER_ALT_M:
			_in_highland_preset = true
			hd2d_env.call("set_preset", 2)  # Preset.MOUNTAIN_HIGHLAND
		elif _in_highland_preset and alt_m <= MOUNTAIN_PRESET_EXIT_ALT_M:
			_in_highland_preset = false
			hd2d_env.call("set_preset", 0)  # Preset.OVERWORLD_SUNLIT


# ==============================================================================
# OVERWORLD HUD, REGION BANNER, FALLBACK FAST-TRAVEL & OPTIONS MENU
# ==============================================================================
func _build_overworld_hud_overlay() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "IslaA1OverworldHud"
	_hud_layer.layer = 32
	_hud_layer.add_to_group("a1_hud")
	add_child(_hud_layer)

	# Bottom-left subtle regional compass & altitude telemetry card
	var telemetry_bg: PanelContainer = PanelContainer.new()
	telemetry_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	telemetry_bg.offset_left = 24.0
	telemetry_bg.offset_right = 410.0
	telemetry_bg.offset_top = -76.0
	telemetry_bg.offset_bottom = -18.0
	telemetry_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NexPanel.apply_to_panel(telemetry_bg, true, 14.0, 8.0, false)
	_hud_layer.add_child(telemetry_bg)

	var tvb: VBoxContainer = VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 2)
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telemetry_bg.add_child(tvb)

	_region_hud_label = Label.new()
	_region_hud_label.text = "ISLA A1 · Mirador Sur"
	_region_hud_label.add_theme_font_size_override("font_size", 15)
	_region_hud_label.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	_region_hud_label.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	_region_hud_label.add_theme_constant_override("outline_size", 3)
	tvb.add_child(_region_hud_label)

	_coords_hud_label = Label.new()
	_coords_hud_label.text = "3,12 km E · 4,68 km S · Alt. 72 m"
	_coords_hud_label.add_theme_font_size_override("font_size", 13)
	_coords_hud_label.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	_coords_hud_label.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	_coords_hud_label.add_theme_constant_override("outline_size", 2)
	tvb.add_child(_coords_hud_label)

	# Bottom-center crisp NexPanel controls bar (zero overlap with bottom-right minimap!)
	var hint_bg: PanelContainer = PanelContainer.new()
	hint_bg.name = "ControlsHintPanel"
	hint_bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_bg.offset_left = -380.0
	hint_bg.offset_right = 380.0
	hint_bg.offset_top = -54.0
	hint_bg.offset_bottom = -18.0
	hint_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NexPanel.apply_to_panel(hint_bg, true, 16.0, 7.0, false)
	_hud_layer.add_child(hint_bg)

	_controls_hint_label = Label.new()
	_controls_hint_label.text = "[WASD] Mover  ·  [Shift] Correr  ·  [Ratón/Q·E] Cámara  ·  [E] Interactuar  ·  [M] Mapa  ·  [J] Arma  ·  [Esc] Opciones"
	_controls_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_hint_label.add_theme_font_size_override("font_size", 13)
	_controls_hint_label.add_theme_color_override("font_color", NexPanel.COLOR_WHITE)
	_controls_hint_label.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	_controls_hint_label.add_theme_constant_override("outline_size", 2)
	hint_bg.add_child(_controls_hint_label)


func _update_overworld_hud(pos: Vector3) -> void:
	if _region_hud_label == null or _coords_hud_label == null:
		return
	var km: Vector2 = world_to_km(pos)
	var alt_m: int = int(round(get_real_altitude_m(pos.x, pos.z)))
	var region: String = _classify_region_name(pos)
	_region_hud_label.text = "ISLA A1 · %s" % region
	_coords_hud_label.text = "%.2f km E · %.2f km S · Alt. %d m" % [km.x, km.y, alt_m]

	if not _arrival_running and not _last_region_name.is_empty() and region != _last_region_name:
		_last_region_name = region
		_show_zone_banner("ISLA A1", region)


func _classify_region_name(pos: Vector3) -> String:
	var dist_city: float = Vector2(pos.x, pos.z).length()
	if dist_city <= 685.0:
		return "Murallas de Ciudad Central"
	if Vector2(pos.x - ARRIVAL_OVERLOOK_XZ.x, pos.z - ARRIVAL_OVERLOOK_XZ.y).length() <= 68.0:
		return "Claro de Llegada · Mirador Sur"
	var uv: Vector2 = terrain.world_to_uv(pos.x, pos.z) if terrain != null else Vector2(0.5, 0.5)
	if uv.distance_to(Vector2(0.608, 0.152)) < 0.075:
		return "Cabo Noreste · Casa del Ser Misterioso"
	if uv.distance_to(Vector2(0.232, 0.192)) < 0.085 or uv.distance_to(Vector2(0.342, 0.158)) < 0.085:
		return "Costa y Puerto Noroeste"
	if uv.distance_to(Vector2(0.888, 0.440)) < 0.095 or uv.distance_to(Vector2(0.822, 0.438)) < 0.085:
		return "Costa y Puerto Este"
	if uv.distance_to(Vector2(0.335, 0.940)) < 0.095 or uv.distance_to(Vector2(0.418, 0.922)) < 0.085:
		return "Costa y Puerto Sur"
	if uv.y < 0.34 and uv.x > 0.20 and uv.x < 0.62:
		return "Cordillera Norte"
	if uv.x > 0.62 and uv.y > 0.42 and uv.y < 0.88:
		return "Cordillera Oriental"
	return "Llanuras Exteriores"


func _show_zone_banner(title_text: String, subtitle_text: String) -> void:
	var banner_layer: CanvasLayer = CanvasLayer.new()
	banner_layer.name = "OverworldZoneBanner"
	banner_layer.layer = 40
	add_child(banner_layer)

	var gs_b: Node = _get_game_state()
	var top_off: float = 72.0 if (gs_b != null and bool(gs_b.get("has_custom_waypoint"))) else 24.0
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = top_off
	center.offset_bottom = top_off + 94.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_layer.add_child(center)

	# Centered top banner (x in [740..1180]) -> >= 92 px clearance from ObjectiveCard [28..648] and FpsOverlay [1706..1900]
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ZoneBannerPanel"
	panel.custom_minimum_size = Vector2(440.0, 86.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	NexPanel.apply_to_panel(panel, false, 28.0, 14.0, true)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var t_lbl: Label = Label.new()
	t_lbl.text = "✦  %s  ✦" % title_text
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", 23)
	t_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	t_lbl.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	t_lbl.add_theme_constant_override("outline_size", 4)
	vb.add_child(t_lbl)

	var s_lbl: Label = Label.new()
	s_lbl.text = subtitle_text
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_size_override("font_size", 15)
	s_lbl.add_theme_color_override("font_color", NexPanel.COLOR_WHITE)
	s_lbl.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	s_lbl.add_theme_constant_override("outline_size", 3)
	vb.add_child(s_lbl)

	var tw: Tween = create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.45)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.60)
	tw.tween_callback(banner_layer.queue_free)


func _open_fallback_teleport_modal() -> void:
	if _fallback_tp_layer != null and is_instance_valid(_fallback_tp_layer):
		return
	_set_player_controls_locked(true)

	_fallback_tp_layer = CanvasLayer.new()
	_fallback_tp_layer.name = "FallbackTeleportModal"
	_fallback_tp_layer.layer = 65
	add_child(_fallback_tp_layer)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.025, 0.055, 0.78)
	_fallback_tp_layer.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fallback_tp_layer.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.theme = NexPanel.get_ui_theme()
	panel.custom_minimum_size = Vector2(560.0, 340.0)
	NexPanel.apply_to_panel(panel, false, 26.0, 22.0, true)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "✦ RED DE TELETRANSPORTE · ISLA A1 ✦"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vbox.add_child(title)

	var gs: Node = _get_game_state()
	var sm: Node = _get_scene_manager()
	var dests: Array[Dictionary] = [
		{"id": "tp_central", "label": "El Núcleo (Ciudad Central)", "scene": CIUDAD_CENTRAL_SCENE_PATH},
		{"id": "tp_noroeste", "label": "Obelisco del Noroeste", "scene": OVERWORLD_SCENE_PATH},
		{"id": "tp_este", "label": "Obelisco del Este", "scene": OVERWORLD_SCENE_PATH},
		{"id": "tp_sur", "label": "Obelisco del Sur", "scene": OVERWORLD_SCENE_PATH},
	]
	for d in dests:
		var did: String = str(d["id"])
		var target_scene: String = str(d["scene"])
		var unlocked: bool = bool(gs.call("is_teleport_unlocked", did)) if (gs != null and gs.has_method("is_teleport_unlocked")) else false
		var btn: Button = Button.new()
		btn.text = str(d["label"]) if unlocked else ("%s — [Sin descubrir]" % str(d["label"]))
		btn.disabled = not unlocked or not ResourceLoader.exists(target_scene)
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.pressed.connect(func() -> void:
			_close_fallback_teleport_modal()
			if sm != null and sm.has_method("change_scene_3d"):
				var tp_style: int = 7
				var styles_var: Variant = sm.get("TransitionStyle")
				if styles_var is Dictionary and (styles_var as Dictionary).has("TELEPORT_CYAN"):
					tp_style = int((styles_var as Dictionary)["TELEPORT_CYAN"])
				sm.call("change_scene_3d", target_scene, did, Vector3.ZERO, false, tp_style, "down")
		)
		vbox.add_child(btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Cerrar"
	close_btn.custom_minimum_size = Vector2(0.0, 38.0)
	close_btn.pressed.connect(_close_fallback_teleport_modal)
	vbox.add_child(close_btn)


func _close_fallback_teleport_modal() -> void:
	if _fallback_tp_layer != null and is_instance_valid(_fallback_tp_layer):
		_fallback_tp_layer.queue_free()
		_fallback_tp_layer = null
	_set_player_controls_locked(false)


func _toggle_options_menu() -> void:
	if options_menu != null and is_instance_valid(options_menu):
		options_menu.queue_free()
		options_menu = null
		_set_player_controls_locked(false)
		return
	if not ResourceLoader.exists(OPTIONS_MENU_SCENE_PATH):
		return
	var res: Resource = ResourceLoader.load(OPTIONS_MENU_SCENE_PATH)
	if not (res is PackedScene):
		return
	options_menu = (res as PackedScene).instantiate()
	add_child(options_menu)
	_set_player_controls_locked(true)
	if options_menu.has_signal("closed"):
		options_menu.connect("closed", func() -> void:
			options_menu = null
			_set_player_controls_locked(false)
		)
	elif options_menu.has_method("open"):
		options_menu.call("open")


func _set_player_controls_locked(locked: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set("controls_locked", locked)


func _save_game_via_manager(location_tag: String) -> void:
	var gs: Node = _get_game_state()
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	var meta: Dictionary = {
		"scene_path": OVERWORLD_SCENE_PATH,
		"spawn_id": str(gs.get("last_spawn_id")) if gs != null else "arrival_clearing",
		"location_tag": location_tag,
		"is_3d": true,
	}
	if player != null and is_instance_valid(player):
		meta["player_pos_3d"] = player.global_position
	if save_mgr != null and save_mgr.has_method("save_game"):
		save_mgr.call("save_game", meta)
	elif gs != null and gs.has_method("save_game"):
		gs.call("save_game")
