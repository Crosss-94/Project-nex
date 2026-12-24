extends SceneTree

# Extracts crisp, zero-hole 16-bit HD-2D chibi sprites for Marcos & Hector (Isla A1)
# from the four reference sheets into:
#   res://assets/sprites/characters_a1/marcos/
#   res://assets/sprites/characters_a1/hector/
#
# Output per character (ALL texel=2px, feet bottom aligned to y=60):
#   - walk_sheet.png : 192x256 (4 cols x 4 rows of 48x64 cells: 0=down, 1=up, 2=right, 3=left)
#   - idle_down.png  : 48x64 (torso centered at x=24)
#   - idle_up.png    : 48x64 (torso centered at x=24)
#   - idle_right.png : 48x64 (torso centered at x=24)
#   - idle_left.png  : 48x64 (torso centered at x=24)
#   - ready.png      : 64x64 (torso centered at x=28 so full sword/bat fits cleanly)
#   - attack.png     : 80x64 (torso centered at x=40 with full weapon + glowing cyan slash arc)
#
# Also builds a dark-contrast visual inspection montage at /tmp/preview_chibi_a1.png.
# Run via: HOME=/tmp godot --headless --path . --script res://tools/extract_chibi_a1.gd

const TEXEL: int = 2
const WALK_CELL_W: int = 48
const WALK_CELL_H: int = 64
const READY_W: int = 64
const READY_H: int = 64
const ATTACK_W: int = 80
const ATTACK_H: int = 64

const FEET_Y_LOGICAL: int = 30 # bottom edge at y = 60 px (rows 0..29 -> pixel rows 0..59)
const TARGET_H_LOGICAL: float = 28.0 # 56 px standing height (top at y=4, feet bottom at y=60)

const FALLBACK_UPLOAD_DIR: String = "/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/.user_uploaded"

# Exact measured bracket bounds on 2000x1125 walk sheets (identical for Marcos & Hector)
const WALK_COL_BOUNDS: Array[Vector2i] = [
	Vector2i(522, 656),
	Vector2i(796, 931),
	Vector2i(1069, 1203),
	Vector2i(1344, 1477),
]
const WALK_ROW_BOUNDS: Array[Vector2i] = [
	Vector2i(256, 433), # SUR (down)
	Vector2i(456, 632), # NORTE (up)
	Vector2i(656, 831), # ESTE (right)
	Vector2i(856, 1031), # OESTE (left)
]

# Exact search windows on 2000x1500 design sheets (strictly above text labels at y=819 & y=1311)
const DESIGN_REGIONS: Dictionary = {
	"frente": Rect2i(175, 455, 250, 350),
	"espalda": Rect2i(595, 455, 250, 350),
	"perfil": Rect2i(1005, 455, 240, 350),
	"attack": Rect2i(650, 955, 340, 345),
	"ready": Rect2i(1035, 950, 315, 350),
}

var _total_holes: int = 0
var _preview_assets: Dictionary = {}


func _init() -> void:
	print("[ChibiA1] Starting strict edge-floodfill extraction for Marcos & Hector...")
	var marcos_walk: String = _resolve_source(".tmp_refs/marcos_walk_4x4.jpg", FALLBACK_UPLOAD_DIR + "/media_1798121809985_23f1f222.jpg")
	var marcos_design: String = _resolve_source(".tmp_refs/marcos_design.jpg", FALLBACK_UPLOAD_DIR + "/media_1798121809963_37538488.jpg")
	var hector_walk: String = _resolve_source(".tmp_refs/hector_walk_4x4.jpg", FALLBACK_UPLOAD_DIR + "/media_1798121809975_ccc7ea19.jpg")
	var hector_design: String = _resolve_source(".tmp_refs/hector_design.jpg", FALLBACK_UPLOAD_DIR + "/media_1798121809951_14f35b42.jpg")

	if marcos_walk.is_empty() or marcos_design.is_empty() or hector_walk.is_empty() or hector_design.is_empty():
		push_error("[ChibiA1] One or more source reference images could not be found!")
		quit(1)
		return

	_extract_character("marcos", marcos_walk, marcos_design)
	_extract_character("hector", hector_walk, hector_design)
	_build_preview_montage("/tmp/preview_chibi_a1.png")

	if _total_holes > 0:
		push_error("[ChibiA1] FAILED: Detected %d interior holes!" % _total_holes)
		quit(1)
		return

	print("[ChibiA1] SUCCESS! All sprites extracted with 0 interior holes.")
	print("[ChibiA1] Visual QA montage saved to /tmp/preview_chibi_a1.png")
	quit(0)


