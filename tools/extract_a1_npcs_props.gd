extends SceneTree

## Headless Godot Image extractor for Isla A1 Town NPCs (8x 64x64) & HD-2D World Props (8x 128x128).
## Produces crisp 2x2 canonical pixel-art PNGs with strict edge-connected vivid magenta flood fill,
## 2-pass border-only magenta fringe despill, binary alpha, and interior hole repair.
##
## Run via:
##   HOME=/tmp godot --headless --path . --script res://tools/extract_a1_npcs_props.gd

const NPC_SHEET_CANDIDATES: Array[String] = [
	"res://.tmp_refs/town_npc_spritesheet.jpg",
	"/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/town_npc_spritesheet_1798121989122.jpg",
]
const PROP_SHEET_CANDIDATES: Array[String] = [
	"res://.tmp_refs/hd2d_props_foliage_sheet.jpg",
	"/home/cross94/.gemini/antigravity/brain/193517f9-dc1c-40ae-9463-d491236aae24/hd2d_props_foliage_sheet_clean_1798122015567.jpg",
]

const NPC_OUT_DIR: String = "res://assets/sprites/npcs_a1"
const PROP_OUT_DIR: String = "res://assets/sprites/props_a1"
const PREVIEW_PATH: String = "/tmp/preview_a1_npcs_props.png"

const TEXEL: int = 2

# NPC canonical sizing: 64x64 (32x32 logical texels x 2px), feet baseline y=60,
# uniform scale so all 8 NPCs stand shoulder-to-shoulder at exact Player25D chibi height (pixel_size=0.025).
const NPC_SIZE: int = 64
const NPC_FEET_Y: int = 60
const NPC_REF_SRC_H: float = 316.0
const NPC_TARGET_H: float = 54.0

# Prop canonical sizing: 128x128 (64x64 logical texels x 2px), bottom anchored at y=122.
const PROP_SIZE: int = 128
const PROP_BASE_Y: int = 122
const PROP_MAX_W: float = 120.0
const PROP_MAX_H: float = 116.0

const PROP_NAMES: Array[String] = [
	"prop_pine",
	"prop_blossom",
	"prop_lantern",
	"prop_obelisk",
	"prop_stall",
	"prop_fountain",
	"prop_rocks",
	"prop_sailboat",
]


func _init() -> void:
	print("[SA-11 Extractor] Starting Isla A1 NPCs (8x 64x64) & Props (8x 128x128) extraction...")

	var npc_sheet_path: String = _resolve_first_existing(NPC_SHEET_CANDIDATES)
	var prop_sheet_path: String = _resolve_first_existing(PROP_SHEET_CANDIDATES)
	if npc_sheet_path.is_empty():
		push_error("[SA-11 Extractor] Missing NPC sprite sheet!")
		quit(1)
		return
	if prop_sheet_path.is_empty():
		push_error("[SA-11 Extractor] Missing Props sprite sheet!")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NPC_OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROP_OUT_DIR))

	var npc_images: Array[Image] = _extract_npcs(npc_sheet_path)
	var prop_images: Array[Image] = _extract_props(prop_sheet_path)

	if npc_images.size() != 8 or prop_images.size() != 8:
		push_error("[SA-11 Extractor] Extraction count mismatch!")
		quit(1)
		return

	_write_preview_montage(npc_images, prop_images)
	print("[SA-11 Extractor] Preview montage written to: " + PREVIEW_PATH)
	print("[SA-11 Extractor] Done!")
	quit(0)


func _resolve_first_existing(candidates: Array[String]) -> String:
	for p in candidates:
		var abs_p: String = ProjectSettings.globalize_path(p) if p.begins_with("res://") else p
		if FileAccess.file_exists(abs_p):
			return abs_p
	return ""


func _is_vivid_magenta(c: Color) -> bool:
	return c.r > 0.60 and c.b > 0.60 and c.g < 0.35 and (c.r - c.g) > 0.32 and (c.b - c.g) > 0.32


func _is_pure_neon_magenta(c: Color) -> bool:
	# Strictly pure #FF00FF background air inside enclosed loops (stall arches, sailboat rigging).
	# Never matches purple robes, pink blossoms, or violet-cyan obelisk crystal.
	return c.r > 0.78 and c.b > 0.78 and c.g < 0.25 and (c.r - c.g) > 0.55 and (c.b - c.g) > 0.55


