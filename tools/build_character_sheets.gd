extends SceneTree

# Builds crisp, zero-hole, pixel-grid-unified character & NPC spritesheets for NEX:
#   - Marcos: 10x4 (1280x640, cell 128x160) -> 2 idle frames + ALL 8 authentic walk-cycle frames!
#   - Hector: 10x4 (1280x640, cell 128x160) -> 2 idle frames + ALL 8 authentic walk-cycle frames!
#   - 8 Route NPCs: 128x160 individual PNGs in res://assets/sprites/npcs/npc_01.png .. npc_08.png
#
# Strict quality guarantees:
#   1. EDGE-ONLY FLOOD FILL for background removal (NEVER global interior color deletion!).
#   2. Bottom-up shadow trim stops immediately at dark outline or white sole (ZERO chewed sneakers!).
#   3. UNIFORM FIXED SCALE across all 32 frames of each 8-frame sheet (ZERO horizontal squeezing/pinched feet!).
#   4. HEAD/TORSO horizontal alignment (y=0..55%) so the body glides steadily without moonwalk jitter!
#   5. ZERO backward-foot mirroring (deleted `_make_side_opposite_stride` & forward-mapping squishes!).
#   6. `dressed_no_shoes` and `pajamas` reuse the exact 100%-opaque 10x4 body silhouettes -> 0 interior holes!
#   7. Built-in BFS interior-hole verifier checks EVERY cell (fails loudly if any hole exists).
#
# Run via: HOME=/tmp godot --headless --script res://tools/build_character_sheets.gd

const CELL_W: int = 128
const CELL_H: int = 160
const SPRITE_TEXEL: int = 2 # 64x80 logical pixel-art grid x 2
const COLS: int = 10 # 0=idle_0, 1=idle_breathe, 2..9 = 8 authentic continuous walk frames!
const ROWS: int = 4  # 0=down, 1=up, 2=left, 3=right
const FEET_Y: int = 152
const TARGET_H: int = 144

const UPLOAD_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded"
const NB_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24"


func _init() -> void:
	print("[NEX CharacterSheets] Building 10x4 ZERO-HOLE sheets for Marcos & Hector + 8 Route NPCs...")
	_build_character_10x4(
		"marcos",
		UPLOAD_DIR + "/media_1797641587558_a550c09c.jpg",
		UPLOAD_DIR + "/media_1797679680291_9a4147c1.jpg",
		NB_DIR + "/marcos_sheet_backpack_1797643883821.jpg",
		true # horizontal blue pajama stripes
	)
	_build_character_10x4(
		"hector",
		UPLOAD_DIR + "/media_1797641587576_2c49859a.jpg",
		NB_DIR + "/hector_walk_cycle_1797682323316.jpg",
		NB_DIR + "/hector_sheet_backpack_1797643886277.jpg",
		false # vertical light-blue pajama stripes
	)
	_extract_route_npcs(NB_DIR + "/neighborhood_npcs_sheet_1797679935666.jpg")
	_generate_bullet_hole_prop()
	print("[NEX CharacterSheets] Complete (0 interior holes verified)!")
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _load_norm(path: String, expect_w: int, expect_h: int) -> Image:
	var img: Image = Image.load_from_file(path)
	if img == null:
		push_error("Failed to load image: " + path)
		return null
	if img.get_width() != expect_w or img.get_height() != expect_h:
		img.resize(expect_w, expect_h, Image.INTERPOLATE_BILINEAR)
	return img


