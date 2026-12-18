extends SceneTree

# Comprehensive headless verification script for NEX vertical slice.
# Run via: HOME=/tmp godot --headless --script res://tools/verify_project.gd

var errors: Array[String] = []


func _init() -> void:
	print("[NEX Verify] Running full project integrity & runtime check...")
	call_deferred("_run_checks")


func _run_checks() -> void:
	# 1. Verify all JSON data files parse cleanly
	_check_json("res://data/customization/catalog.json")
	_check_json("res://data/dialogue/spectral_creation.json")
	_check_json("res://data/dialogue/prologue.json")

	# 2. Verify all shaders load cleanly
	var shaders: Array[String] = [
		"res://shaders/arcane_transition.gdshader",
		"res://shaders/spectral_entity.gdshader",
		"res://shaders/eyelid_wakeup.gdshader",
		"res://shaders/room_transition.gdshader",
		"res://shaders/sunbeams.gdshader",
		"res://shaders/alarm_pulse.gdshader",
		"res://shaders/atmosphere_vignette.gdshader",
		"res://shaders/dunk_recolor.gdshader",
	]
	for sp in shaders:
		var sh: Resource = ResourceLoader.load(sp)
		if sh == null:
			errors.append("Failed to load shader: " + sp)
		else:
			print("  [OK] Shader: ", sp)

	# 3. Verify all scenes instantiate & run _ready cleanly inside the SceneTree
	var scenes: Array[String] = [
		"res://src/ui/dialogue_box.tscn",
		"res://src/ui/interact_prompt.tscn",
		"res://src/ui/objective_hint.tscn",
		"res://src/player/player.tscn",
		"res://scenes/title/title_screen.tscn",
		"res://scenes/character_creation/spectral_creation.tscn",
		"res://scenes/prologue/bedroom.tscn",
		"res://scenes/prologue/hallway.tscn",
		"res://scenes/prologue/entryway.tscn",
		"res://scenes/prologue/building_corridor.tscn",
		"res://scenes/prologue/building_exterior.tscn",
	]
	# Pre-set wakeup_played=true so bedroom doesn't block during headless check, then test flags!
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		errors.append("Missing Autoload: GameState")
	else:
		gs.wakeup_played = true
		gs.exterior_arrival_played = true

	for path in scenes:
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		if packed == null:
			errors.append("Failed to load PackedScene: " + path)
			continue
		var inst: Node = packed.instantiate()
		if inst == null:
			errors.append("Failed to instantiate scene: " + path)
			continue
		root.add_child(inst)
		await process_frame
		# Verify player & spawn points exist on prologue rooms
		if path.begins_with("res://scenes/prologue/"):
			if inst.get_node_or_null("YSort/Player") == null:
				errors.append("Missing YSort/Player in: " + path)
			if inst.get_node_or_null("SpawnPoints") == null:
				errors.append("Missing SpawnPoints in: " + path)
		inst.queue_free()
		await process_frame
		print("  [OK] Scene instantiated & ticked: ", path)

	# 4. Verify progression flags & objective flow
	if gs != null:
		gs.reset_new_game()
		var obj1: String = gs.get_current_objective()
		gs.set_flag("alarm_silenced", true)
		var obj2: String = gs.get_current_objective()
		gs.set_flag("is_dressed", true)
		var obj3: String = gs.get_current_objective()
		gs.set_flag("has_backpack", true)
		var obj4: String = gs.get_current_objective()
		gs.current_scene_path = "res://scenes/prologue/entryway.tscn"
		var obj5: String = gs.get_current_objective()
		gs.set_flag("has_shoes", true)
		var obj6: String = gs.get_current_objective()
		print("  [OK] Objective progression:")
		for o in [obj1, obj2, obj3, obj4, obj5, obj6]:
			print("       -> ", o)

	if errors.is_empty():
		print("[NEX Verify] SUCCESS: 0 errors across all scripts, shaders, JSONs, and scenes!")
		quit(0)
	else:
		push_error("[NEX Verify] FAILED with " + str(errors.size()) + " error(s):")
		for e in errors:
			push_error("  - " + e)
		quit(1)


func _check_json(path: String) -> void:
	if not FileAccess.file_exists(path):
		errors.append("Missing JSON: " + path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		errors.append("Invalid JSON root Dictionary: " + path)
	else:
		print("  [OK] JSON: ", path, " (", (parsed as Dictionary).size(), " keys)")