func _extract_npcs(sheet_path: String) -> Array[Image]:
	var src: Image = Image.load_from_file(sheet_path)
	var results: Array[Image] = []
	if src == null:
		push_error("[SA-11 Extractor] Failed to load NPC sheet: " + sheet_path)
		return results
	src.convert(Image.FORMAT_RGBA8)

	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var cw: int = sw / 4
	var ch: int = sh / 2
	var uniform_scale: float = NPC_TARGET_H / NPC_REF_SRC_H

	print("[SA-11 Extractor] Extracting 8 Town NPCs from %s (%dx%d)..." % [sheet_path, sw, sh])
	for idx in range(8):
		var row: int = idx / 4
		var col: int = idx % 4
		var x0: int = col * cw
		var y0: int = row * ch
		var rw: int = (sw - x0) if col == 3 else cw
		var rh: int = (sh - y0) if row == 1 else ch
		var cell: Image = src.get_region(Rect2i(x0, y0, rw, rh))

		_key_magenta_and_despill(cell, true, "npc")
		var out: Image = _downsample_to_grid(
			cell,
			NPC_SIZE,
			NPC_SIZE,
			NPC_FEET_Y,
			uniform_scale,
			float(NPC_SIZE - 4),
			float(NPC_FEET_Y - 2),
			0.34,
			true
		)
		# Repair ALL enclosed interior holes on chibi NPCs -> guaranteed 0 interior holes!
		out = _repair_interior_holes(out, 999999)
		_enforce_binary_alpha(out)

		var out_name: String = "npc_a1_%02d.png" % (idx + 1)
		var out_path: String = ProjectSettings.globalize_path(NPC_OUT_DIR + "/" + out_name)
		out.save_png(out_path)
		results.append(out)

		var stats: Dictionary = _audit_image(out)
		print("  [OK] %-16s %dx%d | bbox=%s | holes=%d | semi=%d | mag=%d" % [
			out_name,
			out.get_width(),
			out.get_height(),
			str(stats["bbox"]),
			int(stats["holes"]),
			int(stats["semi"]),
			int(stats["magenta"]),
		])
	return results


func _extract_props(sheet_path: String) -> Array[Image]:
	var src: Image = Image.load_from_file(sheet_path)
	var results: Array[Image] = []
	if src == null:
		push_error("[SA-11 Extractor] Failed to load Props sheet: " + sheet_path)
		return results
	src.convert(Image.FORMAT_RGBA8)

	var sw: int = src.get_width()
	var sh: int = src.get_height()
	var cw: int = sw / 4
	var ch: int = sh / 2

	print("[SA-11 Extractor] Extracting 8 HD-2D Props from %s (%dx%d)..." % [sheet_path, sw, sh])
	for idx in range(8):
		var row: int = idx / 4
		var col: int = idx % 4
		var x0: int = col * cw
		var y0: int = row * ch
		var rw: int = (sw - x0) if col == 3 else cw
		var rh: int = (sh - y0) if row == 1 else ch
		var cell: Image = src.get_region(Rect2i(x0, y0, rw, rh))

		var prop_name: String = PROP_NAMES[idx]
		# Preserve genuine open architectural gaps (market stall canopy posts & sailboat rigging),
		# while clearing pure #FF00FF air pockets and repairing any small accidental interior holes.
		var clear_enclosed_air: bool = (prop_name == "prop_stall" or prop_name == "prop_sailboat" or prop_name == "prop_lantern" or prop_name == "prop_blossom")
		_key_magenta_and_despill(cell, clear_enclosed_air, prop_name)

		var out: Image = _downsample_to_grid(
			cell,
			PROP_SIZE,
			PROP_SIZE,
			PROP_BASE_Y,
			-1.0,
			PROP_MAX_W,
			PROP_MAX_H,
			0.32,
			false
		)
		# Repair enclosed accidental holes:
		# - For solid props (pine, blossom, lantern, obelisk, fountain, rocks): repair ALL enclosed holes -> 0 holes!
		# - For open-frame props (stall awning posts, sailboat rigging): keep genuine open-air archways &
		#   rigging sky windows transparently see-through; only repair tiny <= 4px (1 logical texel) pinholes.
		var max_hole_px: int = 4 if (prop_name == "prop_stall" or prop_name == "prop_sailboat") else 999999
		out = _repair_interior_holes(out, max_hole_px)
		_post_despill_output(out, prop_name)
		_enforce_binary_alpha(out)

		var out_file: String = prop_name + ".png"
		var out_path: String = ProjectSettings.globalize_path(PROP_OUT_DIR + "/" + out_file)
		out.save_png(out_path)
		results.append(out)

		var stats: Dictionary = _audit_image(out)
		print("  [OK] %-18s %dx%d | bbox=%s | holes=%d | semi=%d | mag=%d" % [
			out_file,
			out.get_width(),
			out.get_height(),
			str(stats["bbox"]),
			int(stats["holes"]),
			int(stats["semi"]),
			int(stats["magenta"]),
		])
	return results