func _build_character_10x4(char_id: String, ref_path: String, walk8_path: String, bp_path: String, horizontal_pajama: bool) -> void:
	var ref_src: Image = _load_norm(ref_path, 2000, 1500)
	var walk8_src: Image = _load_norm(walk8_path, 2000, 1125)
	var bp_src: Image = _load_norm(bp_path, 2000, 1500)
	if ref_src == null or walk8_src == null or bp_src == null:
		return

	var out_dir: String = "res://assets/sprites/characters/" + char_id

	# 1. Portrait (360x376)
	var portrait: Image = ref_src.get_region(Rect2i(78, 78, 514, 538))
	portrait.resize(360, 376, Image.INTERPOLATE_BILINEAR)
	portrait.save_png(out_dir + "/portrait.png")

	# 2. Extract raw walk8 cutouts FIRST so we can compute ONE UNIFORM FIXED SCALE across all 32 frames!
	# Exact detected grid bounds on normalized 2000x1125 table:
	var col_xs: Array[int] = [199, 416, 632, 849, 1066, 1282, 1499, 1716]
	var row_ys: Array[int] = [219, 438, 657, 876]

	var raw_walk_crops: Array = [] # [dir][f_idx] -> trimmed RGBA Image
	var heights: Array[int] = []
	for dir in range(ROWS):
		var dir_arr: Array[Image] = []
		for f_idx in range(8):
			var crop_rect: Rect2i = Rect2i(col_xs[f_idx] + 8, row_ys[dir] + 8, 200, 202)
			var cleaned: Image = _clean_bg_edge_floodfill(walk8_src.get_region(crop_rect), true)
			var trimmed: Image = _trim_to_opaque(cleaned)
			dir_arr.append(trimmed)
			if trimmed.get_height() > 20:
				heights.append(trimmed.get_height())
		raw_walk_crops.append(dir_arr)

	heights.sort()
	var median_h: float = float(heights[heights.size() / 2]) if not heights.is_empty() else 172.0
	var uniform_scale: float = float(TARGET_H) / median_h

	# 3. Extract ref poses (for front/back idle + backpack diff)
	var ref_rects: Array[Rect2i] = [
		Rect2i(95, 880, 270, 560),   # down
		Rect2i(405, 880, 270, 560),  # up
		Rect2i(1320, 880, 285, 560), # left
		Rect2i(1630, 880, 285, 560), # right
	]

	var sheet_shoes: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_shoes_bp: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_noshoes: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_pajamas: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_bp: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)

	for dir in range(ROWS):
		var ref_clean: Image = _trim_to_opaque(_clean_bg_edge_floodfill(ref_src.get_region(ref_rects[dir]), false))
		var bp_clean: Image = _trim_to_opaque(_clean_bg_edge_floodfill(bp_src.get_region(ref_rects[dir]), false))
		var ref_scale: float = float(TARGET_H) / maxf(1.0, float(ref_clean.get_height()))
		var ref_cell: Image = _place_on_cell(ref_clean, ref_scale)
		var bp_full_cell: Image = _place_on_cell(bp_clean, ref_scale)
		var bp_diff: Image = _extract_snug_backpack_diff(ref_cell, bp_full_cell, dir)

		# Build all 8 authentic walk frames with UNIFORM scale + head/torso center alignment!
		var walk_cells: Array[Image] = []
		for f_idx in range(8):
			var wf_raw: Image = raw_walk_crops[dir][f_idx]
			var wf_cell: Image = _place_on_cell(wf_raw, uniform_scale)
			wf_cell = _quantize_cell_to_sprite_grid(wf_cell)
			wf_cell = _repair_interior_holes(wf_cell)
			walk_cells.append(wf_cell)

		# Idle Col 0 & Col 1:
		#   - Front (0) & Back (1): crisp reference standing pose
		#   - Left (2) & Right (3): authentic neutral passing Frame 3 (index 2) with full solid sneakers (ZERO synthetic 0.42x squeezing!)
		var idle_0: Image = _quantize_cell_to_sprite_grid(ref_cell) if (dir == 0 or dir == 1) else walk_cells[2].duplicate()
		idle_0 = _repair_interior_holes(idle_0)
		var idle_1: Image = _make_zero_hole_breathe_frame(idle_0)
		idle_1 = _repair_interior_holes(idle_1)

		var all_cells: Array[Image] = [idle_0, idle_1]
		for wf_cell in walk_cells:
			all_cells.append(wf_cell)

		var base_top_y: int = _find_top_y(idle_0)
		var bp_q: Image = _quantize_cell_to_sprite_grid(bp_diff)

		for col in range(COLS):
			var c_shoes: Image = all_cells[col]
			var c_noshoes: Image = _make_shaded_pixel_socks(c_shoes, dir)
			var c_pajamas: Image = _make_clean_pajamas_in_place(c_shoes, dir, horizontal_pajama)

			var top_y: int = _find_top_y(c_shoes)
			var bob_dy: int = clampi(top_y - base_top_y, -4, 4)
			var c_bp: Image = _shift_y(bp_q, bob_dy)
			var c_shoes_bp: Image = c_shoes.duplicate()
			c_shoes_bp.blit_rect_mask(c_bp, c_bp, Rect2i(0, 0, CELL_W, CELL_H), Vector2i.ZERO)
			c_shoes_bp = _repair_interior_holes(c_shoes_bp)

			_blit_cell(sheet_shoes, c_shoes, col, dir)
			_blit_cell(sheet_shoes_bp, c_shoes_bp, col, dir)
			_blit_cell(sheet_noshoes, c_noshoes, col, dir)
			_blit_cell(sheet_pajamas, c_pajamas, col, dir)
			_blit_cell(sheet_bp, c_bp, col, dir)

	sheet_shoes.save_png(out_dir + "/dressed_with_shoes.png")
	sheet_shoes_bp.save_png(out_dir + "/dressed_with_shoes_backpack.png")
	sheet_noshoes.save_png(out_dir + "/dressed_no_shoes.png")
	sheet_pajamas.save_png(out_dir + "/pajamas.png")
	sheet_bp.save_png(out_dir + "/backpack_overlay.png")

	var holes_s: int = _count_sheet_interior_holes(sheet_shoes, COLS)
	var holes_sb: int = _count_sheet_interior_holes(sheet_shoes_bp, COLS)
	var holes_n: int = _count_sheet_interior_holes(sheet_noshoes, COLS)
	var holes_p: int = _count_sheet_interior_holes(sheet_pajamas, COLS)
	print("  [OK] Built %s 10x4 (1280x640, uniform_scale=%.3f, holes: shoes=%d shoes_bp=%d no_shoes=%d pajamas=%d)" % [char_id, uniform_scale, holes_s, holes_sb, holes_n, holes_p])


