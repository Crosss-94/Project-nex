extends Node

# Centralized quest & objective progression autoload for NEX.
# Loads structured Spanish objective definitions from res://data/quests/objectives.json,
# stays synced with GameState.state_changed, and powers ObjectiveCard HUD.

signal objective_changed(data: Dictionary)

const OBJECTIVES_PATH: String = "res://data/quests/objectives.json"

var _catalog: Dictionary = {}
var _completed_steps: Dictionary = {}
var _objective_steps: Dictionary = {}
var _current_objective: Dictionary = {}
var _connected_game_state: Node = null


func _ready() -> void:
	_load_objectives_catalog()
	_connect_to_game_state()
	sync_from_game_state()


func _load_objectives_catalog() -> void:
	if not FileAccess.file_exists(OBJECTIVES_PATH):
		push_error("[ObjectiveManager] Missing objectives JSON: " + OBJECTIVES_PATH)
		_catalog = {}
		return
	var raw: String = FileAccess.get_file_as_string(OBJECTIVES_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var root: Dictionary = parsed
		var objs: Variant = root.get("objectives", {})
		if objs is Dictionary:
			_catalog = objs
			return
	push_error("[ObjectiveManager] Invalid objectives JSON format: " + OBJECTIVES_PATH)
	_catalog = {}


func _get_game_state() -> Node:
	if _connected_game_state != null and is_instance_valid(_connected_game_state):
		return _connected_game_state
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		_connected_game_state = gs
	return gs


func _connect_to_game_state() -> void:
	var gs: Node = _get_game_state()
	if gs == null:
		return
	if gs.has_signal("state_changed"):
		var cb: Callable = Callable(self, "_on_game_state_changed")
		if not gs.is_connected("state_changed", cb):
			gs.connect("state_changed", cb)


func _on_game_state_changed() -> void:
	sync_from_game_state()


func get_active_objective() -> Dictionary:
	if _current_objective.is_empty():
		sync_from_game_state()
	return _current_objective.duplicate(true)


func sync_from_game_state() -> void:
	if _catalog.is_empty():
		_load_objectives_catalog()
	var computed: Dictionary = _compute_active_objective()
	if not _objectives_equal(computed, _current_objective):
		_current_objective = computed
		objective_changed.emit(_current_objective.duplicate(true))


func advance_subtask(objective_id: String, step_key: String) -> void:
	var trimmed_key: String = step_key.strip_edges()
	if trimmed_key.is_empty():
		return
	var canonical_key: String = _resolve_canonical_step_key(objective_id, trimmed_key)
	var already_done: bool = bool(_completed_steps.get(canonical_key, false))

	_completed_steps[trimmed_key] = true
	_completed_steps[canonical_key] = true

	if not objective_id.is_empty():
		var bucket: Array = _objective_steps.get(objective_id, [])
		if not bucket.has(canonical_key):
			bucket.append(canonical_key)
			_objective_steps[objective_id] = bucket

	if not already_done:
		sync_from_game_state()


func is_step_done(step_key: String) -> bool:
	var trimmed_key: String = step_key.strip_edges()
	if trimmed_key.is_empty():
		return false
	if bool(_completed_steps.get(trimmed_key, false)):
		return true
	# Also check aliases across all catalog objectives
	for obj_id in _catalog.keys():
		var canonical: String = _resolve_canonical_step_key(str(obj_id), trimmed_key)
		if canonical != trimmed_key and bool(_completed_steps.get(canonical, false)):
			return true
	return false


func serialize() -> Dictionary:
	return {
		"version": 1,
		"completed_steps": _completed_steps.duplicate(true),
		"objective_steps": _objective_steps.duplicate(true),
		"active_objective_id": str(_current_objective.get("id", "")),
	}


func deserialize(data: Dictionary) -> void:
	_completed_steps.clear()
	_objective_steps.clear()
	if data is Dictionary:
		var raw_steps: Variant = data.get("completed_steps", {})
		if raw_steps is Dictionary:
			for k in (raw_steps as Dictionary).keys():
				if bool((raw_steps as Dictionary)[k]):
					_completed_steps[str(k)] = true
		var raw_obj_steps: Variant = data.get("objective_steps", {})
		if raw_obj_steps is Dictionary:
			for obj_k in (raw_obj_steps as Dictionary).keys():
				var arr_v: Variant = (raw_obj_steps as Dictionary)[obj_k]
				if arr_v is Array:
					var cleaned: Array[String] = []
					for item in arr_v:
						var s: String = str(item)
						if not s.is_empty() and not cleaned.has(s):
							cleaned.append(s)
					_objective_steps[str(obj_k)] = cleaned
	_current_objective = {}
	sync_from_game_state()


func reset() -> void:
	_completed_steps.clear()
	_objective_steps.clear()
	_current_objective = {}
	sync_from_game_state()


# ==============================================================================
# INTERNAL PROGRESSION RESOLVER
# ==============================================================================
func _compute_active_objective() -> Dictionary:
	var gs: Node = _get_game_state()
	if gs == null:
		return _make_result(
			"morning_routine",
			"RUTINA DE LA MAÑANA",
			"Apaga el despertador en el escritorio",
			0,
			3,
			false
		)

	var scene_path: String = str(gs.get("current_scene_path"))
	if scene_path.is_empty() and get_tree() != null and get_tree().current_scene != null:
		scene_path = str(get_tree().current_scene.scene_file_path)

	var absorption_done: bool = bool(gs.get("absorption_cutscene_done"))
	var is_in_a1: bool = bool(gs.get("is_in_isla_a1"))
	var in_isla_a1: bool = (
		is_in_a1
		or absorption_done
		or scene_path.contains("world_a1")
		or scene_path.contains("isla_a1")
		or scene_path.contains("ciudad_central")
	)
	if in_isla_a1:
		return _build_isla_a1_objective()

	var returning_home: bool = bool(gs.get("returning_home_with_nex"))
	var class_finished: bool = bool(gs.get("class_finished"))
	var has_nex_game: bool = bool(gs.get("has_nex_game"))
	var nex_paid: bool = bool(gs.get("nex_paid"))

	if returning_home or class_finished or _is_nex_launch_scene(scene_path):
		return _build_nex_launch_objective(scene_path, returning_home, has_nex_game, nex_paid)

	var alarm_silenced: bool = bool(gs.get("alarm_silenced"))
	var is_dressed: bool = bool(gs.get("is_dressed"))
	var has_shoes: bool = bool(gs.get("has_shoes"))
	var has_backpack: bool = bool(gs.get("has_backpack"))

	var morning_prep_done: bool = alarm_silenced and is_dressed and has_shoes and has_backpack
	var in_home: bool = _is_home_scene(scene_path)

	if not morning_prep_done or in_home:
		return _build_morning_routine_objective(
			scene_path,
			alarm_silenced,
			is_dressed,
			has_shoes,
			has_backpack
		)

	return _build_route_to_school_objective(scene_path)


func _build_morning_routine_objective(
	scene_path: String,
	alarm_silenced: bool,
	is_dressed: bool,
	has_shoes: bool,
	has_backpack: bool
) -> Dictionary:
	var cfg: Dictionary = _get_obj_cfg("morning_routine")
	var title: String = str(cfg.get("title", "RUTINA DE LA MAÑANA"))
	var total: int = int(cfg.get("total", 3))
	var tasks: Dictionary = cfg.get("tasks", {})

	if not alarm_silenced:
		return _make_result(
			"morning_routine",
			title,
			str(tasks.get("alarm", "Apaga el despertador en el escritorio")),
			0,
			total,
			false
		)

	if not is_dressed:
		return _make_result(
			"morning_routine",
			title,
			str(tasks.get("dress", "Vístete en el armario blanco")),
			1,
			total,
			false
		)

	if not has_shoes or not has_backpack:
		var step_text: String = str(tasks.get("go_entryway", "Baja al recibidor a por las zapatillas y la mochila"))
		if scene_path.ends_with("entryway.tscn"):
			if not has_shoes and not has_backpack:
				step_text = str(tasks.get("entryway_both", "Ponte las zapatillas y coge tu mochila de {course}"))
			elif not has_shoes:
				step_text = str(tasks.get("entryway_shoes", "Ponte tus zapatillas junto al salón"))
			else:
				step_text = str(tasks.get("entryway_backpack", "Coge tu mochila de {course} en el recibidor"))
		return _make_result("morning_routine", title, step_text, 2, total, false)

	return _make_result(
		"morning_routine",
		title,
		str(tasks.get("leave_home", "Sal por la puerta principal de casa")),
		total,
		total,
		true
	)


func _build_route_to_school_objective(scene_path: String) -> Dictionary:
	var cfg: Dictionary = _get_obj_cfg("route_to_school")
	var title: String = str(cfg.get("title", "CAMINO AL INSTITUTO"))
	var scene_tasks: Dictionary = cfg.get("scene_tasks", {})
	var scene_key: String = _extract_scene_stem(scene_path)
	var task_text: String = str(
		scene_tasks.get(scene_key, scene_tasks.get("default", "Sigue el camino hasta el instituto"))
	)
	return _make_result("route_to_school", title, task_text, 0, 0, false)


func _build_nex_launch_objective(
	scene_path: String,
	returning_home: bool,
	has_nex_game: bool,
	nex_paid: bool
) -> Dictionary:
	var cfg: Dictionary = _get_obj_cfg("nex_launch")
	var title: String = str(cfg.get("title", "EL LANZAMIENTO DE NEX"))
	var tasks: Dictionary = cfg.get("tasks", {})
	var store_total: int = int(cfg.get("store_total", 2))

	if returning_home:
		return _make_result(
			"nex_launch",
			title,
			str(tasks.get("return_home", "Ve a tu habitación e inserta NEX en el PC")),
			0,
			0,
			false
		)

	if scene_path.ends_with("game_store_interior.tscn"):
		if nex_paid:
			return _make_result(
				"nex_launch",
				title,
				str(tasks.get("store_exit", "Sal de la tienda para volver a casa")),
				store_total,
				store_total,
				true
			)
		if has_nex_game:
			return _make_result(
				"nex_launch",
				title,
				str(tasks.get("store_pay_nex", "Paga NEX en caja (30 €)")),
				1,
				store_total,
				false
			)
		return _make_result(
			"nex_launch",
			title,
			str(tasks.get("store_find_nex", "Encuentra NEX en el expositor amarillo")),
			0,
			store_total,
			false
		)

	if scene_path.ends_with("alley_game_store_plaza.tscn"):
		return _make_result(
			"nex_launch",
			title,
			str(tasks.get("alley_game_store_plaza", "Entra en la tienda de videojuegos")),
			0,
			0,
			false
		)

	if scene_path.ends_with("alley_corridor.tscn"):
		return _make_result(
			"nex_launch",
			title,
			str(tasks.get("alley_corridor", "Avanza por el callejón hacia el este")),
			0,
			0,
			false
		)

	return _make_result(
		"nex_launch",
		title,
		str(tasks.get("to_alley", "Ve al callejón junto a CaixaBank hacia la tienda de videojuegos")),
		0,
		0,
		false
	)


func _build_isla_a1_objective() -> Dictionary:
	var cfg: Dictionary = _get_obj_cfg("isla_a1_core")
	var title: String = str(cfg.get("title", "RUMBO AL NÚCLEO (ISLA A1)"))
	var steps_raw: Variant = cfg.get("steps", [])
	var steps: Array = steps_raw if steps_raw is Array else []
	var total: int = int(cfg.get("total", maxi(steps.size(), 3)))

	var done_count: int = 0
	var next_task: String = ""
	var canonical_keys: Array[String] = []
	var gs: Node = _get_game_state()
	var unlocked_tps: Array = []
	if gs != null:
		var raw_tps: Variant = gs.get("unlocked_teleports")
		if raw_tps is Array:
			unlocked_tps = raw_tps as Array

	for item in steps:
		if not (item is Dictionary):
			continue
		var step_dict: Dictionary = item
		var key: String = str(step_dict.get("key", ""))
		canonical_keys.append(key)
		var step_done: bool = is_step_done(key)
		if not step_done and not unlocked_tps.is_empty():
			if key == "visit_core_tower" and unlocked_tps.has("tp_central"):
				step_done = true
			elif key == "explore_isla_a1" and (
				unlocked_tps.has("tp_noroeste")
				or unlocked_tps.has("tp_este")
				or unlocked_tps.has("tp_sur")
			):
				step_done = true
		if step_done:
			done_count += 1
		elif next_task.is_empty():
			next_task = str(step_dict.get("task", ""))

	# Also count any extra custom step keys recorded under "isla_a1_core"
	var extra_bucket: Variant = _objective_steps.get("isla_a1_core", [])
	if extra_bucket is Array:
		for k in (extra_bucket as Array):
			var ks: String = str(k)
			if not canonical_keys.has(ks):
				done_count += 1

	done_count = clampi(done_count, 0, total)
	var completed: bool = done_count >= total
	if completed:
		next_task = str(cfg.get("completed_task", "Explora libremente los puertos y cordilleras de Isla A1"))
	elif next_task.is_empty():
		next_task = "Explorar la Ciudad Central y descubrir el Núcleo"

	return _make_result("isla_a1_core", title, next_task, done_count, total, completed)


func _make_result(
	obj_id: String,
	title: String,
	task: String,
	current: int,
	total: int,
	completed: bool
) -> Dictionary:
	return {
		"id": obj_id,
		"title": _format_text(title).to_upper(),
		"task": _format_text(task),
		"current": current,
		"total": total,
		"completed": completed,
	}


func _format_text(raw: String) -> String:
	if not raw.contains("{"):
		return raw
	var gs: Node = _get_game_state()
	var player_name: String = "Marcos"
	var course_label: String = "tu curso"
	var summer_note: String = "cuando acabe el curso"
	var shoe_label: String = "zapatillas"

	if gs != null:
		var pn: Variant = gs.get("player_name")
		if pn is String and not (pn as String).is_empty():
			player_name = pn as String
		if gs.has_method("get_course_label"):
			course_label = str(gs.call("get_course_label"))
		if gs.has_method("get_summer_note"):
			summer_note = str(gs.call("get_summer_note"))
		if gs.has_method("get_character_data"):
			var cdata: Variant = gs.call("get_character_data")
			if cdata is Dictionary:
				shoe_label = str((cdata as Dictionary).get("shoe_name", "zapatillas"))

	var out: String = raw.replace("{player_name}", player_name)
	out = out.replace("{course}", course_label)
	out = out.replace("{summer_note}", summer_note)
	out = out.replace("{shoe_name}", shoe_label)
	return out


func _get_obj_cfg(obj_id: String) -> Dictionary:
	var entry: Variant = _catalog.get(obj_id, {})
	if entry is Dictionary:
		return entry as Dictionary
	return {}


func _resolve_canonical_step_key(objective_id: String, step_key: String) -> String:
	var cfg: Dictionary = _get_obj_cfg(objective_id)
	var steps_raw: Variant = cfg.get("steps", [])
	if steps_raw is Array:
		for item in (steps_raw as Array):
			if not (item is Dictionary):
				continue
			var step_dict: Dictionary = item
			var canonical: String = str(step_dict.get("key", ""))
			if step_key == canonical:
				return canonical
			var aliases_raw: Variant = step_dict.get("aliases", [])
			if aliases_raw is Array and (aliases_raw as Array).has(step_key):
				return canonical
	return step_key


func _is_home_scene(scene_path: String) -> bool:
	return (
		scene_path.contains("bedroom")
		or scene_path.ends_with("hallway.tscn")
		or scene_path.ends_with("entryway.tscn")
	)


func _is_nex_launch_scene(scene_path: String) -> bool:
	return (
		scene_path.ends_with("game_store_interior.tscn")
		or scene_path.ends_with("alley_game_store_plaza.tscn")
		or scene_path.ends_with("alley_corridor.tscn")
	)


func _extract_scene_stem(scene_path: String) -> String:
	if scene_path.is_empty():
		return ""
	return scene_path.get_file().get_basename()


func _objectives_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return (
		str(a.get("id", "")) == str(b.get("id", ""))
		and str(a.get("title", "")) == str(b.get("title", ""))
		and str(a.get("task", "")) == str(b.get("task", ""))
		and int(a.get("current", 0)) == int(b.get("current", 0))
		and int(a.get("total", 0)) == int(b.get("total", 0))
		and bool(a.get("completed", false)) == bool(b.get("completed", false))
	)
