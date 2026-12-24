extends SceneTree

# Crisp 2x pixel-art UI generator for NEX ObjectiveCard HUD.
# Run via: HOME=/tmp godot --headless --path . --script res://tools/generate_objective_ui_art.gd

const OUT_DIR: String = "res://assets/sprites/ui"

# Frame palette (dark slate-blue metal + bronze/copper riveted corners)
const C_INK: Color = Color(0.047, 0.067, 0.094, 1.0)            # #0c1118
const C_STEEL_HI: Color = Color(0.353, 0.424, 0.494, 1.0)       # #5a6c7e
const C_STEEL_MID: Color = Color(0.243, 0.310, 0.376, 1.0)      # #3e4f60
const C_STEEL_SHAD: Color = Color(0.161, 0.212, 0.271, 1.0)     # #293645
const C_GROOVE: Color = Color(0.075, 0.106, 0.141, 1.0)         # #131b24
const C_INNER_HI: Color = Color(0.220, 0.286, 0.353, 1.0)       # #38495a
const C_INNER_LO: Color = Color(0.141, 0.192, 0.247, 1.0)       # #24313f

const C_HEADER_BG: Color = Color(0.157, 0.216, 0.278, 0.97)     # #283747
const C_HEADER_DITHER: Color = Color(0.118, 0.169, 0.220, 0.97) # #1e2b38
const C_HEADER_SHAD: Color = Color(0.125, 0.176, 0.231, 0.97)   # #202d3b
const C_HEADER_LIFT: Color = Color(0.184, 0.251, 0.322, 0.97)   # #2f4052

const C_BODY_BG: Color = Color(0.106, 0.145, 0.188, 0.97)       # #1b2530
const C_BODY_LIFT: Color = Color(0.129, 0.176, 0.227, 0.97)     # #212d3a

# Bronze / copper corner bracket palette
const C_COP_OUT: Color = Color(0.071, 0.047, 0.039, 1.0)        # #120c0a
const C_COP_SPEC: Color = Color(0.922, 0.725, 0.486, 1.0)       # #ebb97c
const C_COP_HI: Color = Color(0.831, 0.608, 0.361, 1.0)         # #d49b5c
const C_COP_MID: Color = Color(0.659, 0.451, 0.267, 1.0)        # #a87344
const C_COP_SHAD: Color = Color(0.463, 0.294, 0.169, 1.0)       # #764b2b
const C_COP_DARK: Color = Color(0.290, 0.176, 0.098, 1.0)       # #4a2d19

# Cyan crystal & sparkle palette
const C_CYAN_OUT: Color = Color(0.051, 0.235, 0.322, 1.0)       # #0d3c52
const C_CYAN_DEEP: Color = Color(0.078, 0.573, 0.729, 1.0)      # #1492ba
const C_CYAN_MID: Color = Color(0.212, 0.824, 0.949, 1.0)       # #36d2f2
const C_CYAN_BRIGHT: Color = Color(0.455, 0.941, 1.0, 1.0)      # #74f0ff
const C_CYAN_ICE: Color = Color(0.820, 0.988, 1.0, 1.0)         # #d1fcff
const C_WHITE: Color = Color(1.0, 1.0, 1.0, 1.0)


func _init() -> void:
	print("[ObjectiveUIArt] Generating crisp pixel-art textures for ObjectiveCard...")
	_generate_card_frame()
	_generate_cyan_gem()
	_generate_gem_glow()
	_generate_sparkle()
	_generate_checkbox_empty()
	_generate_checkbox_checked()
	print("[ObjectiveUIArt] All textures generated successfully in " + OUT_DIR)
	quit(0)


func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, col)
	elif col.a > 0.0:
		var dst: Color = img.get_pixel(x, y)
		var out_a: float = col.a + dst.a * (1.0 - col.a)
		if out_a > 0.0:
			img.set_pixel(x, y, Color(
				(col.r * col.a + dst.r * dst.a * (1.0 - col.a)) / out_a,
				(col.g * col.a + dst.g * dst.a * (1.0 - col.a)) / out_a,
				(col.b * col.a + dst.b * dst.a * (1.0 - col.a)) / out_a,
				out_a
			))


func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(y, y + h):
		for px_i in range(x, x + w):
			_px(img, px_i, py, col)


func _hline(img: Image, x0: int, x1: int, y: int, col: Color) -> void:
	for x in range(x0, x1 + 1):
		_px(img, x, y, col)


func _vline(img: Image, x: int, y0: int, y1: int, col: Color) -> void:
	for y in range(y0, y1 + 1):
		_px(img, x, y, col)


