extends SceneTree

# Extracts:
# 1. Nano Banana 3 VFX sheets & NEX game box icon (edge-connected magenta flood fill, 2x2 canonical grid, 0 interior holes):
#    - res://assets/sprites/vfx/lightning_strike_sheet.png (1024x576, 4x1 frames of 256x576)
#    - res://assets/sprites/vfx/electric_sparks_sheet.png  (1024x256, 4x1 frames of 256x256)
#    - res://assets/sprites/props/nex_game_box.png         (128x128, 0 interior holes)
# 2. Retro Game Store Interior Y-Sort cutouts (res://assets/environments/fg/):
#    - 3 perspective-sliced central shelf gondolas (6 Z-depth bands each = 18 zero-overlap cutouts!)
#    - Curved wooden counter + glass vitrine + register + CRT monitor (store_counter_fg.png)
#    - Re-extracted back arcade pillars for updated wooden storefront plaza (plaza_store_pillars.png)
#
# Run via: HOME=/tmp godot --headless --script res://tools/extract_vfx_and_store.gd

const BRAIN_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24"
const LIGHTNING_SRC: String = BRAIN_DIR + "/lightning_strike_vfx_sheet_1797798371671.jpg"
const SPARKS_SRC: String = BRAIN_DIR + "/vfx_electric_overload_sheet_1797798375194.jpg"
const NEX_BOX_SRC: String = BRAIN_DIR + "/nex_pc_game_box_icon_1797798369262.jpg"

const VFX_DIR: String = "res://assets/sprites/vfx"
const PROPS_DIR: String = "res://assets/sprites/props"
const FG_DIR: String = "res://assets/environments/fg"


func _init() -> void:
	print("[NEX VFX & Store Extractor] Processing Nano Banana 3 VFX, NEX Box & Store Y-Sort cutouts...")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VFX_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROPS_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FG_DIR))

	_extract_vfx_strip(LIGHTNING_SRC, VFX_DIR + "/lightning_strike_sheet.png", 4, 256, 576, 2, false)
	_extract_vfx_strip(SPARKS_SRC, VFX_DIR + "/electric_sparks_sheet.png", 4, 256, 256, 2, true)
	_extract_nex_box_icon(NEX_BOX_SRC, PROPS_DIR + "/nex_game_box.png")
	_extract_updated_plaza_pillars()
	_extract_store_interior_ysort()

	print("[NEX VFX & Store Extractor] Done!")
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _is_magenta(c: Color) -> bool:
	return c.r > 0.54 and c.b > 0.54 and c.g < 0.44 and (c.r - c.g) > 0.24 and (c.b - c.g) > 0.24


func _remove_magenta_vfx(crop: Image) -> Image:
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	crop.convert(Image.FORMAT_RGBA8)

	# Remove flat magenta everywhere (lightning/sparks have NO magenta pixels, only white/cyan/blue/yellow!)
	for y in range(h):
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			if _is_magenta(c):
				crop.set_pixel(x, y, Color(0, 0, 0, 0))

	# 2-pass magenta halo cleanup on edge pixels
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
				if touches_bg and c.r > c.g + 0.08 and c.b > c.g + 0.08:
					fringe.append(Vector2i(x, y))
		for pt in fringe:
			var c: Color = crop.get_pixel(pt.x, pt.y)
			if c.r > 0.45 and c.b > 0.45 and c.g < 0.52:
				crop.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))
			else:
				# Push tinted blue-magenta edge cleanly to crisp electric blue/cyan
				crop.set_pixel(pt.x, pt.y, Color(minf(c.g, 0.35), clampf(c.g * 1.15, 0.35, 0.95), 1.0, 1.0))
	return crop


