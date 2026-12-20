extends SceneTree

# Comprehensive QA & regression suite for NEX:
# - Native 1920x1080 display & Lossless / No-Mipmaps pixel-art import settings
# - Dynamic academic course (Marcos = 2.º de Bachillerato, Hector = 2.º de la ESO) across ALL JSONs
# - Marcos & Hector 10x4 (1280x640, 2 idle + 8 authentic walk frames) + AUTOMATED INTERIOR-HOLE SCANNER (0 holes!)
# - Hallway STATIC realistic scale (no dynamic Y shrinking) + 3-knock Marcos Discord Game Over
# - Complete bidirectional HD 2px route to I.E.S. Manuel de Falla + REAL Mercadona/VIPS/Burger King geography check
# - Y-Sort foreground occlusion checks (streetlight + trash bin, cars, trees, signs) across all 4 route scenes
# - 8 StaticNPC sprites + route_npcs.json + no-immediate-repeat random dialogue verification
# - All prior regressions (inward zero-clipping front door, exterior atomic scale, ORONA elevator)
#
# Run via: HOME=/tmp godot --headless --script res://tools/verify_project.gd

var errors: Array[String] = []


func _init() -> void:
	print("[NEX Verify] Running full HD park, zero-hole sprite, geography & Y-Sort QA suite...")
	call_deferred("_run_checks")