func _upscale_nearest(src: Image, factor: int) -> Image:
	var out: Image = Image.create(src.get_width() * factor, src.get_height() * factor, false, Image.FORMAT_RGBA8)
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var c: Color = src.get_pixel(x, y)
			for dy in range(factor):
				for dx in range(factor):
					out.set_pixel(x * factor + dx, y * factor + dy, c)
	return out


func _save(img: Image, filename: String) -> void:
	var path: String = OUT_DIR + "/" + filename
	var err: Error = img.save_png(path)
	if err != OK:
		push_error("[ObjectiveUIArt] Failed to save " + path + " (err=" + str(err) + ")")
	else:
		print("[ObjectiveUIArt] Saved " + path + " (%dx%d)" % [img.get_width(), img.get_height()])


# ==============================================================================
# 1. 9-PATCH OBJECTIVE CARD FRAME (Logical 80x52 -> Final 160x104)
#    9-patch margins: left=64, top=54, right=64, bottom=32
# ==============================================================================
func _generate_card_frame() -> void:
	var w: int = 80
	var h: int = 52
	var img: Image = _new_img(w, h)

	# 1. Base body fill (1..w-2, 1..h-2)
	_rect(img, 1, 1, w - 2, h - 2, C_BODY_BG)

	# 2. Outer dark ink border with 1-texel chamfered corners
	_hline(img, 1, w - 2, 0, C_INK)
	_hline(img, 1, w - 2, h - 1, C_INK)
	_vline(img, 0, 1, h - 2, C_INK)
	_vline(img, w - 1, 1, h - 2, C_INK)

	# 3. Outer steel metallic bevel (2 texels thick: 1..2 & w-3..w-2)
	_hline(img, 1, w - 2, 1, C_STEEL_HI)
	_hline(img, 2, w - 3, 2, C_STEEL_MID)
	_hline(img, 1, w - 2, h - 2, C_STEEL_SHAD)
	_hline(img, 2, w - 3, h - 3, C_STEEL_MID)
	_vline(img, 1, 1, h - 2, C_STEEL_HI)
	_vline(img, 2, 2, h - 3, C_STEEL_MID)
	_vline(img, w - 2, 1, h - 2, C_STEEL_SHAD)
	_vline(img, w - 3, 2, h - 3, C_STEEL_MID)

	# 4. Deep recessed dark groove (x=3..w-4, y=3..h-4)
	_hline(img, 3, w - 4, 3, C_GROOVE)
	_hline(img, 3, w - 4, h - 4, C_GROOVE)
	_vline(img, 3, 3, h - 4, C_GROOVE)
	_vline(img, w - 4, 3, h - 4, C_GROOVE)

	# 5. Thin inner steel rim (x=4..w-5, y=4..h-5)
	_hline(img, 4, w - 5, 4, C_INNER_HI)
	_vline(img, 4, 4, h - 5, C_INNER_HI)
	_hline(img, 4, w - 5, h - 5, C_INNER_LO)
	_vline(img, w - 5, 4, h - 5, C_INNER_LO)

	# 6. Header band interior (x=5..w-6, y=5..23)
	_rect(img, 5, 5, w - 10, 19, C_HEADER_BG)
	_hline(img, 5, w - 6, 5, C_HEADER_SHAD)
	_hline(img, 5, w - 6, 23, C_HEADER_LIFT)

	# Subtle pixel checkerboard dithering fading inward from both header corners
	# Kept strictly inside non-stretching left (x < 32) and right (x >= 48) patches!
	for py in range(6, 23):
		var edge_bias: int = 0
		if py <= 8 or py >= 20:
			edge_bias = 3
		elif py <= 10 or py >= 18:
			edge_bias = 1
		for px_i in range(5, 31):
			var dist_l: int = (px_i - 5) - edge_bias
			var use_dither: bool = false
			if dist_l <= 13:
				use_dither = ((px_i + py) % 2) == 0
			elif dist_l <= 19:
				use_dither = (px_i % 2 == 0) and (py % 2 == 0)
			if use_dither:
				_px(img, px_i, py, C_HEADER_DITHER)
		for px_i in range(49, w - 5):
			var dist_r: int = ((w - 6) - px_i) - edge_bias
			var use_dither: bool = false
			if dist_r <= 13:
				use_dither = ((px_i + py) % 2) == 0
			elif dist_r <= 19:
				use_dither = (px_i % 2 == 0) and (py % 2 == 0)
			if use_dither:
				_px(img, px_i, py, C_HEADER_DITHER)

	# 7. Horizontal metallic divider below header (y=24..26 -> ends right at patch_margin_top = 54)
	_hline(img, 4, w - 5, 24, C_GROOVE)
	_hline(img, 4, w - 5, 25, C_INNER_HI)
	_px(img, 4, 25, C_STEEL_HI)
	_px(img, w - 5, 25, C_INNER_LO)
	_hline(img, 4, w - 5, 26, C_GROOVE)

	# 8. Subtle lower body edge lift (inside non-stretching bottom patch y >= 36)
	_hline(img, 5, w - 6, h - 6, C_BODY_LIFT)

	# 9. Four bronze/copper riveted corner brackets
	_draw_copper_bracket_tl(img)
	_draw_copper_bracket_bl(img, h)
	_draw_copper_bracket_br(img, w, h)
	_draw_copper_bracket_tr_gem_cradle(img, w)

	# Upscale 2x nearest-neighbor for ultra-crisp 1080p pixel art
	var final_img: Image = _upscale_nearest(img, 2)
	_save(final_img, "objective_card_frame.png")