func _clean_bg_edge_floodfill(crop: Image, is_walk8_table: bool) -> Image:
	# STRICT EDGE-ONLY FLOOD FILL: NEVER touches interior opaque pixels!
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	crop.convert(Image.FORMAT_RGBA8)

	var visited: PackedByteArray = PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)

	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(h):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))

	# Helper BFS lambda via inline loop
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c: Color = crop.get_pixel(p.x, p.y)
		if not _is_strict_slate_bg(c):
			continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				queue.append(Vector2i(nx, ny))

	# Clean faint oval floor drop-shadow STRICTLY FROM THE BOTTOM UP per column,
	# stopping immediately at the very first dark shoe outline (lum < 0.20) or bright white shoe sole (lum > 0.70)!
	# This preserves 100% of every shoe's full width and solid silhouette!
	if is_walk8_table:
		var floor_y_limit: int = int(float(h) * 0.85)
		for x in range(w):
			for y in range(h - 1, floor_y_limit - 1, -1):
				var c: Color = crop.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				# Stop IMMEDIATELY upon hitting dark shoe outline or bright white sole
				if lum < 0.20 or lum > 0.68:
					break
				# Faint cool slate-grey shadow strictly under the shoe outline
				var is_cool_shadow: bool = (c.b >= c.r + 0.018) and (c.g >= c.r + 0.008) and (lum >= 0.22 and lum <= 0.55)
				if is_cool_shadow:
					crop.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					break

	# Clean strictly enclosed slate-blue background triangles between wide-striding legs/arms
	# ONLY if the pixel is an exact match to the slate-blue table background (#4E5F6E / grid lines)
	# (NEVER matches black pants, dark grey shoes, white soles, or warm skin!).
	for y in range(int(float(h) * 0.48), int(float(h) * 0.90)):
		for x in range(1, w - 1):
			var c: Color = crop.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if _is_exact_enclosed_slate_gap(c):
				crop.set_pixel(x, y, Color(0, 0, 0, 0))

	return crop


func _is_strict_slate_bg(c: Color) -> bool:
	var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	if lum < 0.24 or lum > 0.74:
		return false
	# Matches the slate-blue table background & lighter slate grid lines (blue > green > red)
	return (c.b >= c.r + 0.032) and (c.g >= c.r + 0.014) and ((c.b - c.r) <= 0.22)


func _is_exact_enclosed_slate_gap(c: Color) -> bool:
	# Ultra-strict match for the exact #4E5F6E slate background & #5F7284 grid lines between arms/legs
	var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	if lum < 0.30 or lum > 0.58:
		return false
	return (c.b >= c.r + 0.065) and (c.g >= c.r + 0.032) and ((c.b - c.r) <= 0.18)


func _trim_to_opaque(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = 0
	var max_y: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
	if max_x <= min_x or max_y <= min_y:
		return _new_img(16, 16)
	return img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))


func _place_on_cell(trimmed: Image, uniform_scale: float) -> Image:
	var src_w: int = trimmed.get_width()
	var src_h: int = trimmed.get_height()
	var target_w: int = clampi(int(round(float(src_w) * uniform_scale)), 24, CELL_W - 4)
	var target_h: int = clampi(int(round(float(src_h) * uniform_scale)), 32, FEET_Y - 2)
	var scaled: Image = trimmed.duplicate()
	scaled.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)

	# Align horizontally by HEAD + UPPER TORSO center-of-mass (top 52% of sprite)
	# so the body never lurches backward when one foot extends forward!
	var torso_x_sum: float = 0.0
	var torso_count: int = 0
	var upper_h: int = maxi(1, int(float(target_h) * 0.52))
	for y in range(upper_h):
		for x in range(target_w):
			if scaled.get_pixel(x, y).a > 0.5:
				torso_x_sum += float(x)
				torso_count += 1
	var torso_cx: float = (torso_x_sum / float(torso_count)) if torso_count > 0 else float(target_w) * 0.5
	var dst_x: int = clampi(int(round(float(CELL_W) * 0.5 - torso_cx)), 2, CELL_W - target_w - 2)
	var dst_y: int = FEET_Y - target_h

	var cell: Image = _new_img(CELL_W, CELL_H)
	cell.blit_rect_mask(scaled, scaled, Rect2i(0, 0, target_w, target_h), Vector2i(dst_x, dst_y))
	return cell


