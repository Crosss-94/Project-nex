extends Node3D

## Main Scene Controller for Ciudad Central (Isla A1, 2.5D HD-2D).
## Orchestrates CiudadCentralBuilder, HD2DEnvironment (Preset.CIUDAD_CENTRAL),
## Player25D spawning & surface detection, 16 NPC25D inhabitants, ObjectiveCard,
## IslaA1Map / Minimap HUDs, Teletransporte Central fast-travel & SaveManager
## rest/save, landmark lore interactions, ambient audio, and 4 cardinal gate
## exits back to Isla A1 Overworld.

const OVERWORLD_SCENE_PATH: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const CIUDAD_CENTRAL_SCENE_PATH: String = "res://scenes/world_a1/ciudad_central_a1.tscn"
const PLAYER_25D_SCENE_PATH: String = "res://src/player_3d/player_25d.tscn"
const HD2D_ENV_SCRIPT_PATH: String = "res://src/world_a1/hd2d_environment.gd"
const NPC_25D_SCRIPT_PATH: String = "res://src/world_a1/npc_25d.gd"
const OBJECTIVE_CARD_SCENE_PATH: String = "res://src/ui/objective_card.tscn"
const OBJECTIVE_HINT_FALLBACK_PATH: String = "res://src/ui/objective_hint.tscn"
const ISLA_MAP_SCENE_PATH: String = "res://src/ui/isla_a1_map.tscn"
const ISLA_MINIMAP_SCENE_PATH: String = "res://src/ui/isla_a1_minimap.tscn"
const OPTIONS_MENU_SCENE_PATH: String = "res://src/ui/options_menu.tscn"

const POOL_TO_NPC_VARIANT: Dictionary = {
	"guard_south": 1,
	"guard_north": 1,
	"guard_east": 1,
	"guard_west": 1,
	"blacksmith": 2,
	"armorer": 3,
	"alchemist": 4,
	"guild_receptionist": 5,
	"innkeeper": 6,
	"market_vendor_1": 7,
	"market_vendor_2": 3,
	"upgrade_artisan": 8,
	"nuclearis_acolyte": 8,
	"town_citizen_1": 7,
	"town_citizen_2": 6,
}

const ROLE_TO_NPC_VARIANTS: Dictionary = {
	"guard": [1],
	"artisan": [2, 3],
	"mage": [4, 8],
	"guild": [5],
	"merchant": [6, 7, 3],
	"acolyte": [8],
	"citizen": [7, 6],
}

@onready var city_builder: CiudadCentralBuilder = $CiudadCentralBuilder
@onready var npcs_container: Node3D = $NPCs
@onready var player_container: Node3D = $PlayerRoot

var player: Node3D = null
var hd2d_env: Node = null
var map_ui: Node = null
var minimap_ui: Node = null
var objective_hud: Node = null
var options_menu: Node = null
var _options_layer: CanvasLayer = null

var _exiting_to_overworld: bool = false
var _gate_unlock_timer: float = 1.25
var _library_entry_idx: int = 0
var _guild_notice_idx: int = 0
var _active_ambient_zone: String = ""
var _fallback_tp_layer: CanvasLayer = null
var _rest_in_progress: bool = false
var _controls_hint_label: Label = null
var _zone_banner_panel: PanelContainer = null


func _ready() -> void:
	_sync_game_state_on_enter()
	_setup_hd2d_environment()
	_build_city_world()
	_spawn_player()
	_spawn_town_npcs()
	_setup_hud_and_menus()
	_wire_central_obelisk()
	_update_ambient_audio(true)
	_advance_entry_objective()

	if city_builder != null:
		city_builder.set_gate_triggers_enabled(false)

	_show_zone_banner("CIUDAD CENTRAL", "Corazón del Núcleo Radiomanático")
	call_deferred("_post_enter_sequence")


func _process(delta: float) -> void:
	if _gate_unlock_timer > 0.0:
		_gate_unlock_timer -= delta
		if _gate_unlock_timer <= 0.0 and city_builder != null and not _exiting_to_overworld:
			city_builder.set_gate_triggers_enabled(true)

	if player != null and is_instance_valid(player):
		GameState.current_position_3d = player.global_position
		_update_ambient_audio(false)
		_sync_player_surface_hint()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		if _fallback_tp_layer != null and is_instance_valid(_fallback_tp_layer):
			_close_fallback_teleport_modal()
			get_viewport().set_input_as_handled()
			return
		if DialogueManager.is_active or SceneManager.is_transitioning:
			return
		if map_ui != null and bool(map_ui.get("_is_open")):
			return
		_toggle_options_menu()
		get_viewport().set_input_as_handled()


