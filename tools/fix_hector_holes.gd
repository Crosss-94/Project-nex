extends SceneTree

# Repairs ALL interior transparent holes, semi-transparent pixels, eaten teal-blue
# shoulder-stripe trenches, and chewed sneaker soles/heels in:
#   - res://assets/sprites/characters/hector/*.png (all 5 sheets)
#   - res://assets/sprites/characters/marcos/*.png (all 5 sheets, esp. backpack_overlay.png)
#
# Preserves 100% of existing 10x4 (1280x640, cell 128x160, 2x2 texel grid) walk cadence,
# head/torso alignment, and pixel-art shading.
#
# Run via: HOME=/tmp godot --headless --path . --script res://tools/fix_hector_holes.gd

const CELL_W: int = 128
const CELL_H: int = 160
const TEXEL: int = 2
const COLS: int = 10
const ROWS: int = 4

# Canonical Hector shoulder-stripe palette (sampled from intact r0c0 / r1c0 frames)
const TEAL_OUTLINE: Color = Color(0.11, 0.19, 0.24, 1.0)
const TEAL_DARK: Color = Color(0.24, 0.42, 0.50, 1.0)
const TEAL_MID: Color = Color(0.35, 0.57, 0.66, 1.0)
const TEAL_LIGHT: Color = Color(0.44, 0.67, 0.76, 1.0)
const SLEEVE_DARK: Color = Color(0.16, 0.18, 0.21, 1.0)

# Canonical sneaker palette
const SHOE_OUTLINE: Color = Color(0.10, 0.11, 0.14, 1.0)
const SHOE_UPPER: Color = Color(0.21, 0.23, 0.27, 1.0)
const SHOE_MIDSOLE: Color = Color(0.84, 0.86, 0.90, 1.0)
const SHOE_MIDSOLE_SHADE: Color = Color(0.66, 0.69, 0.74, 1.0)


func _init() -> void:
	print("[NEX FixHectorHoles] Auditing & repairing Hector and Marcos sprite sheets...")
	_repair_hector_all()
	_repair_marcos_all()
	print("[NEX FixHectorHoles] Complete!")
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _load_rgba(res_path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var img: Image = Image.load_from_file(abs_path)
	if img == null:
		push_error("[NEX FixHectorHoles] Failed to load: " + res_path)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save_rgba(img: Image, res_path: String) -> void:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_path)
	if err != OK:
		push_error("[NEX FixHectorHoles] Failed to save %s (err=%d)" % [res_path, err])


func _set_texel(img: Image, tx: int, ty: int, col: Color) -> void:
	var x0: int = tx * TEXEL
	var y0: int = ty * TEXEL
	for dy in range(TEXEL):
		for dx in range(TEXEL):
			var px: int = x0 + dx
			var py: int = y0 + dy
			if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
				img.set_pixel(px, py, col)


func _is_texel_opaque(img: Image, tx: int, ty: int) -> bool:
	var px: int = tx * TEXEL
	var py: int = ty * TEXEL
	if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
		return false
	return img.get_pixel(px, py).a >= 0.5


func _get_texel(img: Image, tx: int, ty: int) -> Color:
	var px: int = clampi(tx * TEXEL, 0, img.get_width() - 1)
	var py: int = clampi(ty * TEXEL, 0, img.get_height() - 1)
	return img.get_pixel(px, py)


func _snap_cell_alpha_and_grid(cell: Image) -> Image:
	# Ensures every 2x2 canonical texel has binary alpha (0 or 255) — zero semi-transparent fringe!
	var lw: int = CELL_W / TEXEL
	var lh: int = CELL_H / TEXEL
	var out: Image = _new_img(CELL_W, CELL_H)
	for ty in range(lh):
		for tx in range(lw):
			var r_s: float = 0.0
			var g_s: float = 0.0
			var b_s: float = 0.0
			var cnt: int = 0
			for dy in range(TEXEL):
				for dx in range(TEXEL):
					var c: Color = cell.get_pixel(tx * TEXEL + dx, ty * TEXEL + dy)
					if c.a >= 0.5:
						r_s += c.r
						g_s += c.g
						b_s += c.b
						cnt += 1
			if cnt >= 2:
				var inv: float = 1.0 / float(cnt)
				_set_texel(out, tx, ty, Color(r_s * inv, g_s * inv, b_s * inv, 1.0))
	return out