func _extract_vfx_strip(src_path: String, out_path: String, cols: int, cw: int, ch: int, texel: int, center_y: bool) -> void:
	var src: Image = Image.load_from_file(src_path)
	if src == null:
		push_error("Missing VFX source: " + src_path)
		return
	src.convert(Image.FORMAT_RGBA8)
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var slice_w: int = sw / cols
	var sheet: Image = _new_img(cw * cols, ch)

	for i in range(cols):
		var x0: int = i * slice_w
		var w_s: int = (sw - x0) if i == cols - 1 else slice_w
		var region: Image = _remove_magenta_vfx(src.get_region(Rect2i(x0, 0, w_s, sh)))

		var min_x: int = w_s
		var min_y: int = sh
		var max_x: int = -1
		var max_y: int = -1
		for y in range(sh):
			for x in range(w_s):
				if region.get_pixel(x, y).a > 0.5:
					if x < min_x: min_x = x
					if y < min_y: min_y = y
					if x > max_x: max_x = x
					if y > max_y: max_y = y
		if max_x < min_x:
			continue

		var trimmed: Image = region.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
		var scale_f: float
		var oy: int
		if center_y:
			# Sparks burst: fit comfortably inside cw x ch centered both axes
			scale_f = minf(float(cw - 12) / float(trimmed.get_width()), float(ch - 12) / float(trimmed.get_height()))
			var nw: int = clampi(int(round(float(trimmed.get_width()) * scale_f)), 2, cw - 4)
			var nh: int = clampi(int(round(float(trimmed.get_height()) * scale_f)), 2, ch - 4)
			var res: Image = trimmed.duplicate()
			res.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
			var cell: Image = _new_img(cw, ch)
			cell.blit_rect_mask(res, res, Rect2i(0, 0, nw, nh), Vector2i((cw - nw) / 2, (ch - nh) / 2))
			cell = _quantize_image(cell, texel)
			sheet.blit_rect_mask(cell, cell, Rect2i(0, 0, cw, ch), Vector2i(i * cw, 0))
		else:
			# Lightning bolt: preserve vertical alignment from top (y=0) to impact bottom (y=ch) using unified height scale!
			scale_f = float(ch) / float(sh)
			var nw: int = clampi(int(round(float(trimmed.get_width()) * scale_f)), 2, cw - 4)
			var nh: int = clampi(int(round(float(trimmed.get_height()) * scale_f)), 2, ch)
			var res: Image = trimmed.duplicate()
			res.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
			var cell: Image = _new_img(cw, ch)
			oy = clampi(int(round(float(min_y) * scale_f)), 0, ch - nh)
			cell.blit_rect_mask(res, res, Rect2i(0, 0, nw, nh), Vector2i((cw - nw) / 2, oy))
			cell = _quantize_image(cell, texel)
			sheet.blit_rect_mask(cell, cell, Rect2i(0, 0, cw, ch), Vector2i(i * cw, 0))

	sheet.save_png(out_path)
	print("  [OK] Saved VFX sheet: %s (%dx%d, %d frames, texel=%dpx)" % [out_path, cw * cols, ch, cols, texel])


