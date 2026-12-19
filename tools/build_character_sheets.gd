extends SceneTree

# Builds authentic 6-column x 4-row (768x640, cell 128x160) animated spritesheets for Marcos & Hector
# directly from their uploaded design sheets + Nano Banana backpack, walking, and pajamas edits!
# Run via: HOME=/tmp godot --headless --script res://tools/build_character_sheets.gd

const CELL_W: int = 128
const CELL_H: int = 160
const COLS: int = 6 # 0=idle_0, 1=idle_breathe, 2=walk_L, 3=walk_pass_1, 4=walk_R, 5=walk_pass_2
const ROWS: int = 4 # 0=down, 1=up, 2=left, 3=right

const UPLOAD_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded"
const NB_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24"


func _init() -> void:
	print("[NEX CharacterSheets 6-Frame] Building Marcos & Hector 6x4 sheets + Nano Banana backpacks...")
	_process_character(
		"marcos",
		UPLOAD_DIR + "/media_1797641587558_a550c09c.jpg",
		NB_DIR + "/marcos_pajamas_sprites_sheet_1797641723842.jpg",
		NB_DIR + "/marcos_sheet_walking_v2_1797643918032.jpg",
		NB_DIR + "/marcos_sheet_backpack_1797643883821.jpg"
	)
	_process_character(
		"hector",
		UPLOAD_DIR + "/media_1797641587576_2c49859a.jpg",
		NB_DIR + "/hector_pajama_sprites_sheet_1797641734096.jpg",
		NB_DIR + "/hector_walking_sprites_edit_v3_1797643927542.jpg",
		NB_DIR + "/hector_sheet_backpack_1797643886277.jpg"
	)
	_generate_bullet_hole_prop()
	print("[NEX CharacterSheets 6-Frame] Complete!")
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _load_norm(path: String) -> Image:
	var img: Image = Image.load_from_file(path)
	if img == null:
		push_error("Failed to load image: " + path)
		return null
	if img.get_width() != 2000 or img.get_height() != 1500:
		img.resize(2000, 1500, Image.INTERPOLATE_NEAREST)
	return img


func _process_character(char_id: String, dressed_path: String, pajama_path: String, walk_path: String, backpack_path: String) -> void:
	var dressed_src: Image = _load_norm(dressed_path)
	var pajama_src: Image = _load_norm(pajama_path)
	var walk_src: Image = _load_norm(walk_path)
	var bp_src: Image = _load_norm(backpack_path)
	if dressed_src == null or pajama_src == null or walk_src == null or bp_src == null:
		return

	var out_dir: String = "res://assets/sprites/characters/" + char_id

	# 1. Portrait (360x376)
	var portrait: Image = dressed_src.get_region(Rect2i(78, 78, 514, 538))
	portrait.resize(360, 376, Image.INTERPOLATE_BILINEAR)
	portrait.save_png(out_dir + "/portrait.png")

	# 2. Extract 4 directional poses (down, up, left, right)
	var rects: Array[Rect2i] = [
		Rect2i(95, 880, 270, 560),   # down
		Rect2i(405, 880, 270, 560),  # up
		Rect2i(1320, 880, 285, 560), # left
		Rect2i(1630, 880, 285, 560), # right
	]

	var dressed_base: Array[Image] = []
	var walk_poses: Array[Image] = []
	var pajama_poses: Array[Image] = []
	var no_shoes_base: Array[Image] = []
	var no_shoes_walk: Array[Image] = []
	var bp_only_poses: Array[Image] = []

	for dir in range(4):
		var r: Rect2i = rects[dir]
		var dp: Image = _extract_clean_pose(dressed_src.get_region(r))
		var wp: Image = _extract_clean_pose(walk_src.get_region(r))
		var pp: Image = _extract_clean_pose(pajama_src.get_region(r))
		var bp_full: Image = _extract_clean_pose(bp_src.get_region(r))
		var bp_diff: Image = _extract_snug_backpack_diff(dp, bp_full, dir)

		dressed_base.append(dp)
		walk_poses.append(wp)
		pajama_poses.append(pp)
		no_shoes_base.append(_make_no_shoes_pose(dp, pp))
		no_shoes_walk.append(_make_no_shoes_pose(wp, pp))
		bp_only_poses.append(bp_diff)

	# 3. Assemble smooth 6x4 animated sheets (768x640, cell 128x160)
	_build_6x4_sheet(dressed_base, walk_poses).save_png(out_dir + "/dressed_with_shoes.png")
	_build_6x4_sheet(no_shoes_base, no_shoes_walk).save_png(out_dir + "/dressed_no_shoes.png")
	_build_6x4_sheet(pajama_poses, []).save_png(out_dir + "/pajamas.png")
	_build_6x4_backpack_sheet(bp_only_poses).save_png(out_dir + "/backpack_overlay.png")
	print("  [OK] Built 6x4 walk sheets & snug Nano Banana backpack for: ", char_id)


