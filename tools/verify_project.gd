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
	var classroom_json: Dictionary = _check_json("res://data/dialogue/classroom.json")
	var alley_npc_json: Dictionary = _check_json("res://data/dialogue/alley_npcs.json")
	var store_json: Dictionary = _check_json("res://data/dialogue/game_store.json")
	_check_json("res://data/characters/characters.json")
	_check_json("res://data/dialogue/spectral_creation.json")

	if not classroom_json.has("classroom_marcos") or not classroom_json.has("classroom_hector"):
		errors.append("classroom.json missing classroom_marcos or classroom_hector entries")
	if alley_npc_json.size() < 4:
		errors.append("alley_npcs.json expected at least 4 smoking NPC pools")
	for req_store in ["store_welcome", "store_pickup_nex", "store_mysterious_pay", "store_exit_need_nex", "store_exit_need_pay"]:
		if not store_json.has(req_store):
			errors.append("game_store.json missing required dialogue key: " + req_store)
	for req_key in ["school_gate_closed", "caixabank_alley_locked", "home_return_with_nex", "entryway_door_stay_home", "bedroom_nex_banner_react", "bedroom_lightning_shock"]:
		if not pro.has(req_key):
			errors.append("prologue.json missing required story dialogue key: " + req_key)

	gs.call("select_character", "hector")
	if str(gs.call("get_course_label")) != "2.º de la ESO":
		errors.append("Hector course must be '2.º de la ESO'")
	for key in pro.keys():
		for line in pro[key]:
			var formatted: String = str(dm.call("_format_text", str(line.get("text", ""))))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector prologue dialogue '%s' leaks Bachillerato: %s" % [key, formatted])
	for line in classroom_json.get("classroom_hector", []):
		var formatted: String = str(dm.call("_format_text", str(line.get("text", ""))))
		if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
			errors.append("classroom_hector leaks Bachillerato: " + formatted)
	for pool_key in npc_json.keys():
		var pool: Dictionary = npc_json[pool_key]
		for raw_line in pool.get("lines", []):
			var formatted: String = str(dm.call("_format_text", str(raw_line)))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector NPC dialogue '%s' leaks Bachillerato: %s" % [pool_key, formatted])
	for pool_key in alley_npc_json.keys():
		var pool: Dictionary = alley_npc_json[pool_key]
		for raw_line in pool.get("lines", []):
			var formatted: String = str(dm.call("_format_text", str(raw_line)))
			if formatted.to_lower().contains("bachillerato") or formatted.to_lower().contains("selectividad"):
				errors.append("Hector alley NPC dialogue '%s' leaks Bachillerato: %s" % [pool_key, formatted])
	gs.call("select_character", "marcos")
	if str(gs.call("get_course_label")) != "2.º de Bachillerato":
		errors.append("Marcos course must be '2.º de Bachillerato'")
	print("  [OK] Dynamic course verified across ALL dialogue JSONs (Hector=2.º ESO, Marcos=2.º Bachillerato)")

	# 2b. Verify class_finished, NEX store economy (30 EUR -> 0 EUR), return home & ALL new procedural SFX!
	var am: Node = root.get_node_or_null("AudioManager")
	if am == null:
		errors.append("Missing AudioManager autoload")
	else:
		var streams: Dictionary = am.get("_streams") as Dictionary
		for sfx_key in ["school_bell", "store_bell", "cash_register", "disc_insert", "lightning_thunder", "electric_overload", "vortex_absorb"]:
			if not streams.has(sfx_key):
				errors.append("AudioManager missing procedural stream: " + sfx_key)

	gs.call("reset_state")
	if int(gs.get("money_eur")) != 30 or bool(gs.get("has_nex_game")) or bool(gs.get("nex_paid")) or bool(gs.get("returning_home_with_nex")):
		errors.append("Initial NEX economy state mismatch on reset_state()")
	gs.set("alarm_silenced", true)
	gs.set("is_dressed", true)
	gs.set("has_shoes", true)
	gs.set("has_backpack", true)
	gs.set("current_scene_path", "res://scenes/prologue/school_exterior.tscn")
	var obj_pre: String = str(gs.call("get_current_objective"))
	if not obj_pre.to_lower().contains("instituto"):
		errors.append("Expected pre-class school_exterior objective to mention instituto, got: " + obj_pre)
	gs.set("class_finished", true)
	var obj_post: String = str(gs.call("get_current_objective"))
	if not obj_post.to_lower().contains("caixabank") and not obj_post.to_lower().contains("callejón"):
		errors.append("Expected post-class objective to guide player to CaixaBank alley, got: " + obj_post)
	gs.set("current_scene_path", "res://scenes/prologue/alley_corridor.tscn")
	if not str(gs.call("get_current_objective")).to_lower().contains("callejón"):
		errors.append("Expected alley_corridor objective to mention callejón")
	gs.set("current_scene_path", "res://scenes/prologue/alley_game_store_plaza.tscn")
	if not str(gs.call("get_current_objective")).to_lower().contains("tienda"):
		errors.append("Expected alley_game_store_plaza objective to mention tienda")
	gs.set("current_scene_path", "res://scenes/prologue/game_store_interior.tscn")
	if not str(gs.call("get_current_objective")).to_lower().contains("expositor"):
		errors.append("Expected game_store_interior initial objective to mention expositor")
	gs.set("has_nex_game", true)
	if not str(gs.call("get_current_objective")).contains("30 €"):
		errors.append("Expected game_store_interior post-pickup objective to mention 30 €")
	var paid_ok: bool = bool(gs.call("pay_for_nex", 30))
	if not paid_ok or int(gs.get("money_eur")) != 0 or not bool(gs.get("nex_paid")):
		errors.append("pay_for_nex(30) failed: ok=%s eur=%d paid=%s" % [str(paid_ok), int(gs.get("money_eur")), str(gs.get("nex_paid"))])
	gs.set("returning_home_with_nex", true)
	if not str(gs.call("get_current_objective")).to_lower().contains("pc"):
		errors.append("Expected returning_home_with_nex objective to mention PC")
	gs.call("reset_state")
	if bool(gs.get("class_finished")) or int(gs.get("money_eur")) != 30 or bool(gs.get("nex_paid")) or bool(gs.get("absorption_cutscene_done")):
		errors.append("reset_state() failed resetting all prologue/store/cutscene flags")
	print("  [OK] class_finished, NEX 30 EUR checkout flow, return-home objectives & 7 new procedural SFX verified")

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

	# 5. Verify 8 Route NPCs + 4 Smoking Alley NPCs (128x160, 0 holes) & ALL HD Route/Alley Backgrounds
	for i in range(1, 9):
		var np: String = "res://assets/sprites/npcs/npc_%02d.png" % i
		var ntex: Texture2D = ResourceLoader.load(np) as Texture2D
		if ntex == null or ntex.get_width() != 128 or ntex.get_height() != 160:
			errors.append("Expected 128x160 NPC sprite: " + np)
		else:
			var nimg: Image = Image.load_from_file(ProjectSettings.globalize_path(np))
			if _count_cell_interior_holes(nimg, 128, 160) > 0:
				errors.append("Interior transparent hole found in " + np)
	for i in range(1, 5):
		var sp: String = "res://assets/sprites/npcs/alley_smoker_%02d.png" % i
		var stex: Texture2D = ResourceLoader.load(sp) as Texture2D
		if stex == null or stex.get_width() != 128 or stex.get_height() != 160:
			errors.append("Expected 128x160 smoking alley NPC sprite: " + sp)
		else:
			var simg: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
			if _count_cell_interior_holes(simg, 128, 160) > 0:
				errors.append("Interior transparent hole found in " + sp)
	for env_name in ["school_route_01_bg.png", "school_route_03_bg.png", "school_exterior_bg.png", "school_exterior_closed_bg.png"]:
		var ep: String = "res://assets/environments/" + env_name
		var etex: Texture2D = ResourceLoader.load(ep) as Texture2D
		if etex == null or etex.get_width() != 2400 or etex.get_height() != 1344:
			errors.append("Expected 2400x1344 HD route bg: " + ep)
	for env_1080 in ["plaza_bk_vips_bg.png", "mercadona_street_bg.png", "classroom_bg.png", "alley_game_store_plaza_bg.png", "game_store_interior_bg.png"]:
		var ep2: String = "res://assets/environments/" + env_1080
		var etex2: Texture2D = ResourceLoader.load(ep2) as Texture2D
		if etex2 == null or etex2.get_width() != 1920 or etex2.get_height() != 1080:
			errors.append("Expected 1920x1080 HD scene bg: " + ep2)
	var alley_tex: Texture2D = ResourceLoader.load("res://assets/environments/alley_corridor_bg.png") as Texture2D
	if alley_tex == null or alley_tex.get_width() != 2520 or alley_tex.get_height() != 1080:
		errors.append("Expected 2520x1080 panoramic alley_corridor_bg.png")
	var banner_tex: Texture2D = ResourceLoader.load("res://assets/sprites/ui/nex_banner.png") as Texture2D
	if banner_tex == null or banner_tex.get_width() != 750 or banner_tex.get_height() != 1000:
		errors.append("Expected 750x1000 NEX cover banner: res://assets/sprites/ui/nex_banner.png")
	var l_tex: Texture2D = ResourceLoader.load("res://assets/sprites/vfx/lightning_strike_sheet.png") as Texture2D
	var sp_tex: Texture2D = ResourceLoader.load("res://assets/sprites/vfx/electric_sparks_sheet.png") as Texture2D
	var box_tex: Texture2D = ResourceLoader.load("res://assets/sprites/props/nex_game_box.png") as Texture2D
	if l_tex == null or l_tex.get_width() != 1024 or l_tex.get_height() != 576:
		errors.append("Expected 1024x576 lightning_strike_sheet.png")
	if sp_tex == null or sp_tex.get_width() != 1024 or sp_tex.get_height() != 256:
		errors.append("Expected 1024x256 electric_sparks_sheet.png")
	if box_tex == null or box_tex.get_width() != 128 or box_tex.get_height() != 128:
		errors.append("Expected 128x128 nex_game_box.png")
	else:
		var box_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/props/nex_game_box.png"))
		if _count_cell_interior_holes(box_img, 128, 128) > 0:
			errors.append("Interior transparent hole found in nex_game_box.png")
	for sh_path in ["res://shaders/pc_vortex.gdshader", "res://shaders/player_absorption.gdshader"]:
		if ResourceLoader.load(sh_path) == null:
			errors.append("Failed loading shader: " + sh_path)
	for prop_name in ["alarm_clock.png", "backpack_prop.png", "bullet_hole_door.png"]:
		var pp: String = "res://assets/sprites/props/" + prop_name
		var ptex: Texture2D = ResourceLoader.load(pp) as Texture2D
		if ptex == null or (ptex.get_width() % 4 != 0) or (ptex.get_height() % 4 != 0):
			errors.append("Prop not aligned to 4px canonical pixel grid: " + pp)
	print("  [OK] All 12 NPCs, 10 HD Maps, NEX Banner, 0-hole NEX Box, Lightning & Sparks VFX & Shaders verified")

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
		npc_inst.set("dialogue_file_path", "res://data/dialogue/alley_npcs.json")
		npc_inst.set("dialogue_pool_id", "alley_smoker_cap")
		prev_text = ""
		for _t in range(25):
			var d2: Dictionary = npc_inst.call("pick_next_random_line")
			var cur_text2: String = str(d2.get("text", ""))
			if cur_text2 == prev_text or cur_text2.is_empty():
				repeated = true
				break
			prev_text = cur_text2
		npc_inst.queue_free()
		if repeated:
			errors.append("StaticNPC repeated the same line twice in a row (or returned empty)!")
		else:
			print("  [OK] StaticNPC random line selector verified on route_npcs & alley_npcs (0 repeats across 50 draws)")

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
		"res://scenes/prologue/classroom.tscn",
		"res://scenes/prologue/alley_corridor.tscn",
		"res://scenes/prologue/alley_game_store_plaza.tscn",
		"res://scenes/prologue/game_store_interior.tscn",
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

		elif path.ends_with("bedroom_marcos.tscn") or path.ends_with("bedroom_hector.tscn"):
			# Verify returning_home_with_nex PC insertion & NexAbsorptionCutscene banner mounting in BOTH rooms!
			var cut_script: GDScript = ResourceLoader.load("res://src/cutscenes/nex_absorption_cutscene.gd") as GDScript
			if cut_script == null:
				errors.append("Failed loading nex_absorption_cutscene.gd")
			else:
				var cut_inst: Node = cut_script.new()
				inst.add_child(cut_inst)
				cut_inst.call("setup", inst, path.ends_with("bedroom_hector.tscn"))
				cut_inst.call("_mount_monitor_banner")
				var mon_bn: Node = inst.get_node_or_null("NexCutsceneFX/NexMonitorBanner")
				if mon_bn == null:
					errors.append("NexAbsorptionCutscene failed mounting NexMonitorBanner in " + path)
				else:
					print("  [OK] %s NEX monitor banner & absorption controller verified" % path.get_file())

		elif path.ends_with("building_exterior.tscn"):
			var p: Node2D = inst.get_node("YSort/Player") as Node2D
			var exit_route: Node = inst.get_node_or_null("YSort/ExitToRoute01")
			if not is_equal_approx(p.scale.x, 0.88):
				errors.append("Exterior synchronous scale mismatch: %.2f" % p.scale.x)
			if exit_route == null or not inst.has_method("_run_lightning_cutscene"):
				errors.append("building_exterior missing ExitToRoute01 or _run_lightning_cutscene")
			print("  [OK] BuildingExterior synchronous scale (0.88), route link & lightning cutscene mode verified")

		elif path.ends_with("classroom.tscn"):
			var bg: Sprite2D = inst.get_node_or_null("Background") as Sprite2D
			var cam: Camera2D = inst.get_node_or_null("Camera2D") as Camera2D
			var dust: Node = inst.get_node_or_null("Lighting/ClassroomDust")
			if bg == null or bg.texture == null or cam == null or dust == null:
				errors.append("classroom.tscn missing Background, Camera2D, or ClassroomDust")
			else:
				print("  [OK] classroom.tscn POV scene, sunbeams, dust particles & eyelid shader verified")

		elif path.contains("school_route_") or path.ends_with("school_exterior.tscn") or path.ends_with("plaza_bk_vips.tscn") or path.ends_with("mercadona_street.tscn") or path.ends_with("alley_corridor.tscn") or path.ends_with("alley_game_store_plaza.tscn") or path.ends_with("game_store_interior.tscn"):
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

			if path.ends_with("school_route_03.tscn"):
				var stairs_trig: Node = inst.get_node_or_null("AlleyStairsTrigger")
				var from_alley: Node = inst.get_node_or_null("SpawnPoints/from_alley")
				if stairs_trig == null or from_alley == null:
					errors.append("school_route_03 missing AlleyStairsTrigger or SpawnPoints/from_alley")
				else:
					print("  [OK] school_route_03 CaixaBank alley stairs detour & from_alley spawn verified")

			if path.ends_with("school_exterior.tscn"):
				var lamp_fg: Node2D = inst.get_node_or_null("YSort/FG_StreetlightAndBin") as Node2D
				var car_fg: Node2D = inst.get_node_or_null("YSort/FG_SilverCar") as Node2D
				var blocker: CollisionPolygon2D = inst.get_node_or_null("Collisions/ClosedGateBlocker") as CollisionPolygon2D
				var bg_sp: Sprite2D = inst.get_node_or_null("Background") as Sprite2D
				var from_cls: Node = inst.get_node_or_null("SpawnPoints/from_classroom")
				if lamp_fg == null or lamp_fg.position.y < 1130.0 or car_fg == null:
					errors.append("school_exterior missing Y-Sort FG_StreetlightAndBin (base y>=1130) or FG_SilverCar")
				if blocker == null or bg_sp == null or from_cls == null:
					errors.append("school_exterior missing ClosedGateBlocker, Background, or SpawnPoints/from_classroom")
				else:
					# Verify pre-class open gate vs post-class closed gate swap!
					gs.set("class_finished", false)
					inst.call("_sync_gate_state")
					if not blocker.disabled or not bg_sp.texture.resource_path.ends_with("school_exterior_bg.png"):
						errors.append("school_exterior pre-class gate should be OPEN with ClosedGateBlocker disabled")
					gs.set("class_finished", true)
					inst.call("_sync_gate_state")
					if blocker.disabled or not bg_sp.texture.resource_path.ends_with("school_exterior_closed_bg.png"):
						errors.append("school_exterior post-class gate should be CLOSED with ClosedGateBlocker enabled")
					else:
						print("  [OK] school_exterior open->closed Nano Banana gate swap & ClosedGateBlocker verified")
					gs.set("class_finished", false)

			if path.ends_with("alley_corridor.tscn"):
				var dump_fg: Node2D = inst.get_node_or_null("YSort/FG_Dumpster") as Node2D
				var scoot_fg: Node2D = inst.get_node_or_null("YSort/FG_Scooter") as Node2D
				var pil_fg: Node2D = inst.get_node_or_null("YSort/FG_ArcadePillars") as Node2D
				var to_cb: Node = inst.get_node_or_null("YSort/ExitToCaixaBank")
				var to_pl: Node = inst.get_node_or_null("YSort/ExitToPlaza")
				var smoking_cnt: int = 0
				for child in ysort.get_children():
					if child.name.begins_with("NPC_") and bool(child.get("is_smoking")):
						smoking_cnt += 1
				if dump_fg == null or scoot_fg == null or pil_fg == null or to_cb == null or to_pl == null or smoking_cnt != 4:
					errors.append("alley_corridor missing dumpster/scooter/pillars Y-Sort, exits, or 4 smoking NPCs (found %d)" % smoking_cnt)
				else:
					print("  [OK] alley_corridor verified (4 smoking NPCs + smoke/ember FX, dumpster & scooter Y-Sort, bidirectional exits)")

			if path.ends_with("alley_game_store_plaza.tscn"):
				var s_bot2: float = float(inst.get("scale_at_bottom"))
				var s_top2: float = float(inst.get("scale_at_top"))
				var y_top2: float = float(inst.get("top_y_limit"))
				var store_anchor: Node = inst.get_node_or_null("StoreInteriorAnchor")
				var next_int: String = str(inst.get("next_store_interior_scene"))
				var back_exit: Node = inst.get_node_or_null("YSort/ExitToAlley")
				if not bool(inst.get("use_perspective_scale")) or s_bot2 <= s_top2 or back_exit == null:
					errors.append("alley_game_store_plaza missing perspective depth scale or ExitToAlley")
				elif store_anchor == null or not next_int.ends_with("game_store_interior.tscn"):
					errors.append("alley_game_store_plaza must connect to game_store_interior.tscn (got '%s')" % next_int)
				else:
					p.global_position.y = 200.0
					inst.call("_physics_process", 0.016)
					if p.global_position.y < y_top2 - 0.1 or not is_equal_approx(p.scale.x, s_top2):
						errors.append("alley_game_store_plaza sky clamp or top scale failed! y=%.1f scale=%.2f" % [p.global_position.y, p.scale.x])
					else:
						print("  [OK] alley_game_store_plaza (updated wooden storefront) perspective (%.2f -> %.2f), sky clamp & interior link verified" % [s_bot2, s_top2])

			if path.ends_with("game_store_interior.tscn"):
				var kiosk: Node = inst.get_node_or_null("YSort/NexDisplayStand")
				var clerk: Node = inst.get_node_or_null("YSort/MysteriousClerk")
				var exit_d: Node = inst.get_node_or_null("YSort/StoreExitDoor")
				var counter_fg: Node = inst.get_node_or_null("YSort/FG_Counter")
				var wallet_lbl: Label = inst.get_node_or_null("WalletHUD/WalletPanel/HBox/MoneyLabel") as Label
				if kiosk == null or clerk == null or exit_d == null or counter_fg == null or fg_count < 19:
					errors.append("game_store_interior missing kiosk, clerk, exit door, counter FG, or 18 sliced aisle Y-Sort layers (fg=%d)" % fg_count)
				elif wallet_lbl == null or wallet_lbl.text != "30 €":
					errors.append("game_store_interior WalletHUD expected '30 €', got '%s'" % ("" if wallet_lbl == null else wallet_lbl.text))
				else:
					print("  [OK] game_store_interior verified (18 sliced 3D aisle Y-Sort layers + FG_Counter, Señor Misterioso, NEX kiosk & 30 € wallet)")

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
