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
	_extract_route_02_fg()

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


func _extract_route_02_fg() -> void:
	var bg: Image = _load_env("school_route_02_bg.png")
	if bg == null:
		return

	# Bottom Avenida Olímpica curb street trees (exact coordinates from grid_hd_school_route_02_bg.png):
	var tree_specs: Array[Dictionary] = [
		{"name": "route02_tree_1", "rect": Rect2i(296, 980, 140, 134)},  # trunk base y=1174
		{"name": "route02_tree_2", "rect": Rect2i(548, 980, 140, 134)},  # trunk base y=1174
		{"name": "route02_tree_3", "rect": Rect2i(800, 980, 140, 134)},  # trunk base y=1174
		{"name": "route02_tree_4", "rect": Rect2i(1126, 980, 140, 134)}, # trunk base y=1174
		{"name": "route02_tree_5", "rect": Rect2i(1414, 980, 140, 134)}, # trunk base y=1174
	]
	for spec in tree_specs:
		var r: Rect2i = spec["rect"]
		var canopy: Image = _extract_tree_canopy(bg, r)
		canopy.save_png(FG_DIR + "/" + str(spec["name"]) + ".png")

	# Lampposts at Burger King corner + both sides of Calle Granada crosswalk
	var lamp_bk: Image = _extract_dark_lamppost(bg, Rect2i(1176, 628, 36, 128))
	lamp_bk.save_png(FG_DIR + "/route02_lamp_bk.png")
	var lamp_gl: Image = _extract_dark_lamppost(bg, Rect2i(1826, 476, 38, 132))
	lamp_gl.save_png(FG_DIR + "/route02_lamp_granada_l.png")
	var lamp_gr: Image = _extract_dark_lamppost(bg, Rect2i(2116, 622, 38, 138))
	lamp_gr.save_png(FG_DIR + "/route02_lamp_granada_r.png")

	# Bottom curb parked cars along Avenida Olímpica (x=380..1656, y=1150..1240 -> 1276x90)
	var r2_cars: Image = _extract_below_terracotta(bg, Rect2i(380, 1150, 1276, 90), 1200)
	r2_cars.save_png(FG_DIR + "/route02_cars.png")

	print("  [OK] Extracted school_route_02 Y-Sort cutouts (5 street tree canopies + 3 lampposts + curb cars)")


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