func _extract_clean_pose(crop: Image) -> Image:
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

	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c: Color = crop.get_pixel(p.x, p.y)
		if not _is_sheet_bg_color(c, p.y, h):
			continue
		visited[idx] = 1
		crop.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				queue.append(Vector2i(nx, ny))

	var min_x: int = w
	var min_y: int = h
	var max_x: int = 0
	var max_y: int = 0
	for y in range(h):
		for x in range(w):
			if crop.get_pixel(x, y).a > 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	if max_x <= min_x or max_y <= min_y:
		return _new_img(CELL_W, CELL_H)

	var trimmed: Image = crop.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	var target_h: int = 144
	var scale_f: float = float(target_h) / float(trimmed.get_height())
	var target_w: int = clampi(int(round(float(trimmed.get_width()) * scale_f)), 32, CELL_W - 6)
	trimmed.resize(target_w, target_h, Image.INTERPOLATE_NEAREST)

	var cell: Image = _new_img(CELL_W, CELL_H)
	var dst_x: int = (CELL_W - target_w) / 2
	var dst_y: int = 152 - target_h
	cell.blit_rect_mask(trimmed, trimmed, Rect2i(0, 0, target_w, target_h), Vector2i(dst_x, dst_y))
	return cell


func _is_sheet_bg_color(c: Color, y: int, h: int) -> bool:
	var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	if lum < 0.23:
		return false
	var is_slate: bool = (c.b >= c.r + 0.025) and (c.g >= c.r + 0.01) and (lum >= 0.28 and lum <= 0.68) and ((c.b - c.r) <= 0.20)
	if is_slate:
		return true
	if y > int(float(h) * 0.88) and (c.b >= c.r + 0.015) and lum >= 0.23 and lum <= 0.50:
		return true
	return false


func _extract_snug_backpack_diff(base_cell: Image, bp_full: Image, dir: int) -> Image:
	# Extracts ONLY the rounded dark-charcoal Nano Banana backpack/straps (filtering out any skin/arm/shirt shifts!)
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(58, 114):
		for x in range(20, 108):
			var bc: Color = base_cell.get_pixel(x, y)
			var pc: Color = bp_full.get_pixel(x, y)
			if pc.a < 0.5:
				continue
			# Reject warm skin tones & bright sky-blue Adidas stripes
			var is_skin: bool = (pc.r > 0.50 and pc.g > 0.32 and (pc.r - pc.b) > 0.14)
			var is_sky_blue: bool = (pc.b > 0.55 and pc.g > 0.48 and (pc.b - pc.r) > 0.12)
			if is_skin or is_sky_blue:
				continue

			var new_silhouette: bool = (bc.a < 0.5)
			var color_diff: float = absf(pc.r - bc.r) + absf(pc.g - bc.g) + absf(pc.b - bc.b)
			var keep: bool = false
			if dir == 0:
				# Front view: crisp shoulder straps strictly over left/right collarbone & upper chest
				var in_strap: bool = (y >= 64 and y <= 92 and ((x >= 44 and x <= 51) or (x >= 77 and x <= 84)))
				keep = in_strap and (color_diff > 0.08 or new_silhouette)
			elif dir == 1:
				# Back view: full rounded Nano Banana charcoal backpack centered cleanly on back
				var in_back: bool = (y >= 60 and y <= 112 and x >= 42 and x <= 86)
				keep = in_back and (new_silhouette or color_diff > 0.06 or (pc.r < 0.45 and pc.g < 0.46 and pc.b < 0.50))
			elif dir == 2:
				# Facing left: protruding rounded backpack behind back (right side of torso)
				keep = (y >= 60 and y <= 112 and x >= 72 and x <= 104) and (new_silhouette or (x >= 76 and color_diff > 0.08))
			else:
				# Facing right: protruding rounded backpack behind back (left side of torso)
				keep = (y >= 60 and y <= 112 and x >= 24 and x <= 56) and (new_silhouette or (x <= 52 and color_diff > 0.08))

			if keep:
				out.set_pixel(x, y, pc)
	return out