# ==============================================================================
# INITIALIZATION PIPELINE
# ==============================================================================
func _sync_game_state_on_enter() -> void:
	GameState.is_in_isla_a1 = true
	GameState.current_scene_path = CIUDAD_CENTRAL_SCENE_PATH
	if not SceneManager.pending_spawn_id.is_empty():
		GameState.last_spawn_id = SceneManager.pending_spawn_id
	GameState.emit_state_changed()


func _setup_hd2d_environment() -> void:
	var existing_env: Node = get_node_or_null("HD2DEnvironment")
	if existing_env != null:
		if existing_env.has_method("setup"):
			existing_env.call("setup")
		# Preset.CIUDAD_CENTRAL = 1
		if existing_env.has_method("set_preset"):
			existing_env.call("set_preset", 1)
		if not existing_env.is_in_group("hd2d_environment"):
			existing_env.add_to_group("hd2d_environment")
		hd2d_env = existing_env
		return

	if ResourceLoader.exists(HD2D_ENV_SCRIPT_PATH):
		var env_script: Resource = ResourceLoader.load(HD2D_ENV_SCRIPT_PATH)
		if env_script is GDScript:
			var env_node: Node = (env_script as GDScript).new()
			env_node.name = "HD2DEnvironment"
			add_child(env_node)
			if env_node.has_method("setup"):
				env_node.call("setup")
			# Preset.CIUDAD_CENTRAL = 1
			if env_node.has_method("set_preset"):
				env_node.call("set_preset", 1)
			env_node.add_to_group("hd2d_environment")
			hd2d_env = env_node
			return

	# Graceful minimal fallback lighting if HD2DEnvironment script were ever absent
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "FallbackSunLight"
	sun.rotation_degrees = Vector3(-46.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.86)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)

	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.glow_enabled = true
	we.environment = env
	add_child(we)


func _build_city_world() -> void:
	if city_builder == null:
		city_builder = CiudadCentralBuilder.new()
		city_builder.name = "CiudadCentralBuilder"
		add_child(city_builder)

	city_builder.build_city()
	if not city_builder.gate_triggered.is_connected(_on_gate_triggered):
		city_builder.gate_triggered.connect(_on_gate_triggered)
	if not city_builder.core_tower_inspected.is_connected(_on_core_tower_inspected):
		city_builder.core_tower_inspected.connect(_on_core_tower_inspected)
	if not city_builder.inn_rest_requested.is_connected(_on_inn_rest_requested):
		city_builder.inn_rest_requested.connect(_on_inn_rest_requested)
	if not city_builder.landmark_interacted.is_connected(_on_landmark_interacted):
		city_builder.landmark_interacted.connect(_on_landmark_interacted)


func _spawn_player() -> void:
	var spawn_id: String = SceneManager.pending_spawn_id
	if spawn_id.is_empty():
		spawn_id = GameState.last_spawn_id if not GameState.last_spawn_id.is_empty() else "from_overworld_south"

	var spawn_pos: Vector3 = city_builder.get_spawn_position(spawn_id)
	var spawn_facing: String = city_builder.get_spawn_facing(spawn_id)
	if not SceneManager.pending_facing.is_empty():
		spawn_facing = SceneManager.pending_facing

	if SceneManager.use_pending_position_3d:
		var cand: Vector3 = SceneManager.pending_position_3d
		SceneManager.use_pending_position_3d = false
		if cand != Vector3.ZERO:
			var flat: Vector2 = Vector2(cand.x, cand.z)
			if flat.length() > 102.0:
				flat = flat.normalized() * 92.0
			spawn_pos = Vector3(flat.x, maxf(cand.y, 0.05), flat.y)

	var existing_player: Node = null
	if player_container != null:
		existing_player = player_container.get_node_or_null("Player25D")
	if existing_player == null:
		existing_player = get_node_or_null("Player25D")

	if existing_player is Node3D:
		player = existing_player as Node3D
		player.set("default_surface", "stone")
		player.position = spawn_pos + Vector3(0.0, 0.06, 0.0)
		if player.has_method("refresh_character"):
			player.call("refresh_character")
		if player.has_method("set_facing_direction"):
			player.call("set_facing_direction", spawn_facing)
		if player.has_method("snap_camera_to_player"):
			player.call("snap_camera_to_player")
		if hd2d_env != null:
			if hd2d_env.has_method("set_follow_target"):
				hd2d_env.call("set_follow_target", player)
			var cam_existing: Variant = player.get("camera")
			if cam_existing is Camera3D and hd2d_env.has_method("apply_to_camera"):
				hd2d_env.call("apply_to_camera", cam_existing as Camera3D)
		return

	if ResourceLoader.exists(PLAYER_25D_SCENE_PATH):
		var ps: Resource = ResourceLoader.load(PLAYER_25D_SCENE_PATH)
		if ps is PackedScene:
			var inst: Node = (ps as PackedScene).instantiate()
			if inst is Node3D:
				player = inst as Node3D
				player.name = "Player25D"
				player.set("default_surface", "stone")
				player.position = spawn_pos + Vector3(0.0, 0.06, 0.0)
				if player_container != null:
					player_container.add_child(player)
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
				return

	# Minimal fallback camera so headless/standalone inspection never fails even without Player25D
	var fallback_rig: Node3D = Node3D.new()
	fallback_rig.name = "FallbackPlayerAnchor"
	fallback_rig.position = spawn_pos
	add_child(fallback_rig)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 9.0, 12.5)
	cam.rotation_degrees = Vector3(-35.0, 0.0, 0.0)
	cam.fov = 36.0
	cam.current = true
	fallback_rig.add_child(cam)
	player = fallback_rig