func _key_magenta_and_despill(img: Image, clear_enclosed_pure_bg: bool, item_tag: String = "") -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	img.convert(Image.FORMAT_RGBA8)

	# 1. Strict edge-connected vivid magenta flood fill from all 4 cell borders.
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

	var dirs: Array[Vector2i] = [
		Vector2i(-1, 0),
		Vector2i(1, 0),
		Vector2i(0, -1),
		Vector2i(0, 1),
	]

	var head: int = 0
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		var idx: int = p.y * w + p.x
		if visited[idx] == 1:
			continue
		var c: Color = img.get_pixel(p.x, p.y)
		if not _is_vivid_magenta(c):
			continue
		visited[idx] = 1
		img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))
		for d in dirs:
			var nx: int = p.x + d.x
			var ny: int = p.y + d.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
				q.append(Vector2i(nx, ny))

	# 2. Clear enclosed background air pockets (seeded strictly so interior art is preserved,
	#    while JPEG-compressed #FF00FF slits inside sailboat rigging, iron lantern curls, and the
	#    right market-stall awning gap clear completely without leaving purple webs).
	if clear_enclosed_pure_bg:
		var inner_q: Array[Vector2i] = []
		var is_no_purple_prop: bool = (item_tag == "prop_sailboat" or item_tag == "prop_lantern")
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var idx: int = y * w + x
				if visited[idx] == 1:
					continue
				var c: Color = img.get_pixel(x, y)
				if c.a <= 0.5:
					continue
				var is_seed: bool = _is_pure_neon_magenta(c)
				if not is_seed and is_no_purple_prop:
					is_seed = _is_vivid_magenta(c) or (c.r > 0.48 and c.b > 0.44 and c.g < 0.38 and (c.r - c.g) > 0.16 and (c.b - c.g) > 0.14)
				elif not is_seed and item_tag == "prop_stall":
					# Vivid magenta corner air (never touches muted dark purple grapes in lower basket)
					is_seed = (c.r > 0.62 and c.b > 0.58 and c.g < 0.34 and (c.r - c.g) > 0.34 and (c.b - c.g) > 0.30)
				if is_seed:
					inner_q.append(Vector2i(x, y))
		var ihead: int = 0
		while ihead < inner_q.size():
			var p: Vector2i = inner_q[ihead]
			ihead += 1
			var idx: int = p.y * w + p.x
			if visited[idx] == 1:
				continue
			var c: Color = img.get_pixel(p.x, p.y)
			if c.a < 0.5:
				continue
			var expandable: bool = _is_vivid_magenta(c)
			if not expandable and is_no_purple_prop:
				expandable = (c.r > 0.44 and c.b > 0.40 and c.g < 0.38 and (c.r - c.g) > 0.14 and (c.b - c.g) > 0.12)
			if not expandable:
				continue
			visited[idx] = 1
			img.set_pixel(p.x, p.y, Color(0.0, 0.0, 0.0, 0.0))
			for d in dirs:
				var nx: int = p.x + d.x
				var ny: int = p.y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and visited[ny * w + nx] == 0:
					inner_q.append(Vector2i(nx, ny))

	# 3. Border-only magenta fringe despill on opaque pixels touching transparency.
	#    Specifically neutralizes JPEG ringing on thin features (fountain spray, lantern scrolls,
	#    sailboat rigging ropes, fern tips) while protecting purple/pink interior art.
	var protect_pink_purple: bool = (item_tag == "prop_blossom" or item_tag == "prop_obelisk" or item_tag == "npc")
	var passes: int = 2 if protect_pink_purple else 4
	for pass_idx in range(passes):
		var fringe_clear: Array[Vector2i] = []
		var fringe_despill: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var touches_bg: bool = (
					img.get_pixel(x - 1, y).a < 0.5 or img.get_pixel(x + 1, y).a < 0.5 or
					img.get_pixel(x, y - 1).a < 0.5 or img.get_pixel(x, y + 1).a < 0.5
				)
				if not touches_bg:
					continue
				var rb_close: bool = absf(c.r - c.b) < 0.28
				if c.r > 0.50 and c.b > 0.50 and c.g < 0.44 and (c.r - c.g) > 0.20 and (c.b - c.g) > 0.20 and rb_close:
					fringe_clear.append(Vector2i(x, y))
				elif (c.r - c.g) > 0.06 and (c.b - c.g) > 0.06:
					if protect_pink_purple:
						if absf(c.r - c.b) < 0.22 and c.g < 0.36:
							fringe_despill.append(Vector2i(x, y))
					else:
						fringe_despill.append(Vector2i(x, y))
		for pt in fringe_clear:
			img.set_pixel(pt.x, pt.y, Color(0.0, 0.0, 0.0, 0.0))
		for pt in fringe_despill:
			var c: Color = img.get_pixel(pt.x, pt.y)
			if item_tag == "prop_fountain":
				var new_r: float = minf(c.r, c.g * 0.96)
				img.set_pixel(pt.x, pt.y, Color(new_r, c.g, maxf(c.b, c.g), 1.0))
			elif item_tag == "prop_sailboat" or item_tag == "prop_stall":
				var new_b: float = minf(c.b, c.g * 0.74)
				var new_r: float = minf(c.r, c.g + 0.14)
				img.set_pixel(pt.x, pt.y, Color(new_r, c.g, new_b, 1.0))
			elif item_tag == "prop_rocks" or item_tag == "prop_pine":
				var new_r: float = minf(c.r, c.g * 0.90)
				var new_b: float = minf(c.b, c.g * 0.82)
				img.set_pixel(pt.x, pt.y, Color(new_r, c.g, new_b, 1.0))
			elif item_tag == "prop_lantern":
				var lum: float = minf(c.g + 0.02, 0.26)
				img.set_pixel(pt.x, pt.y, Color(minf(c.r, lum + 0.03), c.g, minf(c.b, lum), 1.0))
			else:
				var cap: float = minf(c.g + 0.03, 0.24)
				img.set_pixel(pt.x, pt.y, Color(minf(c.r, cap), c.g, minf(c.b, cap * 1.05), 1.0))
		if pass_idx == 0 and item_tag == "prop_fountain":
			for y in range(1, int(float(h) * 0.42)):
				for x in range(1, w - 1):
					var c: Color = img.get_pixel(x, y)
					if c.a >= 0.5 and (c.r - c.g) > 0.06 and (c.b - c.g) > 0.06:
						img.set_pixel(x, y, Color(minf(c.r, c.g * 0.95), c.g, maxf(c.b, c.g), 1.0))