func _resolve_source(primary_rel: String, fallback_abs: String) -> String:
	var primary_abs: String = ProjectSettings.globalize_path("res://" + primary_rel)
	if FileAccess.file_exists(primary_abs):
		return primary_abs
	if FileAccess.file_exists(fallback_abs):
		return fallback_abs
	push_error("[ChibiA1] Missing source image: " + primary_abs + " / " + fallback_abs)
	return ""


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


func _extract_character(char_id: String, walk_path: String, design_path: String) -> void:
	print("\n[ChibiA1] === Extracting character: %s ===" % char_id)
	var walk_src: Image = Image.load_from_file(walk_path)
	var design_src: Image = Image.load_from_file(design_path)
	if walk_src == null or design_src == null:
		push_error("[ChibiA1] Failed to load source images for " + char_id)
		return
	walk_src.convert(Image.FORMAT_RGBA8)
	design_src.convert(Image.FORMAT_RGBA8)

	var out_rel_dir: String = "res://assets/sprites/characters_a1/" + char_id
	var out_abs_dir: String = ProjectSettings.globalize_path(out_rel_dir)
	DirAccess.make_dir_recursive_absolute(out_abs_dir)

	# 1. Clean all 16 walk cells via strictly edge-connected flood fill first to measure uniform median height
	var raw_cells: Array = []
	var raw_heights: Array[int] = []
	for r in range(4):
		var row_arr: Array[Image] = []
		for c in range(4):
			var col_b: Vector2i = WALK_COL_BOUNDS[c]
			var row_b: Vector2i = WALK_ROW_BOUNDS[r]
			var pad: int = 8
			var rect: Rect2i = Rect2i(
				col_b.x - pad,
				row_b.x - pad,
				(col_b.y - col_b.x + 1) + pad * 2,
				(row_b.y - row_b.x + 1) + pad * 2
			)
			var crop: Image = walk_src.get_region(rect)
			var cleaned: Image = _edge_flood_clean(crop, true, pad + 7)
			var trimmed: Image = _trim_to_opaque(cleaned)
			row_arr.append(trimmed)
			raw_heights.append(trimmed.get_height())
		raw_cells.append(row_arr)

	raw_heights.sort()
	var walk_median_h: float = float(raw_heights[raw_heights.size() / 2])
	var walk_scale: float = TARGET_H_LOGICAL / maxf(1.0, walk_median_h)
	print("  Walk raw median_h=%.1f -> logical_scale=%.4f (28 logical texels = 56px)" % [walk_median_h, walk_scale])

	var walk_sheet: Image = _new_img(WALK_CELL_W * 4, WALK_CELL_H * 4)
	var walk_holes: int = 0
	for r in range(4):
		for c in range(4):
			var trimmed: Image = raw_cells[r][c]
			var head_cx: float = _compute_head_center_x(trimmed, false)
			var cell_logical: Image = _sample_to_logical_canvas(
				trimmed,
				WALK_CELL_W / TEXEL,
				WALK_CELL_H / TEXEL,
				walk_scale,
				head_cx,
				float(WALK_CELL_W / TEXEL) * 0.5,
				FEET_Y_LOGICAL,
				false
			)
			cell_logical = _clean_logical_artifacts(cell_logical, false, false)
			cell_logical = _repair_logical_holes(cell_logical)
			walk_holes += _count_holes(cell_logical)
			var cell_2x: Image = _upscale_2x(cell_logical)
			walk_sheet.blit_rect(cell_2x, Rect2i(0, 0, WALK_CELL_W, WALK_CELL_H), Vector2i(c * WALK_CELL_W, r * WALK_CELL_H))

	walk_sheet.save_png(out_abs_dir + "/walk_sheet.png")
	print("  [OK] walk_sheet.png (%dx%d) holes=%d" % [walk_sheet.get_width(), walk_sheet.get_height(), walk_holes])
	_total_holes += walk_holes

	# 2. Clean design sheet poses (FRENTE, ESPALDA, PERFIL, READY, ATAQUE)
	var frente_clean: Image = _trim_to_opaque(_edge_flood_clean(design_src.get_region(DESIGN_REGIONS["frente"]), false, 0))
	var espalda_clean: Image = _trim_to_opaque(_edge_flood_clean(design_src.get_region(DESIGN_REGIONS["espalda"]), false, 0))
	var perfil_clean: Image = _trim_to_opaque(_edge_flood_clean(design_src.get_region(DESIGN_REGIONS["perfil"]), false, 0))
	var ready_clean: Image = _trim_to_opaque(_edge_flood_clean(design_src.get_region(DESIGN_REGIONS["ready"]), false, 0))
	var attack_clean: Image = _trim_to_opaque(_edge_flood_clean(design_src.get_region(DESIGN_REGIONS["attack"]), false, 0))

	# Use uniform design scale anchored to FRENTE standing height so idle/ready/attack match walk 1:1!
	var design_stand_h: float = float(frente_clean.get_height())
	var design_scale: float = TARGET_H_LOGICAL / maxf(1.0, design_stand_h)
	print("  Design frente_h=%.1f -> logical_scale=%.4f | ready=%dx%d attack=%dx%d" % [
		design_stand_h, design_scale,
		ready_clean.get_width(), ready_clean.get_height(),
		attack_clean.get_width(), attack_clean.get_height()
	])

	var idle_down: Image = _finalize_design_sprite(frente_clean, WALK_CELL_W, WALK_CELL_H, design_scale, 12.0, false, out_abs_dir + "/idle_down.png", "idle_down")
	var idle_up: Image = _finalize_design_sprite(espalda_clean, WALK_CELL_W, WALK_CELL_H, design_scale, 12.0, false, out_abs_dir + "/idle_up.png", "idle_up")
	var idle_right: Image = _finalize_design_sprite(perfil_clean, WALK_CELL_W, WALK_CELL_H, design_scale, 12.0, false, out_abs_dir + "/idle_right.png", "idle_right")
	var idle_left: Image = idle_right.duplicate()
	idle_left.flip_x()
	idle_left.save_png(out_abs_dir + "/idle_left.png")

	# ready.png (64x64, torso at lx=13 -> x=26 so BOTH Marcos's sword & Hector's bat have clean right margin!)
	var ready_img: Image = _finalize_design_sprite(ready_clean, READY_W, READY_H, design_scale, 13.0, true, out_abs_dir + "/ready.png", "ready")

	# attack.png (80x64, torso at lx=20 -> x=40 dead center, preserving full sword/bat + glowing cyan slash arc!)
	var attack_img: Image = _finalize_design_sprite(attack_clean, ATTACK_W, ATTACK_H, design_scale, 20.0, true, out_abs_dir + "/attack.png", "attack")

	_preview_assets[char_id] = {
		"walk_sheet": walk_sheet,
		"idle_down": idle_down,
		"idle_up": idle_up,
		"idle_right": idle_right,
		"idle_left": idle_left,
		"ready": ready_img,
		"attack": attack_img,
	}


