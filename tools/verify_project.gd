extends SceneTree

# Comprehensive QA & regression suite for NEX (ESO/Bachillerato, 6x4 Nano Banana animations,
# atomic exterior scale, hallway depth curve, inward zero-clipping front door & Marcos 3-knock Game Over).
# Run via: HOME=/tmp godot --headless --script res://tools/verify_project.gd

var errors: Array[String] = []


func _init() -> void:
	print("[NEX Verify] Running full polish & bug-fix verification suite...")
	call_deferred("_run_checks")


func _run_checks() -> void:
	# 1. Verify native 1920x1080 display without 1280x720 debug override
	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	var w_ov: int = int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var h_ov: int = int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	var smode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	if vw != 1920 or vh != 1080 or w_ov != 0 or h_ov != 0 or smode != "canvas_items":
		errors.append("Display config mismatch: %dx%d override=%dx%d mode=%s" % [vw, vh, w_ov, h_ov, smode])
	else:
		print("  [OK] Native 1920x1080 display config (no 1280x720 override)")

	# 2. Verify dynamic course texts: Marcos = 2.º de Bachillerato, Hector = 2.º de la ESO
	var gs: Node = root.get_node_or_null("GameState")
	var dm: Node = root.get_node_or_null("DialogueManager")
	if gs == null or dm == null:
		errors.append("Missing GameState or DialogueManager autoload")
		quit(1)
		return

	var pro: Dictionary = _check_json("res://data/dialogue/prologue.json")
	_check_json("res://data/characters/characters.json")
	_check_json("res://data/dialogue/spectral_creation.json")

	gs.call("select_character", "hector")
	if str(gs.call("get_course_label")) != "2.º de la ESO":
		errors.append("Hector course must be '2.º de la ESO'")
	for key in pro.keys():
		var arr: Array = pro[key]
		for line in arr:
			var formatted: String = str(dm.call("_format_text", str(line.get("text", ""))))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector dialogue '%s' still mentions Bachillerato/Selectividad: %s" % [key, formatted])
	gs.call("select_character", "marcos")
	if str(gs.call("get_course_label")) != "2.º de Bachillerato":
		errors.append("Marcos course must be '2.º de Bachillerato'")
	print("  [OK] Dynamic academic course verified: Hector = 2.º de la ESO (0 Bachillerato leaks), Marcos = 2.º de Bachillerato")

	# 3. Verify all 3 Marcos Discord shout dialogues + knock counter reset
	for s_idx in [1, 2, 3]:
		var sk: String = "hallway_marcos_shout_" + str(s_idx)
		if not pro.has(sk):
			errors.append("Missing Marcos easter egg dialogue: " + sk)
	gs.call("reset_new_game")
	if int(gs.get("marcos_door_knocks")) != 0:
		errors.append("marcos_door_knocks did not reset to 0")
	gs.call("increment_marcos_door_knocks")
	gs.call("increment_marcos_door_knocks")
	gs.call("increment_marcos_door_knocks")
	if int(gs.get("marcos_door_knocks")) != 3:
		errors.append("marcos_door_knocks failed incrementing to 3")
	gs.call("reset_new_game")
	print("  [OK] Marcos 3-knock Discord counter & dialogues verified")

	# 4. Verify 6x4 (768x640) animated spritesheets + snug Nano Banana backpacks
	for cid in ["marcos", "hector"]:
		var base: String = "res://assets/sprites/characters/" + cid
		for sheet in ["pajamas.png", "dressed_no_shoes.png", "dressed_with_shoes.png", "backpack_overlay.png"]:
			var tex: Texture2D = ResourceLoader.load(base + "/" + sheet) as Texture2D
			if tex == null or tex.get_width() != 768 or tex.get_height() != 640:
				errors.append("Expected 768x640 (6x4) sheet for %s/%s" % [cid, sheet])
	print("  [OK] Marcos & Hector 6x4 (768x640) walk sheets & snug Nano Banana backpacks verified")

	# 5. Verify scenes & synchronous scale/door/elevator/easter-egg guarantees
	gs.set("wakeup_played", true)
	gs.set("exterior_arrival_played", true)
	gs.call("select_character", "hector")

	var scenes: Array[String] = [
		"res://scenes/title/title_screen.tscn",
		"res://scenes/character_creation/spectral_creation.tscn",
		"res://scenes/prologue/bedroom_marcos.tscn",
		"res://scenes/prologue/bedroom_hector.tscn",
		"res://scenes/prologue/hallway.tscn",
		"res://scenes/prologue/entryway.tscn",
		"res://scenes/prologue/building_corridor.tscn",
		"res://scenes/prologue/building_exterior.tscn",
		"res://scenes/ui/game_over.tscn",
	]

	for path in scenes:
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		if packed == null:
			errors.append("Failed loading PackedScene: " + path)
			continue
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		# Check synchronous scale IMMEDIATELY after _ready() (0 physics frames needed!)
		if path.ends_with("building_exterior.tscn"):
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			if not is_equal_approx(p.scale.x, 0.88):
				errors.append("Exterior initial synchronous scale bug! Expected 0.88 immediately after _ready, got %.2f" % p.scale.x)
			else:
				print("  [OK] Exterior atomic synchronous scale verified immediately in _ready (0.88, 0 giant frames!)")

		elif path.ends_with("hallway.tscn"):
			var s_far: float = float(inst.get("scale_at_far_end"))
			var s_ent: float = float(inst.get("scale_at_entryway"))
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			var bhole: Node = inst.get_node_or_null("EasterEggFX/BulletHole")
			if s_far <= s_ent or s_far < 2.2:
				errors.append("Hallway depth scale invalid: far=%.2f entryway=%.2f" % [s_far, s_ent])
			elif p.scale.x < 1.8:
				errors.append("Hallway player initial scale too small: %.2f" % p.scale.x)
			elif bhole == null:
				errors.append("Hallway missing EasterEggFX/BulletHole")
			else:
				print("  [OK] Hallway scale curve verified (far=%.2f -> entryway=%.2f, initial=%.2f) + gunshot FX ready" % [s_far, s_ent, p.scale.x])

		elif path.ends_with("entryway.tscn"):
			var mask: CanvasItem = inst.get_node_or_null("DoorwayLightMask") as CanvasItem
			var poly: Polygon2D = inst.get_node_or_null("FrontDoorNode/FrontDoorPoly") as Polygon2D
			if mask == null or mask.clip_children != CanvasItem.CLIP_CHILDREN_ONLY:
				errors.append("Entryway DoorwayLightMask missing CLIP_CHILDREN_ONLY")
			else:
				inst.call("_set_front_door_open_amount", 1.0)
				var pts: PackedVector2Array = poly.polygon
				var out_of_bounds: bool = false
				for pt in pts:
					if pt.x > 1846.0:
						out_of_bounds = true
				if out_of_bounds:
					errors.append("Entryway front door clipped past right wall/screen boundary!")
				else:
					print("  [OK] Entryway inward horizontal front door + clipped light mask verified (0 edge clipping!)")

		await process_frame
		inst.queue_free()
		await process_frame
		print("  [OK] Scene verified: ", path)

	if errors.is_empty():
		print("[NEX Verify] SUCCESS: 0 errors across all polish, animation, scale, clipping, ESO & easter egg checks!")
		quit(0)
	else:
		push_error("[NEX Verify] FAILED with " + str(errors.size()) + " error(s):")
		for e in errors:
			push_error("  - " + e)
		quit(1)


func _check_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("Missing JSON: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		errors.append("Invalid JSON root Dictionary: " + path)
		return {}
	print("  [OK] JSON: ", path, " (", (parsed as Dictionary).size(), " keys)")
	return parsed as Dictionary