func _post_despill_output(img: Image, prop_name: String) -> void:
	# Neutralize residual JPEG magenta ringing strictly on the 2x2 canonical texel grid (0 mixels).
	var w: int = img.get_width()
	var h: int = img.get_height()
	for by in range(0, h, TEXEL):
		for bx in range(0, w, TEXEL):
			var c: Color = img.get_pixel(bx, by)
			if c.a < 0.5:
				continue
			var out_c: Color = c
			var modified: bool = false
			if prop_name == "prop_sailboat":
				if (c.r - c.g) > 0.06 and (c.b - c.g) > 0.04:
					out_c = Color(minf(c.r, c.g + 0.16), c.g, minf(c.b, c.g * 0.78), 1.0)
					modified = true
			elif prop_name == "prop_lantern":
				if (c.r - c.g) > 0.04 and (c.b - c.g) > 0.04:
					var lum: float = minf(c.g + 0.02, 0.30)
					out_c = Color(minf(c.r, lum + 0.04), c.g, minf(c.b, lum), 1.0)
					modified = true
			elif prop_name == "prop_fountain":
				if by < int(float(h) * 0.46) and (c.r - c.g) > 0.05 and (c.b - c.g) > 0.05:
					out_c = Color(minf(c.r, c.g * 0.96), c.g, maxf(c.b, c.g), 1.0)
					modified = true
			elif prop_name == "prop_stall":
				# Edge-only despill on stall so interior purple grapes stay intact while outlines turn warm wood-brown
				var touches: bool = false
				for d in [Vector2i(-TEXEL, 0), Vector2i(TEXEL, 0), Vector2i(0, -TEXEL), Vector2i(0, TEXEL)]:
					var nx: int = bx + d.x
					var ny: int = by + d.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixel(nx, ny).a < 0.5:
						touches = true
						break
				if touches and (c.r - c.g) > 0.06 and (c.b - c.g) > 0.05:
					out_c = Color(minf(c.r, c.g + 0.16), c.g, minf(c.b, c.g * 0.78), 1.0)
					modified = true
			elif prop_name == "prop_rocks":
				var touches_r: bool = false
				for d in [Vector2i(-TEXEL, 0), Vector2i(TEXEL, 0), Vector2i(0, -TEXEL), Vector2i(0, TEXEL)]:
					var nx: int = bx + d.x
					var ny: int = by + d.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h or img.get_pixel(nx, ny).a < 0.5:
						touches_r = true
						break
				if touches_r and (c.r - c.g) > 0.06 and (c.b - c.g) > 0.05:
					out_c = Color(minf(c.r, c.g * 0.92), c.g, minf(c.b, c.g * 0.84), 1.0)
					modified = true
			if modified:
				for dy in range(TEXEL):
					for dx in range(TEXEL):
						img.set_pixel(bx + dx, by + dy, out_c)


