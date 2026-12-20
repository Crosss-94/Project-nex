extends SceneTree

# Extracts pixel-exact Y-Sort foreground occlusion cutouts from the 4 HD 2400x1344 exterior route maps:
#   - school_exterior: tall metal streetlight + trash bin (so player walks BEHIND pole & bin!), parked silver sedan
#   - school_route_03: no-parking street sign + pole, bottom parked navy & silver cars
#   - school_route_01: park trees (canopies), bottom curb street trees, diagonal walkway lampposts
#   - school_route_02: Avenida Olímpica bottom street trees, bottom parked cars, commercial lampposts
#
# Run via: HOME=/tmp godot --headless --script res://tools/extract_route_foregrounds.gd

const FG_DIR: String = "res://assets/environments/fg"


func _init() -> void:
	print("[NEX ForegroundExtractor] Extracting pixel-exact Y-Sort occlusion cutouts...")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FG_DIR))

	_extract_school_exterior_fg()
	_extract_route_03_fg()
	_extract_route_01_fg()
	_extract_plaza_bk_vips_fg()
	_extract_mercadona_street_fg()
	_extract_alley_corridor_fg()
	_extract_alley_plaza_fg()

	print("[NEX ForegroundExtractor] Done!")
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _load_env(name: String) -> Image:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/environments/" + name))
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _extract_school_exterior_fg() -> void:
	var bg: Image = _load_env("school_exterior_bg.png")
	if bg == null:
		return

	# 1. Streetlight pole shaft (y=700..1142, exact x=442..464) + attached dark trash bin (x=464..504, y=1020..1118)
	var ox: int = 442
	var oy: int = 700
	var lw: int = 64
	var lh: int = 442
	var lamp_img: Image = _new_img(lw, lh)
	for py in range(lh):
		var wy: int = oy + py
		for px in range(lw):
			var wx: int = ox + px
			var c: Color = bg.get_pixel(wx, wy)
			var keep: bool = false

			# Exact vertical metal pole shaft (x=442..464, y=700..1140)
			if wx >= 442 and wx <= 464 and wy >= 700 and wy <= 1140:
				if wy >= 1136 and (wx <= 444 or wx >= 462):
					keep = false
				else:
					keep = true

			# Exact solid rounded dark trash bin (x=465..504, y=1020..1118) — ZERO interior alpha holes!
			elif wx >= 465 and wx <= 504 and wy >= 1020 and wy <= 1118:
				var top_corner: bool = (wy < 1028 and (wx < 470 or wx > 498))
				var bot_corner: bool = (wy > 1112 and (wx < 470 or wx > 498))
				if not top_corner and not bot_corner:
					keep = true

			if keep:
				lamp_img.set_pixel(px, py, c)
	lamp_img.save_png(FG_DIR + "/school_ext_lamp_bin.png")

	# 2. Silver sedan along bottom-left curb (x=76..592, y=1108..1344 -> 516x236)
	var cx: int = 76
	var cy: int = 1108
	var cw: int = 516
	var ch: int = 236
	var car_img: Image = _extract_below_terracotta(bg, Rect2i(cx, cy, cw, ch), 1200)
	# Clear the pole base above the car windshield (wx >= 434, wy <= 1152)
	for py in range(mini(ch, 1154 - cy)):
		for px in range(maxi(0, 432 - cx), cw):
			car_img.set_pixel(px, py, Color(0, 0, 0, 0))
	car_img.save_png(FG_DIR + "/school_ext_car.png")
	print("  [OK] Extracted school_exterior Y-Sort cutouts (lamp+bin & silver car)")


func _extract_route_03_fg() -> void:
	var bg: Image = _load_env("school_route_03_bg.png")
	if bg == null:
		return

	# 1. Bottom parked navy sedan + silver hatchback (x=1208..2172, y=1100..1344 -> 964x244)
	var cars_img: Image = _extract_below_terracotta(bg, Rect2i(1208, 1100, 964, 244), 1196)
	cars_img.save_png(FG_DIR + "/route03_cars.png")

	# 2. No-parking red/blue sign + pole (x=1498..1598, y=656..938 -> 100x282)
	var sx: int = 1498
	var sy: int = 656
	var sw: int = 100
	var sh: int = 282
	var sign_img: Image = _new_img(sw, sh)
	for py in range(sh):
		var wy: int = sy + py
		for px in range(sw):
			var wx: int = sx + px
			var c: Color = bg.get_pixel(wx, wy)
			var keep: bool = false
			# Circular sign disc centered around (1552, 708), radius 44
			var dist_disc: float = Vector2(float(wx) - 1552.0, float(wy) - 708.0).length()
			if dist_disc <= 44.0:
				keep = true
			# Vertical metal sign pole (x=1544..1560, y=748..934)
			elif wx >= 1544 and wx <= 1560 and wy >= 748 and wy <= 934:
				keep = true
			if keep:
				sign_img.set_pixel(px, py, c)
	sign_img.save_png(FG_DIR + "/route03_sign.png")
	print("  [OK] Extracted school_route_03 Y-Sort cutouts (cars & traffic sign)")