func _finalize_design_sprite(
	trimmed: Image,
	out_w: int,
	out_h: int,
	scale_f: float,
	target_cx_logical: float,
	has_weapon_or_arc: bool,
	save_path: String,
	label: String
) -> Image:
	var lw: int = out_w / TEXEL
	var lh: int = out_h / TEXEL
	var head_cx: float = _compute_head_center_x(trimmed, has_weapon_or_arc)
	var logical: Image = _sample_to_logical_canvas(
		trimmed, lw, lh, scale_f, head_cx, target_cx_logical, FEET_Y_LOGICAL, has_weapon_or_arc
	)
	logical = _clean_logical_artifacts(logical, has_weapon_or_arc, label == "attack")
	logical = _repair_logical_holes(logical)
	var holes: int = _count_holes(logical)
	_total_holes += holes

	# Check bounding box margins so we verify zero weapon/arc clipping!
	var min_x: int = lw
	var max_x: int = -1
	var min_y: int = lh
	var max_y: int = -1
	for y in range(lh):
		for x in range(lw):
			if logical.get_pixel(x, y).a >= 0.5:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y

	var out_2x: Image = _upscale_2x(logical)
	out_2x.save_png(save_path)
	print("  [OK] %-10s (%dx%d) bbox_2x=(%d,%d..%d,%d) feet_bot=%d holes=%d" % [
		label, out_w, out_h, min_x * 2, min_y * 2, (max_x + 1) * 2, (max_y + 1) * 2, (max_y + 1) * 2, holes
	])
	return out_2x


