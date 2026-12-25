extends SceneTree

# Upgrades Isla A1 chibi walk sheets for Marcos and Hector from rigid 4-frame sheets
# to biomechanically fluid 8-frame cycles (384x256 = 8 cols x 4 rows of 48x64, exact 2x2 grid).
#
# Preserves 100% of authentic head/hair/face/chest-gem/sword-scabbard/Adidas-stripes from
# each character's canonical idle_*.png while animating true alternating leg strides,
# knee passing/crosses, opposite arm swing, and subtle +/-1 logical-texel torso bob.
# Strictly 0 interior holes, 0 semi-transparent pixels, 0 changes to Mostoles sprites!
#
# Run via: HOME=/tmp godot --headless --path . --script res://tools/upgrade_chibi_walk_8frames.gd

const LW: int = 24
const LH: int = 32
const SCALE: int = 2
const CELL_W: int = LW * SCALE  # 48
const CELL_H: int = LH * SCALE  # 64
const FRAMES: int = 8
const ROWS: int = 4

const BASE_DIR: String = "res://assets/sprites/characters_a1"


func _init() -> void:
	print("[ChibiWalk8] Upgrading Marcos & Hector Isla A1 walk_sheet.png to fluid 8-frame cycles (384x256)...")
	_build_character_sheet("marcos")
	_build_character_sheet("hector")
	print("[ChibiWalk8] Complete!")
	quit(0)