func _extract_route_01_fg() -> void:
	var bg: Image = _load_env("school_route_01_bg.png")
	if bg == null:
		return

	# Extract lush leafy canopies (strictly green foliage + dark canopy outline) for trees the player can walk behind!
	# Coordinates measured directly from /tmp/grid_hd_school_route_01_bg.png:
	var tree_specs: Array[Dictionary] = [
		{"name": "route01_tree_park_midleft", "rect": Rect2i(486, 324, 240, 210)},   # trunk base y=624
		{"name": "route01_tree_park_lowleft", "rect": Rect2i(336, 650, 224, 200)},   # trunk base y=924
		{"name": "route01_tree_park_midbot",  "rect": Rect2i(1224, 704, 212, 220)},  # trunk base y=1004
		{"name": "route01_tree_park_upper",   "rect": Rect2i(1022, 76, 240, 216)},   # trunk base y=376
		{"name": "route01_tree_park_right",   "rect": Rect2i(1716, 212, 242, 220)},  # trunk base y=514
		{"name": "route01_tree_curb_1",       "rect": Rect2i(196, 948, 214, 208)},   # trunk base y=1234
		{"name": "route01_tree_curb_2",       "rect": Rect2i(564, 950, 214, 206)},   # trunk base y=1234
		{"name": "route01_tree_curb_3",       "rect": Rect2i(964, 950, 214, 206)},   # trunk base y=1234
		{"name": "route01_tree_curb_4",       "rect": Rect2i(1966, 952, 214, 204)},  # trunk base y=1234
	]
	for spec in tree_specs:
		var r: Rect2i = spec["rect"]
		var canopy: Image = _extract_tree_canopy(bg, r)
		canopy.save_png(FG_DIR + "/" + str(spec["name"]) + ".png")

	# Park lampposts along diagonal terracotta path (exact pole columns from grid_hd_school_route_01_bg.png):
	var lamp_specs: Array[Dictionary] = [
		{"name": "route01_lamp_1", "rect": Rect2i(784, 152, 40, 208)},  # base (804, 358)
		{"name": "route01_lamp_2", "rect": Rect2i(942, 480, 40, 208)},  # base (962, 686)
		{"name": "route01_lamp_3", "rect": Rect2i(1380, 448, 40, 204)}, # base (1400, 650)
		{"name": "route01_lamp_4", "rect": Rect2i(1688, 566, 40, 224)}, # base (1708, 788)
	]
	for spec in lamp_specs:
		var r: Rect2i = spec["rect"]
		var lamp: Image = _extract_dark_lamppost(bg, r)
		lamp.save_png(FG_DIR + "/" + str(spec["name"]) + ".png")

	print("  [OK] Extracted school_route_01 Y-Sort cutouts (9 tree canopies + 4 lampposts)")


func _extract_plaza_bk_vips_fg() -> void:
	var bg: Image = _load_env("plaza_bk_vips_bg.png")
	if bg == null:
		return

	# Prominent foreground white cylindrical planter + bush (x=1234..1326, y=624..726 -> 92x102)
	var r: Rect2i = Rect2i(1234, 624, 92, 102)
	var crop: Image = bg.get_region(r)
	var out: Image = _new_img(92, 102)
	for py in range(102):
		for px in range(92):
			var c: Color = crop.get_pixel(px, py)
			var keep: bool = false
			# Solid cylindrical white planter pot body (px=6..84, py=46..98 minus bottom rounded corners)
			if px >= 6 and px <= 84 and py >= 46 and py <= 98:
				var bot_corner: bool = (py > 92 and (px < 12 or px > 78))
				if not bot_corner:
					keep = true
			# Dense green rounded bush crown sitting directly inside the pot (py=8..52)
			elif py >= 8 and py <= 52 and px >= 4 and px <= 86:
				var is_green: bool = (c.g > c.r + 0.03 and c.g > c.b + 0.035 and c.g > 0.16)
				var is_dark_leaf: bool = (c.g >= c.r and c.g >= c.b and c.g < 0.32)
				if is_green or is_dark_leaf:
					keep = true
			if keep:
				out.set_pixel(px, py, c)

	out.save_png(FG_DIR + "/plaza_planter_front.png")
	print("  [OK] Extracted plaza_bk_vips Y-Sort cutout (solid foreground cylindrical planter)")