func _spawn_town_npcs() -> void:
	if npcs_container == null:
		npcs_container = Node3D.new()
		npcs_container.name = "NPCs"
		add_child(npcs_container)

	var npc_script: GDScript = null
	if ResourceLoader.exists(NPC_25D_SCRIPT_PATH):
		var res: Resource = ResourceLoader.load(NPC_25D_SCRIPT_PATH)
		if res is GDScript:
			npc_script = res as GDScript

	var role_counts: Dictionary = {}
	for idx in range(city_builder.npc_spawn_specs.size()):
		var spec: Dictionary = city_builder.npc_spawn_specs[idx]
		var pool_id: String = str(spec.get("pool", "town_citizen_1"))
		var role: String = str(spec.get("role", "citizen"))
		var pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var facing: String = str(spec.get("facing", "down"))
		var speaker_name: String = str(spec.get("name", ""))

		var seen: int = int(role_counts.get(role, 0))
		role_counts[role] = seen + 1
		var variant_id: int = 8
		if POOL_TO_NPC_VARIANT.has(pool_id):
			variant_id = int(POOL_TO_NPC_VARIANT[pool_id])
		else:
			var variants: Array = ROLE_TO_NPC_VARIANTS.get(role, [8]) as Array
			variant_id = int(variants[seen % variants.size()])
		var flip_left: bool = (facing == "left")

		if npc_script != null:
			var npc: Node = npc_script.new()
			npc.name = "NPC_%02d_%s" % [idx + 1, pool_id]
			if npc is Node3D:
				(npc as Node3D).position = pos
			if npc.has_method("configure"):
				npc.call("configure", pool_id, variant_id, speaker_name, flip_left)
			else:
				npc.set("dialogue_pool_id", pool_id)
				npc.set("npc_variant", variant_id)
				npc.set("display_name", speaker_name)
				npc.set("flip_h", flip_left)
			npcs_container.add_child(npc)
			if npc.has_signal("interacted"):
				npc.connect("interacted", Callable(self, "_on_town_npc_interacted"))