func _make_no_shoes_pose(dressed_cell: Image, pajama_cell: Image) -> Image:
	var out: Image = dressed_cell.duplicate()
	for y in range(136, CELL_H):
		for x in range(CELL_W):
			var pc: Color = pajama_cell.get_pixel(x, y)
			var dc: Color = dressed_cell.get_pixel(x, y)
			if pc.a > 0.5:
				out.set_pixel(x, y, pc)
			elif dc.a > 0.5 and y >= 140:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return out


func _build_6x4_sheet(base_poses: Array[Image], walk_poses: Array[Image]) -> Image:
	var sheet: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var has_walk: bool = (walk_poses.size() == 4)

	for dir in range(ROWS):
		var base: Image = base_poses[dir]
		if dir == 0 or dir == 1:
			# Front & Back:
			# Col 0: idle_0 | Col 1: idle_breathe
			# Col 2: walk_contact_L (authentic Nano Banana walk pose!)
			# Col 3: walk_passing_1 (subtle elevated neutral passing frame)
			# Col 4: walk_contact_R (mirrored opposite leg & arm stride, keeping chest logo/hair unflipped!)
			# Col 5: walk_passing_2
			var walk_l: Image = _shift_y(walk_poses[dir], -2) if has_walk else _make_front_walk_frame(base, true)
			var walk_r: Image = _make_mirrored_front_walk(base, walk_poses[dir]) if has_walk else _make_front_walk_frame(base, false)
			var pass_1: Image = _make_passing_frame(base, -1)
			var pass_2: Image = _make_passing_frame(base, -1)
			_blit_cell(sheet, base, 0, dir)
			_blit_cell(sheet, _make_breathe_frame(base), 1, dir)
			_blit_cell(sheet, walk_l, 2, dir)
			_blit_cell(sheet, pass_1, 3, dir)
			_blit_cell(sheet, walk_r, 4, dir)
			_blit_cell(sheet, pass_2, 5, dir)
		else:
			# Left (2) & Right (3):
			# Col 0: upright side stand | Col 1: breathing stand
			# Col 2: stride A (original crisp stride pose, bob -2px)
			# Col 3: passing mid-stance (legs smoothly gathered mid-step, bob +0px)
			# Col 4: stride B (opposite leg phase + Nano Banana reversed arm swing, bob -2px)
			# Col 5: passing mid-stance
			var stand: Image = _make_side_stand_frame(base)
			var stride_a: Image = _shift_y(base, -2)
			var arm_src: Image = walk_poses[dir] if has_walk else base
			var stride_b: Image = _make_side_opposite_stride(arm_src)
			var pass_s: Image = _make_side_passing_frame(base)
			_blit_cell(sheet, stand, 0, dir)
			_blit_cell(sheet, _make_breathe_frame(stand), 1, dir)
			_blit_cell(sheet, stride_a, 2, dir)
			_blit_cell(sheet, pass_s, 3, dir)
			_blit_cell(sheet, stride_b, 4, dir)
			_blit_cell(sheet, pass_s, 5, dir)
	return sheet


func _build_6x4_backpack_sheet(bp_poses: Array[Image]) -> Image:
	# Syncs the snug Nano Banana backpack bob vertically across all 6 frames!
	var sheet: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var bobs: Array[int] = [0, 2, -2, -1, -2, -1]
	for dir in range(ROWS):
		var bp: Image = bp_poses[dir]
		for col in range(COLS):
			_blit_cell(sheet, _shift_y(bp, bobs[col]), col, dir)
	return sheet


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


func _make_breathe_frame(cell: Image) -> Image:
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(106, CELL_H):
		for x in range(CELL_W):
			out.set_pixel(x, y, cell.get_pixel(x, y))
	for y in range(106):
		var ny: int = clampi(y + 2, 0, CELL_H - 1)
		for x in range(CELL_W):
			var c: Color = cell.get_pixel(x, y)
			if c.a > 0.01:
				out.set_pixel(x, ny, c)
	return out


func _make_passing_frame(base: Image, dy: int) -> Image:
	# Subtle lifted passing stance between strides (feet planted, torso gently lifted)
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(108, CELL_H):
		for x in range(CELL_W):
			out.set_pixel(x, y, base.get_pixel(x, y))
	for y in range(110):
		var ny: int = clampi(y + dy, 0, CELL_H - 1)
		for x in range(CELL_W):
			var c: Color = base.get_pixel(x, y)
			if c.a > 0.01:
				out.set_pixel(x, ny, c)
	return out