func _extract_mercadona_street_fg() -> void:
	var bg: Image = _load_env("mercadona_street_bg.png")
	if bg == null:
		return

	# Extract ALL 3 foreground parked cars cleanly for true Y-Sort occlusion behind their roofs & windshields!
	_extract_mercadona_car(bg, Rect2i(0, 676, 314, 404), 812, false).save_png(FG_DIR + "/mercadona_car_grey.png")
	_extract_mercadona_car(bg, Rect2i(532, 676, 476, 404), 812, false).save_png(FG_DIR + "/mercadona_car_red.png")
	_extract_mercadona_car(bg, Rect2i(1074, 676, 846, 404), 956, true).save_png(FG_DIR + "/mercadona_car_white.png")
	print("  [OK] Extracted mercadona_street Y-Sort foreground cutouts (grey, red & white parked cars)")


func _extract_alley_corridor_fg() -> void:
	var bg: Image = _load_env("alley_corridor_bg.png")
	if bg == null:
		return

	# 1. Green dumpster (x=1584..1704, y=878..998 -> 120x120), Y-Sort base y=984
	var dump: Image = _keep_largest_component(_extract_outlined_prop(bg, Rect2i(1584, 878, 120, 120), true))
	# Trim 3 tiny brick/curb edge nubs touching outside the dumpster frame
	for py in range(120):
		for px in range(120):
			if py < 6 or (py > 82 and (px < 8 or px > 110)):
				dump.set_pixel(px, py, Color(0, 0, 0, 0))
	dump.save_png(FG_DIR + "/alley_dumpster.png")

	# 2. Grey scooter (x=1754..1942, y=862..996 -> 188x134), Y-Sort base y=986
	# Exact silhouette polygon + wheels measured from 3x gridded crop (0 interior holes, 0 brick wall!)
	var scoot_crop: Image = bg.get_region(Rect2i(1754, 862, 188, 134))
	var scoot: Image = _new_img(188, 134)
	var body_poly: PackedVector2Array = PackedVector2Array([
		Vector2(47, 21), Vector2(63, 21), Vector2(73, 28), Vector2(76, 12), Vector2(86, 12),
		Vector2(86, 26), Vector2(75, 31), Vector2(84, 36), Vector2(82, 41), Vector2(68, 42),
		Vector2(64, 65), Vector2(75, 92), Vector2(96, 92), Vector2(102, 72), Vector2(94, 66),
		Vector2(94, 56), Vector2(101, 52), Vector2(126, 52), Vector2(138, 44), Vector2(168, 44),
		Vector2(174, 54), Vector2(178, 60), Vector2(173, 70), Vector2(185, 88), Vector2(181, 95),
		Vector2(173, 86), Vector2(166, 114), Vector2(109, 114), Vector2(101, 132), Vector2(95, 132),
		Vector2(103, 114), Vector2(68, 114), Vector2(56, 98), Vector2(46, 84), Vector2(14, 81),
		Vector2(14, 75), Vector2(22, 68), Vector2(34, 66), Vector2(36, 56), Vector2(48, 42),
		Vector2(46, 35)
	])
	for py in range(134):
		for px in range(188):
			var pt: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5)
			var in_front_wheel: bool = pt.distance_to(Vector2(31.0, 104.0)) <= 24.5
			var in_rear_wheel: bool = pt.distance_to(Vector2(154.0, 104.0)) <= 24.5
			var in_body: bool = Geometry2D.is_point_in_polygon(pt, body_poly)
			if in_body or in_front_wheel or in_rear_wheel:
				scoot.set_pixel(px, py, scoot_crop.get_pixel(px, py))
	scoot.save_png(FG_DIR + "/alley_scooter.png")

	# 3. All 9 vertical concrete arcade pillars sharing exact base y=942 (2520x220 strip covering y=724..944)
	var pillars: Image = _new_img(2520, 220)
	var pillar_xs: Array[Vector2i] = [
		Vector2i(22, 54), Vector2i(174, 206), Vector2i(472, 504),
		Vector2i(622, 654), Vector2i(774, 806),
		Vector2i(2006, 2038), Vector2i(2158, 2190), Vector2i(2310, 2342), Vector2i(2460, 2492)
	]
	for px_range in pillar_xs:
		for wy in range(728, 944):
			for wx in range(px_range.x, px_range.y + 1):
				pillars.set_pixel(wx, wy - 724, bg.get_pixel(wx, wy))
	pillars.save_png(FG_DIR + "/alley_corridor_pillars.png")
	print("  [OK] Extracted alley_corridor Y-Sort cutouts (dumpster, scooter & 9 arcade pillars)")