func _setup_hud_and_menus() -> void:
	# 1. ObjectiveCard (preferred) or ObjectiveHint fallback
	if ResourceLoader.exists(OBJECTIVE_CARD_SCENE_PATH):
		var oc_res: Resource = ResourceLoader.load(OBJECTIVE_CARD_SCENE_PATH)
		if oc_res is PackedScene:
			objective_hud = (oc_res as PackedScene).instantiate()
			objective_hud.name = "ObjectiveCard"
			add_child(objective_hud)
	elif ResourceLoader.exists(OBJECTIVE_HINT_FALLBACK_PATH):
		var oh_res: Resource = ResourceLoader.load(OBJECTIVE_HINT_FALLBACK_PATH)
		if oh_res is PackedScene:
			objective_hud = (oh_res as PackedScene).instantiate()
			objective_hud.name = "ObjectiveHint"
			add_child(objective_hud)

	# 2. Isla A1 Interactive Map & Fast Travel modal ([M] / [Tab])
	if ResourceLoader.exists(ISLA_MAP_SCENE_PATH):
		var map_res: Resource = ResourceLoader.load(ISLA_MAP_SCENE_PATH)
		if map_res is PackedScene:
			map_ui = (map_res as PackedScene).instantiate()
			map_ui.name = "IslaA1Map"
			map_ui.set("is_city_interior_override", 1)
			add_child(map_ui)
			map_ui.add_to_group("isla_a1_map")
			if player != null and map_ui.has_method("set_player_node"):
				map_ui.call("set_player_node", player)

	# 3. Isla A1 Minimap (bottom-right HD-2D radar)
	if ResourceLoader.exists(ISLA_MINIMAP_SCENE_PATH):
		var mm_res: Resource = ResourceLoader.load(ISLA_MINIMAP_SCENE_PATH)
		if mm_res is PackedScene:
			minimap_ui = (mm_res as PackedScene).instantiate()
			minimap_ui.name = "IslaA1Minimap"
			add_child(minimap_ui)
			minimap_ui.add_to_group("a1_minimap")
			if minimap_ui.has_method("set_is_city_interior"):
				minimap_ui.call("set_is_city_interior", true)
			if player != null and minimap_ui.has_method("set_player_node"):
				minimap_ui.call("set_player_node", player)

	# 4. Crisp subtle controls strip at bottom-right (1080p native)
	_build_city_hud_overlay()


func _wire_central_obelisk() -> void:
	if city_builder == null or city_builder.central_obelisk == null:
		return
	var ob: Node = city_builder.central_obelisk
	if map_ui != null and ob.has_method("set_map_ui"):
		ob.call("set_map_ui", map_ui)
	if ob.has_signal("obelisk_discovered"):
		ob.connect("obelisk_discovered", Callable(self, "_on_central_obelisk_discovered"))
	if ob.has_signal("fast_travel_requested"):
		ob.connect("fast_travel_requested", Callable(self, "_on_central_fast_travel_requested"))


func _post_enter_sequence() -> void:
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return

	# Play first-arrival wonder dialogue once when first entering Ciudad Central
	if not GameState.has_meta("ciudad_central_intro_played"):
		GameState.set_meta("ciudad_central_intro_played", true)
		_play_story_dialogue("a1_enter_ciudad_central", [
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "¡Increíble! Calles empedradas, jardines, herrerías y gente por todas partes... Ciudad Central respira de verdad.",
			},
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "Y esa torre gigante del fondo tiene que ser la Torre del Núcleo. Toca acercarse y echar un vistazo.",
			},
		])


# ==============================================================================
# PROGRESSION, AMBIENT AUDIO & SURFACE FEEDBACK
# ==============================================================================
func _advance_entry_objective() -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("advance_subtask"):
		obj_mgr.call("advance_subtask", "isla_a1_core", "enter_ciudad_central")


func _advance_core_tower_objective() -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("advance_subtask"):
		obj_mgr.call("advance_subtask", "isla_a1_core", "visit_core_tower")


func _on_town_npc_interacted(_player_node: Node) -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("advance_subtask"):
		obj_mgr.call("advance_subtask", "isla_a1_core", "talk_town_npcs")


func _on_central_obelisk_discovered(_tp_id: String, _disp_name: String) -> void:
	_advance_core_tower_objective()


func _update_ambient_audio(force: bool) -> void:
	var desired: String = "ciudad_central"
	if player != null and is_instance_valid(player):
		var dist_core: float = Vector2(player.global_position.x, player.global_position.z).length()
		if dist_core < 27.5:
			desired = "core_hum"
	if force or desired != _active_ambient_zone:
		_active_ambient_zone = desired
		AudioManager.set_ambient(desired)


func _sync_player_surface_hint() -> void:
	if city_builder == null or player == null:
		return
	var surf: String = city_builder.get_surface_at(player.global_position)
	city_builder.set_floor_surface_hint(surf)
	if player.get("default_surface") != surf:
		player.set("default_surface", surf)


