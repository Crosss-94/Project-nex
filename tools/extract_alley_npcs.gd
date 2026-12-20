extends SceneTree

# Extracts the 4 Nano Banana 3 smoking alley NPCs into canonical 128x160 (texel=2px, 0 interior holes) PNGs
# AND prints exact ember tip pixel coordinates for smoke GPUParticles2D + ember PointLight2D!
# Run via: HOME=/tmp godot --headless --script res://tools/extract_alley_npcs.gd

const SRC_SHEET: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/urban_smokers_strip_v2_1797793755043.jpg"
const OUT_DIR: String = "res://assets/sprites/npcs"
const CELL_W: int = 128
const CELL_H: int = 160
const TARGET_H: int = 144
const FEET_Y: int = 152
const TEXEL: int = 2


func _init() -> void:
	print("[NEX AlleyNPCs] Extracting 4 smoking NPCs (128x160, texel=2px, 0 interior holes)...")
	var src: Image = Image.load_from_file(SRC_SHEET)
	if src == null:
		push_error("Missing source sheet: " + SRC_SHEET)
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var cell_w: int = sw / 4

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	for i in range(4):
		var x0: int = i * cell_w
		var w_slice: int = (sw - x0) if i == 3 else cell_w
		var region: Image = src.get_region(Rect2i(x0, 0, w_slice, sh))
		var cell: Image = _extract_clean_npc(region)
		var quantized: Image = _quantize_cell(cell)
		quantized = _repair_interior_holes(quantized)
		var holes: int = _count_interior_holes(quantized)
		var out_path: String = "%s/alley_smoker_%02d.png" % [OUT_DIR, i + 1]
		quantized.save_png(out_path)

		var ember: Vector2i = _find_ember_tip(quantized)
		# StaticNPC renders NPCSprite with offset=(0, -72) and centered=true on 128x160:
		# pixel (px, py) maps to local sprite offset (px - 64, py - 80 - 72) = (px - 64, py - 152)
		var rel_x: int = ember.x - 64
		var rel_y: int = ember.y - 152
		print("  [OK] alley_smoker_%02d.png | holes=%d | ember_px=(%d, %d) | local_offset=Vector2(%d, %d)" % [
			i + 1, holes, ember.x, ember.y, rel_x, rel_y
		])

	print("[NEX AlleyNPCs] Done!")
	quit(0)


func _is_vivid_magenta(c: Color) -> bool:
	return c.r > 0.56 and c.b > 0.56 and c.g < 0.38 and (c.r - c.g) > 0.30 and (c.b - c.g) > 0.30


func _is_bright_interior_magenta(c: Color) -> bool:
	# Strictly bright pure #FF00FF gap between legs/arms (never matches dark burgundy hoodie!)
	return c.r > 0.72 and c.b > 0.72 and c.g < 0.28 and (c.r - c.g) > 0.48 and (c.b - c.g) > 0.48


func _extract_clean_npc(crop: Image) -> Image:
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	crop.convert(Image.FORMAT_RGBA8)

	# 1. Edge-connected flood fill from all 4 borders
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
		if not _is_vivid_magenta(c):
			continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				q.append(Vector2i(nx, ny))

	# 2. Clear enclosed pure neon magenta gaps (e.g. between arm/torso or legs)
	for y in range(h):
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			if c.a > 0.5 and _is_bright_interior_magenta(c):
				crop.set_pixel(x, y, Color(0, 0, 0, 0))

	# 3. 2-pass magenta fringe despill ONLY on pixels touching transparency
	for _pass in range(2):
		var fringe: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c: Color = crop.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var touches_bg: bool = (
					crop.get_pixel(x - 1, y).a < 0.5 or crop.get_pixel(x + 1, y).a < 0.5 or
					crop.get_pixel(x, y - 1).a < 0.5 or crop.get_pixel(x, y + 1).a < 0.5
				)
				if touches_bg and (c.r > c.g + 0.10) and (c.b > c.g + 0.10):
					fringe.append(Vector2i(x, y))
		for pt in fringe:
			var c: Color = crop.get_pixel(pt.x, pt.y)
			if c.r > 0.50 and c.b > 0.50 and c.g < 0.42:
				crop.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))
			else:
				var lum: float = minf(c.g, 0.16)
				crop.set_pixel(pt.x, pt.y, Color(lum, lum, lum * 1.04, 1.0))

	# 4. Trim to opaque bounding box & place cleanly centered on 128x160 with feet at y=152
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if crop.get_pixel(x, y).a > 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	var trimmed: Image = crop.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var scale_f: float = float(TARGET_H) / maxf(1.0, float(trimmed.get_height()))
	var new_w: int = clampi(int(round(float(trimmed.get_width()) * scale_f)), 1, CELL_W - 4)
	var new_h: int = clampi(int(round(float(trimmed.get_height()) * scale_f)), 1, TARGET_H)
	# Preserve aspect ratio if clamped by width
	if float(trimmed.get_width()) * scale_f > float(CELL_W - 4):
		scale_f = float(CELL_W - 4) / float(trimmed.get_width())
		new_w = CELL_W - 4
		new_h = clampi(int(round(float(trimmed.get_height()) * scale_f)), 1, TARGET_H)

	var resized: Image = trimmed.duplicate()
	resized.resize(new_w, new_h, Image.INTERPOLATE_BILINEAR)
	# Snap alpha strictly binary
	for y in range(new_h):
		for x in range(new_w):
			var c: Color = resized.get_pixel(x, y)
			if c.a < 0.5:
				resized.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				resized.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))

	var cell: Image = Image.create(CELL_W, CELL_H, false, Image.FORMAT_RGBA8)
	cell.fill(Color(0, 0, 0, 0))
	var ox: int = (CELL_W - new_w) / 2
	var oy: int = FEET_Y - new_h
	cell.blit_rect_mask(resized, resized, Rect2i(0, 0, new_w, new_h), Vector2i(ox, oy))
	return cell