func _keep_largest_component(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var comp: PackedInt32Array = PackedInt32Array()
	comp.resize(w * h)
	comp.fill(-1)
	var best_id: int = -1
	var best_size: int = 0
	var cur_id: int = 0
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a < 0.5 or comp[y * w + x] != -1:
				continue
			var q: Array[Vector2i] = [Vector2i(x, y)]
			comp[y * w + x] = cur_id
			var head: int = 0
			while head < q.size():
				var p: Vector2i = q[head]
				head += 1
				for d in dirs:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var nidx: int = ny * w + nx
						if comp[nidx] == -1 and img.get_pixel(nx, ny).a >= 0.5:
							comp[nidx] = cur_id
							q.append(Vector2i(nx, ny))
			if q.size() > best_size:
				best_size = q.size()
				best_id = cur_id
			cur_id += 1
	var out: Image = _new_img(w, h)
	for y in range(h):
		for x in range(w):
			if comp[y * w + x] == best_id:
				out.set_pixel(x, y, img.get_pixel(x, y))
	return out


func _extract_alley_plaza_fg() -> void:
	var bg: Image = _load_env("alley_game_store_plaza_bg.png")
	if bg == null:
		return

	# Back arcade pillars framing arcade machine, retro window, and open VIDEOJUEGOS doorway (base y=840)
	var pillars: Image = _new_img(1920, 208)
	var pillar_xs: Array[Vector2i] = [
		Vector2i(766, 796), Vector2i(904, 934), Vector2i(1172, 1202),
		Vector2i(1312, 1342), Vector2i(1450, 1480)
	]
	for px_range in pillar_xs:
		for wy in range(638, 842):
			for wx in range(px_range.x, px_range.y + 1):
				pillars.set_pixel(wx, wy - 636, bg.get_pixel(wx, wy))
	pillars.save_png(FG_DIR + "/plaza_store_pillars.png")
	print("  [OK] Extracted alley_game_store_plaza Y-Sort cutout (5 back arcade pillars)")


func _extract_outlined_prop(bg: Image, rect: Rect2i, is_green_dumpster: bool) -> Image:
	var crop: Image = bg.get_region(rect)
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var q: Array[Vector2i] = []
	for x in range(w):
		q.append(Vector2i(x, 0))
		q.append(Vector2i(x, h - 1))
	for y in range(h):
		q.append(Vector2i(0, y))
		q.append(Vector2i(w - 1, y))

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c: Color = crop.get_pixel(p.x, p.y)
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		# Stop cleanly at dark charcoal pixel-art outline
		if lum < 0.26:
			continue
		if is_green_dumpster:
			# Also never penetrate sage/olive green dumpster body
			if c.g > c.r + 0.02 and c.g > c.b + 0.015:
				continue
		else:
			# Stop at red taillight on scooter
			if c.r > 0.54 and c.g < 0.28 and c.b < 0.28:
				continue
			# Don't eat into bright chrome headlight or beige front fender once inside
			var wy: int = rect.position.y + p.y
			if wy < 896 and c.r > 0.72 and c.g > 0.70 and c.b > 0.65:
				continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				q.append(Vector2i(nx, ny))

	return crop


func _extract_mercadona_car(bg: Image, rect: Rect2i, curb_y: int, seed_right_edge: bool) -> Image:
	# Edge-connected flood-fill from top & open sides removing warm terracotta sidewalk tiles,
	# diagonal sidewalk shadow strips, and light curb stone while keeping 100% solid car roofs, glass, mirrors & antenna!
	var crop: Image = bg.get_region(rect)
	var w: int = crop.get_width()
	var h: int = crop.get_height()

	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var q: Array[Vector2i] = []
	for x in range(w):
		q.append(Vector2i(x, 0))
	var max_side_y: int = mini(h, curb_y - rect.position.y)
	for y in range(max_side_y):
		if rect.position.x > 0:
			q.append(Vector2i(0, y))
		if seed_right_edge or (rect.position.x + w < bg.get_width()):
			q.append(Vector2i(w - 1, y))

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var wy: int = rect.position.y + p.y
		if wy >= curb_y:
			continue
		var c: Color = crop.get_pixel(p.x, p.y)
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		# Warm terracotta tile OR warm-grey sidewalk shadow / curb stone (NEVER matches bright white car lum>0.79, dark outline lum<0.36, or red car paint c.g<0.30)
		var is_terracotta: bool = (c.r > c.b + 0.06 and c.g > c.b + 0.02 and c.r > 0.44 and c.g > 0.32)
		var is_sidewalk_shadow_or_curb: bool = (lum >= 0.44 and lum <= 0.74 and c.r >= c.b - 0.01 and (c.r - c.b) <= 0.10 and c.g >= 0.40)
		if not is_terracotta and not is_sidewalk_shadow_or_curb:
			continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				q.append(Vector2i(nx, ny))

	return crop


func _extract_below_terracotta(bg: Image, rect: Rect2i, solid_road_y: int) -> Image:
	# Extracts parked cars at the bottom curb cleanly by flood-filling warm terracotta sidewalk from the top edge!
	var crop: Image = bg.get_region(rect)
	var w: int = crop.get_width()
	var h: int = crop.get_height()

	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
	for y in range(mini(h, solid_road_y - rect.position.y)):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var wy: int = rect.position.y + p.y
		if wy >= solid_road_y:
			continue
		var c: Color = crop.get_pixel(p.x, p.y)
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		# Stop at dark car outline (lum < 0.28) or cool grey/blue car metal
		var is_terracotta_or_curb: bool = (c.r > c.b + 0.08 and lum > 0.36) or (wy >= solid_road_y - 26 and lum > 0.58 and absf(c.r - c.b) < 0.08)
		if not is_terracotta_or_curb:
			continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				queue.append(Vector2i(nx, ny))

	# Also remove pure asphalt road pixels outside cars at the bottom so cars blend cleanly
	for y in range(h):
		var wy: int = rect.position.y + y
		if wy < solid_road_y - 10:
			continue
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			if c.a < 0.5:
				continue
			# Keep car body/wheels; pure flat road strip at very left/right edges can stay opaque safely
	return crop


func _extract_tree_canopy(bg: Image, rect: Rect2i) -> Image:
	# Cleanly extracts the rounded green foliage crown + its dark outline (excluding sandy grass & grey stone around it!)
	var crop: Image = bg.get_region(rect)
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w * h)
	mask.fill(0)

	# Pass 1: mark every foliage green pixel
	for y in range(h):
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			var is_leaf: bool = (c.g > c.r + 0.04 and c.g > c.b + 0.04 and c.g > 0.18)
			if is_leaf:
				mask[y * w + x] = 1

	# Pass 2: include 2px dark outline immediately adjacent to green foliage
	var out: Image = _new_img(w, h)
	for y in range(h):
		for x in range(w):
			var idx: int = y * w + x
			if mask[idx] == 1:
				out.set_pixel(x, y, crop.get_pixel(x, y))
				continue
			var c: Color = crop.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if lum < 0.34:
				var near_leaf: bool = false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1:
							near_leaf = true
							break
					if near_leaf:
						break
				if near_leaf:
					out.set_pixel(x, y, c)
	return out


func _extract_dark_lamppost(bg: Image, rect: Rect2i) -> Image:
	# Cleanly extracts dark charcoal metal park lamppost & glowing lantern head
	var crop: Image = bg.get_region(rect)
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	var cx: float = float(w) * 0.5
	var out: Image = _new_img(w, h)
	for y in range(h):
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var sat: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
			var dx: float = absf(float(x) - cx)
			var keep: bool = false
			if y < 34 and dx <= 16.0:
				# Lamp cap & light bulb
				if lum < 0.42 or (lum > 0.78 and c.r > 0.78 and c.g > 0.74):
					keep = true
			elif dx <= 10.0:
				# Straight dark metal pole shaft & base
				if lum < 0.44 and sat < 0.12:
					keep = true
			if keep:
				out.set_pixel(x, y, c)
	return out