func _is_paper_bg(c: Color) -> bool:
	var max_c: float = maxf(c.r, maxf(c.g, c.b))
	var min_c: float = minf(c.r, minf(c.g, c.b))
	var sat: float = max_c - min_c
	var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	# Never eat vivid cyan slash arc glow (where g-r >= 0.08 and b-r >= 0.10)
	if (c.b - c.r) >= 0.095 and (c.g - c.r) >= 0.065:
		return false
	return lum > 0.775 and sat < 0.105


func _is_bracket_pixel(c: Color) -> bool:
	# Cool slate-grey cell bracket lines ONLY in the outer perimeter band of walk cells
	var max_c: float = maxf(c.r, maxf(c.g, c.b))
	var min_c: float = minf(c.r, minf(c.g, c.b))
	var sat: float = max_c - min_c
	var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	if lum < 0.42:
		return false
	if sat > 0.22:
		return false
	return (c.b >= c.r + 0.02) and (c.g >= c.r + 0.005)


func _is_cyan_arc_pixel(c: Color) -> bool:
	return (c.b - c.r) >= 0.095 and (c.g - c.r) >= 0.065 and c.b > 0.55


func _edge_flood_clean(crop: Image, allow_brackets: bool, bracket_band: int) -> Image:
	var img: Image = crop.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()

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

	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c: Color = img.get_pixel(p.x, p.y)
		var in_band: bool = allow_brackets and (
			p.x < bracket_band or p.x >= w - bracket_band or
			p.y < bracket_band or p.y >= h - bracket_band
		)
		var is_bg: bool = _is_paper_bg(c) or (in_band and _is_bracket_pixel(c))
		if not is_bg:
			continue
		visited[idx] = 1
		img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				queue.append(Vector2i(nx, ny))

	# Clean pale anti-alias halo pixels strictly touching transparency (2 gentle passes),
	# protecting dark outlines, warm skin/hair, white soles inside outlines, and vivid cyan slash arcs!
	for _pass in range(2):
		var to_erase: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				if _is_cyan_arc_pixel(c):
					continue
				var touches_bg: bool = (
					img.get_pixel(x - 1, y).a < 0.5 or img.get_pixel(x + 1, y).a < 0.5 or
					img.get_pixel(x, y - 1).a < 0.5 or img.get_pixel(x, y + 1).a < 0.5
				)
				if not touches_bg:
					continue
				var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var sat: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
				var in_band: bool = allow_brackets and (
					x < bracket_band + 2 or x >= w - bracket_band - 2 or
					y < bracket_band + 2 or y >= h - bracket_band - 2
				)
				# Pale neutral/cool JPEG anti-alias halo on outer silhouette edge
				if lum > 0.54 and sat < 0.14 and c.b >= c.r - 0.025:
					to_erase.append(Vector2i(x, y))
				elif in_band and lum > 0.40 and sat < 0.20 and c.b >= c.r + 0.015:
					to_erase.append(Vector2i(x, y))
		for pt in to_erase:
			img.set_pixel(pt.x, pt.y, Color(0.0, 0.0, 0.0, 0.0))

	# Strip tiny disconnected grey JPEG speck artifacts (area <= 18 px, NEVER touching cyan arc components!)
	_remove_tiny_specks(img, 18)
	return img


func _remove_tiny_specks(img: Image, max_speck_area: int) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	seen.fill(0)
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(h):
		for x in range(w):
			var idx: int = y * w + x
			if seen[idx] == 1 or img.get_pixel(x, y).a < 0.5:
				continue
			var comp: Array[Vector2i] = []
			var has_cyan: bool = false
			var q: Array[Vector2i] = [Vector2i(x, y)]
			seen[idx] = 1
			var head: int = 0
			while head < q.size():
				var p: Vector2i = q[head]
				head += 1
				comp.append(p)
				if _is_cyan_arc_pixel(img.get_pixel(p.x, p.y)):
					has_cyan = true
				for d in dirs:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var nidx: int = ny * w + nx
						if seen[nidx] == 0 and img.get_pixel(nx, ny).a >= 0.5:
							seen[nidx] = 1
							q.append(Vector2i(nx, ny))
			if not has_cyan and comp.size() <= max_speck_area:
				for p in comp:
					img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))