func _downsample_to_grid(
	src: Image,
	out_w: int,
	out_h: int,
	anchor_y: int,
	preferred_scale: float,
	max_w: float,
	max_h: float,
	coverage_threshold: float,
	crisp_center_sample: bool = false
) -> Image:
	var w: int = src.get_width()
	var h: int = src.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if src.get_pixel(x, y).a >= 0.5:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	var out: Image = Image.create(out_w, out_h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 0.0, 0.0, 0.0))
	if max_x < min_x or max_y < min_y:
		return out

	var trim_w: float = float(max_x - min_x + 1)
	var trim_h: float = float(max_y - min_y + 1)
	var fit_scale: float = minf(max_w / trim_w, max_h / trim_h)
	var scale_f: float = fit_scale if preferred_scale <= 0.0 else minf(preferred_scale, fit_scale)

	# Snap logical width/height to even multiples of TEXEL for razor-sharp 2x2 blocks.
	var logical_cols: int = out_w / TEXEL
	var logical_rows: int = out_h / TEXEL
	var target_lw: int = clampi(int(round((trim_w * scale_f) / float(TEXEL))), 1, logical_cols - 2)
	var target_lh: int = clampi(int(round((trim_h * scale_f) / float(TEXEL))), 1, logical_rows - 2)

	var ox_l: int = (logical_cols - target_lw) / 2
	var oy_l: int = (anchor_y / TEXEL) - target_lh
	if oy_l < 1:
		oy_l = 1

	# Area-average ONLY opaque source pixels inside each logical texel footprint!
	# For chibi NPCs (crisp_center_sample=true), use tight center-weighted sampling so dark eyes
	# and pixel-art outlines stay super crisp and expressive instead of washing into skin tone!
	for ly in range(target_lh):
		var sy0: float = float(min_y) + (float(ly) / float(target_lh)) * trim_h
		var sy1: float = float(min_y) + (float(ly + 1) / float(target_lh)) * trim_h
		var sy_mid: float = (sy0 + sy1) * 0.5
		var sy_half: float = maxf((sy1 - sy0) * 0.5, 0.5)
		var iy0: int = clampi(int(floor(sy0)), min_y, max_y)
		var iy1: int = clampi(int(ceil(sy1)) - 1, iy0, max_y)
		for lx in range(target_lw):
			var sx0: float = float(min_x) + (float(lx) / float(target_lw)) * trim_w
			var sx1: float = float(min_x) + (float(lx + 1) / float(target_lw)) * trim_w
			var sx_mid: float = (sx0 + sx1) * 0.5
			var sx_half: float = maxf((sx1 - sx0) * 0.5, 0.5)
			var ix0: int = clampi(int(floor(sx0)), min_x, max_x)
			var ix1: int = clampi(int(ceil(sx1)) - 1, ix0, max_x)

			var r_sum: float = 0.0
			var g_sum: float = 0.0
			var b_sum: float = 0.0
			var w_sum: float = 0.0
			var opaque_cnt: int = 0
			var total_cnt: int = 0
			for sy in range(iy0, iy1 + 1):
				var dy_n: float = absf((float(sy) + 0.5 - sy_mid) / sy_half)
				for sx in range(ix0, ix1 + 1):
					total_cnt += 1
					var c: Color = src.get_pixel(sx, sy)
					if c.a >= 0.5:
						opaque_cnt += 1
						var wt: float = 1.0
						if crisp_center_sample:
							var dx_n: float = absf((float(sx) + 0.5 - sx_mid) / sx_half)
							var dist: float = sqrt(dx_n * dx_n + dy_n * dy_n)
							wt = exp(-dist * dist * 2.2)
						r_sum += c.r * wt
						g_sum += c.g * wt
						b_sum += c.b * wt
						w_sum += wt

			var cov: float = float(opaque_cnt) / maxf(float(total_cnt), 1.0)
			if cov >= coverage_threshold and w_sum > 0.0001:
				var avg_col: Color = Color(
					r_sum / w_sum,
					g_sum / w_sum,
					b_sum / w_sum,
					1.0
				)
				var dst_x: int = (ox_l + lx) * TEXEL
				var dst_y: int = (oy_l + ly) * TEXEL
				if dst_x >= 0 and dst_y >= 0 and dst_x + TEXEL <= out_w and dst_y + TEXEL <= out_h:
					for dy in range(TEXEL):
						for dx in range(TEXEL):
							out.set_pixel(dst_x + dx, dst_y + dy, avg_col)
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