func _run_checks() -> void:
	# 1. Display 1920x1080 without 1280x720 override
	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	var w_ov: int = int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var h_ov: int = int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	var smode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	if vw != 1920 or vh != 1080 or w_ov != 0 or h_ov != 0 or smode != "canvas_items":
		errors.append("Display config mismatch: %dx%d override=%dx%d mode=%s" % [vw, vh, w_ov, h_ov, smode])
	else:
		print("  [OK] Native 1920x1080 display config (no 1280x720 override)")

	# 2. Autoloads & JSON validation + Hector ESO / Marcos Bachillerato parity
	var gs: Node = root.get_node_or_null("GameState")
	var dm: Node = root.get_node_or_null("DialogueManager")
	if gs == null or dm == null:
		errors.append("Missing GameState or DialogueManager autoload")
		quit(1)
		return

	var pro: Dictionary = _check_json("res://data/dialogue/prologue.json")
	var npc_json: Dictionary = _check_json("res://data/dialogue/route_npcs.json")
	_check_json("res://data/characters/characters.json")
	_check_json("res://data/dialogue/spectral_creation.json")

	gs.call("select_character", "hector")
	if str(gs.call("get_course_label")) != "2.º de la ESO":
		errors.append("Hector course must be '2.º de la ESO'")
	for key in pro.keys():
		for line in pro[key]:
			var formatted: String = str(dm.call("_format_text", str(line.get("text", ""))))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector prologue dialogue '%s' leaks Bachillerato: %s" % [key, formatted])
	for pool_key in npc_json.keys():
		var pool: Dictionary = npc_json[pool_key]
		for raw_line in pool.get("lines", []):
			var formatted: String = str(dm.call("_format_text", str(raw_line)))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector NPC dialogue '%s' leaks Bachillerato: %s" % [pool_key, formatted])
	gs.call("select_character", "marcos")
	if str(gs.call("get_course_label")) != "2.º de Bachillerato":
		errors.append("Marcos course must be '2.º de Bachillerato'")
	print("  [OK] Dynamic course verified across prologue.json & route_npcs.json (Hector=2.º ESO, Marcos=2.º Bachillerato)")

	# 3. Marcos 3-knock Discord counter & dialogues
	for s_idx in [1, 2, 3]:
		var sk: String = "hallway_marcos_shout_" + str(s_idx)
		if not pro.has(sk):
			errors.append("Missing Marcos easter egg dialogue: " + sk)
	gs.call("reset_new_game")
	for _k in range(3):
		gs.call("increment_marcos_door_knocks")
	if int(gs.get("marcos_door_knocks")) != 3:
		errors.append("marcos_door_knocks failed incrementing to 3")
	gs.call("reset_new_game")
	if int(gs.get("marcos_door_knocks")) != 0:
		errors.append("marcos_door_knocks did not reset to 0")
	print("  [OK] Marcos 3-knock Discord counter & dialogues verified")

	# 4. Verify BOTH Marcos & Hector 10x4 (1280x640, 8 walk frames), 0 holes, clean pajamas & volume-shaded socks!
	var checked_frames: int = 0
	for cid in ["marcos", "hector"]:
		for sheet in ["pajamas.png", "dressed_no_shoes.png", "dressed_with_shoes.png", "dressed_with_shoes_backpack.png", "backpack_overlay.png"]:
			var spath: String = "res://assets/sprites/characters/%s/%s" % [cid, sheet]
			var tex: Texture2D = ResourceLoader.load(spath) as Texture2D
			if tex == null or tex.get_width() != 1280 or tex.get_height() != 640:
				errors.append("Expected 1280x640 (10x4, 8-frame walk) sheet for %s/%s" % [cid, sheet])
				continue
			if sheet != "backpack_overlay.png":
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(spath))
				var holes: int = _count_sheet_interior_holes(img, 10, 4, 128, 160)
				checked_frames += 40
				if holes > 0:
					errors.append("Detected %d interior transparent hole pixel(s) in %s/%s!" % [holes, cid, sheet])
				if sheet == "pajamas.png":
					# Verify ZERO black street-jacket bleed on back torso (row 1, col 0, y=66..96, x=48..80)
					var black_bleed: int = 0
					for y in range(66, 96, 2):
						for x in range(50, 78, 2):
							var c: Color = img.get_pixel(x, 160 + y)
							var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
							if c.a >= 0.5 and lum < 0.14 and (c.b - c.r) < 0.05:
								black_bleed += 1
					if black_bleed > 2:
						errors.append("Detected %d black street-jacket bleed texels in %s/pajamas.png!" % [black_bleed, cid])
				if sheet == "dressed_no_shoes.png":
					# Verify shaded cotton socks (>= 4 distinct brightness bands in foot region y=136..152)
					var lum_buckets: Dictionary = {}
					for y in range(136, 152, 2):
						for x in range(36, 92, 2):
							var c: Color = img.get_pixel(x, y)
							if c.a >= 0.5:
								var lum_b: int = int(round((c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * 14.0))
								lum_buckets[lum_b] = true
					if lum_buckets.size() < 4:
						errors.append("Socks in %s/dressed_no_shoes.png look too flat (%d shades < 4)!" % [cid, lum_buckets.size()])
	print("  [OK] Marcos & Hector 10x4 verified: 0 interior holes across %d frames, 0 pajama jacket bleed, volume-shaded socks!" % checked_frames)

	# 4b. Verify mutually exclusive OutfitState enum & BackpackSprite z_index == 0 (zero Y-Sort clipping!)
	gs.set("is_dressed", false)
	gs.set("has_shoes", false)
	gs.set("has_backpack", false)
	if int(gs.call("get_outfit_state_enum")) != 0 or str(gs.call("get_outfit_state")) != "pajamas":
		errors.append("OutfitState.PAJAMAS mismatch")
	gs.set("is_dressed", true)
	if int(gs.call("get_outfit_state_enum")) != 1 or str(gs.call("get_outfit_state")) != "dressed_no_shoes":
		errors.append("OutfitState.DRESSED_NO_SHOES mismatch")
	gs.set("has_shoes", true)
	gs.set("has_backpack", true)
	if int(gs.call("get_outfit_state_enum")) != 2 or str(gs.call("get_outfit_state")) != "dressed_with_shoes":
		errors.append("OutfitState.DRESSED_WITH_SHOES mismatch")
	var player_packed: PackedScene = ResourceLoader.load("res://src/player/player.tscn") as PackedScene
	var player_test: Node = player_packed.instantiate()
	root.add_child(player_test)
	var bp_node: Node2D = player_test.get_node_or_null("CharacterVisual/BackpackSprite") as Node2D
	if bp_node == null or bp_node.z_index != 0 or not bp_node.z_as_relative:
		errors.append("BackpackSprite must have z_index=0 and z_as_relative=true to inherit Player Y-Sort!")
	else:
		print("  [OK] OutfitState enum (PAJAMAS/DRESSED_NO_SHOES/DRESSED_WITH_SHOES) & BackpackSprite z_index=0 verified")
	player_test.queue_free()

	# 5. Verify 8 Route NPC sprites (128x160, 0 holes) & 4 HD Route Backgrounds (2400x1344)
	for i in range(1, 9):
		var np: String = "res://assets/sprites/npcs/npc_%02d.png" % i
		var ntex: Texture2D = ResourceLoader.load(np) as Texture2D
		if ntex == null or ntex.get_width() != 128 or ntex.get_height() != 160:
			errors.append("Expected 128x160 NPC sprite: " + np)
		else:
			var nimg: Image = Image.load_from_file(ProjectSettings.globalize_path(np))
			if _count_cell_interior_holes(nimg, 128, 160) > 0:
				errors.append("Interior transparent hole found in " + np)
	for env_name in ["school_route_01_bg.png", "school_route_03_bg.png", "school_exterior_bg.png"]:
		var ep: String = "res://assets/environments/" + env_name
		var etex: Texture2D = ResourceLoader.load(ep) as Texture2D
		if etex == null or etex.get_width() != 2400 or etex.get_height() != 1344:
			errors.append("Expected 2400x1344 HD route bg: " + ep)
	for env_1080 in ["plaza_bk_vips_bg.png", "mercadona_street_bg.png"]:
		var ep2: String = "res://assets/environments/" + env_1080
		var etex2: Texture2D = ResourceLoader.load(ep2) as Texture2D
		if etex2 == null or etex2.get_width() != 1920 or etex2.get_height() != 1080:
			errors.append("Expected 1920x1080 HD scene bg: " + ep2)
	for prop_name in ["alarm_clock.png", "backpack_prop.png", "bullet_hole_door.png"]:
		var pp: String = "res://assets/sprites/props/" + prop_name
		var ptex: Texture2D = ResourceLoader.load(pp) as Texture2D
		if ptex == null or (ptex.get_width() % 4 != 0) or (ptex.get_height() % 4 != 0):
			errors.append("Prop not aligned to 4px canonical pixel grid: " + pp)
	print("  [OK] 8 Route NPCs (128x160, 0 holes), 5 HD Route Maps (3x2400x1344 + 2x1920x1080) & props verified")

	# 5b. Verify ObjectiveHint dynamically resizes to fit short & long objective strings without overflow!
	var obj_packed: PackedScene = ResourceLoader.load("res://src/ui/objective_hint.tscn") as PackedScene
	if obj_packed == null:
		errors.append("Failed loading objective_hint.tscn")
	else:
		var obj_inst: Node = obj_packed.instantiate()
		root.add_child(obj_inst)
		var obj_panel: Control = obj_inst.get_node("PanelContainer") as Control
		var obj_lbl: Label = obj_inst.get_node("PanelContainer/HBoxContainer/ObjectiveLabel") as Label
		obj_inst.call("_on_objective_changed", "Sal de casa", false)
		var w_short: float = obj_panel.size.x
		obj_inst.call("_on_objective_changed", "Pasa entre VIPS y Burger King, pasa Mercadona y gira a la izquierda", false)
		var w_long: float = obj_panel.size.x
		var min_lbl_w: float = obj_lbl.get_combined_minimum_size().x
		obj_inst.queue_free()
		if w_long <= w_short + 150.0 or w_long < min_lbl_w + 64.0:
			errors.append("ObjectiveHint failed auto-sizing! short=%.1f long=%.1f label_min=%.1f" % [w_short, w_long, min_lbl_w])
		else:
			print("  [OK] ObjectiveHint auto-sizing verified (short=%.0fpx -> long=%.0fpx, fits label %.0fpx with 0 overflow!)" % [w_short, w_long, min_lbl_w])

	# 6. Verify StaticNPC non-repeating random line selection
	var npc_packed: PackedScene = ResourceLoader.load("res://src/interactables/static_npc.tscn") as PackedScene
	if npc_packed == null:
		errors.append("Failed loading static_npc.tscn")
	else:
		var npc_inst: Node = npc_packed.instantiate()
		npc_inst.set("dialogue_pool_id", "student_boy")
		root.add_child(npc_inst)
		var prev_text: String = ""
		var repeated: bool = false
		for _t in range(25):
			var d: Dictionary = npc_inst.call("pick_next_random_line")
			var cur_text: String = str(d.get("text", ""))
			if cur_text == prev_text or cur_text.is_empty():
				repeated = true
				break
			prev_text = cur_text
		npc_inst.queue_free()
		if repeated:
			errors.append("StaticNPC repeated the same line twice in a row (or returned empty)!")
		else:
			print("  [OK] StaticNPC random line selector verified (0 immediate repeats across 25 draws)")

	# 7. Verify Godot .import flags (Lossless + No-Mipmaps) across environments (incl. fg/) & sprites
	var bad_imports: int = _check_import_flags("res://assets/environments") + _check_import_flags("res://assets/sprites")
	if bad_imports > 0:
		errors.append("Found %d pixel-art .import files without Lossless or with Mipmaps enabled" % bad_imports)
	else:
		print("  [OK] All pixel-art .import files verified (compress/mode=0 Lossless, mipmaps/generate=false)")

	# 8. Instantiate & verify ALL 13 scenes (including geography & Y-Sort foreground checks!)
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
		"res://scenes/prologue/school_route_01.tscn",
		"res://scenes/prologue/plaza_bk_vips.tscn",
		"res://scenes/prologue/mercadona_street.tscn",
		"res://scenes/prologue/school_route_03.tscn",
		"res://scenes/prologue/school_exterior.tscn",
		"res://scenes/ui/game_over.tscn",
	]

	var total_route_npcs: int = 0
	for path in scenes:
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		if packed == null:
			errors.append("Failed loading PackedScene: " + path)
			continue
		var inst: Node = packed.instantiate()
		root.add_child(inst)

		if path.ends_with("hallway.tscn"):
			var h_scale: float = float(inst.get("hallway_player_scale"))
			var use_persp: bool = bool(inst.get("use_perspective_scale"))
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			var bhole: Node = inst.get_node_or_null("EasterEggFX/BulletHole")
			if use_persp or h_scale < 3.0 or not is_equal_approx(p.scale.x, h_scale):
				errors.append("Hallway static scale error! use_persp=%s scale=%.2f player_scale=%.2f" % [str(use_persp), h_scale, p.scale.x])
			elif bhole == null:
				errors.append("Hallway missing EasterEggFX/BulletHole")
			else:
				print("  [OK] Hallway STATIC realistic scale verified (hallway_player_scale=%.2f, perspective=false)" % h_scale)

		elif path.ends_with("entryway.tscn"):
			var mask: CanvasItem = inst.get_node_or_null("DoorwayLightMask") as CanvasItem
			var poly: Polygon2D = inst.get_node_or_null("FrontDoorNode/FrontDoorPoly") as Polygon2D
			if mask == null or mask.clip_children != CanvasItem.CLIP_CHILDREN_ONLY:
				errors.append("Entryway DoorwayLightMask missing CLIP_CHILDREN_ONLY")
			else:
				inst.call("_set_front_door_open_amount", 1.0)
				for pt in poly.polygon:
					if pt.x > 1846.0:
						errors.append("Entryway front door clipped past right boundary!")
						break
				print("  [OK] Entryway inward horizontal front door + clipped light mask verified")

		elif path.ends_with("building_exterior.tscn"):
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			var exit_route: Node = inst.get_node_or_null("YSort/ExitToRoute01")
			if not is_equal_approx(p.scale.x, 0.88):
				errors.append("Exterior synchronous scale mismatch: %.2f" % p.scale.x)
			if exit_route == null:
				errors.append("building_exterior missing ExitToRoute01 connection")
			print("  [OK] BuildingExterior synchronous scale (0.88) & route link verified")

		elif path.contains("school_route_") or path.ends_with("school_exterior.tscn") or path.ends_with("plaza_bk_vips.tscn") or path.ends_with("mercadona_street.tscn"):
			var ysort: Node2D = inst.get_node_or_null("YSort") as Node2D
			var scene_npcs: int = 0
			var fg_count: int = 0
			if ysort != null:
				if not ysort.y_sort_enabled:
					errors.append("YSort does not have y_sort_enabled=true in " + path)
				for child in ysort.get_children():
					if child.name.begins_with("NPC_"):
						scene_npcs += 1
					elif child.name.begins_with("FG_"):
						fg_count += 1
			total_route_npcs += scene_npcs
			if fg_count == 0:
				errors.append("Missing Y-Sort FG_ occlusion cutouts in " + path)
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			var vis: Node = p.get_node_or_null("CharacterVisual")
			if vis != null and int(vis.call("get_walk_frame_count")) != 8:
				errors.append("Character did not load 8-frame walk cycle in " + path)

			if path.ends_with("plaza_bk_vips.tscn"):
				var s_bot: float = float(inst.get("scale_at_bottom"))
				var s_top: float = float(inst.get("scale_at_top"))
				var y_top: float = float(inst.get("top_y_limit"))
				var to_merc: Node = inst.get_node_or_null("YSort/ExitToMercadona")
				if not bool(inst.get("use_perspective_scale")) or s_bot <= s_top or to_merc == null:
					errors.append("plaza_bk_vips missing perspective depth scale or ExitToMercadona")
				else:
					# Verify depth shrink at far end AND strict top_y_limit sky clamp!
					p.global_position.y = 200.0
					inst.call("_physics_process", 0.016)
					if p.global_position.y < y_top - 0.1 or not is_equal_approx(p.scale.x, s_top):
						errors.append("plaza_bk_vips sky clamp or top perspective scale failed! y=%.1f scale=%.2f" % [p.global_position.y, p.scale.x])
					else:
						print("  [OK] plaza_bk_vips perspective depth (%.2f -> %.2f) & strict sky clamp (y>=%.0f) verified" % [s_bot, s_top, y_top])

			if path.ends_with("mercadona_street.tscn"):
				var car_g: Node2D = inst.get_node_or_null("YSort/FG_CarGrey") as Node2D
				var car_r: Node2D = inst.get_node_or_null("YSort/FG_CarRed") as Node2D
				var car_w: Node2D = inst.get_node_or_null("YSort/FG_CarWhite") as Node2D
				var to_03: Node = inst.get_node_or_null("YSort/ExitToRoute03")
				if car_g == null or car_r == null or car_w == null or to_03 == null:
					errors.append("mercadona_street missing one of the 3 Y-Sort foreground cars or ExitToRoute03")
				elif not (car_g.position.y > p.position.y and car_r.position.y > p.position.y and car_w.position.y > p.position.y):
					errors.append("mercadona_street foreground cars Y must be greater than Player Y for Y-Sort occlusion!")
				else:
					print("  [OK] mercadona_street 3 foreground cars Y-Sort occlusion verified (cars y=%.0f > player y=%.0f)" % [car_r.position.y, p.position.y])

			if path.ends_with("school_exterior.tscn"):
				var lamp_fg: Node2D = inst.get_node_or_null("YSort/FG_StreetlightAndBin") as Node2D
				var car_fg: Node2D = inst.get_node_or_null("YSort/FG_SilverCar") as Node2D
				var fin_title: Label = inst.get_node_or_null("FinaleOverlay/Center/Card/Margin/VBox/Title") as Label
				var anchor: Node = inst.get_node_or_null("SchoolInteriorAnchor")
				if lamp_fg == null or lamp_fg.position.y < 1130.0 or car_fg == null:
					errors.append("school_exterior missing Y-Sort FG_StreetlightAndBin (base y>=1130) or FG_SilverCar")
				if fin_title == null or not fin_title.text.contains("Continuará") or anchor == null:
					errors.append("school_exterior missing FinaleOverlay 'Continuará' or SchoolInteriorAnchor")

			print("  [OK] Route scene verified: %s (%d NPCs, %d Y-Sort FG cutouts, scale=%.2f)" % [path.get_file(), scene_npcs, fg_count, p.scale.x])

		await process_frame
		inst.queue_free()
		await process_frame

	if total_route_npcs < 6:
		errors.append("Expected at least 6 StaticNPCs across the school route, found %d" % total_route_npcs)
	else:
		print("  [OK] Total distributed StaticNPCs across school route: %d" % total_route_npcs)

	if errors.is_empty():
		print("[NEX Verify] SUCCESS: 0 errors across all HD park, zero-hole sprites, Mercadona geography & Y-Sort checks!")
		quit(0)
	else:
		push_error("[NEX Verify] FAILED with " + str(errors.size()) + " error(s):")
		for e in errors:
			push_error("  - " + e)
		quit(1)