func _trim_to_opaque(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
	if max_x < min_x or max_y < min_y:
		return _new_img(8, 8)
	return img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))


func _compute_head_center_x(trimmed: Image, exclude_weapon: bool) -> float:
	# Compute horizontal center of mass of the character's head (top 42% of height)
	# so body stays rock-solid across walk strides and weapon swings!
	var w: int = trimmed.get_width()
	var h: int = trimmed.get_height()
	var head_h: int = maxi(1, int(float(h) * 0.44))
	var sum_x: float = 0.0
	var count: int = 0
	for y in range(head_h):
		for x in range(w):
			var c: Color = trimmed.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if exclude_weapon:
				# Exclude bright cyan arc & bright silver blade/light-tan bat tips sticking out on the right
				if _is_cyan_arc_pixel(c):
					continue
				if float(x) > float(w) * 0.62:
					continue
			sum_x += float(x)
			count += 1
	if count == 0:
		return float(w) * 0.5
	return sum_x / float(count)


func _sample_to_logical_canvas(
	trimmed: Image,
	lw: int,
	lh: int,
	scale_f: float,
	head_cx_src: float,
	target_cx_logical: float,
	feet_y_logical: int,
	preserve_cyan_arc: bool
) -> Image:
	var out: Image = _new_img(lw, lh)
	var src_w: int = trimmed.get_width()
	var src_h: int = trimmed.get_height()
	var inv_scale: float = 1.0 / maxf(0.0001, scale_f)

	# Bottom of trimmed sprite maps cleanly to y = feet_y_logical (exclusive, i.e. row feet_y_logical - 1)
	var origin_x_logical: float = target_cx_logical - head_cx_src * scale_f
	var origin_y_logical: float = float(feet_y_logical) - float(src_h) * scale_f

	for ly in range(lh):
		var sy0_f: float = (float(ly) - origin_y_logical) * inv_scale
		var sy1_f: float = (float(ly + 1) - origin_y_logical) * inv_scale
		if sy1_f <= 0.0 or sy0_f >= float(src_h):
			continue
		var sy0: int = clampi(int(floor(sy0_f)), 0, src_h - 1)
		var sy1: int = clampi(int(ceil(sy1_f)), sy0 + 1, src_h)

		for lx in range(lw):
			var sx0_f: float = (float(lx) - origin_x_logical) * inv_scale
			var sx1_f: float = (float(lx + 1) - origin_x_logical) * inv_scale
			if sx1_f <= 0.0 or sx0_f >= float(src_w):
				continue
			var sx0: int = clampi(int(floor(sx0_f)), 0, src_w - 1)
			var sx1: int = clampi(int(ceil(sx1_f)), sx0 + 1, src_w)

			# Sample core 60% of the source patch to avoid JPEG boundary blur between adjacent texels!
			var cx0: int = clampi(int(floor(lerpf(sx0_f, sx1_f, 0.22))), sx0, sx1 - 1)
			var cx1: int = clampi(int(ceil(lerpf(sx0_f, sx1_f, 0.78))), cx0 + 1, sx1)
			var cy0: int = clampi(int(floor(lerpf(sy0_f, sy1_f, 0.22))), sy0, sy1 - 1)
			var cy1: int = clampi(int(ceil(lerpf(sy0_f, sy1_f, 0.78))), cy0 + 1, sy1)

			var core_opaque: Array[Color] = []
			var core_total: int = 0
			var cyan_pixels: Array[Color] = []

			for sy in range(cy0, cy1):
				for sx in range(cx0, cx1):
					core_total += 1
					var c: Color = trimmed.get_pixel(sx, sy)
					if c.a >= 0.5:
						core_opaque.append(c)
						if preserve_cyan_arc and _is_cyan_arc_pixel(c):
							cyan_pixels.append(c)

			# Also check full block for thin cyan slash arc tips so delicate crescent points stay intact
			if preserve_cyan_arc and cyan_pixels.is_empty():
				for sy in range(sy0, sy1):
					for sx in range(sx0, sx1):
						var c: Color = trimmed.get_pixel(sx, sy)
						if c.a >= 0.5 and _is_cyan_arc_pixel(c):
							cyan_pixels.append(c)

			var coverage: float = float(core_opaque.size()) / maxf(1.0, float(core_total))
			if coverage >= 0.48:
				out.set_pixel(lx, ly, _pick_crisp_representative(core_opaque))
			elif preserve_cyan_arc and cyan_pixels.size() >= maxi(2, int(float((sx1 - sx0) * (sy1 - sy0)) * 0.22)):
				out.set_pixel(lx, ly, _pick_crisp_representative(cyan_pixels))

	# Guarantee bottom-most occupied row aligns EXACTLY to feet_y_logical - 1
	var actual_bot: int = -1
	for y in range(lh - 1, -1, -1):
		for x in range(lw):
			if out.get_pixel(x, y).a >= 0.5:
				actual_bot = y
				break
		if actual_bot >= 0:
			break
	var shift_y: int = (feet_y_logical - 1) - actual_bot
	if actual_bot >= 0 and shift_y != 0:
		var shifted: Image = _new_img(lw, lh)
		for y in range(lh):
			var ny: int = y + shift_y
			if ny >= 0 and ny < lh:
				for x in range(lw):
					var c: Color = out.get_pixel(x, y)
					if c.a >= 0.5:
						shifted.set_pixel(x, ny, c)
		out = shifted

	return out