# ==============================================================================
# INTERACTIVE LANDMARKS & GATE TRANSITIONS
# ==============================================================================
func _on_gate_triggered(_gate_id: String, overworld_spawn_id: String, facing: String) -> void:
	if _exiting_to_overworld or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if not ResourceLoader.exists(OVERWORLD_SCENE_PATH):
		_start_custom_dialogue([
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "El camino hacia los llanos exteriores de Isla A1 todavía se está despejando.",
			}
		], "gate_overworld_missing")
		return

	_exiting_to_overworld = true
	if city_builder != null:
		city_builder.set_gate_triggers_enabled(false)
	_set_player_controls_locked(true)
	AudioManager.play_door_open()
	SceneManager.change_scene_3d(
		OVERWORLD_SCENE_PATH,
		overworld_spawn_id,
		Vector3.ZERO,
		false,
		SceneManager.TransitionStyle.FADE,
		facing
	)


func _on_core_tower_inspected(_player_node: Node) -> void:
	if DialogueManager.is_active or SceneManager.is_transitioning:
		return
	var first_time: bool = not GameState.has_meta("core_tower_inspected_once")
	GameState.set_meta("core_tower_inspected_once", true)
	GameState.unlock_teleport("tp_central")
	_advance_core_tower_objective()

	if first_time:
		AudioManager.play_objective_complete()
	else:
		AudioManager.play_arcane_swell()

	_play_story_dialogue("a1_core_tower_inspect", [
		{
			"speaker": "{player_name}",
			"voice": "player",
			"text": "El Núcleo Radiomanático... Al acercarme noto exactamente el mismo zumbido eléctrico que sentía en el aire antes del relámpago.",
		},
		{
			"speaker": "{player_name}",
			"voice": "player",
			"text": "Su haz cian sostiene toda Isla A1 y mantiene a raya el horizonte. De cerca impresiona todavía más que en la portada.",
		},
		{
			"speaker": "???",
			"voice": "spectral",
			"text": "(...Un pulso cálido resuena desde el cristal suspendido, como si reconociera tu llegada...)",
		},
	])


func _on_inn_rest_requested(_player_node: Node) -> void:
	if _rest_in_progress or DialogueManager.is_active or SceneManager.is_transitioning:
		return
	_rest_in_progress = true
	_set_player_controls_locked(true)
	AudioManager.play_door_open()

	# Warm cozy rest transition flash + SaveManager.save_game()
	var fade_layer: CanvasLayer = CanvasLayer.new()
	fade_layer.layer = 70
	add_child(fade_layer)
	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.08, 0.05, 0.03, 0.0)
	fade_layer.add_child(rect)

	var tw_in: Tween = create_tween()
	tw_in.tween_property(rect, "color:a", 0.88, 0.45)
	await tw_in.finished

	_save_game_via_manager("posada_descanso_viajero")
	AudioManager.play_objective_complete()
	await get_tree().create_timer(0.45).timeout

	var tw_out: Tween = create_tween()
	tw_out.tween_property(rect, "color:a", 0.0, 0.50)
	await tw_out.finished
	fade_layer.queue_free()

	_set_player_controls_locked(false)
	_rest_in_progress = false

	_start_custom_dialogue([
		{
			"speaker": "Posadero",
			"voice": "npc",
			"text": "¡Un buen descanso en «El Descanso del Viajero» siempre devuelve las fuerzas! Toma un caldo caliente antes de volver a patear Isla A1.",
		},
		{
			"speaker": "Sistema",
			"voice": "spectral",
			"text": "Has descansado en la posada. Tu partida ha quedado guardada correctamente.",
		},
	], "inn_rest_save")


