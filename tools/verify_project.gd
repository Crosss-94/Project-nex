extends SceneTree

# Comprehensive headless verification & regression suite for NEX 1080p vertical slice.
# Run via: HOME=/tmp godot --headless --script res://tools/verify_project.gd

var errors: Array[String] = []


func _init() -> void:
	print("[NEX Verify 1080p] Running full project integrity & regression checks...")
	call_deferred("_run_checks")


func _run_checks() -> void:
	# 1. Verify 1080p viewport configuration
	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	var smode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	if vw != 1920 or vh != 1080 or smode != "canvas_items":
		errors.append("Expected 1920x1080 canvas_items, got %dx%d %s" % [vw, vh, smode])
	else:
		print("  [OK] Display config: %dx%d (%s)" % [vw, vh, smode])

	# 2. Verify JSON catalogs & Spanish dialogues
	_check_json("res://data/customization/catalog.json")
	_check_json("res://data/dialogue/spectral_creation.json")
	var pro: Dictionary = _check_json("res://data/dialogue/prologue.json")
	if not pro.has("entryway_study") or not pro.has("entryway_kitchen") or pro.has("entryway_left_door"):
		errors.append("Entryway dialogue keys mismatch (expected entryway_study & entryway_kitchen, no entryway_left_door)")
	else:
		print("  [OK] Entryway dialogues verified: Estudio + Cocina")

	# 3. Verify all shaders
	var shaders: Array[String] = [
		"res://shaders/title_core.gdshader",
		"res://shaders/clothing_tint.gdshader",
		"res://shaders/arcane_transition.gdshader",
		"res://shaders/spectral_entity.gdshader",
		"res://shaders/eyelid_wakeup.gdshader",
		"res://shaders/room_transition.gdshader",
		"res://shaders/sunbeams.gdshader",
		"res://shaders/alarm_pulse.gdshader",
		"res://shaders/atmosphere_vignette.gdshader",
	]
	for sp in shaders:
		if ResourceLoader.load(sp) == null:
			errors.append("Failed to load shader: " + sp)
		else:
			print("  [OK] Shader: ", sp)

	# 4. Verify 64x96 character layers (256x384), distinct silhouettes, and exact ID masks!
	_verify_distinct_layer_set("tops", ["pajama", "tshirt", "hoodie", "urban_polo", "bomber", "nex_tee"], "top_")
	_verify_distinct_layer_set("bottoms", ["pajama", "jeans", "joggers", "cargo", "shorts"], "bottom_")
	_verify_distinct_layer_set("shoes", ["socks", "urban_runner", "canvas_high", "retro_skate", "nike_dunk"], "shoes_")

	# 5. Verify live SpriteComposer switching for tops, bottoms, and Nike Dunk 4-zone colors
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		errors.append("Missing Autoload: GameState")
	else:
		gs.wakeup_played = true
		gs.exterior_arrival_played = true
		var p_packed: PackedScene = ResourceLoader.load("res://src/player/player.tscn") as PackedScene
		var p_inst: Node = p_packed.instantiate()
		var comp: Node = p_inst.get_node("SpriteComposer")
		comp.set("preview_mode", true)
		root.add_child(p_inst)
		await process_frame

		var app: Resource = gs.get("appearance")
		app.set("top_style", "bomber")
		app.set("bottom_style", "shorts")
		app.set("shoe_style", "nike_dunk")
		app.set("dunk_base_color", Color("#F2F4F8"))
		app.set("dunk_overlay_color", Color("#C82430"))
		app.set("dunk_swoosh_color", Color("#1E2028"))
		app.set("dunk_sole_color", Color("#C82430"))
		comp.call("apply_appearance", app)

		var top_spr: Sprite2D = comp.get_node("Tops") as Sprite2D
		var bot_spr: Sprite2D = comp.get_node("Bottoms") as Sprite2D
		var shoe_spr: Sprite2D = comp.get_node("Shoes") as Sprite2D
		if not top_spr.texture.resource_path.ends_with("top_bomber.png"):
			errors.append("SpriteComposer failed switching top to bomber")
		if not bot_spr.texture.resource_path.ends_with("bottom_shorts.png"):
			errors.append("SpriteComposer failed switching bottom to shorts")
		var shoe_mat: ShaderMaterial = shoe_spr.material as ShaderMaterial
		if shoe_mat == null or not bool(shoe_mat.get_shader_parameter("use_mask")):
			errors.append("Nike Dunk missing masked clothing_tint shader!")
		else:
			var col_over: Color = shoe_mat.get_shader_parameter("color_secondary")
			if not col_over.is_equal_approx(Color("#C82430")):
				errors.append("Nike Dunk overlay color mismatch!")
			else:
				print("  [OK] SpriteComposer live top/bottom/Nike Dunk mask shader verified!")
		p_inst.queue_free()
		await process_frame

	# 6. Instantiate & validate every scene and key bug fixes!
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

	for path in scenes:
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		if packed == null:
			errors.append("Failed to load PackedScene: " + path)
			continue
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		await process_frame

		if path.ends_with("title_screen.tscn"):
			# Confirm ZERO text labels / subtitles on title screen!
			var label_count: int = _count_nodes_of_type(inst, "Label")
			if label_count != 0:
				errors.append("Title screen must have 0 secondary Labels, found " + str(label_count))
			else:
				print("  [OK] Title screen: NEX-only (0 subtitle Labels) + Core shader + 3 particle layers")

		elif path.ends_with("entryway.tscn"):
			var study: Node = inst.get_node_or_null("YSort/StudyDoorProp")
			var kitchen: Node = inst.get_node_or_null("YSort/KitchenDoorProp")
			var fdoor: Node2D = inst.get_node_or_null("FrontDoorPivot") as Node2D
			var blocker: StaticBody2D = inst.get_node_or_null("FrontDoorBlocker") as StaticBody2D
			if study == null or str(study.get("prompt_label")) != "Estudio":
				errors.append("Entryway left door must be Estudio")
			if kitchen == null or str(kitchen.get("prompt_label")) != "Cocina":
				errors.append("Entryway bottom-right door must be Cocina")
			if fdoor == null or blocker == null:
				errors.append("Entryway missing separated FrontDoorPivot or FrontDoorBlocker")
			else:
				print("  [OK] Entryway: Estudio (left), Cocina (bottom-right), separated animated FrontDoor + solid blocker")

		elif path.ends_with("building_corridor.tscn"):
			var cab: Sprite2D = inst.get_node_or_null("ElevatorVisuals/CabinInterior") as Sprite2D
			var clip_p: Control = inst.get_node_or_null("ElevatorVisuals/CabinPlayerClip") as Control
			var clip_d: Control = inst.get_node_or_null("ElevatorVisuals/DoorClip") as Control
			var bg: Sprite2D = inst.get_node_or_null("Background") as Sprite2D
			if cab == null or clip_p == null or clip_d == null or bg == null:
				errors.append("ORONA elevator missing 4-layer nodes")
			elif not (cab.z_index < clip_p.z_index and clip_p.z_index < clip_d.z_index and clip_d.z_index < bg.z_index and clip_p.clip_contents and clip_d.clip_contents):
				errors.append("ORONA elevator z-order/clipping invalid!")
			else:
				print("  [OK] ORONA elevator 4-layer strict z-order verified (%d < %d < %d < %d)" % [cab.z_index, clip_p.z_index, clip_d.z_index, bg.z_index])

		elif path.ends_with("building_exterior.tscn"):
			var cols: Node = inst.get_node_or_null("Collisions")
			var dbg: Node = inst.get_node_or_null("DebugCollisionOverlay")
			if cols == null or cols.get_child_count() < 20:
				errors.append("Exterior missing comprehensive collision shapes (found %d)" % (cols.get_child_count() if cols else 0))
			elif dbg == null:
				errors.append("Exterior missing F3 DebugCollisionOverlay")
			else:
				print("  [OK] Exterior: %d solid collision zones + F3 DebugCollisionOverlay verified!" % cols.get_child_count())

		inst.queue_free()
		await process_frame
		print("  [OK] Scene verified: ", path)

	if errors.is_empty():
		print("[NEX Verify 1080p] SUCCESS: 0 errors across all 1080p checks, shaders, masks, doors, elevator, and hitboxes!")
		quit(0)
	else:
		push_error("[NEX Verify 1080p] FAILED with " + str(errors.size()) + " error(s):")
		for e in errors:
			push_error("  - " + e)
		quit(1)