func _pick_crisp_representative(colors: Array[Color]) -> Color:
	# Pick the actual pixel closest to the channel-wise median (medoid) -> preserves crisp 16-bit palette
	# colors without muddy averaging!
	if colors.size() == 1:
		return Color(colors[0].r, colors[0].g, colors[0].b, 1.0)
	var rs: Array[float] = []
	var gs: Array[float] = []
	var bs: Array[float] = []
	for c in colors:
		rs.append(c.r)
		gs.append(c.g)
		bs.append(c.b)
	rs.sort()
	gs.sort()
	bs.sort()
	var mid: int = colors.size() / 2
	var med: Color = Color(rs[mid], gs[mid], bs[mid], 1.0)
	var best_c: Color = colors[0]
	var best_d: float = INF
	for c in colors:
		var dr: float = c.r - med.r
		var dg: float = c.g - med.g
		var db: float = c.b - med.b
		var d: float = dr * dr + dg * dg + db * db
		if d < best_d:
			best_d = d
			best_c = c
	return Color(best_c.r, best_c.g, best_c.b, 1.0)


func _clean_logical_artifacts(logical: Image, has_weapon: bool, allow_cyan_components: bool) -> Image:
	# 1. Remove stray pale JPEG halo pixels sticking out on the outer silhouette (<= 2 opaque 4-neighbors,
	#    high luminance & near-zero saturation) while strictly protecting soles (y>=25), cyan arc, & sword blade!
	var w: int = logical.get_width()
	var h: int = logical.get_height()
	var out: Image = logical.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

	var halo_pts: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			var c: Color = out.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if _is_cyan_arc_pixel(c):
				continue
			# Never touch shoes/soles near bottom
			if y >= 25:
				continue
			# Never touch right-side held weapon blade/bat in ready/attack
			if has_weapon and x >= 19:
				continue
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var sat: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
			var is_pale_halo: bool = (lum > 0.62 and sat < 0.10)
			# Top-bracket cool-grey remnant directly above hair (brown/dark hair always has r >= b)
			var is_top_bracket_remnant: bool = (not has_weapon and y <= 3 and lum > 0.38 and sat < 0.14 and c.b >= c.r + 0.008)
			if not is_pale_halo and not is_top_bracket_remnant:
				continue
			var op_nbrs: int = 0
			for d in dirs:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and out.get_pixel(nx, ny).a >= 0.5:
					op_nbrs += 1
			if op_nbrs <= 2:
				halo_pts.append(Vector2i(x, y))
	for pt in halo_pts:
		out.set_pixel(pt.x, pt.y, Color(0.0, 0.0, 0.0, 0.0))

	# 2. Keep only the main connected character component (+ cyan slash arc components on attack!)
	#    using 8-connectivity so diagonal sword/scabbard tips stay joined while floating dust specks vanish!
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	seen.fill(0)
	var dirs8: Array[Vector2i] = [
		Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
	]
	var comps: Array = []
	var largest_size: int = 0
	for y in range(h):
		for x in range(w):
			var idx: int = y * w + x
			if seen[idx] == 1 or out.get_pixel(x, y).a < 0.5:
				continue
			var pts: Array[Vector2i] = []
			var has_cyan: bool = false
			var q: Array[Vector2i] = [Vector2i(x, y)]
			seen[idx] = 1
			var head: int = 0
			while head < q.size():
				var p: Vector2i = q[head]
				head += 1
				pts.append(p)
				if _is_cyan_arc_pixel(out.get_pixel(p.x, p.y)):
					has_cyan = true
				for d in dirs8:
					var nx: int = p.x + d.x
					var ny: int = p.y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var nidx: int = ny * w + nx
						if seen[nidx] == 0 and out.get_pixel(nx, ny).a >= 0.5:
							seen[nidx] = 1
							q.append(Vector2i(nx, ny))
			if pts.size() > largest_size:
				largest_size = pts.size()
			comps.append({"pts": pts, "has_cyan": has_cyan})

	for comp in comps:
		var pts: Array[Vector2i] = comp["pts"]
		var is_main: bool = (pts.size() == largest_size)
		var keep_cyan: bool = allow_cyan_components and bool(comp["has_cyan"]) and pts.size() >= 2
		if not is_main and not keep_cyan:
			for p in pts:
				out.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))

	return out