func _extract_nex_box_icon(src_path: String, out_path: String) -> void:
	var src: Image = Image.load_from_file(src_path)
	if src == null:
		push_error("Missing NEX box source: " + src_path)
		return
	src.convert(Image.FORMAT_RGBA8)
	var w: int = src.get_width()
	var h: int = src.get_height()

	# Strictly edge-connected magenta flood fill (ZERO interior deletion!)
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
		var c: Color = src.get_pixel(p.x, p.y)
		if not _is_magenta(c):
			continue
		visited[idx] = 1
		src.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				q.append(Vector2i(nx, ny))

	# 2-pass magenta fringe despill on silhouette edge
	for _pass in range(2):
		var fringe: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c: Color = src.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var touches_bg: bool = (
					src.get_pixel(x - 1, y).a < 0.5 or src.get_pixel(x + 1, y).a < 0.5 or
					src.get_pixel(x, y - 1).a < 0.5 or src.get_pixel(x, y + 1).a < 0.5
				)
				if touches_bg and c.r > c.g + 0.10 and c.b > c.g + 0.10:
					fringe.append(Vector2i(x, y))
		for pt in fringe:
			var c: Color = src.get_pixel(pt.x, pt.y)
			if c.r > 0.50 and c.b > 0.50 and c.g < 0.42:
				src.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))
			else:
				var lum: float = minf(c.g, 0.14)
				src.set_pixel(pt.x, pt.y, Color(lum, lum, lum * 1.08, 1.0))

	# Trim & fit cleanly onto 128x128 (texel=2px)
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if src.get_pixel(x, y).a > 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
	var trimmed: Image = src.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var scale_f: float = minf(116.0 / float(trimmed.get_width()), 116.0 / float(trimmed.get_height()))
	var nw: int = clampi(int(round(float(trimmed.get_width()) * scale_f)), 2, 120)
	var nh: int = clampi(int(round(float(trimmed.get_height()) * scale_f)), 2, 120)
	trimmed.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	var out: Image = _new_img(128, 128)
	out.blit_rect_mask(trimmed, trimmed, Rect2i(0, 0, nw, nh), Vector2i((128 - nw) / 2, (128 - nh) / 2))
	out = _quantize_image(out, 2)
	out.save_png(out_path)
	print("  [OK] Saved NEX physical game box icon: %s (128x128, texel=2px)" % out_path)


func _quantize_image(img: Image, texel: int) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var lw: int = w / texel
	var lh: int = h / texel
	var out: Image = _new_img(w, h)
	for by in range(lh):
		for bx in range(lw):
			var r_s: float = 0.0
			var g_s: float = 0.0
			var b_s: float = 0.0
			var cnt: int = 0
			for dy in range(texel):
				for dx in range(texel):
					var c: Color = img.get_pixel(bx * texel + dx, by * texel + dy)
					if c.a >= 0.45:
						cnt += 1
						r_s += c.r
						g_s += c.g
						b_s += c.b
			if cnt >= 2:
				var col: Color = Color(r_s / cnt, g_s / cnt, b_s / cnt, 1.0)
				for dy in range(texel):
					for dx in range(texel):
						out.set_pixel(bx * texel + dx, by * texel + dy, col)
	return out


func _extract_updated_plaza_pillars() -> void:
	var bg: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/environments/alley_game_store_plaza_bg.png"))
	if bg == null:
		return
	bg.convert(Image.FORMAT_RGBA8)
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
	print("  [OK] Updated plaza_store_pillars.png from new wooden storefront plaza")