func _quantize_cell(cell: Image) -> Image:
	var lw: int = CELL_W / TEXEL
	var lh: int = CELL_H / TEXEL
	var out: Image = Image.create(CELL_W, CELL_H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for by in range(lh):
		for bx in range(lw):
			var r_sum: float = 0.0
			var g_sum: float = 0.0
			var b_sum: float = 0.0
			var opaque_cnt: int = 0
			var has_ember: bool = false
			var ember_col: Color = Color(1, 0.45, 0.05, 1)
			for dy in range(TEXEL):
				for dx in range(TEXEL):
					var c: Color = cell.get_pixel(bx * TEXEL + dx, by * TEXEL + dy)
					if c.a >= 0.5:
						opaque_cnt += 1
						r_sum += c.r
						g_sum += c.g
						b_sum += c.b
						# Preserve bright glowing orange ember tip cleanly!
						if c.r > 0.80 and c.g > 0.25 and c.g < 0.72 and c.b < 0.22:
							has_ember = true
							ember_col = Color(c.r, c.g, c.b, 1.0)
			if opaque_cnt >= 2:
				var col: Color = ember_col if has_ember else Color(r_sum / opaque_cnt, g_sum / opaque_cnt, b_sum / opaque_cnt, 1.0)
				for dy in range(TEXEL):
					for dx in range(TEXEL):
						out.set_pixel(bx * TEXEL + dx, by * TEXEL + dy, col)
	return out


func _find_exterior_mask(img: Image) -> PackedByteArray:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ext: PackedByteArray = PackedByteArray()
	ext.resize(w * h)
	ext.fill(0)
	var q: Array[Vector2i] = []
	for x in range(w):
		if img.get_pixel(x, 0).a < 0.5:
			q.append(Vector2i(x, 0))
		if img.get_pixel(x, h - 1).a < 0.5:
			q.append(Vector2i(x, h - 1))
	for y in range(h):
		if img.get_pixel(0, y).a < 0.5:
			q.append(Vector2i(0, y))
		if img.get_pixel(w - 1, y).a < 0.5:
			q.append(Vector2i(w - 1, y))
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		var idx: int = p.y * w + p.x
		if ext[idx] == 1:
			continue
		ext[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and ext[ny * w + nx] == 0:
				if img.get_pixel(nx, ny).a < 0.5:
					q.append(Vector2i(nx, ny))
	return ext


func _repair_interior_holes(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ext: PackedByteArray = _find_exterior_mask(img)
	var out: Image = img.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	# Fill any enclosed small transparent pocket inside silhouette (preserving intentional wide leg gaps > 140px? No, legs touch bottom border!)
	for _iter in range(6):
		var changed: bool = false
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				if out.get_pixel(x, y).a < 0.5 and ext[y * w + x] == 0:
					var r_sum: float = 0.0
					var g_sum: float = 0.0
					var b_sum: float = 0.0
					var cnt: int = 0
					for d in dirs:
						var nc: Color = out.get_pixel(x + d.x, y + d.y)
						if nc.a >= 0.5:
							r_sum += nc.r
							g_sum += nc.g
							b_sum += nc.b
							cnt += 1
					if cnt > 0:
						out.set_pixel(x, y, Color(r_sum / cnt, g_sum / cnt, b_sum / cnt, 1.0))
						changed = true
		if not changed:
			break
	return out


func _count_interior_holes(img: Image) -> int:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ext: PackedByteArray = _find_exterior_mask(img)
	var count: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a < 0.5 and ext[y * w + x] == 0:
				count += 1
	return count


func _find_ember_tip(img: Image) -> Vector2i:
	var best_score: float = -1.0
	var best_pt: Vector2i = Vector2i(64, 72)
	for y in range(30, 115):
		for x in range(CELL_W):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			# Glowing orange-red ember score
			var score: float = (c.r - c.b) * 2.0 + c.r - absf(c.g - 0.45) * 1.6
			if c.r > 0.72 and c.b < 0.25 and score > best_score:
				best_score = score
				best_pt = Vector2i(x, y)
	return best_pt