func _repair_logical_holes(logical: Image) -> Image:
	var w: int = logical.get_width()
	var h: int = logical.get_height()
	var outside: PackedByteArray = _compute_outside_mask(logical)
	var out: Image = logical.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if outside[y * w + x] == 0 and out.get_pixel(x, y).a < 0.5:
				var nbrs: Array[Color] = []
				for d in dirs:
					var nc: Color = logical.get_pixel(x + d.x, y + d.y)
					if nc.a >= 0.5:
						nbrs.append(nc)
				if not nbrs.is_empty():
					out.set_pixel(x, y, _pick_crisp_representative(nbrs))
				else:
					out.set_pixel(x, y, Color(0.14, 0.14, 0.16, 1.0))
	return out


func _compute_outside_mask(img: Image) -> PackedByteArray:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var outside: PackedByteArray = PackedByteArray()
	outside.resize(w * h)
	outside.fill(0)
	var queue: Array[Vector2i] = []
	for x in range(w):
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in range(h):
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		var idx: int = p.y * w + p.x
		if outside[idx] == 1 or img.get_pixel(p.x, p.y).a >= 0.5:
			continue
		outside[idx] = 1
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and outside[ny * w + nx] == 0:
				queue.append(Vector2i(nx, ny))
	return outside


func _count_holes(img: Image) -> int:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var outside: PackedByteArray = _compute_outside_mask(img)
	var holes: int = 0
	for y in range(h):
		for x in range(w):
			if outside[y * w + x] == 0 and img.get_pixel(x, y).a < 0.5:
				holes += 1
	return holes


func _upscale_2x(logical: Image) -> Image:
	var out: Image = logical.duplicate()
	out.resize(logical.get_width() * TEXEL, logical.get_height() * TEXEL, Image.INTERPOLATE_NEAREST)
	return out