func _extract_store_interior_ysort() -> void:
	var bg: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/environments/game_store_interior_bg.png"))
	if bg == null:
		push_error("Missing game_store_interior_bg.png")
		return
	bg.convert(Image.FORMAT_RGBA8)

	# 1. Perspective-projected Y-Sort slicing for ALL 3 central wooden shelf gondolas (6 Z-bands each!)
	# Each gondola is defined by its exact 3D-projected corners on 1920x1080:
	#   back_top (y=506), back_floor (y=704), front_top (y=720), front_floor (y=994)
	# Slicing from front-to-back into non-overlapping Z bands ensures 100% real 3D occlusion in EVERY aisle!
	var aisles: Array[Dictionary] = [
		{
			"id": "L",
			"back_x0": 518.0, "back_x1": 620.0,
			"front_x0": 376.0, "front_x1": 506.0,
			"back_top_y": 506.0, "back_bot_y": 706.0,
			"front_top_y": 720.0, "front_bot_y": 996.0,
		},
		{
			"id": "C",
			"back_x0": 778.0, "back_x1": 884.0,
			"front_x0": 714.0, "front_x1": 848.0,
			"back_top_y": 506.0, "back_bot_y": 706.0,
			"front_top_y": 720.0, "front_bot_y": 996.0,
		},
		{
			"id": "R",
			"back_x0": 1038.0, "back_x1": 1138.0,
			"front_x0": 1060.0, "front_x1": 1204.0,
			"back_top_y": 506.0, "back_bot_y": 706.0,
			"front_top_y": 720.0, "front_bot_y": 996.0,
		},
	]

	var num_bands: int = 6
	for a in aisles:
		var aid: String = str(a["id"])
		var min_x: int = int(floor(minf(float(a["back_x0"]), float(a["front_x0"])))) - 4
		var max_x: int = int(ceil(maxf(float(a["back_x1"]), float(a["front_x1"])))) + 4
		var min_y: int = int(floor(float(a["back_top_y"]))) - 4
		var max_y: int = int(ceil(float(a["front_bot_y"]))) + 2
		var rw: int = max_x - min_x
		var rh: int = max_y - min_y

		# Claimed pixel mask (front bands claim pixels first so front endcap/sides cleanly cover back bands!)
		var claimed: PackedByteArray = PackedByteArray()
		claimed.resize(rw * rh)
		claimed.fill(0)

		var band_imgs: Array[Image] = []
		for _b in range(num_bands):
			band_imgs.append(_new_img(rw, rh))

		# Iterate from FRONT (b = num_bands - 1) to BACK (b = 0)
		for b in range(num_bands - 1, -1, -1):
			var t0: float = float(b) / float(num_bands)
			var t1: float = float(b + 1) / float(num_bands)

			var x0_back: float = lerpf(float(a["back_x0"]), float(a["front_x0"]), t0)
			var x1_back: float = lerpf(float(a["back_x1"]), float(a["front_x1"]), t0)
			var y_top_back: float = lerpf(float(a["back_top_y"]), float(a["front_top_y"]), t0)
			var y_bot_back: float = lerpf(float(a["back_bot_y"]), float(a["front_bot_y"]), t0)

			var x0_front: float = lerpf(float(a["back_x0"]), float(a["front_x0"]), t1)
			var x1_front: float = lerpf(float(a["back_x1"]), float(a["front_x1"]), t1)
			var y_top_front: float = lerpf(float(a["back_top_y"]), float(a["front_top_y"]), t1)
			var y_bot_front: float = lerpf(float(a["back_bot_y"]), float(a["front_bot_y"]), t1)

			# Convex 6-point projected hexahedron hull for slice [t0..t1]
			var poly: PackedVector2Array
			if aid == "L":
				poly = PackedVector2Array([
					Vector2(x0_back, y_top_back),
					Vector2(x1_back, y_top_back),
					Vector2(x1_back, y_bot_back),
					Vector2(x1_front, y_bot_front),
					Vector2(x0_front, y_bot_front),
					Vector2(x0_front, y_top_front),
				])
			elif aid == "R":
				poly = PackedVector2Array([
					Vector2(x0_back, y_top_back),
					Vector2(x1_back, y_top_back),
					Vector2(x1_front, y_top_front),
					Vector2(x1_front, y_bot_front),
					Vector2(x0_front, y_bot_front),
					Vector2(x0_back, y_bot_back),
				])
			else:
				# Center aisle nearly symmetric — widen slightly across top/bottom edges
				poly = PackedVector2Array([
					Vector2(minf(x0_back, x0_front), y_top_back),
					Vector2(maxf(x1_back, x1_front), y_top_back),
					Vector2(x1_front, y_top_front),
					Vector2(x1_front, y_bot_front),
					Vector2(x0_front, y_bot_front),
					Vector2(x0_front, y_top_front),
				])
				# Actually exact 8-point envelope of both faces guarantees zero corners missed:
				var top_poly: PackedVector2Array = PackedVector2Array([
					Vector2(x0_back, y_top_back), Vector2(x1_back, y_top_back),
					Vector2(x1_front, y_top_front), Vector2(x0_front, y_top_front)
				])
				var front_poly: PackedVector2Array = PackedVector2Array([
					Vector2(x0_front, y_top_front), Vector2(x1_front, y_top_front),
					Vector2(x1_front, y_bot_front), Vector2(x0_front, y_bot_front)
				])
				var side_l_poly: PackedVector2Array = PackedVector2Array([
					Vector2(x0_back, y_top_back), Vector2(x0_front, y_top_front),
					Vector2(x0_front, y_bot_front), Vector2(x0_back, y_bot_back)
				])
				var side_r_poly: PackedVector2Array = PackedVector2Array([
					Vector2(x1_back, y_top_back), Vector2(x1_front, y_top_front),
					Vector2(x1_front, y_bot_front), Vector2(x1_back, y_bot_back)
				])
				for py in range(rh):
					var wy: float = float(min_y + py) + 0.5
					for px in range(rw):
						if claimed[py * rw + px] == 1:
							continue
						var pt: Vector2 = Vector2(float(min_x + px) + 0.5, wy)
						if (
							Geometry2D.is_point_in_polygon(pt, top_poly) or
							Geometry2D.is_point_in_polygon(pt, front_poly) or
							Geometry2D.is_point_in_polygon(pt, side_l_poly) or
							Geometry2D.is_point_in_polygon(pt, side_r_poly)
						):
							claimed[py * rw + px] = 1
							band_imgs[b].set_pixel(px, py, bg.get_pixel(min_x + px, min_y + py))
				continue

			for py in range(rh):
				var wy: float = float(min_y + py) + 0.5
				for px in range(rw):
					if claimed[py * rw + px] == 1:
						continue
					var pt: Vector2 = Vector2(float(min_x + px) + 0.5, wy)
					if Geometry2D.is_point_in_polygon(pt, poly):
						claimed[py * rw + px] = 1
						band_imgs[b].set_pixel(px, py, bg.get_pixel(min_x + px, min_y + py))

		for b in range(num_bands):
			var y_sort_base: int = int(round(lerpf(float(a["back_bot_y"]), float(a["front_bot_y"]), float(b + 1) / float(num_bands))))
			var fname: String = "%s/store_aisle_%s_%d.png" % [FG_DIR, aid, b]
			band_imgs[b].save_png(fname)
			print("  [OK] %s | origin=(%d, %d) | size=%dx%d | y_sort=%d" % [fname, min_x, min_y, rw, rh, y_sort_base])

	# 2. Curved wooden counter + glass vitrine + cash register + beige CRT monitor (strictly in front of Señor Misterioso!)
	# Covers x=1278..1708, y=464..728 -> 430x264, Y-Sort base y=724
	var cx: int = 1278
	var cy: int = 464
	var cw: int = 430
	var ch: int = 264
	var counter_img: Image = _new_img(cw, ch)
	# Exact polygon tracing the wooden box, cash register, counter front lip (below Señor Misterioso's torso!), CRT monitor & glass base
	var counter_poly: PackedVector2Array = PackedVector2Array([
		Vector2(1280, 480), Vector2(1310, 466), Vector2(1352, 466), Vector2(1366, 514),
		Vector2(1414, 534), Vector2(1426, 558), Vector2(1574, 558), Vector2(1580, 492),
		Vector2(1656, 488), Vector2(1672, 520), Vector2(1690, 560), Vector2(1706, 610),
		Vector2(1706, 724), Vector2(1424, 724), Vector2(1344, 704), Vector2(1280, 560)
	])
	for py in range(ch):
		var wy: float = float(cy + py) + 0.5
		for px in range(cw):
			var pt: Vector2 = Vector2(float(cx + px) + 0.5, wy)
			if Geometry2D.is_point_in_polygon(pt, counter_poly):
				counter_img.set_pixel(px, py, bg.get_pixel(cx + px, cy + py))
	counter_img.save_png(FG_DIR + "/store_counter_fg.png")
	print("  [OK] Extracted store_counter_fg.png (430x264, origin=(1278,464), y_sort=724)")