func _repair_interior_holes(img: Image, max_component_pixels: int) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ext: PackedByteArray = _find_exterior_mask(img)
	var out: Image = img.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

	# Find connected components of interior transparent pixels
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	seen.fill(0)
	var to_fill: Array[Vector2i] = []

	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var idx: int = y * w + x
			if out.get_pixel(x, y).a < 0.5 and ext[idx] == 0 and seen[idx] == 0:
				var comp: Array[Vector2i] = []
				var cq: Array[Vector2i] = [Vector2i(x, y)]
				seen[idx] = 1
				var chead: int = 0
				while chead < cq.size():
					var p: Vector2i = cq[chead]
					chead += 1
					comp.append(p)
					for d in dirs:
						var nx: int = p.x + d.x
						var ny: int = p.y + d.y
						if nx >= 0 and ny >= 0 and nx < w and ny < h:
							var nidx: int = ny * w + nx
							if seen[nidx] == 0 and ext[nidx] == 0 and out.get_pixel(nx, ny).a < 0.5:
								seen[nidx] = 1
								cq.append(Vector2i(nx, ny))
				if comp.size() <= max_component_pixels:
					for pt in comp:
						to_fill.append(pt)

	if to_fill.is_empty():
		return out

	# Fill iteratively on the 2x2 canonical texel grid from opaque neighbors.
	var fill_mask: PackedByteArray = PackedByteArray()
	fill_mask.resize(w * h)
	fill_mask.fill(0)
	for pt in to_fill:
		fill_mask[pt.y * w + pt.x] = 1

	for _iter in range(12):
		var changed: bool = false
		for by in range(0, h, TEXEL):
			for bx in range(0, w, TEXEL):
				if fill_mask[by * w + bx] == 0 or out.get_pixel(bx, by).a >= 0.5:
					continue
				var r_sum: float = 0.0
				var g_sum: float = 0.0
				var b_sum: float = 0.0
				var cnt: int = 0
				for d in dirs:
					var nx: int = bx + d.x * TEXEL
					var ny: int = by + d.y * TEXEL
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var nc: Color = out.get_pixel(nx, ny)
						if nc.a >= 0.5:
							r_sum += nc.r
							g_sum += nc.g
							b_sum += nc.b
							cnt += 1
				if cnt > 0:
					var col: Color = Color(r_sum / float(cnt), g_sum / float(cnt), b_sum / float(cnt), 1.0)
					for dy in range(TEXEL):
						for dx in range(TEXEL):
							out.set_pixel(bx + dx, by + dy, col)
					changed = true
		if not changed:
			break
	return out