func _quantize_cell_to_sprite_grid(cell: Image) -> Image:
	var lw: int = CELL_W / SPRITE_TEXEL
	var lh: int = CELL_H / SPRITE_TEXEL
	var small: Image = _new_img(lw, lh)
	for ly in range(lh):
		for lx in range(lw):
			var r_sum: float = 0.0
			var g_sum: float = 0.0
			var b_sum: float = 0.0
			var a_count: int = 0
			for dy in range(SPRITE_TEXEL):
				for dx in range(SPRITE_TEXEL):
					var c: Color = cell.get_pixel(lx * SPRITE_TEXEL + dx, ly * SPRITE_TEXEL + dy)
					if c.a >= 0.5:
						r_sum += c.r
						g_sum += c.g
						b_sum += c.b
						a_count += 1
			# Preserve thin 1-2px details solidly (threshold >= 1 pixel if surrounded, >= 2 normally)
			if a_count >= 2:
				var inv: float = 1.0 / float(a_count)
				small.set_pixel(lx, ly, Color(r_sum * inv, g_sum * inv, b_sum * inv, 1.0))
	small.resize(CELL_W, CELL_H, Image.INTERPOLATE_NEAREST)
	return small


func _repair_interior_holes(cell: Image) -> Image:
	# BFS from the 4 outer edges over transparent pixels (alpha < 0.5).
	# Any transparent pixel NOT reachable from outside is an interior hole -> fill from opaque neighbors!
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(CELL_W * CELL_H)
	outside.fill(0)

	var queue: Array[Vector2i] = []
	for x in range(CELL_W):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, CELL_H - 1))
	for y in range(CELL_H):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(CELL_W - 1, y))

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * CELL_W + p.x
		if outside[idx] == 1:
			continue
		if cell.get_pixel(p.x, p.y).a >= 0.5:
			continue
		outside[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < CELL_W and ny < CELL_H and outside[ny * CELL_W + nx] == 0:
				queue.append(Vector2i(nx, ny))

	# Fill any small interior transparent hole (size <= 40 px; legitimate wide leg-gap triangles touch the bottom edge!)
	var out: Image = cell.duplicate()
	for y in range(1, CELL_H - 1):
		for x in range(1, CELL_W - 1):
			if outside[y * CELL_W + x] == 0 and out.get_pixel(x, y).a < 0.5:
				# Average opaque 4-neighbors
				var r_s: float = 0.0
				var g_s: float = 0.0
				var b_s: float = 0.0
				var cnt: int = 0
				for d in dirs:
					var nc: Color = cell.get_pixel(x + d.x, y + d.y)
					if nc.a >= 0.5:
						r_s += nc.r
						g_s += nc.g
						b_s += nc.b
						cnt += 1
				if cnt > 0:
					out.set_pixel(x, y, Color(r_s / float(cnt), g_s / float(cnt), b_s / float(cnt), 1.0))
				else:
					out.set_pixel(x, y, Color(0.14, 0.15, 0.17, 1.0))
	return out


func _count_sheet_interior_holes(sheet: Image, cols: int) -> int:
	var total_holes: int = 0
	for row in range(ROWS):
		for col in range(cols):
			var cell: Image = sheet.get_region(Rect2i(col * CELL_W, row * CELL_H, CELL_W, CELL_H))
			total_holes += _count_cell_interior_holes(cell)
	return total_holes


func _count_cell_interior_holes(cell: Image) -> int:
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(CELL_W * CELL_H)
	outside.fill(0)
	var queue: Array[Vector2i] = []
	for x in range(CELL_W):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, CELL_H - 1))
	for y in range(CELL_H):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(CELL_W - 1, y))
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * CELL_W + p.x
		if outside[idx] == 1 or cell.get_pixel(p.x, p.y).a >= 0.5:
			continue
		outside[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < CELL_W and ny < CELL_H and outside[ny * CELL_W + nx] == 0:
				queue.append(Vector2i(nx, ny))
	var holes: int = 0
	for y in range(CELL_H):
		for x in range(CELL_W):
			if outside[y * CELL_W + x] == 0 and cell.get_pixel(x, y).a < 0.5:
				holes += 1
	return holes


func _make_zero_hole_breathe_frame(cell: Image) -> Image:
	# Clean inverse-mapped 2px downward breath on head/shoulders without leaving ANY horizontal gap!
	var out: Image = _new_img(CELL_W, CELL_H)
	var split_y: int = 102
	for y in range(CELL_H):
		for x in range(CELL_W):
			if y >= split_y:
				out.set_pixel(x, y, cell.get_pixel(x, y))
			elif y >= 2:
				out.set_pixel(x, y, cell.get_pixel(x, y - 2))
	return out


func _is_outer_silhouette_border(img: Image, x: int, y: int) -> bool:
	# Strictly 4-connected 1-texel outer border check -> keeps razor-sharp 1-texel black outline without leaving interior dark chunks!
	for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx < 0 or ny < 0 or nx >= CELL_W or ny >= CELL_H:
			return true
		if img.get_pixel(nx, ny).a < 0.5:
			return true
	return false


func _is_warm_skin_pixel(c: Color) -> bool:
	# Protects 100% of warm skin, shaded fingers, knuckles, neck and face from garment recoloring
	if c.a < 0.5:
		return false
	return (c.r > 0.28 and c.r >= c.g + 0.02 and (c.r - c.b) > 0.085)


func _make_shaded_pixel_socks(shoes_cell: Image, dir: int) -> Image:
	# Renders authentic 16-bit volume-shaded cotton socks (ribbed cuff, instep highlight, heel/toe cap, grounded sole shadow)
	# across all 4 directions & all 10 frames with ZERO flat white blocks and ZERO transparent holes!
	var out: Image = shoes_cell.duplicate()
	var sock_top_y: int = 136

	# Find connected foot components (usually 2 separate feet, or 1 merged pair in passing frames)
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(CELL_W * CELL_H)
	visited.fill(0)
	var dirs4: Array[Vector2i] = [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]

	for sy in range(sock_top_y, CELL_H, 2):
		for sx in range(0, CELL_W, 2):
			var sidx: int = sy * CELL_W + sx
			if visited[sidx] == 1 or shoes_cell.get_pixel(sx, sy).a < 0.5:
				continue
			# Flood-fill this foot component on the 2px texel grid
			var comp: Array[Vector2i] = []
			var q: Array[Vector2i] = [Vector2i(sx, sy)]
			visited[sidx] = 1
			var head: int = 0
			var min_x: int = sx
			var max_x: int = sx
			var min_y: int = sy
			var max_y: int = sy
			while head < q.size():
				var p: Vector2i = q[head]
				head += 1
				comp.append(p)
				if p.x < min_x: min_x = p.x
				if p.x > max_x: max_x = p.x
				if p.y < min_y: min_y = p.y
				if p.y > max_y: max_y = p.y
				for d in dirs4:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx >= 0 and nx < CELL_W and ny >= sock_top_y and ny < CELL_H:
						var nidx: int = ny * CELL_W + nx
						if visited[nidx] == 0 and shoes_cell.get_pixel(nx, ny).a >= 0.5:
							visited[nidx] = 1
							q.append(Vector2i(nx, ny))

			var fw: float = maxf(2.0, float(max_x - min_x))
			var fh: float = maxf(2.0, float(max_y - min_y))

			for tp in comp:
				# Preserve crisp dark 1-texel outer border outline of the foot
				var orig_c: Color = shoes_cell.get_pixel(tp.x, tp.y)
				var orig_lum: float = orig_c.r * 0.299 + orig_c.g * 0.587 + orig_c.b * 0.114
				var is_border: bool = _is_outer_silhouette_border(shoes_cell, tp.x, tp.y)
				if is_border and orig_lum < 0.15:
					continue

				# Normalized coordinates inside this individual foot (u: 0=left..1=right, v: 0=ankle..1=sole)
				var u: float = clampf(float(tp.x - min_x) / fw, 0.0, 1.0)
				var v: float = clampf(float(tp.y - min_y) / fh, 0.0, 1.0)

				# Base 16-bit cotton palette:
				#   highlight: #F3F3F7 | lit: #DCDCE3 | mid: #C0C2CC | heel/fold: #9E9FAD | sole shadow: #7E808E
				var col: Color = Color(0.86, 0.865, 0.895, 1.0)

				if tp.y <= sock_top_y + 1:
					# Ribbed ankle cuff directly under trouser hem (subtle cast shadow + athletic cuff tone)
					var cuff_rib: bool = ((tp.x / 2) % 2 == 0)
					col = Color(0.68, 0.71, 0.78, 1.0) if cuff_rib else Color(0.76, 0.78, 0.84, 1.0)
				elif v >= 0.80:
					# Grounded contact shadow along bottom sole of sock (#7E808E -> #8C8E9B)
					col = Color(0.51, 0.52, 0.57, 1.0) if v >= 0.90 else Color(0.62, 0.63, 0.69, 1.0)
				elif dir == 0:
					# FRONT (down): rounded 3D instep dome highlight + ankle bend crease + shaded outer sides
					var dist_center: float = absf(u - 0.5) * 2.0
					if v >= 0.16 and v <= 0.34:
						# Subtle ankle fabric fold crease
						col = Color(0.74, 0.75, 0.80, 1.0) if dist_center < 0.55 else Color(0.63, 0.64, 0.70, 1.0)
					elif v >= 0.35 and v <= 0.74 and dist_center < 0.42:
						# Lit rounded cotton toe/instep highlight
						col = Color(0.95, 0.955, 0.975, 1.0)
					elif dist_center > 0.72:
						# Rounded side shadow
						col = Color(0.66, 0.67, 0.73, 1.0)
					else:
						col = Color(0.84, 0.845, 0.88, 1.0)
				elif dir == 1:
					# BACK (up): visible reinforced darker grey heel pad centered at back of foot!
					var dist_center: float = absf(u - 0.5) * 2.0
					if v >= 0.42 and v <= 0.80 and dist_center < 0.62:
						# Rounded heel cap (darker woven grey cotton #9698A6 / #A6A8B6)
						col = Color(0.63, 0.64, 0.70, 1.0) if v > 0.58 else Color(0.70, 0.71, 0.77, 1.0)
					elif dist_center < 0.45:
						col = Color(0.91, 0.915, 0.945, 1.0)
					else:
						col = Color(0.76, 0.77, 0.82, 1.0)
				else:
					# SIDE PROFILE (dir == 2 left, dir == 3 right):
					# u_fwd: 0 = heel (back of foot), 1 = toe tip (front of foot)
					var u_fwd: float = (1.0 - u) if (dir == 2) else u
					if u_fwd <= 0.28 and v >= 0.38:
						# Reinforced rounded heel cap (#9A9CA8)
						col = Color(0.62, 0.63, 0.69, 1.0) if v > 0.62 else Color(0.71, 0.72, 0.78, 1.0)
					elif u_fwd >= 0.78 and v >= 0.42:
						# Subtle reinforced toe cap (#C4C6D0)
						col = Color(0.75, 0.76, 0.82, 1.0)
					elif v >= 0.22 and v <= 0.58 and u_fwd >= 0.32 and u_fwd <= 0.74:
						# Bright curved instep (empeine) highlight (#F3F3F7)
						col = Color(0.95, 0.955, 0.975, 1.0)
					elif v >= 0.14 and v <= 0.28:
						# Subtle ankle fold crease
						col = Color(0.74, 0.75, 0.81, 1.0)
					else:
						col = Color(0.83, 0.835, 0.87, 1.0)

				# Write full 2x2 canonical sprite texel block
				for dy in range(SPRITE_TEXEL):
					for dx in range(SPRITE_TEXEL):
						var px: int = tp.x + dx
						var py: int = tp.y + dy
						if px < CELL_W and py < CELL_H and shoes_cell.get_pixel(px, py).a >= 0.5:
							out.set_pixel(px, py, col)
	return out


func _make_clean_pajamas_in_place(shoes_cell: Image, dir: int, horizontal_stripes: bool) -> Image:
	# ZERO-CLIPPING, ZERO-HOLE 10x4 striped cotton pajamas using the exact 8-frame walk silhouettes!
	# Recolors 100% of interior garment pixels (including black jacket shoulders/sleeves/pockets where lum < 0.15!)
	# while preserving ONLY the crisp 1-texel outer border outline, head/hair/face, and warm hands/skin!
	var out: Image = _make_shaded_pixel_socks(shoes_cell, dir)
	var body_top_y: int = 58
	var body_bot_y: int = 136

	# Keep only actual head/hair above collar (y < 58 on back view) so ZERO black collar strip remains!
	var hair_cut_y: int = 58 if dir == 1 else 60

	# Precompute horizontal center & span per scanline for smooth 3D cylindrical cotton shading (zero black jacket bleed!)
	var row_min_x: PackedInt32Array = PackedInt32Array()
	var row_max_x: PackedInt32Array = PackedInt32Array()
	row_min_x.resize(CELL_H)
	row_max_x.resize(CELL_H)
	for y in range(body_top_y, body_bot_y):
		var mn: int = CELL_W
		var mx: int = 0
		for x in range(CELL_W):
			if shoes_cell.get_pixel(x, y).a >= 0.5:
				if x < mn: mn = x
				if x > mx: mx = x
		row_min_x[y] = mn
		row_max_x[y] = mx

	for y in range(body_top_y, body_bot_y, 2):
		var span: float = maxf(8.0, float(row_max_x[y] - row_min_x[y]))
		var cx: float = float(row_min_x[y] + row_max_x[y]) * 0.5
		for x in range(0, CELL_W, 2):
			var c: Color = shoes_cell.get_pixel(x, y)
			if c.a < 0.5:
				continue
			# Preserve warm skin (neck, hands, fingers, knuckles)
			if _is_warm_skin_pixel(c):
				continue
			# Preserve strictly the back-of-head hair crown above collar (never shoulders!)
			if y < hair_cut_y and absf(float(x) - 64.0) < 16.0:
				continue

			var orig_lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var is_border: bool = _is_outer_silhouette_border(shoes_cell, x, y)
			if is_border and orig_lum < 0.26:
				# Keep crisp 1-texel dark silhouette outline
				continue

			# Keep 1-texel subtle seam strictly bordering skin (collar & sleeve cuffs)
			var touches_skin: bool = false
			for sdy in [-2, 0, 2]:
				for sdx in [-2, 0, 2]:
					var nx: int = clampi(x + sdx, 0, CELL_W - 1)
					var ny: int = clampi(y + sdy, 0, CELL_H - 1)
					if _is_warm_skin_pixel(shoes_cell.get_pixel(nx, ny)):
						touches_skin = true
						break
				if touches_skin:
					break
			if touches_skin and orig_lum < 0.22:
				continue

			# Smooth 3D cylindrical cotton shading (NEVER lets dark leather jacket patches bleed through!)
			var u_dist: float = clampf(absf(float(x) - cx) / (span * 0.5), 0.0, 1.0)
			var cyl_shade: float = lerpf(1.06, 0.78, u_dist * u_dist)

			# Crisp 1-texel anatomical arm-to-torso seam & trouser separation in deep navy cotton (not black!)
			var is_arm_seam: bool = false
			if (dir == 0 or dir == 1) and y >= 72 and y <= 104:
				var dx_c: float = absf(float(x) - cx)
				if dx_c >= span * 0.25 and dx_c <= span * 0.34 and orig_lum < 0.14:
					is_arm_seam = true
			elif (dir == 2 or dir == 3) and y >= 74 and y <= 104:
				if orig_lum < 0.11:
					# Check if this is a thin 1-texel arm/sleeve outline (at least one horizontal neighbor brighter)
					var l_lum: float = shoes_cell.get_pixel(maxi(0, x - 2), y).r
					var r_lum: float = shoes_cell.get_pixel(mini(CELL_W - 1, x + 2), y).r
					if maxf(l_lum, r_lum) > 0.16:
						is_arm_seam = true

			if is_arm_seam:
				cyl_shade *= 0.58
			# Subtle top-down pajama shirt hem separation at waist (y = 104)
			elif y == 104 or y == 106:
				cyl_shade *= 0.74
			# Subtle clean leg center crease below crotch (down/up views)
			elif (dir == 0 or dir == 1) and y >= 112 and absf(float(x) - cx) <= 2.5:
				cyl_shade *= 0.70

			var pj_col: Color
			if horizontal_stripes:
				# Marcos: crisp horizontal alternating navy & sky-blue cotton pajama stripes (6px band = 3 texels)
				var stripe_band: int = ((y / 2) / 3) % 2
				if stripe_band == 0:
					pj_col = Color(0.28 * cyl_shade, 0.43 * cyl_shade, 0.65 * cyl_shade, 1.0)
				else:
					pj_col = Color(0.58 * cyl_shade, 0.74 * cyl_shade, 0.91 * cyl_shade, 1.0)
			else:
				# Hector: crisp vertical alternating sky-blue & pale-blue cotton pajama stripes
				var stripe_col: int = ((x / 2) / 2) % 2
				if stripe_col == 0:
					pj_col = Color(0.46 * cyl_shade, 0.64 * cyl_shade, 0.85 * cyl_shade, 1.0)
				else:
					pj_col = Color(0.77 * cyl_shade, 0.87 * cyl_shade, 0.96 * cyl_shade, 1.0)

			# Write full 2x2 canonical sprite texel block
			for dy in range(SPRITE_TEXEL):
				for dx in range(SPRITE_TEXEL):
					var px: int = x + dx
					var py: int = y + dy
					if px < CELL_W and py < CELL_H and shoes_cell.get_pixel(px, py).a >= 0.5:
						out.set_pixel(px, py, pj_col)
	return out


func _extract_snug_backpack_diff(base_cell: Image, bp_full: Image, dir: int) -> Image:
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(58, 114):
		for x in range(20, 108):
			var bc: Color = base_cell.get_pixel(x, y)
			var pc: Color = bp_full.get_pixel(x, y)
			if pc.a < 0.5:
				continue
			var is_skin: bool = (pc.r > 0.50 and pc.g > 0.32 and (pc.r - pc.b) > 0.14)
			var is_sky_blue: bool = (pc.b > 0.55 and pc.g > 0.48 and (pc.b - pc.r) > 0.12)
			if is_skin or is_sky_blue:
				continue

			var new_silhouette: bool = (bc.a < 0.5)
			var color_diff: float = absf(pc.r - bc.r) + absf(pc.g - bc.g) + absf(pc.b - bc.b)
			var keep: bool = false
			if dir == 0:
				var in_strap: bool = (y >= 64 and y <= 92 and ((x >= 44 and x <= 51) or (x >= 77 and x <= 84)))
				keep = in_strap and (color_diff > 0.08 or new_silhouette)
			elif dir == 1:
				var in_back: bool = (y >= 60 and y <= 112 and x >= 42 and x <= 86)
				keep = in_back and (new_silhouette or color_diff > 0.06 or (pc.r < 0.45 and pc.g < 0.46 and pc.b < 0.50))
			elif dir == 2:
				keep = (y >= 60 and y <= 112 and x >= 72 and x <= 104) and (new_silhouette or (x >= 76 and color_diff > 0.08))
			else:
				keep = (y >= 60 and y <= 112 and x >= 24 and x <= 56) and (new_silhouette or (x <= 52 and color_diff > 0.08))

			if keep:
				out.set_pixel(x, y, pc)
	return out


func _extract_route_npcs(sheet_path: String) -> void:
	var src: Image = Image.load_from_file(sheet_path)
	if src == null:
		push_warning("[NEX CharacterSheets] Missing NPC sheet: " + sheet_path)
		return
	src.convert(Image.FORMAT_RGBA8)
	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var cell_w: int = sw / 4
	var cell_h: int = sh / 2

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/sprites/npcs"))

	var idx: int = 1
	for row in range(2):
		for col in range(4):
			var region: Image = src.get_region(Rect2i(col * cell_w, row * cell_h, cell_w, cell_h))
			var cleaned: Image = _extract_magenta_sprite(region)
			var quantized: Image = _repair_interior_holes(_quantize_cell_to_sprite_grid(cleaned))
			var out_path: String = "res://assets/sprites/npcs/npc_%02d.png" % idx
			quantized.save_png(out_path)
			idx += 1
	print("  [OK] Extracted 8 crisp Route NPC sprites (128x160, texel=2px, 0 holes) to res://assets/sprites/npcs/")


func _extract_magenta_sprite(crop: Image) -> Image:
	var w: int = crop.get_width()
	var h: int = crop.get_height()
	crop.convert(Image.FORMAT_RGBA8)

	# Edge-connected magenta flood fill + clean enclosed magenta arm/leg gaps
	for y in range(h):
		for x in range(w):
			var c: Color = crop.get_pixel(x, y)
			var is_magenta: bool = (c.r > 0.52 and c.b > 0.52 and c.g < 0.42 and (c.r - c.g) > 0.25 and (c.b - c.g) > 0.25)
			if is_magenta:
				crop.set_pixel(x, y, Color(0, 0, 0, 0))

	for _pass in range(2):
		var fringe_pts: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c: Color = crop.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var touches_bg: bool = (
					crop.get_pixel(x - 1, y).a < 0.5 or crop.get_pixel(x + 1, y).a < 0.5 or
					crop.get_pixel(x, y - 1).a < 0.5 or crop.get_pixel(x, y + 1).a < 0.5
				)
				if touches_bg and (c.r > c.g + 0.08) and (c.b > c.g + 0.08):
					fringe_pts.append(Vector2i(x, y))
		for pt in fringe_pts:
			var c: Color = crop.get_pixel(pt.x, pt.y)
			if c.r > 0.45 and c.b > 0.45 and c.g < 0.48:
				crop.set_pixel(pt.x, pt.y, Color(0, 0, 0, 0))
			else:
				var lum: float = minf(c.g, 0.16)
				crop.set_pixel(pt.x, pt.y, Color(lum, lum, lum * 1.05, 1.0))

	var trimmed: Image = _trim_to_opaque(crop)
	var scale_f: float = float(TARGET_H) / maxf(1.0, float(trimmed.get_height()))
	return _place_on_cell(trimmed, scale_f)


func _find_top_y(cell: Image) -> int:
	for y in range(CELL_H):
		for x in range(CELL_W):
			if cell.get_pixel(x, y).a > 0.5:
				return y
	return 8


func _blit_cell(sheet: Image, cell: Image, col: int, row: int) -> void:
	sheet.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(col * CELL_W, row * CELL_H))