func _on_landmark_interacted(landmark_id: String, _player_node: Node) -> void:
	if DialogueManager.is_active or SceneManager.is_transitioning:
		return
	AudioManager.play_ui_confirm()

	match landmark_id:
		"biblioteca_arcana":
			_show_library_lore_entry()
		"gremio_aventureros":
			_show_guild_notice_entry()
		"puesto_guardia":
			_start_custom_dialogue([
				{
					"speaker": "Parte de la Guardia",
					"voice": "npc",
					"text": "INFORME DE VIGILANCIA — ISLA A1 (6,25 × 7,50 km): Puertos Noroeste, Este y Sur despejados pero cerrados a navegación por maná inestable.",
				},
				{
					"speaker": "Parte de la Guardia",
					"voice": "npc",
					"text": "AVISO NORTE: Se recuerda a los viajeros no forzar la cabaña cerrada de la costa norte más allá de la Cordillera Norte.",
				},
			], "landmark_guard_post")
		"forja_armas":
			var weapon_hint: String = "una espada bien templada" if GameState.selected_character == "marcos" else "un bate de madera reforzada"
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "El calor de la fragua se nota a varios metros... Entre chispas y acero enano, seguro que aquí se forjan las mejores armas de Isla A1.",
				},
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "De momento me apaño con %s, pero cuando abran nuevos encargos volveré a pasar por el yunque." % weapon_hint,
				},
			], "landmark_forge")
		"armeria_central":
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Escudos remachados, corazas de cuero y lanzas de la guardia alineadas al milímetro. Da respeto ver todo esto fuera de una pantalla.",
				},
			], "landmark_armory")
		"taller_mejoras":
			var item_note: String = "mi espada y la gema del pecho vibran" if GameState.selected_character == "marcos" else "mi bate de madera vibra de forma rarísima"
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Estos cristales cian y violeta flotan solos sobre la mesa rúnica... Al acercarme noto cómo %s." % item_note,
				},
				{
					"speaker": "Artesano de Mejoras",
					"voice": "npc",
					"text": "¡Ajá! ¿Lo sientes? Esa resonancia viene directamente del Núcleo Radiomanático. Tráeme minerales de las cordilleras cuando los encuentres.",
				},
			], "landmark_upgrade")
		"tienda_pociones":
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Huele a hierbabuena de montaña, lavanda y... ¿ozono? Los frascos brillan en esmeralda y violeta como si tuvieran luciérnagas dentro.",
				},
			], "landmark_potions")
		"mercado_central":
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Pan recién hecho, tarros de miel de la Cordillera Norte, brújulas de cuarzo y mapas de Isla A1. Esto tiene más vida que un mercadillo de domingo.",
				},
			], "landmark_market")
		_:
			_start_custom_dialogue([
				{
					"speaker": "{player_name}",
					"voice": "player",
					"text": "Cada rincón de Ciudad Central tiene su propia historia.",
				},
			], "landmark_generic")


func _show_library_lore_entry() -> void:
	var chapters: Array[Array] = [
		[
			{
				"speaker": "Archivo Arcano — Tomo I: El Núcleo Radiomanático",
				"voice": "spectral",
				"text": "«En el centro exacto del perímetro habitable de veinticinco por veinticinco kilómetros arde el Núcleo Radiomanático, ancla primordial de la realidad estable.»",
			},
			{
				"speaker": "Archivo Arcano — Tomo I",
				"voice": "spectral",
				"text": "«Su columna celeste apacigua el maná en Isla A1 y sirve de faro a humanos, elfos, enanos, arcanos y hombres bestia.»",
			},
		],
		[
			{
				"speaker": "Archivo Arcano — Tomo II: Isla A1, el Zorro Blanco",
				"voice": "spectral",
				"text": "«Vista desde las corrientes altas, Isla A1 dibuja la silueta de un zorro blanco acurrucado en torno a las murallas circulares de Ciudad Central.»",
			},
			{
				"speaker": "Archivo Arcano — Tomo II",
				"voice": "spectral",
				"text": "«Dos cordilleras mayores —la Cordillera Norte y la Cordillera Oriental— superan los mil quinientos metros y protegen sus tres puertos costeros.»",
			},
		],
		[
			{
				"speaker": "Archivo Arcano — Tomo III: Las Cuatro Anclas de Maná",
				"voice": "spectral",
				"text": "«Cuatro Torres Ancla sostienen los límites del mundo habitable frente al maná inestable exterior, donde vagan los Maníacos nacidos del caos.»",
			},
		],
		[
			{
				"speaker": "Archivo Arcano — Tomo IV: Nuclearis y Nocleo",
				"voice": "spectral",
				"text": "«Mientras la orden de Nuclearis vela por la armonía del Núcleo, los seguidores de Nocleo buscan resquebrajar su equilibrio. Quien camine por estas tierras deberá elegir con sabiduría.»",
			},
		],
	]
	var selected: Array = chapters[_library_entry_idx % chapters.size()]
	_library_entry_idx = (_library_entry_idx + 1) % chapters.size()
	_start_custom_dialogue(selected, "library_lore_%d" % _library_entry_idx)