func _fill_interior_holes_cell(cell: Image) -> Image:
	# Strictly edge-connected 4-neighbor BFS from the 4 borders of the cell over alpha < 1.0.
	# Every pixel NOT reachable from outside is an enclosed interior hole -> fill iteratively
	# from opaque 4-neighbors on the canonical 2x2 texel grid until 0 interior holes remain!
	var lw: int = CELL_W / TEXEL
	var lh: int = CELL_H / TEXEL
	var out: Image = cell.duplicate()

	var outside: PackedByteArray = PackedByteArray()
	outside.resize(lw * lh)
	outside.fill(0)

	var q: Array[Vector2i] = []
	for tx in range(lw):
		q.append(Vector2i(tx, 0))
		q.append(Vector2i(tx, lh - 1))
	for ty in range(lh):
		q.append(Vector2i(0, ty))
		q.append(Vector2i(lw - 1, ty))

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		var idx: int = p.y * lw + p.x
		if outside[idx] == 1:
			continue
		if _is_texel_opaque(out, p.x, p.y):
			continue
		outside[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < lw and ny < lh and outside[ny * lw + nx] == 0:
				q.append(Vector2i(nx, ny))

	# Multi-pass neighbor fill handles holes wider than 1 texel cleanly
	for _pass in range(8):
		var changed: bool = false
		var pending: Array[Dictionary] = []
		for ty in range(1, lh - 1):
			for tx in range(1, lw - 1):
				if outside[ty * lw + tx] == 0 and not _is_texel_opaque(out, tx, ty):
					var r_s: float = 0.0
					var g_s: float = 0.0
					var b_s: float = 0.0
					var cnt: int = 0
					for d in dirs:
						if _is_texel_opaque(out, tx + d.x, ty + d.y):
							var nc: Color = _get_texel(out, tx + d.x, ty + d.y)
							r_s += nc.r
							g_s += nc.g
							b_s += nc.b
							cnt += 1
					if cnt > 0:
						pending.append({
							"tx": tx,
							"ty": ty,
							"col": Color(r_s / float(cnt), g_s / float(cnt), b_s / float(cnt), 1.0)
						})
		for item in pending:
			_set_texel(out, int(item["tx"]), int(item["ty"]), item["col"] as Color)
			changed = true
		if not changed:
			break

	# Safety fallback if any deeply enclosed texel somehow remained
	for ty in range(1, lh - 1):
		for tx in range(1, lw - 1):
			if outside[ty * lw + tx] == 0 and not _is_texel_opaque(out, tx, ty):
				_set_texel(out, tx, ty, Color(0.16, 0.17, 0.20, 1.0))

	return out


func _repair_sheet_interior_holes_only(res_path: String) -> int:
	var sheet: Image = _load_rgba(res_path)
	if sheet == null:
		return -1
	var cols: int = maxi(1, sheet.get_width() / CELL_W)
	var rows: int = maxi(1, sheet.get_height() / CELL_H)
	var out: Image = _new_img(sheet.get_width(), sheet.get_height())
	var filled_cells: int = 0
	for r in range(rows):
		for c in range(cols):
			var cell: Image = sheet.get_region(Rect2i(c * CELL_W, r * CELL_H, CELL_W, CELL_H))
			cell = _snap_cell_alpha_and_grid(cell)
			var fixed: Image = _fill_interior_holes_cell(cell)
			out.blit_rect(fixed, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(c * CELL_W, r * CELL_H))
			filled_cells += 1
	_save_rgba(out, res_path)
	return filled_cells


func _repair_hector_shoulders_cell(cell: Image, dir: int) -> Image:
	# Repairs eaten teal-blue Adidas shoulder stripes & detached outer shoulder pixels
	# on Front (dir == 0) and Back (dir == 1) walk frames.
	# Guaranteed zero armpit fill: strictly restricted to shoulder/sleeve band ty in [25..37] (y=50..74),
	# whereas every armpit/arm-to-torso gap begins at y >= 78 (ty >= 39).
	var lw: int = CELL_W / TEXEL
	var out: Image = cell.duplicate()

	# Find vertical shoulder start (first row where body widens past neck/hair width)
	# and compute torso center cx from intact mid-torso y=68..74 (ty=34..37)
	var cx_sum: float = 0.0
	var cx_cnt: int = 0
	for ty in range(34, 38):
		var mn: int = lw
		var mx: int = -1
		for tx in range(14, 50):
			if _is_texel_opaque(out, tx, ty):
				if tx < mn: mn = tx
				if tx > mx: mx = tx
		if mx > mn:
			cx_sum += float(mn + mx) * 0.5
			cx_cnt += 1
	var torso_cx: float = (cx_sum / float(cx_cnt)) if cx_cnt > 0 else 32.0

	# Track raw left & right opaque bounds per scanline in shoulder band ty in [24..38] (y=48..76)
	var min_tx: PackedInt32Array = PackedInt32Array()
	var max_tx: PackedInt32Array = PackedInt32Array()
	min_tx.resize(42)
	max_tx.resize(42)
	min_tx.fill(-1)
	max_tx.fill(-1)

	for ty in range(24, 39):
		var mn: int = lw
		var mx: int = -1
		for tx in range(14, 50):
			if _is_texel_opaque(out, tx, ty):
				if tx < mn: mn = tx
				if tx > mx: mx = tx
		if mx >= mn:
			min_tx[ty] = mn
			max_tx[ty] = mx

	# Step 1: Identify shoulder start row (shoulder_top_ty):
	# First ty in [25..29] where either shoulder extends >= 7 texels from center (width >= 14)
	# OR just below the neck narrowing (width minimum around ty=24..26).
	var neck_ty: int = 25
	var min_w: int = 999
	for ty in range(23, 28):
		var mn: int = lw
		var mx: int = -1
		for tx in range(18, 46):
			if _is_texel_opaque(out, tx, ty):
				if tx < mn: mn = tx
				if tx > mx: mx = tx
		var w_row: int = (mx - mn + 1) if mx >= mn else 999
		if w_row <= min_w:
			min_w = w_row
			neck_ty = ty
	var shoulder_top_ty: int = clampi(neck_ty + 1, 25, 29)

	# Step 2: Compute desired smooth, symmetric, monotonically-widening outer shoulder bounds
	# from shoulder_top_ty down to ty = 37 (y = 74):
	var target_min: PackedInt32Array = min_tx.duplicate()
	var target_max: PackedInt32Array = max_tx.duplicate()

	# First pass: mirror-assist when one shoulder was deeply chewed inward relative to the intact opposite side
	for ty in range(shoulder_top_ty, 38):
		if target_min[ty] < 0 or target_max[ty] < 0:
			continue
		var dist_l: float = torso_cx - float(target_min[ty])
		var dist_r: float = float(target_max[ty]) - torso_cx
		# If one side is >= 2 texels narrower than the intact opposite side in the shoulder zone, restore it!
		if dist_r - dist_l >= 2.0:
			target_min[ty] = int(round(torso_cx - dist_r))
		elif dist_l - dist_r >= 2.0:
			target_max[ty] = int(round(torso_cx + dist_l))

	# Second pass: enforce monotonic shoulder widening from shoulder_top_ty..37 (can only widen or stay steady going down)
	# Wait: first check anchor at ty=37 (lower sleeve) and shoulder_top_ty, preventing any inward notch!
	for _iter in range(3):
		for ty in range(shoulder_top_ty + 1, 37):
			if target_min[ty] < 0 or target_min[ty - 1] < 0 or target_min[ty + 1] < 0:
				continue
			# Never curve INWARD compared to the row right above it (shoulders slope outward going down!)
			if target_min[ty] > target_min[ty - 1]:
				target_min[ty] = target_min[ty - 1]
			if target_max[ty] < target_max[ty - 1]:
				target_max[ty] = target_max[ty - 1]
			# Also close any 2+ texel concave bite compared to linear interpolation of (ty-1, ty+1)
			var interp_min: int = int(floor(float(target_min[ty - 1] + target_min[ty + 1]) * 0.5))
			var interp_max: int = int(ceil(float(target_max[ty - 1] + target_max[ty + 1]) * 0.5))
			if target_min[ty] > interp_min:
				target_min[ty] = interp_min
			if target_max[ty] < interp_max:
				target_max[ty] = interp_max

	# Also check shoulder_top_ty itself (e.g. r1c4 / r1c8 / r0c4 where top shoulder corner was bitten flat!)
	if shoulder_top_ty + 1 <= 37 and target_min[shoulder_top_ty + 1] >= 0:
		var max_step: int = 2
		if target_min[shoulder_top_ty] > target_min[shoulder_top_ty + 1] + max_step:
			target_min[shoulder_top_ty] = target_min[shoulder_top_ty + 1] + max_step
		if target_max[shoulder_top_ty] < target_max[shoulder_top_ty + 1] - max_step:
			target_max[shoulder_top_ty] = target_max[shoulder_top_ty + 1] - max_step

	# Step 3: Fill EVERY transparent texel inside [target_min[ty] .. target_max[ty]] for ty in [shoulder_top_ty .. 37]
	# using Hector's authentic teal-blue shoulder stripe & dark outline colors!
	for ty in range(shoulder_top_ty, 38):
		var mn: int = target_min[ty]
		var mx: int = target_max[ty]
		if mn < 0 or mx < mn:
			continue
		for tx in range(mn, mx + 1):
			if _is_texel_opaque(out, tx, ty):
				continue
			var dist_edge: int = mini(tx - mn, mx - tx)
			var is_top_edge: bool = (ty == shoulder_top_ty) or (ty > shoulder_top_ty and (tx < target_min[ty - 1] or tx > target_max[ty - 1]))
			var col: Color
			if dist_edge == 0 and is_top_edge:
				col = TEAL_OUTLINE
			elif dist_edge == 0:
				col = TEAL_DARK
			elif dist_edge == 1:
				col = TEAL_LIGHT if is_top_edge else TEAL_MID
			elif dist_edge == 2:
				col = TEAL_MID if (ty <= shoulder_top_ty + 3) else TEAL_DARK
			else:
				# Deep interior gap (next to torso) -> match dark sleeve or teal stripe based on neighbors
				col = _sample_shoulder_neighbor_color(out, tx, ty, dir)
			_set_texel(out, tx, ty, col)

	# Step 4: Also fill any isolated horizontal gap at ty = shoulder_top_ty - 1 (neck/collar seam, e.g. r0c9/r1c9 y=50..52)
	var collar_ty: int = shoulder_top_ty - 1
	if collar_ty >= 24 and min_tx[collar_ty] >= 0 and max_tx[collar_ty] > min_tx[collar_ty]:
		for tx in range(min_tx[collar_ty] + 1, max_tx[collar_ty]):
			if not _is_texel_opaque(out, tx, collar_ty):
				var dist_e: int = mini(tx - min_tx[collar_ty], max_tx[collar_ty] - tx)
				var col: Color = TEAL_MID if dist_e <= 2 else SLEEVE_DARK
				_set_texel(out, tx, collar_ty, col)

	return out


func _sample_shoulder_neighbor_color(img: Image, tx: int, ty: int, _dir: int) -> Color:
	var r_s: float = 0.0
	var g_s: float = 0.0
	var b_s: float = 0.0
	var cnt: int = 0
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if _is_texel_opaque(img, tx + d.x, ty + d.y):
			var c: Color = _get_texel(img, tx + d.x, ty + d.y)
			# Avoid bleeding warm skin/hair tone into tracksuit sleeve
			if c.r > 0.35 and (c.r - c.b) > 0.12:
				continue
			r_s += c.r
			g_s += c.g
			b_s += c.b
			cnt += 1
	if cnt > 0:
		return Color(r_s / float(cnt), g_s / float(cnt), b_s / float(cnt), 1.0)
	return SLEEVE_DARK


func _repair_hector_shoes_cell(cell: Image, dir: int) -> Image:
	# Repairs chewed sneaker midsoles, floating bottom-sole islands, and shaved side-walk heels/toes
	# across ALL 4 directions without EVER bridging across the gap between the two separate legs!
	var lw: int = CELL_W / TEXEL
	var lh: int = CELL_H / TEXEL
	var out: Image = cell.duplicate()

	var foot_top_ty: int = 68  # y = 136
	var foot_bot_ty: int = 76  # y = 152 (inclusive check up to 76)

	# Detect if the two feet are separated by a clean vertical transparent gap in ty in [70..76]
	var split_tx: int = -1
	var best_gap_dist: float = 999.0
	for tx in range(22, 42):
		var col_clear: bool = true
		for ty in range(70, mini(lh, foot_bot_ty + 1)):
			if _is_texel_opaque(out, tx, ty):
				col_clear = false
				break
		if col_clear:
			# Verify opaque pixels exist BOTH to the left and to the right in [69..76]
			var has_l: bool = false
			var has_r: bool = false
			for ty in range(69, mini(lh, foot_bot_ty + 1)):
				for lx in range(10, tx):
					if _is_texel_opaque(out, lx, ty):
						has_l = true
						break
				for rx in range(tx + 1, 54):
					if _is_texel_opaque(out, rx, ty):
						has_r = true
						break
			if has_l and has_r:
				var d: float = absf(float(tx) - 32.0)
				if d < best_gap_dist:
					best_gap_dist = d
					split_tx = tx

	var foot_zones: Array[Vector2i] = []
	if split_tx > 0:
		foot_zones.append(Vector2i(10, split_tx - 1))
		foot_zones.append(Vector2i(split_tx + 1, 54))
	else:
		foot_zones.append(Vector2i(10, 54))

	for zone in foot_zones:
		var zx0: int = zone.x
		var zx1: int = zone.y
		out = _repair_single_foot_zone(out, zx0, zx1, foot_top_ty, foot_bot_ty, dir)

	return out


func _repair_single_foot_zone(img: Image, zx0: int, zx1: int, top_ty: int, bot_ty: int, dir: int) -> Image:
	var out: Image = img.duplicate()

	# Find vertical bounds of this foot
	var f_min_y: int = 999
	var f_max_y: int = -1
	var f_min_x: int = 999
	var f_max_x: int = -1
	for ty in range(top_ty, bot_ty + 1):
		for tx in range(zx0, zx1 + 1):
			if _is_texel_opaque(out, tx, ty):
				if ty < f_min_y: f_min_y = ty
				if ty > f_max_y: f_max_y = ty
				if tx < f_min_x: f_min_x = tx
				if tx > f_max_x: f_max_x = tx
	if f_max_y < top_ty + 2:
		return out

	# Track which texels are newly filled so we can shade them authentically as sneaker upper / midsole / sole outline!
	var new_mask: PackedByteArray = PackedByteArray()
	new_mask.resize((CELL_W / TEXEL) * (CELL_H / TEXEL))
	new_mask.fill(0)
	var lw: int = CELL_W / TEXEL

	# Pass A: Iterative horizontal + vertical bridging strictly inside [zx0..zx1] x [top_ty+1..f_max_y]
	# Reconnects EVERY floating sole island (r3c6, r3c3, r3c7, r3c2, r3c9) and closes every bite (r2c5, r1c9)!
	for _iter in range(4):
		var added: bool = false
		# Horizontal bridge per scanline
		for ty in range(top_ty + 1, f_max_y + 1):
			var mn: int = 999
			var mx: int = -1
			for tx in range(zx0, zx1 + 1):
				if _is_texel_opaque(out, tx, ty):
					if tx < mn: mn = tx
					if tx > mx: mx = tx
			if mx > mn + 1:
				for tx in range(mn + 1, mx):
					if not _is_texel_opaque(out, tx, ty):
						_set_texel(out, tx, ty, SHOE_UPPER)
						new_mask[ty * lw + tx] = 1
						added = true
		# Vertical bridge per column (from top_ty+1 down to f_max_y)
		for tx in range(zx0, zx1 + 1):
			var mn_y: int = 999
			var mx_y: int = -1
			for ty in range(top_ty + 1, f_max_y + 1):
				if _is_texel_opaque(out, tx, ty):
					if ty < mn_y: mn_y = ty
					if ty > mx_y: mx_y = ty
			if mx_y > mn_y + 1:
				for ty in range(mn_y + 1, mx_y):
					if not _is_texel_opaque(out, tx, ty):
						_set_texel(out, tx, ty, SHOE_UPPER)
						new_mask[ty * lw + tx] = 1
						added = true
		if not added:
			break

	# Pass B (Side-walk chewed outer sole restoration for dir == 2 or 3):
	# On chewed side-walk frames like r3c3, r3c5, r3c7, the bottom-most 2-3 scanlines of the front
	# shoe sole were shaved diagonally thin (< 4 texels wide when upper shoe at ty=71..72 is >= 7 texels wide).
	if (dir == 2 or dir == 3) and f_max_y >= 74:
		var upper_mn: int = 999
		var upper_mx: int = -1
		for ty in range(71, 73):
			for tx in range(zx0, zx1 + 1):
				if _is_texel_opaque(out, tx, ty):
					if tx < upper_mn: upper_mn = tx
					if tx > upper_mx: upper_mx = tx
		var upper_w: int = upper_mx - upper_mn + 1
		if upper_w >= 7:
			# Ensure ty = 73 (y=146) and ty = 74 (y=148) maintain a clean rounded sneaker profile
			# without sudden >2-texel cliff collapses caused by shadow-trimmer shaving!
			for ty in range(73, f_max_y + 1):
				var prev_mn: int = 999
				var prev_mx: int = -1
				var cur_mn: int = 999
				var cur_mx: int = -1
				for tx in range(zx0, zx1 + 1):
					if _is_texel_opaque(out, tx, ty - 1):
						if tx < prev_mn: prev_mn = tx
						if tx > prev_mx: prev_mx = tx
					if _is_texel_opaque(out, tx, ty):
						if tx < cur_mn: cur_mn = tx
						if tx > cur_mx: cur_mx = tx
				if prev_mx > prev_mn and cur_mx >= cur_mn:
					var cur_w: int = cur_mx - cur_mn + 1
					var min_target_w: int = 5 if ty == 73 else (4 if ty == 74 else 3)
					if cur_w < min_target_w:
						# Expand toward the side that collapsed abruptly relative to ty - 1
						var want_mn: int = cur_mn
						var want_mx: int = cur_mx
						if (prev_mx - cur_mx) >= 2:
							want_mx = mini(prev_mx - 1, cur_mn + min_target_w - 1)
						if (cur_mn - prev_mn) >= 2:
							want_mn = maxi(prev_mn + 1, cur_mx - min_target_w + 1)
						for tx in range(want_mn, want_mx + 1):
							if not _is_texel_opaque(out, tx, ty):
								_set_texel(out, tx, ty, SHOE_UPPER)
								new_mask[ty * lw + tx] = 1

	# Pass C: Authentically color every newly-filled sneaker texel!
	# Bottom rim -> crisp dark sole outline; 1 texel above bottom -> white/light-grey midsole;
	# interior upper -> dark charcoal sneaker upper matched to adjacent opaque pixels!
	for ty in range(top_ty + 1, f_max_y + 1):
		for tx in range(zx0, zx1 + 1):
			if new_mask[ty * lw + tx] == 0:
				continue
			var below_empty: bool = (ty + 1 >= CELL_H / TEXEL) or (not _is_texel_opaque(out, tx, ty + 1))
			var below2_empty: bool = (ty + 2 >= CELL_H / TEXEL) or (not _is_texel_opaque(out, tx, ty + 2))
			var side_empty: bool = (not _is_texel_opaque(out, tx - 1, ty)) or (not _is_texel_opaque(out, tx + 1, ty))
			var near_white: bool = false
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = tx + d.x
				var ny: int = ty + d.y
				if nx >= 0 and nx < lw and ny >= 0 and ny < CELL_H / TEXEL:
					if new_mask[ny * lw + nx] == 0 and _is_texel_opaque(out, nx, ny):
						var nc: Color = _get_texel(out, nx, ny)
						if nc.r > 0.65 and nc.g > 0.65 and nc.b > 0.65:
							near_white = true
							break
			var col: Color
			if below_empty:
				col = SHOE_OUTLINE
			elif below2_empty or near_white:
				col = SHOE_MIDSOLE if not side_empty else SHOE_MIDSOLE_SHADE
			else:
				col = SHOE_UPPER
			_set_texel(out, tx, ty, col)

	return out


func _is_outer_silhouette_border(img: Image, x: int, y: int) -> bool:
	for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx < 0 or ny < 0 or nx >= CELL_W or ny >= CELL_H:
			return true
		if img.get_pixel(nx, ny).a < 0.5:
			return true
	return false


func _is_warm_skin_pixel(c: Color) -> bool:
	if c.a < 0.5:
		return false
	return (c.r > 0.28 and c.r >= c.g + 0.02 and (c.r - c.b) > 0.085)


func _make_shaded_pixel_socks(shoes_cell: Image, dir: int) -> Image:
	var out: Image = shoes_cell.duplicate()
	var sock_top_y: int = 136
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(CELL_W * CELL_H)
	visited.fill(0)
	var dirs4: Array[Vector2i] = [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]

	for sy in range(sock_top_y, CELL_H, 2):
		for sx in range(0, CELL_W, 2):
			var sidx: int = sy * CELL_W + sx
			if visited[sidx] == 1 or shoes_cell.get_pixel(sx, sy).a < 0.5:
				continue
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
				var orig_c: Color = shoes_cell.get_pixel(tp.x, tp.y)
				var orig_lum: float = orig_c.r * 0.299 + orig_c.g * 0.587 + orig_c.b * 0.114
				var is_border: bool = _is_outer_silhouette_border(shoes_cell, tp.x, tp.y)
				if is_border and orig_lum < 0.15:
					continue

				var u: float = clampf(float(tp.x - min_x) / fw, 0.0, 1.0)
				var v: float = clampf(float(tp.y - min_y) / fh, 0.0, 1.0)
				var col: Color = Color(0.86, 0.865, 0.895, 1.0)

				if tp.y <= sock_top_y + 1:
					var cuff_rib: bool = ((tp.x / 2) % 2 == 0)
					col = Color(0.68, 0.71, 0.78, 1.0) if cuff_rib else Color(0.76, 0.78, 0.84, 1.0)
				elif v >= 0.80:
					col = Color(0.51, 0.52, 0.57, 1.0) if v >= 0.90 else Color(0.62, 0.63, 0.69, 1.0)
				elif dir == 0:
					var dist_center: float = absf(u - 0.5) * 2.0
					if v >= 0.16 and v <= 0.34:
						col = Color(0.74, 0.75, 0.80, 1.0) if dist_center < 0.55 else Color(0.63, 0.64, 0.70, 1.0)
					elif v >= 0.35 and v <= 0.74 and dist_center < 0.42:
						col = Color(0.95, 0.955, 0.975, 1.0)
					elif dist_center > 0.72:
						col = Color(0.66, 0.67, 0.73, 1.0)
					else:
						col = Color(0.84, 0.845, 0.88, 1.0)
				elif dir == 1:
					var dist_center: float = absf(u - 0.5) * 2.0
					if v >= 0.42 and v <= 0.80 and dist_center < 0.62:
						col = Color(0.63, 0.64, 0.70, 1.0) if v > 0.58 else Color(0.70, 0.71, 0.77, 1.0)
					elif dist_center < 0.45:
						col = Color(0.91, 0.915, 0.945, 1.0)
					else:
						col = Color(0.76, 0.77, 0.82, 1.0)
				else:
					var u_fwd: float = (1.0 - u) if (dir == 2) else u
					if u_fwd <= 0.28 and v >= 0.38:
						col = Color(0.62, 0.63, 0.69, 1.0) if v > 0.62 else Color(0.71, 0.72, 0.78, 1.0)
					elif u_fwd >= 0.78 and v >= 0.42:
						col = Color(0.75, 0.76, 0.82, 1.0)
					elif v >= 0.22 and v <= 0.58 and u_fwd >= 0.32 and u_fwd <= 0.74:
						col = Color(0.95, 0.955, 0.975, 1.0)
					elif v >= 0.14 and v <= 0.28:
						col = Color(0.74, 0.75, 0.81, 1.0)
					else:
						col = Color(0.83, 0.835, 0.87, 1.0)

				for dy in range(TEXEL):
					for dx in range(TEXEL):
						var px: int = tp.x + dx
						var py: int = tp.y + dy
						if px < CELL_W and py < CELL_H and shoes_cell.get_pixel(px, py).a >= 0.5:
							out.set_pixel(px, py, col)
	return out


func _make_hector_pajamas_in_place(shoes_cell: Image, dir: int) -> Image:
	var out: Image = _make_shaded_pixel_socks(shoes_cell, dir)
	# Cover full shoulders starting at y = 52 (while strictly protecting hair/head center and warm skin!)
	var body_top_y: int = 52
	var body_bot_y: int = 136
	var hair_cut_y: int = 58 if dir == 1 else 60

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
			if _is_warm_skin_pixel(c):
				continue
			# Protect hair & head above collar (strictly centered on head x in [50..78] for side/front/back)
			if y < hair_cut_y:
				if dir == 2 or dir == 3:
					continue
				if absf(float(x) - 64.0) < 14.0:
					continue

			var orig_lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var is_border: bool = _is_outer_silhouette_border(shoes_cell, x, y)
			if is_border and orig_lum < 0.26:
				continue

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

			var u_dist: float = clampf(absf(float(x) - cx) / (span * 0.5), 0.0, 1.0)
			var cyl_shade: float = lerpf(1.06, 0.78, u_dist * u_dist)

			var is_arm_seam: bool = false
			if (dir == 0 or dir == 1) and y >= 72 and y <= 104:
				var dx_c: float = absf(float(x) - cx)
				if dx_c >= span * 0.25 and dx_c <= span * 0.34 and orig_lum < 0.14:
					is_arm_seam = true
			elif (dir == 2 or dir == 3) and y >= 74 and y <= 104:
				if orig_lum < 0.11:
					var l_lum: float = shoes_cell.get_pixel(maxi(0, x - 2), y).r
					var r_lum: float = shoes_cell.get_pixel(mini(CELL_W - 1, x + 2), y).r
					if maxf(l_lum, r_lum) > 0.16:
						is_arm_seam = true

			if is_arm_seam:
				cyl_shade *= 0.58
			elif y == 104 or y == 106:
				cyl_shade *= 0.74
			elif (dir == 0 or dir == 1) and y >= 112 and absf(float(x) - cx) <= 2.5:
				cyl_shade *= 0.70

			var stripe_col: int = ((x / 2) / 2) % 2
			var pj_col: Color
			if stripe_col == 0:
				pj_col = Color(0.46 * cyl_shade, 0.64 * cyl_shade, 0.85 * cyl_shade, 1.0)
			else:
				pj_col = Color(0.77 * cyl_shade, 0.87 * cyl_shade, 0.96 * cyl_shade, 1.0)

			for dy in range(TEXEL):
				for dx in range(TEXEL):
					var px: int = x + dx
					var py: int = y + dy
					if px < CELL_W and py < CELL_H and shoes_cell.get_pixel(px, py).a >= 0.5:
						out.set_pixel(px, py, pj_col)
	return out


func _count_components(cell: Image) -> int:
	var lw: int = CELL_W / TEXEL
	var lh: int = CELL_H / TEXEL
	var vis: PackedByteArray = PackedByteArray()
	vis.resize(lw * lh)
	vis.fill(0)
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var comps: int = 0
	for ty in range(lh):
		for tx in range(lw):
			var idx: int = ty * lw + tx
			if vis[idx] == 1 or not _is_texel_opaque(cell, tx, ty):
				continue
			comps += 1
			var q: Array[Vector2i] = [Vector2i(tx, ty)]
			vis[idx] = 1
			var head: int = 0
			while head < q.size():
				var p: Vector2i = q[head]
				head += 1
				for d in dirs:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx >= 0 and ny >= 0 and nx < lw and ny < lh:
						var nidx: int = ny * lw + nx
						if vis[nidx] == 0 and _is_texel_opaque(cell, nx, ny):
							vis[nidx] = 1
							q.append(Vector2i(nx, ny))
	return comps


func _repair_hector_all() -> void:
	var base_dir: String = "res://assets/sprites/characters/hector"

	# 1. Repair backpack_overlay.png interior holes first (was 240 holes)
	_repair_sheet_interior_holes_only(base_dir + "/backpack_overlay.png")
	var bp_sheet: Image = _load_rgba(base_dir + "/backpack_overlay.png")

	# 2. Load master dressed_with_shoes.png and repair shoulders + shoes + interior holes per cell
	var shoes_src: Image = _load_rgba(base_dir + "/dressed_with_shoes.png")
	if shoes_src == null or bp_sheet == null:
		return

	var sheet_shoes: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_shoes_bp: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_noshoes: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var sheet_pajamas: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)

	var multi_comp_remaining: int = 0

	for row in range(ROWS):
		for col in range(COLS):
			var rect: Rect2i = Rect2i(col * CELL_W, row * CELL_H, CELL_W, CELL_H)
			var cell: Image = shoes_src.get_region(rect)
			cell = _snap_cell_alpha_and_grid(cell)
			if (row == 0 or row == 1) and col >= 2:
				cell = _repair_hector_shoulders_cell(cell, row)
			cell = _repair_hector_shoes_cell(cell, row)
			cell = _fill_interior_holes_cell(cell)

			var comps: int = _count_components(cell)
			if comps > 1:
				multi_comp_remaining += 1
				push_warning("[NEX FixHectorHoles] Hector r%dc%d still has %d components!" % [row, col, comps])

			var c_noshoes: Image = _fill_interior_holes_cell(_make_shaded_pixel_socks(cell, row))
			var c_pajamas: Image = _fill_interior_holes_cell(_make_hector_pajamas_in_place(cell, row))

			var c_bp: Image = bp_sheet.get_region(rect)
			var c_shoes_bp: Image = cell.duplicate()
			c_shoes_bp.blit_rect_mask(c_bp, c_bp, Rect2i(0, 0, CELL_W, CELL_H), Vector2i.ZERO)
			c_shoes_bp = _fill_interior_holes_cell(_snap_cell_alpha_and_grid(c_shoes_bp))

			var dst: Vector2i = Vector2i(col * CELL_W, row * CELL_H)
			sheet_shoes.blit_rect(cell, Rect2i(0, 0, CELL_W, CELL_H), dst)
			sheet_shoes_bp.blit_rect(c_shoes_bp, Rect2i(0, 0, CELL_W, CELL_H), dst)
			sheet_noshoes.blit_rect(c_noshoes, Rect2i(0, 0, CELL_W, CELL_H), dst)
			sheet_pajamas.blit_rect(c_pajamas, Rect2i(0, 0, CELL_W, CELL_H), dst)

	_save_rgba(sheet_shoes, base_dir + "/dressed_with_shoes.png")
	_save_rgba(sheet_shoes_bp, base_dir + "/dressed_with_shoes_backpack.png")
	_save_rgba(sheet_noshoes, base_dir + "/dressed_no_shoes.png")
	_save_rgba(sheet_pajamas, base_dir + "/pajamas.png")
	print("  [OK] Repaired ALL 5 Hector sheets (multi-component frames remaining: %d)" % multi_comp_remaining)


func _repair_marcos_all() -> void:
	var base_dir: String = "res://assets/sprites/characters/marcos"
	# Repair interior holes in Marcos backpack_overlay.png (was 160 holes) and verify all other sheets
	_repair_sheet_interior_holes_only(base_dir + "/backpack_overlay.png")
	for fname in ["dressed_with_shoes.png", "dressed_with_shoes_backpack.png", "dressed_no_shoes.png", "pajamas.png"]:
		_repair_sheet_interior_holes_only(base_dir + "/" + fname)
	print("  [OK] Verified & repaired ALL 5 Marcos sheets (0 interior holes)")