func _load_logical(res_path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var src: Image = Image.load_from_file(abs_path)
	if src == null or src.is_empty():
		push_error("[ChibiWalk8] Missing image: " + res_path)
		return null
	src.convert(Image.FORMAT_RGBA8)
	var out: Image = Image.create(LW, LH, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for ty in range(LH):
		for tx in range(LW):
			var c: Color = src.get_pixel(tx * SCALE, ty * SCALE)
			if c.a >= 0.5:
				out.set_pixel(tx, ty, Color(c.r, c.g, c.b, 1.0))
	return out


func _upscale_cell(logical: Image) -> Image:
	var out: Image = Image.create(CELL_W, CELL_H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for ty in range(LH):
		for tx in range(LW):
			var c: Color = logical.get_pixel(tx, ty)
			if c.a < 0.5:
				continue
			var oc: Color = Color(c.r, c.g, c.b, 1.0)
			out.set_pixel(tx * 2, ty * 2, oc)
			out.set_pixel(tx * 2 + 1, ty * 2, oc)
			out.set_pixel(tx * 2, ty * 2 + 1, oc)
			out.set_pixel(tx * 2 + 1, ty * 2 + 1, oc)
	return out


func _set_px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < LW and y >= 0 and y < LH:
		img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))


func _get_palette(char_id: String) -> Dictionary:
	if char_id == "marcos":
		return {
			"outline": Color("#1b171b"),
			"pants_dark": Color("#1f2430"),
			"pants_mid": Color("#2f3747"),
			"pants_lit": Color("#444f63"),
			"shoe_dark": Color("#42281c"),
			"shoe_mid": Color("#6e432c"),
			"shoe_lit": Color("#996241"),
			"sole": Color("#2a1912"),
			"sleeve_dark": Color("#232732"),
			"sleeve_mid": Color("#353b4a"),
			"skin": Color("#efc29b"),
			"skin_shade": Color("#cc966e"),
			"hip_y": 24,
			"arm_y0": 18,
			"arm_y1": 23,
		}
	return {
		"outline": Color("#1a1920"),
		"pants_dark": Color("#1d2028"),
		"pants_mid": Color("#2c313d"),
		"pants_lit": Color("#404757"),
		"shoe_dark": Color("#252830"),
		"shoe_mid": Color("#3d424e"),
		"shoe_lit": Color("#c8d0db"),
		"sole": Color("#e8edf2"),
		"sleeve_dark": Color("#20242d"),
		"sleeve_mid": Color("#303642"),
		"skin": Color("#f0c39a"),
		"skin_shade": Color("#ce976c"),
		"hip_y": 24,
		"arm_y0": 18,
		"arm_y1": 23,
	}


func _copy_upper_body(src: Image, dst: Image, max_y_inclusive: int, dy: int, dx: int = 0) -> void:
	for y in range(0, mini(max_y_inclusive + 1, LH)):
		var ty: int = y + dy
		if ty < 0 or ty >= LH:
			continue
		for x in range(LW):
			var tx: int = x + dx
			if tx < 0 or tx >= LW:
				continue
			var c: Color = src.get_pixel(x, y)
			if c.a >= 0.5:
				dst.set_pixel(tx, ty, c)


func _fill_interior_holes(img: Image) -> void:
	# Edge-connected 4-neighbor BFS guarantees 0 interior transparent holes!
	var ext: PackedByteArray = PackedByteArray()
	ext.resize(LW * LH)
	ext.fill(0)
	var q: Array[Vector2i] = []
	for x in range(LW):
		if img.get_pixel(x, 0).a < 0.5:
			ext[x] = 1
			q.append(Vector2i(x, 0))
		if img.get_pixel(x, LH - 1).a < 0.5:
			ext[(LH - 1) * LW + x] = 1
			q.append(Vector2i(x, LH - 1))
	for y in range(LH):
		if img.get_pixel(0, y).a < 0.5 and ext[y * LW] == 0:
			ext[y * LW] = 1
			q.append(Vector2i(0, y))
		if img.get_pixel(LW - 1, y).a < 0.5 and ext[y * LW + LW - 1] == 0:
			ext[y * LW + LW - 1] = 1
			q.append(Vector2i(LW - 1, y))

	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and nx < LW and ny >= 0 and ny < LH:
				var idx: int = ny * LW + nx
				if ext[idx] == 0 and img.get_pixel(nx, ny).a < 0.5:
					ext[idx] = 1
					q.append(Vector2i(nx, ny))

	for y in range(LH):
		for x in range(LW):
			if ext[y * LW + x] == 0 and img.get_pixel(x, y).a < 0.5:
				var fill_c: Color = Color("#2b303c")
				for d in dirs:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and nx < LW and ny >= 0 and ny < LH:
						var nc: Color = img.get_pixel(nx, ny)
						if nc.a >= 0.5:
							fill_c = nc
							break
				img.set_pixel(x, y, fill_c)


func _draw_front_back_leg(
	img: Image,
	cx: int,
	top_y: int,
	foot_y: int,
	is_forward: bool,
	is_back_view: bool,
	pal: Dictionary
) -> void:
	# Draws a crisp 4-texel-wide chibi leg + shaded boot/sneaker from hip down to foot_y (ground <= 29)
	var out_c: Color = pal["outline"]
	var p_dark: Color = pal["pants_dark"]
	var p_mid: Color = pal["pants_lit"] if is_forward else pal["pants_mid"]
	var s_dark: Color = pal["shoe_dark"]
	var s_mid: Color = pal["shoe_mid"]
	var s_lit: Color = pal["shoe_lit"]
	var sole_c: Color = pal["sole"]

	var leg_len: int = maxi(2, foot_y - top_y)
	for ly in range(top_y, foot_y + 1):
		var is_shoe: bool = ly >= foot_y - 1
		var is_sole: bool = ly == foot_y
		if is_sole:
			_set_px(img, cx - 1, ly, out_c)
			_set_px(img, cx, ly, sole_c if is_forward else s_dark)
			_set_px(img, cx + 1, ly, sole_c if is_forward else s_dark)
			_set_px(img, cx + 2, ly, out_c)
		elif is_shoe:
			_set_px(img, cx - 1, ly, out_c)
			_set_px(img, cx, ly, s_lit if (is_forward and not is_back_view) else s_mid)
			_set_px(img, cx + 1, ly, s_mid if is_forward else s_dark)
			_set_px(img, cx + 2, ly, out_c)
		else:
			_set_px(img, cx - 1, ly, out_c)
			_set_px(img, cx, ly, p_mid if is_forward else p_dark)
			_set_px(img, cx + 1, ly, p_dark)
			_set_px(img, cx + 2, ly, out_c)
	# Sole bottom outline pixel line when foot is lifted off ground
	if foot_y < 29 and leg_len >= 2:
		_set_px(img, cx, foot_y + 1, out_c)
		_set_px(img, cx + 1, foot_y + 1, out_c)


func _build_front_back_frame(base: Image, f: int, is_back_view: bool, pal: Dictionary) -> Image:
	# 8-frame front/back cycle:
	#   0: L forward contact | 1: L absorb (dy=+1) | 2: L pass | 3: R drive (dy=-1)
	#   4: R forward contact | 5: R absorb (dy=+1) | 6: R pass | 7: L drive (dy=-1)
	var bob_arr: Array[int] = [0, 1, 0, -1, 0, 1, 0, -1]
	var l_foot_arr: Array[int] = [30, 29, 29, 28, 27, 28, 29, 29]
	var r_foot_arr: Array[int] = [27, 28, 29, 29, 30, 29, 29, 28]
	var l_fwd_arr: Array[bool] = [true, true, false, false, false, false, true, true]
	var r_fwd_arr: Array[bool] = [false, false, true, true, true, true, false, false]
	# Subtle opposing arm swing shift (left arm vs right arm vertical delta)
	var l_arm_dy: Array[int] = [-1, 0, 0, 1, 1, 0, 0, -1]
	var r_arm_dy: Array[int] = [1, 0, 0, -1, -1, 0, 0, 1]

	var dy: int = bob_arr[f]
	var hip_y: int = int(pal["hip_y"]) + dy
	var out: Image = Image.create(LW, LH, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))

	# Draw legs first (behind lower hem), grounded solidly to y <= 30 (60px in 48x64 cell)
	var l_fy: int = mini(30, l_foot_arr[f])
	var r_fy: int = mini(30, r_foot_arr[f])
	# Draw rear leg first, forward leg second for crisp depth overlap
	if l_fwd_arr[f]:
		_draw_front_back_leg(out, 13, hip_y, r_fy, false, is_back_view, pal)
		_draw_front_back_leg(out, 9, hip_y, l_fy, true, is_back_view, pal)
	else:
		_draw_front_back_leg(out, 9, hip_y, l_fy, false, is_back_view, pal)
		_draw_front_back_leg(out, 13, hip_y, r_fy, true, is_back_view, pal)

	# Copy crisp authentic upper body (head + torso up to hip_y) with subtle vertical stride bob
	_copy_upper_body(base, out, int(pal["hip_y"]), dy, 0)

	# Animate subtle opposing hand/arm pump on outer edges (x=5..7 left, x=16..18 right)
	var ay0: int = int(pal["arm_y0"])
	var ay1: int = int(pal["arm_y1"])
	var la_shift: int = l_arm_dy[f]
	var ra_shift: int = r_arm_dy[f]
	if la_shift != 0:
		for y in range(ay0, ay1 + 1):
			for x in range(5, 8):
				var c: Color = base.get_pixel(x, y)
				if c.a >= 0.5:
					_set_px(out, x, y + dy + la_shift, c)
	if ra_shift != 0:
		for y in range(ay0, ay1 + 1):
			for x in range(16, 19):
				var c: Color = base.get_pixel(x, y)
				if c.a >= 0.5:
					_set_px(out, x, y + dy + ra_shift, c)

	# Clean groin/hip seam fill so no 1px gap ever opens between torso and animated legs
	var seam_y: int = clampi(int(pal["hip_y"]) + dy, 0, LH - 2)
	for x in range(9, 15):
		if out.get_pixel(x, seam_y).a < 0.5:
			_set_px(out, x, seam_y, pal["pants_dark"])
		if out.get_pixel(x, seam_y + 1).a < 0.5 and (x != 11 and x != 12):
			_set_px(out, x, seam_y + 1, pal["pants_dark"])

	_fill_interior_holes(out)
	return out