func _draw_copper_bracket_tl(img: Image) -> void:
	# Chunky stepped bronze L-bracket at top-left (0..11, 0..11)
	var mask: Array[String] = [
		".OOOOOOOOOO.",
		"OSSSSSSHHHOO",
		"OSHMMMRMMHMO",
		"OSMHHMMMMDO.",
		"OSMMDDDDOO..",
		"OSMMDOOO....",
		"OHMRDO......",
		"OHMMDO......",
		"OMMMDO......",
		"OHMDO.......",
		"OODO........",
		".OO.........",
	]
	_stamp_copper_mask(img, mask, 0, 0)


func _draw_copper_bracket_bl(img: Image, h: int) -> void:
	var mask: Array[String] = [
		".OO.........",
		"OOHD........",
		"OHMDO.......",
		"OHMMDO......",
		"OMMRDO......",
		"OSMMDOOO....",
		"OSMMHHHHOO..",
		"OSHMMMMMMDO.",
		"OSHMMMRMMDMO",
		"ODDDDDDDDDOO",
		".OOOOOOOOOO.",
	]
	_stamp_copper_mask(img, mask, 0, h - mask.size())


func _draw_copper_bracket_br(img: Image, w: int, h: int) -> void:
	var mask: Array[String] = [
		".........OO.",
		"........DHOO",
		".......ODHHO",
		"......ODMMHO",
		"......ODRMMO",
		"....OOODMMDO",
		"..OOHHHHMMDO",
		".ODMMMMMMHDO",
		"ODMRMMMMDHDO",
		"OODDDDDDDDDO",
		".OOOOOOOOOO.",
	]
	_stamp_copper_mask(img, mask, w - 12, h - mask.size())


func _draw_copper_bracket_tr_gem_cradle(img: Image, w: int) -> void:
	# Angled copper cradle at top-right leaving a clean stepped socket for objective_cyan_gem.png!
	# Occupies x = w-15..w-1 (15 cols), y = 0..14 (15 rows)
	var ox: int = w - 15
	# Clear the upper-right exterior corner behind the crystal cleanly (strictly above the copper diagonal!)
	for py in range(0, 9):
		for px_i in range(w - 9, w):
			if (px_i - (w - 9)) >= py:
				img.set_pixel(px_i, py, Color(0.0, 0.0, 0.0, 0.0))

	var mask: Array[String] = [
		".OOOOOOO.......",
		"OSSSSHHHO......",
		"ODMMMMMHHO.....",
		".OODMMMRHHO....",
		"....OODMMHHO...",
		"......OODMHHO..",
		".......OODMHHO.",
		"........OODMMHO",
		".........OODMDO",
		"..........ODMMO",
		"..........OHMMO",
		"..........OHRMO",
		"..........ODMMO",
		"...........ODMO",
		"............OO.",
	]
	_stamp_copper_mask(img, mask, ox, 0)


func _stamp_copper_mask(img: Image, mask: Array[String], ox: int, oy: int) -> void:
	for r in range(mask.size()):
		var row: String = mask[r]
		for c in range(row.length()):
			var ch: String = row[c]
			if ch == ".":
				continue
			var col: Color = C_COP_MID
			match ch:
				"O":
					col = C_COP_OUT
				"S":
					col = C_COP_SPEC
				"H":
					col = C_COP_HI
				"M":
					col = C_COP_MID
				"D":
					col = C_COP_SHAD
				"R":
					# Rivet center highlight (with dark pit underneath on adjacent D)
					col = C_COP_SPEC
			_px(img, ox + c, oy + r, col)
			if ch == "R":
				_px(img, ox + c, oy + r + 1, C_COP_DARK)