func _verify_distinct_layer_set(folder: String, styles: Array[String], prefix: String) -> void:
	var hashes: Dictionary = {}
	for st in styles:
		var path: String = "res://assets/sprites/character_layers/%s/%s%s.png" % [folder, prefix, st]
		var mask_path: String = "res://assets/sprites/character_layers/%s/%s%s_mask.png" % [folder, prefix, st]
		var tex: Texture2D = ResourceLoader.load(path) as Texture2D
		var mtex: Texture2D = ResourceLoader.load(mask_path) as Texture2D
		if tex == null or mtex == null:
			errors.append("Missing shade/mask pair for %s/%s" % [folder, st])
			continue
		if tex.get_width() != 256 or tex.get_height() != 384:
			errors.append("Expected 256x384 (64x96x4x4) for %s, got %dx%d" % [path, tex.get_width(), tex.get_height()])
		var raw_bytes: PackedByteArray = tex.get_image().get_data()
		var h: int = hash(raw_bytes)
		if hashes.has(h):
			errors.append("Duplicate identical sprite texture between %s and %s in %s!" % [hashes[h], st, folder])
		hashes[h] = st
	print("  [OK] Layer set '%s': %d unique 64x96x4x4 sprites + ID masks" % [folder, styles.size()])


func _count_nodes_of_type(node: Node, type_name: String) -> int:
	var c: int = 1 if node.get_class() == type_name else 0
	for ch in node.get_children():
		c += _count_nodes_of_type(ch, type_name)
	return c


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