func _draw_side_leg(
	img: Image,
	hip_x: int,
	hip_y: int,
	foot_x: int,
	foot_y: int,
	knee_bias_x: int,
	is_near_leg: bool,
	pal: Dictionary
) -> void:
	# Draws an articulated 2-segment side-profile chibi leg (thigh -> knee -> calf -> shoe facing +X!)
	var out_c: Color = pal["outline"]
	var p_fill: Color = pal["pants_lit"] if is_near_leg else pal["pants_dark"]
	var p_edge: Color = pal["pants_mid"] if is_near_leg else pal["outline"]
	var s_fill: Color = pal["shoe_mid"] if is_near_leg else pal["shoe_dark"]
	var s_hi: Color = pal["shoe_lit"] if is_near_leg else pal["shoe_mid"]
	var sole_c: Color = pal["sole"] if is_near_leg else pal["shoe_dark"]

	var knee_x: float = (float(hip_x) + float(foot_x)) * 0.5 + float(knee_bias_x)
	var knee_y: float = float(hip_y) + float(foot_y - hip_y) * 0.48

	# Rasterize thigh (hip -> knee) and calf (knee -> ankle) with crisp 3-texel width + outline
	var ankle_y: int = maxi(hip_y + 1, foot_y - 1)
	for seg in range(2):
		var p0: Vector2 = Vector2(float(hip_x), float(hip_y)) if seg == 0 else Vector2(knee_x, knee_y)
		var p1: Vector2 = Vector2(knee_x, knee_y) if seg == 0 else Vector2(float(foot_x), float(ankle_y))
		var steps: int = maxi(4, int(ceil(p0.distance_to(p1) * 2.0)))
		for s in range(steps + 1):
			var t: float = float(s) / float(steps)
			var px: int = int(round(lerpf(p0.x, p1.x, t)))
			var py: int = int(round(lerpf(p0.y, p1.y, t)))
			_set_px(img, px - 1, py, out_c)
			_set_px(img, px, py, p_fill)
			_set_px(img, px + 1, py, p_edge)
			_set_px(img, px + 2, py, out_c)

	# Draw side-profile shoe/boot pointing right (+X: heel at foot_x-1, toe at foot_x+3)
	var sy: int = clampi(foot_y, hip_y + 2, 30)
	_set_px(img, foot_x - 1, sy - 1, out_c)
	_set_px(img, foot_x, sy - 1, s_fill)
	_set_px(img, foot_x + 1, sy - 1, s_hi)
	_set_px(img, foot_x + 2, sy - 1, s_fill)
	_set_px(img, foot_x + 3, sy - 1, out_c)

	_set_px(img, foot_x - 1, sy, out_c)
	_set_px(img, foot_x, sy, sole_c)
	_set_px(img, foot_x + 1, sy, sole_c)
	_set_px(img, foot_x + 2, sy, sole_c)
	_set_px(img, foot_x + 3, sy, out_c)

	# Subtle ground-edge outline when foot is raised mid-stride
	if sy < 30:
		_set_px(img, foot_x, sy + 1, out_c)
		_set_px(img, foot_x + 1, sy + 1, out_c)
		_set_px(img, foot_x + 2, sy + 1, out_c)