func _show_guild_notice_entry() -> void:
	var notices: Array[Array] = [
		[
			{
				"speaker": "Tablón del Gremio — Aviso #1",
				"voice": "npc",
				"text": "«SE BUSCAN EXPLORADORES: Sintoniza los cuatro obeliscos de teletransporte de Isla A1 (El Núcleo, Noroeste, Este y Sur) para restablecer la red de enlace.»",
			},
		],
		[
			{
				"speaker": "Tablón del Gremio — Aviso #2",
				"voice": "npc",
				"text": "«RUTAS MARÍTIMAS CERRADAS: Los puertos de Isla A1 permanecen en pausa hasta que remitan las fluctuaciones de maná hacia las islas exteriores.»",
			},
		],
		[
			{
				"speaker": "Tablón del Gremio — Aviso #3",
				"voice": "npc",
				"text": "«PRECAUCIÓN EN LOS PASOS DE MONTAÑA: Varios mensajeros han reportado individuos encapuchados de Nocleo merodeando cerca de la Cordillera Oriental.»",
			},
		],
	]
	var selected: Array = notices[_guild_notice_idx % notices.size()]
	_guild_notice_idx = (_guild_notice_idx + 1) % notices.size()
	_start_custom_dialogue(selected, "guild_notice_%d" % _guild_notice_idx)


# ==============================================================================
# CENTRAL TELEPORT FALLBACK MODAL (USED ONLY IF IslaA1Map IS NOT PRESENT)
# ==============================================================================
func _on_central_fast_travel_requested(_tp_id: String) -> void:
	if map_ui != null and is_instance_valid(map_ui):
		# TeleportObelisk already opens IslaA1Map automatically!
		return
	_open_fallback_teleport_modal()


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
	bg.color = Color(0.02, 0.04, 0.09, 0.72)
	_fallback_tp_layer.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fallback_tp_layer.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560.0, 360.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.17, 0.96)
	style.border_color = Color(0.28, 0.90, 1.0, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "✦ TELETRANSPORTE CENTRAL (EL NÚCLEO) ✦"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
	vbox.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Viaja a un obelisco sintonizado de Isla A1 o guarda tu aventura."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vbox.add_child(sub)

	var dests: Array[Dictionary] = [
		{"id": "tp_noroeste", "label": "Teletransporte Noroeste (Puerto NO)"},
		{"id": "tp_este", "label": "Teletransporte Este (Puerto Este)"},
		{"id": "tp_sur", "label": "Teletransporte Sur (Puerto Sur)"},
	]
	for d in dests:
		var did: String = str(d["id"])
		var unlocked: bool = GameState.is_teleport_unlocked(did)
		var btn: Button = Button.new()
		btn.text = str(d["label"]) if unlocked else ("%s — [Sin descubrir]" % str(d["label"]))
		btn.disabled = not unlocked or not ResourceLoader.exists(OVERWORLD_SCENE_PATH)
		btn.custom_minimum_size = Vector2(0.0, 42.0)
		btn.pressed.connect(func() -> void:
			_close_fallback_teleport_modal()
			SceneManager.change_scene_3d(
				OVERWORLD_SCENE_PATH,
				did,
				Vector3.ZERO,
				false,
				SceneManager.TransitionStyle.TELEPORT_CYAN,
				"down"
			)
		)
		vbox.add_child(btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Guardar partida en el Núcleo"
	save_btn.custom_minimum_size = Vector2(0.0, 44.0)
	save_btn.pressed.connect(func() -> void:
		_save_game_via_manager("tp_central")
		AudioManager.play_objective_complete()
		sub.text = "✦ Partida guardada correctamente en el Núcleo. ✦"
		sub.add_theme_color_override("font_color", Color(0.48, 1.0, 0.78))
	)
	vbox.add_child(save_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Cerrar"
	close_btn.custom_minimum_size = Vector2(0.0, 40.0)
	close_btn.pressed.connect(_close_fallback_teleport_modal)
	vbox.add_child(close_btn)


func _close_fallback_teleport_modal() -> void:
	if _fallback_tp_layer != null and is_instance_valid(_fallback_tp_layer):
		_fallback_tp_layer.queue_free()
		_fallback_tp_layer = null
	_set_player_controls_locked(false)


# ==============================================================================
# HUD OVERLAY, ZONE BANNER & OPTIONS MENU
# ==============================================================================
func _build_city_hud_overlay() -> void:
	var hud_layer: CanvasLayer = CanvasLayer.new()
	hud_layer.name = "CiudadCentralHudOverlay"
	hud_layer.layer = 32
	add_child(hud_layer)

	# Bottom-right crisp controls bar
	var hint_bg: PanelContainer = PanelContainer.new()
	hint_bg.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint_bg.offset_left = -640.0
	hint_bg.offset_right = -24.0
	hint_bg.offset_top = -54.0
	hint_bg.offset_bottom = -18.0
	hint_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hstyle: StyleBoxFlat = StyleBoxFlat.new()
	hstyle.bg_color = Color(0.04, 0.06, 0.12, 0.72)
	hstyle.border_color = Color(0.32, 0.76, 0.92, 0.45)
	hstyle.set_border_width_all(1)
	hstyle.set_corner_radius_all(5)
	hstyle.content_margin_left = 14.0
	hstyle.content_margin_right = 14.0
	hstyle.content_margin_top = 6.0
	hstyle.content_margin_bottom = 6.0
	hint_bg.add_theme_stylebox_override("panel", hstyle)
	hud_layer.add_child(hint_bg)

	_controls_hint_label = Label.new()
	_controls_hint_label.text = "[WASD] Mover  ·  [Shift] Correr  ·  [E] Interactuar  ·  [M] Mapa  ·  [J] Arma  ·  [Esc] Opciones"
	_controls_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_controls_hint_label.add_theme_font_size_override("font_size", 14)
	_controls_hint_label.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98, 0.92))
	hint_bg.add_child(_controls_hint_label)


func _show_zone_banner(title_text: String, subtitle_text: String) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ZoneBannerLayer"
	layer.layer = 40
	add_child(layer)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 34.0
	center.offset_bottom = 132.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460.0, 82.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.15, 0.86)
	style.border_color = Color(0.32, 0.88, 1.0, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var t_lbl: Label = Label.new()
	t_lbl.text = "✦  %s  ✦" % title_text
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", 24)
	t_lbl.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0))
	vb.add_child(t_lbl)

	var s_lbl: Label = Label.new()
	s_lbl.text = subtitle_text
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_size_override("font_size", 15)
	s_lbl.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98))
	vb.add_child(s_lbl)

	_zone_banner_panel = panel
	var tw: Tween = create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.45)
	tw.tween_interval(2.8)
	tw.tween_property(panel, "modulate:a", 0.0, 0.65)
	tw.tween_callback(layer.queue_free)