func _make_mirrored_front_walk(base: Image, walk_l: Image) -> Image:
	# Keeps unflipped head & chest (preserving hair parting & Adidas logo!) while mirroring the Nano Banana walking legs & arms!
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(CELL_H):
		for x in range(CELL_W):
			var ny: int = clampi(y - 2, 0, CELL_H - 1)
			if y >= 104 or (y >= 66 and (x < 44 or x > 84)):
				var mx: int = clampi(127 - x, 0, CELL_W - 1)
				var wc: Color = walk_l.get_pixel(mx, y)
				if wc.a > 0.01:
					out.set_pixel(x, ny, wc)
			else:
				var bc: Color = base.get_pixel(x, y)
				if bc.a > 0.01:
					out.set_pixel(x, ny, bc)
	return out


func _make_front_walk_frame(cell: Image, left_step: bool) -> Image:
	var out: Image = _new_img(CELL_W, CELL_H)
	var mid_x: int = CELL_W / 2
	for y in range(102, CELL_H):
		for x in range(CELL_W):
			var c: Color = cell.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var is_left: bool = x < mid_x
			var is_stepping: bool = (left_step and is_left) or ((not left_step) and (not is_left))
			if is_stepping:
				out.set_pixel(x, clampi(y - 6, 0, CELL_H - 1), c)
			else:
				out.set_pixel(x, y, c)
				if y <= 112:
					out.set_pixel(x, clampi(y - 3, 0, CELL_H - 1), c)
	for y in range(108):
		for x in range(CELL_W):
			var c: Color = cell.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var dy: int = -2
			if y >= 82 and (x < 42 or x > 86):
				var is_left_arm: bool = x < mid_x
				var arm_back: bool = (left_step and is_left_arm) or ((not left_step) and (not is_left_arm))
				dy = -1 if arm_back else -4
			out.set_pixel(x, clampi(y + dy, 0, CELL_H - 1), c)
	return out


func _make_side_stand_frame(stride_cell: Image) -> Image:
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(CELL_H):
		for x in range(CELL_W):
			var c: Color = stride_cell.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var nx: int = x
			if y >= 108:
				var t: float = clampf(float(y - 108) / 44.0, 0.0, 1.0)
				nx = int(round(lerpf(float(x), 64.0 + (float(x) - 64.0) * 0.42, t)))
			out.set_pixel(clampi(nx, 0, CELL_W - 1), y, c)
	return out


func _make_side_passing_frame(stride_cell: Image) -> Image:
	# Crisp passing mid-step with legs closer together & slight knee lift!
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(CELL_H):
		for x in range(CELL_W):
			var c: Color = stride_cell.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var nx: int = x
			var ny: int = clampi(y - 1, 0, CELL_H - 1)
			if y >= 108:
				var t: float = clampf(float(y - 108) / 44.0, 0.0, 1.0)
				nx = int(round(lerpf(float(x), 64.0 + (float(x) - 64.0) * 0.56, t)))
			out.set_pixel(clampi(nx, 0, CELL_W - 1), ny, c)
	return out


func _make_side_opposite_stride(stride_cell: Image) -> Image:
	var out: Image = _new_img(CELL_W, CELL_H)
	for y in range(CELL_H):
		for x in range(CELL_W):
			var c: Color = stride_cell.get_pixel(x, y)
			if c.a < 0.01:
				continue
			var nx: int = x
			var ny: int = clampi(y - 2, 0, CELL_H - 1)
			if y >= 114:
				nx = clampi(127 - x, 0, CELL_W - 1)
			out.set_pixel(nx, ny, c)
	return out


func _generate_bullet_hole_prop() -> void:
	# Crisp pixel-art splintered bullet hole decal for Marcos's closed door easter egg (64x64)
	var img: Image = _new_img(64, 64)
	var center: Vector2 = Vector2(32.0, 32.0)
	for y in range(64):
		for x in range(64):
			var d: Vector2 = Vector2(float(x) - center.x, float(y) - center.y)
			var dist: float = d.length()
			var ang: float = atan2(d.y, d.x)
			var jag: float = sin(ang * 7.0) * 3.5 + cos(ang * 11.0) * 2.2
			if dist < 9.5 + jag * 0.45:
				img.set_pixel(x, y, Color(0.05, 0.04, 0.06, 1.0)) # deep dark hole
			elif dist < 14.5 + jag * 0.8:
				img.set_pixel(x, y, Color(0.46, 0.34, 0.24, 1.0)) # splintered raw wood rim
			elif dist < 21.0 + jag * 1.4 and absf(sin(ang * 6.0)) > 0.72:
				img.set_pixel(x, y, Color(0.24, 0.18, 0.14, 0.92)) # radial cracks
			elif dist < 19.0 + jag * 0.6:
				img.set_pixel(x, y, Color(0.18, 0.16, 0.18, 0.42)) # gunpowder scorch halo
	img.save_png("res://assets/sprites/props/bullet_hole_door.png")