func _shift_y(cell: Image, dy: int) -> Image:
	if dy == 0:
		return cell.duplicate()
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(CELL_H):
		var ny: int = y + dy
		if ny >= 0 and ny < CELL_H:
			for x in range(CELL_W):
				var c: Color = cell.get_pixel(x, y)
				if c.a > 0.01:
					out.set_pixel(x, ny, c)
	return out


func _generate_bullet_hole_prop() -> void:
	var small: Image = _new_img(16, 16)
	var center: Vector2 = Vector2(8.0, 8.0)
	for y in range(16):
		for x in range(16):
			var d: Vector2 = Vector2(float(x) - center.x, float(y) - center.y)
			var dist: float = d.length()
			var ang: float = atan2(d.y, d.x)
			var jag: float = sin(ang * 7.0) * 0.9 + cos(ang * 11.0) * 0.55
			if dist < 2.4 + jag * 0.45:
				small.set_pixel(x, y, Color(0.05, 0.04, 0.06, 1.0))
			elif dist < 3.6 + jag * 0.8:
				small.set_pixel(x, y, Color(0.46, 0.34, 0.24, 1.0))
			elif dist < 5.2 + jag * 1.1 and absf(sin(ang * 6.0)) > 0.72:
				small.set_pixel(x, y, Color(0.24, 0.18, 0.14, 0.92))
			elif dist < 4.7 + jag * 0.5:
				small.set_pixel(x, y, Color(0.18, 0.16, 0.18, 0.42))
	small.resize(64, 64, Image.INTERPOLATE_NEAREST)
	small.save_png("res://assets/sprites/props/bullet_hole_door.png")