# ==============================================================================
# 2. GLOWING FACETED CYAN CORNER GEM (Logical 14x14 -> Final 28x28)
#    Seats flush in top-right copper cradle at offset (card_width - 24, -4)!
# ==============================================================================
func _generate_cyan_gem() -> void:
	var sz: int = 14
	var img: Image = _new_img(sz, sz)

	# Soft pixel-art cyan glow aura around the crystal
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - 7.5) / 6.8
			var dy: float = (float(y) - 6.0) / 6.8
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist < 1.0:
				var a: float = pow(1.0 - dist, 2.0) * 0.45
				_px(img, x, y, Color(0.28, 0.90, 1.0, a))

	# Compact crisp corner crystal (10x10) nestled cleanly above the copper diagonal!
	var gem_art: Array[String] = [
		".OOOOOOOOO",
		"OIIIIIIIWO",
		"OIWWBBBBWO",
		".OIBOOOBMO",
		"..OIBIWBBO",
		"...OIBMMBO",
		"....OIBMDO",
		".....OIMDO",
		"......ODDO",
		".......OO.",
	]
	var ox: int = 2
	var oy: int = 2
	for r in range(gem_art.size()):
		var row: String = gem_art[r]
		for c in range(row.length()):
			var ch: String = row[c]
			if ch == ".":
				continue
			var col: Color = C_CYAN_MID
			match ch:
				"O":
					col = C_CYAN_OUT
				"W":
					col = C_WHITE
				"I":
					col = C_CYAN_ICE
				"B":
					col = C_CYAN_BRIGHT
				"M":
					col = C_CYAN_MID
				"D":
					col = C_CYAN_DEEP
			_px(img, ox + c, oy + r, col)

	# Tiny crisp specular twinkle pixels at the outer top-right corner
	_px(img, 12, 1, Color(0.88, 0.99, 1.0, 0.88))
	_px(img, 10, 0, Color(0.70, 0.97, 1.0, 0.72))

	var final_img: Image = _upscale_nearest(img, 2)
	_save(final_img, "objective_cyan_gem.png")


# ==============================================================================
# 3. SOFT ADDITIVE GEM GLOW HALO (72x72)
# ==============================================================================
func _generate_gem_glow() -> void:
	var sz: int = 72
	var img: Image = _new_img(sz, sz)
	var half: float = float(sz) * 0.5 - 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			if d < 1.0:
				var a: float = pow(1.0 - d, 2.3) * 0.68
				var col: Color = Color(0.32, 0.92, 1.0, a).lerp(Color(0.85, 0.99, 1.0, a), pow(1.0 - d, 4.0))
				img.set_pixel(x, y, col)
	_save(img, "objective_gem_glow.png")


# ==============================================================================
# 4. CYAN 4-POINT PIXEL SPARKLE (Logical 14x14 -> Final 28x28)
# ==============================================================================
func _generate_sparkle() -> void:
	var sz: int = 14
	var img: Image = _new_img(sz, sz)

	# Soft outer cyan star bloom
	for y in range(sz):
		for x in range(sz):
			var dx: float = absf(float(x) - 6.5)
			var dy: float = absf(float(y) - 6.5)
			var radial: float = sqrt(dx * dx + dy * dy)
			if radial < 6.5:
				var halo: float = pow(clampf(1.0 - radial / 6.5, 0.0, 1.0), 2.1) * 0.42
				_px(img, x, y, Color(0.24, 0.85, 1.0, halo))

	# Crisp symmetrical 4-point pixel star
	var art: Array[String] = [
		"......dd......",
		"......MM......",
		"......BB......",
		".....MBBM.....",
		"....MBIIBM....",
		"...MBIWWIBM...",
		"dMBBIWWWWIBBMd",
		"dMBBIWWWWIBBMd",
		"...MBIWWIBM...",
		"....MBIIBM....",
		".....MBBM.....",
		"......BB......",
		"......MM......",
		"......dd......",
	]
	for r in range(art.size()):
		var row: String = art[r]
		for c in range(row.length()):
			var ch: String = row[c]
			if ch == ".":
				continue
			var col: Color = C_CYAN_MID
			match ch:
				"W":
					col = C_WHITE
				"I":
					col = C_CYAN_ICE
				"B":
					col = C_CYAN_BRIGHT
				"M":
					col = C_CYAN_MID
				"d":
					col = Color(0.18, 0.72, 0.92, 0.78)
			_px(img, c, r, col)

	var final_img: Image = _upscale_nearest(img, 2)
	_save(final_img, "objective_sparkle.png")