func _draw_side_arm(img: Image, sh_x: int, sh_y: int, hand_x: int, hand_y: int, is_near: bool, pal: Dictionary) -> void:
	var out_c: Color = pal["outline"]
	var sl_c: Color = pal["sleeve_mid"] if is_near else pal["sleeve_dark"]
	var sk_c: Color = pal["skin"] if is_near else pal["skin_shade"]
	var steps: int = maxi(3, int(ceil(Vector2(sh_x, sh_y).distance_to(Vector2(hand_x, hand_y)) * 2.0)))
	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var px: int = int(round(lerpf(float(sh_x), float(hand_x), t)))
		var py: int = int(round(lerpf(float(sh_y), float(hand_y), t)))
		var col: Color = sk_c if t > 0.72 else sl_c
		_set_px(img, px - 1, py, out_c)
		_set_px(img, px, py, col)
		_set_px(img, px + 1, py, out_c)


func _build_side_right_frame(base: Image, f: int, pal: Dictionary) -> Image:
	# Authentic 8-frame side-profile (+X right) walk cycle with TRUE scissor -> pass -> opposite scissor!
	#   0: Stride A (Near fwd +4, Far back -4)
	#   1: Absorb A (Near planted +2, Far trailing -3, dy=+1)
	#   2: Pass   A (Near straight 0, Far crossing 0 lifted y=29)
	#   3: Drive  B (Far knee driving +3 lifted y=29, Near push -2, dy=-1)
	#   4: Stride B (Far fwd +4, Near back -4)
	#   5: Absorb B (Far planted +2, Near trailing -3, dy=+1)
	#   6: Pass   B (Far straight 0, Near crossing 0 lifted y=29)
	#   7: Drive  A (Near knee driving +3 lifted y=29, Far push -2, dy=-1)
	var bob_arr: Array[int] = [0, 1, 0, -1, 0, 1, 0, -1]
	var near_fx: Array[int] = [15, 13, 11, 9,  8,  9, 11, 14]
	var near_fy: Array[int] = [30, 30, 30, 29, 30, 29, 28, 29]
	var near_kb: Array[int] = [1,  1,  0,  0,  0,  1,  2,  2]

	var far_fx: Array[int]  = [8,  9,  11, 14, 15, 13, 11, 9]
	var far_fy: Array[int]  = [30, 29, 28, 29, 30, 30, 30, 29]
	var far_kb: Array[int]  = [0,  1,  2,  2,  1,  1,  0,  0]

	# Opposite arm swing (far arm swings with near leg; near arm swings with far leg!)
	var near_hx: Array[int] = [9,  10, 12, 14, 15, 14, 12, 10]
	var far_hx: Array[int]  = [15, 14, 12, 10, 9,  10, 12, 14]

	var dy: int = bob_arr[f]
	var hip_x: int = 11
	var hip_y: int = int(pal["hip_y"]) + dy
	var sh_x: int = 11
	var sh_y: int = 19 + dy

	var out: Image = Image.create(LW, LH, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))

	# 1. Far arm (behind torso)
	if far_hx[f] >= 13 or far_hx[f] <= 9:
		_draw_side_arm(out, sh_x + 1, sh_y, far_hx[f], 23 + dy, false, pal)

	# 2. Far leg (darker shaded, behind near leg)
	_draw_side_leg(out, hip_x, hip_y, far_fx[f], far_fy[f], far_kb[f], false, pal)

	# 3. Near leg (brighter shaded, cleanly overlapping far leg during passing frames!)
	_draw_side_leg(out, hip_x, hip_y, near_fx[f], near_fy[f], near_kb[f], true, pal)

	# 4. Crisp authentic upper body (head, hair, face, sword scabbard / Adidas stripe)
	_copy_upper_body(base, out, int(pal["hip_y"]), dy, 0)

	# 5. Near arm swinging smoothly in front of torso
	_draw_side_arm(out, sh_x, sh_y, near_hx[f], 23 + dy, true, pal)

	_fill_interior_holes(out)
	return out