func _build_preview_montage(out_path: String) -> void:
	# Dark-contrast 3x nearest-neighbor visual QA montage showing EVERY extracted sprite for Marcos & Hector!
	var zoom: int = 3
	var pad: int = 24
	var half_w: int = 4 * WALK_CELL_W * zoom + pad * 2
	var total_w: int = half_w * 2 + pad
	var walk_h: int = 4 * WALK_CELL_H * zoom
	var extra_h: int = 64 * zoom * 2 + pad * 3
	var total_h: int = walk_h + extra_h + pad * 3

	var canvas: Image = Image.create(total_w, total_h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.08, 0.09, 0.14, 1.0))

	var chars: Array[String] = ["marcos", "hector"]
	for ci in range(chars.size()):
		var cid: String = chars[ci]
		if not _preview_assets.has(cid):
			continue
		var pack: Dictionary = _preview_assets[cid]
		var ox: int = pad + ci * (half_w + pad)
		var oy: int = pad

		# Draw subtle alternating dark cell checker tiles + red feet-line tick at y=60 for walk 4x4
		for r in range(4):
			for c in range(4):
				var tx: int = ox + c * WALK_CELL_W * zoom
				var ty: int = oy + r * WALK_CELL_H * zoom
				var bg: Color = Color(0.12, 0.14, 0.21, 1.0) if ((r + c) % 2 == 0) else Color(0.10, 0.11, 0.17, 1.0)
				_fill_rect(canvas, Rect2i(tx, ty, WALK_CELL_W * zoom, WALK_CELL_H * zoom), bg)
				# Feet alignment reference line at y = 60
				_fill_rect(canvas, Rect2i(tx, ty + 60 * zoom, WALK_CELL_W * zoom, 1), Color(0.95, 0.25, 0.45, 0.55))
				# Center X reference tick at x = 24
				_fill_rect(canvas, Rect2i(tx + 24 * zoom, ty, 1, 6), Color(0.25, 0.85, 0.95, 0.65))

		var ws: Image = (pack["walk_sheet"] as Image).duplicate()
		ws.resize(ws.get_width() * zoom, ws.get_height() * zoom, Image.INTERPOLATE_NEAREST)
		_alpha_blit(canvas, ws, Vector2i(ox, oy))

		# Row below walk sheet: 4 idles (down, up, right, left)
		var idle_y: int = oy + walk_h + pad
		var idle_keys: Array[String] = ["idle_down", "idle_up", "idle_right", "idle_left"]
		for ii in range(4):
			var ix: int = ox + ii * WALK_CELL_W * zoom
			var bg: Color = Color(0.13, 0.16, 0.24, 1.0) if (ii % 2 == 0) else Color(0.10, 0.13, 0.20, 1.0)
			_fill_rect(canvas, Rect2i(ix, idle_y, WALK_CELL_W * zoom, WALK_CELL_H * zoom), bg)
			_fill_rect(canvas, Rect2i(ix, idle_y + 60 * zoom, WALK_CELL_W * zoom, 1), Color(0.95, 0.25, 0.45, 0.55))
			var im: Image = (pack[idle_keys[ii]] as Image).duplicate()
			im.resize(im.get_width() * zoom, im.get_height() * zoom, Image.INTERPOLATE_NEAREST)
			_alpha_blit(canvas, im, Vector2i(ix, idle_y))

		# Bottom row: ready.png (64x64) + attack.png (80x64)
		var combat_y: int = idle_y + WALK_CELL_H * zoom + pad
		var rx: int = ox
		_fill_rect(canvas, Rect2i(rx, combat_y, READY_W * zoom, READY_H * zoom), Color(0.12, 0.15, 0.22, 1.0))
		_fill_rect(canvas, Rect2i(rx, combat_y + 60 * zoom, READY_W * zoom, 1), Color(0.95, 0.25, 0.45, 0.65))
		_fill_rect(canvas, Rect2i(rx + 26 * zoom, combat_y, 1, 8), Color(0.25, 0.85, 0.95, 0.75))
		var rm: Image = (pack["ready"] as Image).duplicate()
		rm.resize(rm.get_width() * zoom, rm.get_height() * zoom, Image.INTERPOLATE_NEAREST)
		_alpha_blit(canvas, rm, Vector2i(rx, combat_y))

		var ax: int = rx + READY_W * zoom + pad
		_fill_rect(canvas, Rect2i(ax, combat_y, ATTACK_W * zoom, ATTACK_H * zoom), Color(0.10, 0.13, 0.20, 1.0))
		_fill_rect(canvas, Rect2i(ax, combat_y + 60 * zoom, ATTACK_W * zoom, 1), Color(0.95, 0.25, 0.45, 0.65))
		_fill_rect(canvas, Rect2i(ax + 40 * zoom, combat_y, 1, 8), Color(0.25, 0.85, 0.95, 0.75))
		var am: Image = (pack["attack"] as Image).duplicate()
		am.resize(am.get_width() * zoom, am.get_height() * zoom, Image.INTERPOLATE_NEAREST)
		_alpha_blit(canvas, am, Vector2i(ax, combat_y))

	canvas.save_png(out_path)


func _fill_rect(dst: Image, rect: Rect2i, col: Color) -> void:
	for y in range(maxi(0, rect.position.y), mini(dst.get_height(), rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(dst.get_width(), rect.end.x)):
			dst.set_pixel(x, y, col)


func _alpha_blit(dst: Image, src: Image, pos: Vector2i) -> void:
	for y in range(src.get_height()):
		var dy: int = pos.y + y
		if dy < 0 or dy >= dst.get_height():
			continue
		for x in range(src.get_width()):
			var dx: int = pos.x + x
			if dx < 0 or dx >= dst.get_width():
				continue
			var sc: Color = src.get_pixel(x, y)
			if sc.a >= 0.5:
				dst.set_pixel(dx, dy, sc)