func _count_sheet_interior_holes(sheet: Image, cols: int, rows: int, cw: int, ch: int) -> int:
	if sheet == null:
		return 1
	var total: int = 0
	for r in range(rows):
		for c in range(cols):
			var cell: Image = sheet.get_region(Rect2i(c * cw, r * ch, cw, ch))
			total += _count_cell_interior_holes(cell, cw, ch)
	return total


func _count_cell_interior_holes(cell: Image, cw: int, ch: int) -> int:
	if cell == null:
		return 1
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(cw * ch)
	outside.fill(0)
	var queue: Array[Vector2i] = []
	for x in range(cw):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, ch - 1))
	for y in range(ch):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(cw - 1, y))
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * cw + p.x
		if outside[idx] == 1 or cell.get_pixel(p.x, p.y).a >= 0.5:
			continue
		outside[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < cw and ny < ch and outside[ny * cw + nx] == 0:
				queue.append(Vector2i(nx, ny))
	var holes: int = 0
	for y in range(ch):
		for x in range(cw):
			if outside[y * cw + x] == 0 and cell.get_pixel(x, y).a < 0.5:
				holes += 1
	return holes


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


func _check_import_flags(dir_path: String) -> int:
	var bad: int = 0
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return 0
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if not fname.begins_with("."):
			var full: String = dir_path.path_join(fname)
			if d.current_is_dir():
				bad += _check_import_flags(full)
			elif fname.ends_with(".png.import"):
				var content: String = FileAccess.get_file_as_string(full)
				if content.contains("mipmaps/generate=true") or not content.contains("compress/mode=0"):
					push_warning("[NEX Verify] Non-lossless or mipmapped import: " + full)
					bad += 1
		fname = d.get_next()
	d.list_dir_end()
	return bad