func _mirror_horizontal(src: Image) -> Image:
	var out: Image = Image.create(LW, LH, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in range(LH):
		for x in range(LW):
			out.set_pixel(LW - 1 - x, y, src.get_pixel(x, y))
	return out


func _build_character_sheet(char_id: String) -> void:
	var dir_path: String = BASE_DIR + "/" + char_id
	var idle_down: Image = _load_logical(dir_path + "/idle_down.png")
	var idle_up: Image = _load_logical(dir_path + "/idle_up.png")
	var idle_right: Image = _load_logical(dir_path + "/idle_right.png")
	if idle_down == null or idle_up == null or idle_right == null:
		return

	var pal: Dictionary = _get_palette(char_id)
	var sheet: Image = Image.create(CELL_W * FRAMES, CELL_H * ROWS, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	for f in range(FRAMES):
		var f_down: Image = _build_front_back_frame(idle_down, f, false, pal)
		var f_up: Image = _build_front_back_frame(idle_up, f, true, pal)
		var f_right: Image = _build_side_right_frame(idle_right, f, pal)
		var f_left: Image = _mirror_horizontal(f_right)

		sheet.blit_rect(_upscale_cell(f_down), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(f * CELL_W, 0 * CELL_H))
		sheet.blit_rect(_upscale_cell(f_up), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(f * CELL_W, 1 * CELL_H))
		sheet.blit_rect(_upscale_cell(f_right), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(f * CELL_W, 2 * CELL_H))
		sheet.blit_rect(_upscale_cell(f_left), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(f * CELL_W, 3 * CELL_H))

	var save_path: String = ProjectSettings.globalize_path(dir_path + "/walk_sheet.png")
	var err: Error = sheet.save_png(save_path)
	if err != OK:
		push_error("[ChibiWalk8] Failed saving " + save_path)
	else:
		print("  -> Saved 8-frame sheet: %s (%dx%d)" % [dir_path + "/walk_sheet.png", sheet.get_width(), sheet.get_height()])