func _toggle_options_menu() -> void:
	if options_menu != null and is_instance_valid(options_menu):
		if options_menu.has_method("close"):
			options_menu.call("close", true)
		else:
			_cleanup_options_menu()
		return
	if not ResourceLoader.exists(OPTIONS_MENU_SCENE_PATH):
		return
	var res: Resource = ResourceLoader.load(OPTIONS_MENU_SCENE_PATH)
	if not (res is PackedScene):
		return
	_options_layer = CanvasLayer.new()
	_options_layer.name = "OptionsMenuLayer"
	_options_layer.layer = 68
	add_child(_options_layer)
	options_menu = (res as PackedScene).instantiate()
	_options_layer.add_child(options_menu)
	_set_player_controls_locked(true)
	if options_menu.has_signal("closed"):
		options_menu.connect("closed", Callable(self, "_cleanup_options_menu"))
	if options_menu.has_method("open"):
		options_menu.call("open")


func _cleanup_options_menu() -> void:
	if options_menu != null and is_instance_valid(options_menu):
		options_menu.queue_free()
	options_menu = null
	if _options_layer != null and is_instance_valid(_options_layer):
		_options_layer.queue_free()
	_options_layer = null
	_set_player_controls_locked(false)


# ==============================================================================
# HELPERS
# ==============================================================================
func _set_player_controls_locked(locked: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set("controls_locked", locked)


func _save_game_via_manager(location_tag: String) -> void:
	var save_mgr: Node = get_node_or_null("/root/SaveManager")
	var meta: Dictionary = {
		"scene_path": CIUDAD_CENTRAL_SCENE_PATH,
		"spawn_id": GameState.last_spawn_id,
		"location_tag": location_tag,
		"is_3d": true,
	}
	if player != null and is_instance_valid(player):
		meta["player_pos_3d"] = player.global_position
	if save_mgr != null and save_mgr.has_method("save_game"):
		save_mgr.call("save_game", meta)
	else:
		GameState.save_game()


func _play_story_dialogue(dialogue_id: String, fallback_lines: Array) -> void:
	var entries_var: Variant = DialogueManager.get("_entries")
	if entries_var is Dictionary and (entries_var as Dictionary).has(dialogue_id):
		DialogueManager.start_dialogue(dialogue_id)
	else:
		_start_custom_dialogue(fallback_lines, dialogue_id)


func _start_custom_dialogue(lines: Array, dialogue_id: String) -> void:
	DialogueManager.start_custom_lines(lines, dialogue_id)