func _enforce_binary_alpha(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))


func _audit_image(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ext: PackedByteArray = _find_exterior_mask(img)
	var holes: int = 0
	var semi: int = 0
	var magenta: int = 0
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			var a8: int = c.a8
			if a8 > 0 and a8 < 255:
				semi += 1
			if a8 < 255 and ext[y * w + x] == 0:
				holes += 1
			if a8 == 255:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y
				if _is_pure_neon_magenta(c):
					magenta += 1
	return {
		"holes": holes,
		"semi": semi,
		"magenta": magenta,
		"bbox": Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1),
	}


func _write_preview_montage(npcs: Array[Image], props: Array[Image]) -> void:
	# Build a crisp nearest-neighbor inspection montage on a neutral slate/forest checker background
	# Top 2 rows: 8 NPCs zoomed 4x (256x256 per tile)
	# Bottom 2 rows: 8 Props zoomed 2x (256x256 per tile)
	var tile: int = 256
	var pad: int = 12
	var cols: int = 4
	var rows: int = 4
	var mw: int = cols * (tile + pad) + pad
	var mh: int = rows * (tile + pad) + pad

	var canvas: Image = Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.08, 0.10, 0.14, 1.0))

	# Draw NPCs (rows 0..1) and Props (rows 2..3)
	for i in range(8):
		var r: int = i / 4
		var c: int = i % 4
		var dx: int = pad + c * (tile + pad)
		var dy: int = pad + r * (tile + pad)
		_draw_checker_tile(canvas, dx, dy, tile, Color(0.16, 0.21, 0.26, 1.0), Color(0.20, 0.27, 0.32, 1.0))
		var zoomed_npc: Image = npcs[i].duplicate()
		zoomed_npc.resize(tile, tile, Image.INTERPOLATE_NEAREST)
		canvas.blend_rect(zoomed_npc, Rect2i(0, 0, tile, tile), Vector2i(dx, dy))
		# Draw subtle cyan baseline guide at feet y=60*4=240
		for gx in range(tile):
			canvas.set_pixel(dx + gx, dy + NPC_FEET_Y * 4, Color(0.20, 0.85, 1.0, 0.45))

	for i in range(8):
		var r: int = 2 + (i / 4)
		var c: int = i % 4
		var dx: int = pad + c * (tile + pad)
		var dy: int = pad + r * (tile + pad)
		_draw_checker_tile(canvas, dx, dy, tile, Color(0.18, 0.26, 0.18, 1.0), Color(0.22, 0.31, 0.22, 1.0))
		var zoomed_prop: Image = props[i].duplicate()
		zoomed_prop.resize(tile, tile, Image.INTERPOLATE_NEAREST)
		canvas.blend_rect(zoomed_prop, Rect2i(0, 0, tile, tile), Vector2i(dx, dy))
		# Draw subtle cyan baseline guide at base y=122*2=244
		for gx in range(tile):
			canvas.set_pixel(dx + gx, dy + PROP_BASE_Y * 2, Color(0.20, 0.85, 1.0, 0.45))

	canvas.save_png(PREVIEW_PATH)


func _draw_checker_tile(canvas: Image, x0: int, y0: int, size: int, c1: Color, c2: Color) -> void:
	for y in range(size):
		for x in range(size):
			var even: bool = (((x / 16) + (y / 16)) % 2) == 0
			canvas.set_pixel(x0 + x, y0 + y, c1 if even else c2)