# ==============================================================================
# 5. EMPTY CHECKBOX (Logical 12x12 -> Final 24x24)
# ==============================================================================
func _generate_checkbox_empty() -> void:
	var sz: int = 12
	var img: Image = _new_img(sz, sz)
	var hi: Color = Color(0.580, 0.663, 0.749, 1.0)     # #94a9bf
	var mid: Color = Color(0.451, 0.533, 0.620, 1.0)    # #73889e
	var lo: Color = Color(0.322, 0.396, 0.478, 1.0)     # #52657a
	var bg: Color = Color(0.082, 0.118, 0.161, 1.0)     # #151e29
	var bg_sh: Color = Color(0.055, 0.078, 0.110, 1.0)  # #0e141c

	_rect(img, 1, 1, 10, 10, bg)
	# Outer dark ink outline
	_hline(img, 1, 10, 0, C_INK)
	_hline(img, 1, 10, 11, C_INK)
	_vline(img, 0, 1, 10, C_INK)
	_vline(img, 11, 1, 10, C_INK)

	# Crisp steel checkbox border (1..10)
	_hline(img, 1, 10, 1, hi)
	_vline(img, 1, 1, 10, hi)
	_hline(img, 1, 10, 10, lo)
	_vline(img, 10, 1, 10, lo)
	_px(img, 1, 10, mid)
	_px(img, 10, 1, mid)

	# Inner recess shadow
	_hline(img, 2, 9, 2, bg_sh)
	_vline(img, 2, 2, 9, bg_sh)

	var final_img: Image = _upscale_nearest(img, 2)
	_save(final_img, "objective_checkbox_empty.png")


# ==============================================================================
# 6. CHECKED CHECKBOX (Logical 12x12 -> Final 24x24)
# ==============================================================================
func _generate_checkbox_checked() -> void:
	var sz: int = 12
	var img: Image = _new_img(sz, sz)
	var rim_hi: Color = Color(0.420, 0.902, 0.945, 1.0)   # #6be6f1
	var rim_mid: Color = Color(0.255, 0.725, 0.784, 1.0)  # #41b9c8
	var rim_lo: Color = Color(0.165, 0.502, 0.565, 1.0)   # #2a8090
	var bg: Color = Color(0.067, 0.173, 0.200, 1.0)       # #112c33
	var chk_hi: Color = Color(0.820, 1.0, 0.945, 1.0)     # #d1fff1
	var chk_mid: Color = Color(0.396, 0.969, 0.761, 1.0)  # #65f7c2
	var chk_sh: Color = Color(0.114, 0.620, 0.478, 1.0)   # #1d9e7a

	_rect(img, 1, 1, 10, 10, bg)
	# Outer dark ink outline
	_hline(img, 1, 10, 0, C_INK)
	_hline(img, 1, 10, 11, C_INK)
	_vline(img, 0, 1, 10, C_INK)
	_vline(img, 11, 1, 10, C_INK)

	# Luminous cyan-teal rim
	_hline(img, 1, 10, 1, rim_hi)
	_vline(img, 1, 1, 10, rim_hi)
	_hline(img, 1, 10, 10, rim_lo)
	_vline(img, 10, 1, 10, rim_lo)
	_px(img, 1, 10, rim_mid)
	_px(img, 10, 1, rim_mid)

	# Crisp emerald-cyan checkmark framed cleanly inside the box (2..9, 3..8)
	var check_pts: Array[Vector2i] = [
		Vector2i(3, 6), Vector2i(4, 7), Vector2i(5, 8),
		Vector2i(6, 7), Vector2i(7, 6), Vector2i(8, 5),
		Vector2i(9, 4),
	]
	# Drop shadow beneath check stroke
	for pt in check_pts:
		if pt.y + 1 <= 9:
			_px(img, pt.x, pt.y + 1, chk_sh)
	# Main thick check stroke
	for pt in check_pts:
		_px(img, pt.x, pt.y, chk_mid)
		_px(img, pt.x, pt.y - 1, chk_hi)
	# Crisp dark contrast notch under vertex
	_px(img, 5, 9, C_INK)

	var final_img: Image = _upscale_nearest(img, 2)
	_save(final_img, "objective_checkbox_checked.png")
