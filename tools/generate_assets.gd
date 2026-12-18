extends SceneTree

# Procedural high-craft pixel-art asset generator for NEX vertical slice.
# Run via: godot --headless --script res://tools/generate_assets.gd

const CELL_W: int = 32
const CELL_H: int = 48
const COLS: int = 4
const ROWS: int = 4

# Zone mask colors used by shoes_recolor.gdshader (pure channel keys):
# R = base leather, G = overlay panels, B = swoosh/accent, Yellow(R+G) = midsole/sole
const MASK_BASE: Color = Color(1.0, 0.0, 0.0, 1.0)
const MASK_OVERLAY: Color = Color(0.0, 1.0, 0.0, 1.0)
const MASK_SWOOSH: Color = Color(0.0, 0.0, 1.0, 1.0)
const MASK_SOLE: Color = Color(1.0, 1.0, 0.0, 1.0)
const MASK_OUTLINE: Color = Color(0.08, 0.07, 0.12, 1.0)

func _init() -> void:
	print("[NEX AssetGen] Starting pixel-art asset generation...")
	_generate_lights()
	_generate_ui_assets()
	_generate_title_and_entity_assets()
	_generate_props()
	_generate_character_layers()
	_extract_environment_overlays()
	print("[NEX AssetGen] All assets generated successfully!")
	quit(0)


# ==============================================================================
# PIXEL DRAWING HELPERS
# ==============================================================================
func _new_img(w: int, h: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		if col.a >= 0.999:
			img.set_pixel(x, y, col)
		elif col.a > 0.0:
			var dst: Color = img.get_pixel(x, y)
			var out_a: float = col.a + dst.a * (1.0 - col.a)
			if out_a > 0.0:
				var out_r: float = (col.r * col.a + dst.r * dst.a * (1.0 - col.a)) / out_a
				var out_g: float = (col.g * col.a + dst.g * dst.a * (1.0 - col.a)) / out_a
				var out_b: float = (col.b * col.a + dst.b * dst.a * (1.0 - col.a)) / out_a
				img.set_pixel(x, y, Color(out_r, out_g, out_b, out_a))

func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(y, y + h):
		for px_i in range(x, x + w):
			_px(img, px_i, py, col)

func _outline_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for px_i in range(x, x + w):
		_px(img, px_i, y, col)
		_px(img, px_i, y + h - 1, col)
	for py in range(y, y + h):
		_px(img, x, py, col)
		_px(img, x + w - 1, py, col)

func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	for py in range(int(floor(cy - ry - 1)), int(ceil(cy + ry + 1))):
		for px_i in range(int(floor(cx - rx - 1)), int(ceil(cx + rx + 1))):
			var dx: float = (float(px_i) + 0.5 - cx) / maxf(rx, 0.01)
			var dy: float = (float(py) + 0.5 - cy) / maxf(ry, 0.01)
			if dx * dx + dy * dy <= 1.0:
				_px(img, px_i, py, col)

func _add_pixel_outline(img: Image, outline_col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var copy: Image = img.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(h):
		for x in range(w):
			if copy.get_pixel(x, y).a < 0.1:
				var neighbor: bool = false
				for d in dirs:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						if copy.get_pixel(nx, ny).a > 0.5:
							neighbor = true
							break
				if neighbor:
					img.set_pixel(x, y, outline_col)

func _save(img: Image, path: String) -> void:
	var err: Error = img.save_png(path)
	if err != OK:
		push_error("Failed to save PNG: " + path + " err=" + str(err))


# ==============================================================================
# 1. LIGHT TEXTURES
# ==============================================================================
func _generate_lights() -> void:
	# Radial soft light
	var rad: Image = _new_img(256, 256)
	for y in range(256):
		for x in range(256):
			var dx: float = (float(x) - 127.5) / 127.5
			var dy: float = (float(y) - 127.5) / 127.5
			var dist: float = sqrt(dx * dx + dy * dy)
			var v: float = clampf(1.0 - dist, 0.0, 1.0)
			v = pow(v, 1.9)
			rad.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	_save(rad, "res://assets/lights/radial_light.png")

	# Directional cone sunbeam light
	var cone: Image = _new_img(256, 256)
	for y in range(256):
		var ty: float = float(y) / 255.0
		var half_w: float = lerpf(0.18, 0.50, ty)
		for x in range(256):
			var tx: float = absf((float(x) / 255.0) - 0.5)
			var horiz: float = clampf(1.0 - tx / maxf(half_w, 0.01), 0.0, 1.0)
			var vert: float = clampf(1.0 - ty, 0.0, 1.0) * smoothstep(0.0, 0.12, ty)
			var v: float = pow(horiz, 1.6) * pow(vert, 0.85)
			cone.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	_save(cone, "res://assets/lights/cone_light.png")

	# Horizontal LED strip cove light
	var led: Image = _new_img(256, 64)
	for y in range(64):
		var ty: float = absf((float(y) / 63.0) - 0.5) * 2.0
		var vy: float = pow(clampf(1.0 - ty, 0.0, 1.0), 2.2)
		for x in range(256):
			var tx: float = absf((float(x) / 255.0) - 0.5) * 2.0
			var vx: float = smoothstep(1.0, 0.82, tx)
			led.set_pixel(x, y, Color(1.0, 1.0, 1.0, vy * vx))
	_save(led, "res://assets/lights/led_strip_light.png")


# ==============================================================================
# 2. UI PIXEL ART ASSETS
# ==============================================================================
func _generate_ui_assets() -> void:
	# 48x48 9-patch dialogue box (JRPG Radiant Historia / Pokemon inspired)
	var dlg: Image = _new_img(48, 48)
	var bg_dark: Color = Color(0.06, 0.07, 0.13, 0.94)
	var bg_inner: Color = Color(0.09, 0.11, 0.19, 0.94)
	var border_out: Color = Color(0.03, 0.03, 0.06, 1.0)
	var border_gold: Color = Color(0.76, 0.84, 0.96, 1.0)
	var border_cyan: Color = Color(0.36, 0.72, 0.94, 1.0)
	var border_mid: Color = Color(0.20, 0.27, 0.42, 1.0)

	_rect(dlg, 1, 1, 46, 46, bg_dark)
	_rect(dlg, 4, 4, 40, 40, bg_inner)
	_outline_rect(dlg, 0, 0, 48, 48, border_out)
	_outline_rect(dlg, 1, 1, 46, 46, border_gold)
	_outline_rect(dlg, 2, 2, 44, 44, border_mid)
	_outline_rect(dlg, 3, 3, 42, 42, border_cyan * Color(1, 1, 1, 0.45))
	# Clean rounded pixel corners
	for c in [Vector2i(0, 0), Vector2i(47, 0), Vector2i(0, 47), Vector2i(47, 47)]:
		dlg.set_pixel(c.x, c.y, Color(0, 0, 0, 0))
	for c in [Vector2i(1, 1), Vector2i(46, 1), Vector2i(1, 46), Vector2i(46, 46)]:
		dlg.set_pixel(c.x, c.y, border_out)
	# Corner diamond accents
	for c in [Vector2i(4, 4), Vector2i(43, 4), Vector2i(4, 43), Vector2i(43, 43)]:
		dlg.set_pixel(c.x, c.y, border_cyan)
	_save(dlg, "res://assets/sprites/ui/dialogue_frame.png")

	# 32x32 compact UI panel frame
	var pnl: Image = _new_img(32, 32)
	_rect(pnl, 1, 1, 30, 30, Color(0.06, 0.08, 0.14, 0.90))
	_outline_rect(pnl, 0, 0, 32, 32, Color(0.03, 0.04, 0.08, 1.0))
	_outline_rect(pnl, 1, 1, 30, 30, Color(0.45, 0.68, 0.90, 0.85))
	_outline_rect(pnl, 2, 2, 28, 28, Color(0.16, 0.22, 0.34, 0.85))
	for c in [Vector2i(0, 0), Vector2i(31, 0), Vector2i(0, 31), Vector2i(31, 31)]:
		pnl.set_pixel(c.x, c.y, Color(0, 0, 0, 0))
	_save(pnl, "res://assets/sprites/ui/panel_frame.png")

	# 20x20 [E] keycap badge
	var key: Image = _new_img(20, 20)
	_rect(key, 2, 2, 16, 16, Color(0.11, 0.14, 0.23, 0.96))
	_rect(key, 2, 15, 16, 3, Color(0.05, 0.07, 0.12, 1.0))
	_outline_rect(key, 1, 1, 18, 18, Color(0.95, 0.96, 1.0, 1.0))
	_outline_rect(key, 0, 0, 20, 20, Color(0.04, 0.05, 0.09, 1.0))
	for c in [Vector2i(0, 0), Vector2i(19, 0), Vector2i(0, 19), Vector2i(19, 19)]:
		key.set_pixel(c.x, c.y, Color(0, 0, 0, 0))
	# Crisp letter E (7x9)
	var e_col: Color = Color(0.55, 0.92, 1.0, 1.0)
	_rect(key, 7, 5, 2, 9, e_col)
	_rect(key, 7, 5, 6, 2, e_col)
	_rect(key, 7, 9, 5, 2, e_col)
	_rect(key, 7, 12, 6, 2, e_col)
	_save(key, "res://assets/sprites/ui/prompt_e.png")

	# Continue arrow 12x10
	var arr: Image = _new_img(12, 10)
	for row in range(6):
		var span: int = 10 - row * 2
		var sx: int = 1 + row
		for i in range(span):
			var col: Color = Color(0.52, 0.92, 1.0, 1.0) if row < 3 else Color(0.88, 0.96, 1.0, 1.0)
			_px(arr, sx + i, 2 + row, col)
	_add_pixel_outline(arr, Color(0.04, 0.05, 0.10, 1.0))
	_save(arr, "res://assets/sprites/ui/continue_arrow.png")

	# Objective icon 12x12 diamond star
	var ico: Image = _new_img(12, 12)
	for y in range(12):
		for x in range(12):
			var d: int = abs(x - 5) + abs(y - 5)
			if d <= 3:
				_px(ico, x, y, Color(0.45, 0.90, 1.0, 1.0) if d > 1 else Color(0.95, 0.98, 1.0, 1.0))
	_add_pixel_outline(ico, Color(0.05, 0.07, 0.14, 1.0))
	_save(ico, "res://assets/sprites/ui/icon_objective.png")


# ==============================================================================
# 3. TITLE LOGO, FOX CORE EMBLEM & SPECTRAL ENTITY
# ==============================================================================
func _generate_title_and_entity_assets() -> void:
	# Stylized NEX pixel-art logo (180x56)
	var logo: Image = _new_img(180, 56)
	# Bitmap patterns for N, E, X in bold geometric arcane JRPG lettering (scale 4px blocks + bevel)
	var letters: Dictionary = {
		"N": [
			"110000011",
			"111000011",
			"111100011",
			"110110011",
			"110011011",
			"110001111",
			"110000111",
			"110000011",
			"110000011",
		],
		"E": [
			"111111111",
			"111111111",
			"110000000",
			"110000000",
			"111111100",
			"111111100",
			"110000000",
			"111111111",
			"111111111",
		],
		"X": [
			"110000011",
			"111000111",
			"011101110",
			"001111100",
			"000111000",
			"001111100",
			"011101110",
			"111000111",
			"110000011",
		]
	}
	var order: Array[String] = ["N", "E", "X"]
	var start_x: int = 18
	var start_y: int = 8
	var blk: int = 4
	for li in range(3):
		var pat: Array = letters[order[li]]
		var ox: int = start_x + li * 52
		for r in range(pat.size()):
			var line: String = pat[r]
			for c in range(line.length()):
				if line[c] == "1":
					var t: float = float(r) / float(pat.size() - 1)
					var col: Color = Color(0.92, 0.97, 1.0).lerp(Color(0.36, 0.78, 0.98), t * 0.8)
					if li == 2 and r >= 3 and r <= 5:
						col = col.lerp(Color(0.75, 0.56, 1.0), 0.35)
					# Drop shadow
					_rect(logo, ox + c * blk + 2, start_y + r * blk + 3, blk, blk, Color(0.06, 0.04, 0.16, 0.85))
					_rect(logo, ox + c * blk, start_y + r * blk, blk, blk, col)
					# Top specular bevel
					if r == 0 or (r > 0 and pat[r - 1][c] == "0"):
						_rect(logo, ox + c * blk, start_y + r * blk, blk, 1, Color(1.0, 1.0, 1.0, 0.95))
	# Arcane diamond accent bar below NEX
	_rect(logo, 26, 49, 128, 2, Color(0.38, 0.82, 1.0, 0.85))
	_rect(logo, 86, 47, 8, 6, Color(0.90, 0.97, 1.0, 1.0))
	_add_pixel_outline(logo, Color(0.05, 0.05, 0.14, 1.0))
	_save(logo, "res://assets/sprites/props/nex_logo.png")

	# Fox Core Emblem (Isla A1 sleeping white fox + 4 horizon anchors) 128x64
	var fox: Image = _new_img(128, 64)
	# Subtle arcane ring (25x25km perimeter hint)
	for a in range(360):
		var rad_a: float = deg_to_rad(float(a))
		var rx: int = int(round(64.0 + cos(rad_a) * 48.0))
		var ry: int = int(round(34.0 + sin(rad_a) * 18.0))
		_px(fox, rx, ry, Color(0.35, 0.78, 1.0, 0.45))
	# 4 Anchor towers (S1, A2, S3, S4) at the cardinal/diagonal diamond points
	var anchors: Array[Vector2i] = [Vector2i(16, 34), Vector2i(112, 34), Vector2i(64, 16), Vector2i(64, 52)]
	for p in anchors:
		_rect(fox, p.x - 1, p.y - 4, 3, 7, Color(0.70, 0.92, 1.0, 0.9))
		_px(fox, p.x, p.y - 5, Color(1.0, 1.0, 1.0, 1.0))
	# Curled white fox island silhouette in center
	_ellipse(fox, 64.0, 35.0, 18.0, 9.0, Color(0.86, 0.94, 1.0, 0.92))
	_ellipse(fox, 53.0, 31.0, 7.0, 6.0, Color(0.95, 0.98, 1.0, 0.96)) # head
	# Fox ears
	_rect(fox, 48, 22, 3, 5, Color(0.95, 0.98, 1.0, 1.0))
	_rect(fox, 55, 22, 3, 5, Color(0.95, 0.98, 1.0, 1.0))
	_px(fox, 49, 24, Color(0.55, 0.85, 1.0, 1.0))
	_px(fox, 56, 24, Color(0.55, 0.85, 1.0, 1.0))
	# Curled fluffy tail wrapping front
	_ellipse(fox, 76.0, 38.0, 10.0, 5.0, Color(0.96, 0.99, 1.0, 0.96))
	_ellipse(fox, 65.0, 41.0, 9.0, 3.5, Color(0.82, 0.94, 1.0, 0.90))
	# Glowing Radiomatic Core heart
	_ellipse(fox, 64.0, 34.0, 3.0, 3.0, Color(0.45, 0.95, 1.0, 1.0))
	_px(fox, 64, 34, Color(1.0, 1.0, 1.0, 1.0))
	_save(fox, "res://assets/sprites/props/fox_core_emblem.png")

	# Spectral Entity (64x96) - Ethereal cloaked arcane guardian
	var ent: Image = _new_img(64, 96)
	var cloak_deep: Color = Color(0.16, 0.20, 0.44, 0.92)
	var cloak_mid: Color = Color(0.28, 0.44, 0.78, 0.94)
	var cloak_light: Color = Color(0.58, 0.86, 1.0, 0.96)
	var core_white: Color = Color(0.92, 0.98, 1.0, 1.0)
	var void_face: Color = Color(0.05, 0.06, 0.14, 0.98)

	# Ethereal flowing lower wisps
	for y in range(42, 90):
		var t: float = float(y - 42) / 48.0
		var half_w: float = lerpf(16.0, 6.0, t) + sin(t * 9.0) * 2.5
		for x in range(int(32.0 - half_w), int(32.0 + half_w)):
			var edge: float = absf(float(x) - 32.0) / maxf(half_w, 1.0)
			var alpha: float = (1.0 - t * 0.78) * (1.0 - pow(edge, 2.2) * 0.5)
			if y > 76 and ((x + y) % 5 == 0):
				alpha *= 0.25
			var col: Color = cloak_mid.lerp(cloak_light, clampf(edge * 0.75, 0.0, 1.0))
			if edge < 0.35:
				col = cloak_deep.lerp(cloak_mid, t)
			col.a = clampf(alpha, 0.0, 0.96)
			_px(ent, x, y, col)

	# Shoulders & upper cloak mantle
	_ellipse(ent, 32.0, 42.0, 18.0, 12.0, cloak_mid)
	_ellipse(ent, 32.0, 40.0, 15.0, 9.0, cloak_deep)
	# Hood
	_ellipse(ent, 32.0, 24.0, 13.0, 14.0, cloak_mid)
	_ellipse(ent, 32.0, 22.0, 11.0, 12.0, cloak_light * Color(0.85, 0.9, 1.0, 0.85))
	# Deep shadow inside hood
	_ellipse(ent, 32.0, 26.0, 8.0, 9.0, void_face)
	# Glowing arcane eyes
	_rect(ent, 27, 25, 3, 2, core_white)
	_rect(ent, 34, 25, 3, 2, core_white)
	_px(ent, 26, 25, cloak_light)
	_px(ent, 37, 25, cloak_light)
	# Floating chest sigil (radiomatic diamond)
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			if abs(dx) + abs(dy) <= 4:
				var c: Color = core_white if abs(dx) + abs(dy) <= 2 else cloak_light
				_px(ent, 32 + dx, 46 + dy, c)
	# Ethereal hands raised subtly
	_ellipse(ent, 15.0, 47.0, 4.0, 5.0, cloak_light * Color(1, 1, 1, 0.75))
	_ellipse(ent, 49.0, 47.0, 4.0, 5.0, cloak_light * Color(1, 1, 1, 0.75))
	# Floating halo crown / four micro shards around head
	for p in [Vector2i(14, 18), Vector2i(50, 18), Vector2i(20, 8), Vector2i(44, 8)]:
		_rect(ent, p.x, p.y, 2, 3, core_white)
		_px(ent, p.x, p.y - 1, cloak_light)
	_save(ent, "res://assets/sprites/entities/spectral_entity.png")


# ==============================================================================
# 4. INTERACTIVE PROPS (ALARM, BACKPACK, NIKE DUNK SHOWCASE & FLOOR PAIR, ELEVATOR)
# ==============================================================================
func _generate_props() -> void:
	# Alarm clock (20x16)
	var clk: Image = _new_img(20, 16)
	_rect(clk, 2, 4, 16, 10, Color(0.18, 0.20, 0.26, 1.0))
	_rect(clk, 3, 3, 14, 2, Color(0.32, 0.35, 0.42, 1.0)) # top snooze button
	_rect(clk, 6, 2, 8, 2, Color(0.88, 0.26, 0.24, 1.0)) # red alarm stop button
	_rect(clk, 4, 6, 12, 6, Color(0.06, 0.04, 0.08, 1.0)) # LED screen
	# Glowing red digits "7:45"
	var led_r: Color = Color(1.0, 0.26, 0.20, 1.0)
	_rect(clk, 5, 7, 2, 1, led_r); _px(clk, 6, 8, led_r); _px(clk, 6, 9, led_r); _px(clk, 6, 10, led_r)
	_px(clk, 8, 8, led_r); _px(clk, 8, 10, led_r)
	_px(clk, 10, 7, led_r); _px(clk, 10, 8, led_r); _rect(clk, 10, 9, 2, 1, led_r); _rect(clk, 11, 7, 1, 4, led_r)
	_rect(clk, 13, 7, 2, 1, led_r); _px(clk, 13, 8, led_r); _rect(clk, 13, 9, 2, 1, led_r); _px(clk, 14, 10, led_r); _rect(clk, 13, 10, 2, 1, led_r)
	_add_pixel_outline(clk, Color(0.06, 0.06, 0.10, 1.0))
	_save(clk, "res://assets/sprites/props/alarm_clock.png")

	# Resting school backpack prop (22x26)
	var bp: Image = _new_img(22, 26)
	var bp_main: Color = Color(0.20, 0.34, 0.56, 1.0)
	var bp_dark: Color = Color(0.12, 0.20, 0.36, 1.0)
	var bp_hi: Color = Color(0.36, 0.54, 0.78, 1.0)
	var bp_zip: Color = Color(0.85, 0.88, 0.92, 1.0)
	_rect(bp, 8, 3, 6, 3, bp_dark) # top carry loop
	_rect(bp, 4, 6, 14, 17, bp_main)
	_rect(bp, 5, 5, 12, 2, bp_hi)
	_rect(bp, 4, 19, 14, 4, bp_dark) # base leather
	_rect(bp, 6, 12, 10, 8, bp_hi * Color(0.88, 0.90, 0.95, 1.0)) # front pocket
	_rect(bp, 6, 12, 10, 1, bp_zip) # zipper line
	_rect(bp, 10, 13, 2, 2, Color(0.95, 0.72, 0.28, 1.0)) # NEX keychain tag!
	_add_pixel_outline(bp, Color(0.06, 0.07, 0.12, 1.0))
	_save(bp, "res://assets/sprites/props/backpack_prop.png")

	# Top-down Nike Dunk pair for entryway floor (28x20, 4-zone color-masked!)
	var pair: Image = _new_img(28, 20)
	for shoe_i in range(2):
		var sx: int = 2 + shoe_i * 13
		# Sole perimeter
		_rect(pair, sx + 1, 2, 9, 16, MASK_SOLE)
		# Toe box & tongue (base)
		_rect(pair, sx + 2, 3, 7, 13, MASK_BASE)
		# Mudguard & heel collar overlay
		_rect(pair, sx + 1, 3, 2, 13, MASK_OVERLAY)
		_rect(pair, sx + 8, 3, 2, 13, MASK_OVERLAY)
		_rect(pair, sx + 2, 2, 7, 3, MASK_OVERLAY)
		_rect(pair, sx + 2, 14, 7, 3, MASK_OVERLAY)
		# Laces
		_rect(pair, sx + 4, 7, 3, 1, MASK_SWOOSH)
		_rect(pair, sx + 4, 9, 3, 1, MASK_SWOOSH)
		_rect(pair, sx + 4, 11, 3, 1, MASK_SWOOSH)
		# Inner dark sockliner hole
		_rect(pair, sx + 4, 12, 3, 3, MASK_OUTLINE)
	_add_pixel_outline(pair, MASK_OUTLINE)
	_save(pair, "res://assets/sprites/props/nike_dunk_pair.png")

	# Side-profile detailed Nike Dunk Low showcase sprite (64x36, 4-zone color-masked!)
	var dunk: Image = _new_img(64, 36)
	# Outsole (bottom rubber)
	_rect(dunk, 6, 28, 52, 4, MASK_SOLE)
	_rect(dunk, 8, 25, 49, 3, MASK_BASE) # crisp midsole
	# Main leather quarter & toe box (BASE)
	_rect(dunk, 10, 14, 44, 11, MASK_BASE)
	_rect(dunk, 48, 18, 9, 7, MASK_BASE) # toe box slope
	_rect(dunk, 10, 9, 18, 6, MASK_BASE) # ankle collar
	_rect(dunk, 26, 7, 8, 8, MASK_BASE) # tongue
	# OVERLAY panels (classic Nike Dunk Low colorblocking: mudguard, eyestay, heel wrap!)
	_rect(dunk, 46, 20, 11, 5, MASK_OVERLAY) # front toe mudguard
	_rect(dunk, 50, 18, 6, 3, MASK_OVERLAY)
	_rect(dunk, 8, 14, 12, 11, MASK_OVERLAY) # heel counter
	_rect(dunk, 9, 10, 10, 5, MASK_OVERLAY) # heel tab / collar overlay
	# Eyestay diagonal
	for step in range(9):
		_rect(dunk, 28 + step * 2, 10 + step, 5, 3, MASK_OVERLAY)
	# Iconic NIKE SWOOSH curving smoothly from heel tab across midpanel!
	for sx in range(13, 45):
		var t: float = float(sx - 13) / 31.0
		var sy: int = int(round(19.0 + sin(t * PI) * 4.0 - t * 3.5))
		var thick: int = 3 if t > 0.25 and t < 0.65 else 2
		_rect(dunk, sx, sy, 2, thick, MASK_SWOOSH)
	_rect(dunk, 11, 17, 4, 3, MASK_SWOOSH) # swoosh tail anchored into heel overlay
	# Ankle opening interior
	_rect(dunk, 14, 8, 11, 4, MASK_OUTLINE)
	_add_pixel_outline(dunk, MASK_OUTLINE)
	_save(dunk, "res://assets/sprites/props/nike_dunk_preview.png")

	# Warm lit ORONA elevator cabin interior (92x148)
	var cab: Image = _new_img(92, 148)
	_rect(cab, 0, 0, 92, 148, Color(0.24, 0.25, 0.29, 1.0))
	# Ceiling LED panel
	_rect(cab, 10, 4, 72, 12, Color(0.98, 0.94, 0.84, 1.0))
	# Back mirror & wood-steel paneling
	_rect(cab, 10, 20, 72, 92, Color(0.36, 0.39, 0.46, 1.0))
	_rect(cab, 18, 26, 56, 54, Color(0.62, 0.70, 0.78, 1.0)) # mirror
	_rect(cab, 20, 28, 12, 48, Color(0.76, 0.84, 0.92, 0.65)) # mirror sheen
	# Handrail
	_rect(cab, 12, 86, 68, 4, Color(0.78, 0.80, 0.84, 1.0))
	_rect(cab, 12, 90, 68, 2, Color(0.42, 0.44, 0.48, 1.0))
	# Floor perspective
	_rect(cab, 0, 112, 92, 36, Color(0.30, 0.31, 0.35, 1.0))
	for gx in range(0, 92, 16):
		_rect(cab, gx, 112, 1, 36, Color(0.22, 0.23, 0.27, 1.0))
	# Button column on right wall
	_rect(cab, 82, 56, 7, 36, Color(0.55, 0.57, 0.62, 1.0))
	for b in range(6):
		_rect(cab, 84, 60 + b * 5, 3, 3, Color(1.0, 0.72, 0.28, 1.0) if b == 5 else Color(0.86, 0.88, 0.90, 1.0))
	_save(cab, "res://assets/sprites/props/elevator_cabin.png")


# ==============================================================================
# 5. LAYERED CHARACTER SPRITESHEETS (32x48 x 4x4 = 128x192)
# ==============================================================================
func _generate_character_layers() -> void:
	# Bodies (neutral white-shaded luminance so modulate tints cleanly to any skin tone!)
	for gender in ["male", "female", "neutral"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_body_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, gender)
		_save(img, "res://assets/sprites/character_layers/body/body_%s.png" % gender)

	# Faces
	for style in ["expressive", "serene", "determined"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_face_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/face/face_%s.png" % style)

	# Eyes (white sclera + tintable iris mask via separate layer OR neutral bright iris!)
	# To allow eye color tinting while keeping whites white, we split sclera baked on face and iris on eyes!
	for style in ["classic", "sharp", "bright"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_eyes_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/eyes/eyes_%s.png" % style)

	# Hairstyles (6 distinct styles, luminance-shaded for clean tinting)
	for style in ["messy_short", "anime_bangs", "medium_flow", "high_ponytail", "curly_short", "long_straight"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_hair_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/hair/hair_%s.png" % style)

	# Tops (pajama + 5 casual)
	for style in ["pajama", "tshirt", "hoodie", "urban_polo", "bomber", "nex_tee"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_top_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/tops/top_%s.png" % style)

	# Bottoms (pajama + 4 casual)
	for style in ["pajama", "jeans", "joggers", "cargo", "shorts"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_bottom_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/bottoms/bottom_%s.png" % style)

	# Shoes (socks + 3 standard + dedicated 4-zone masked nike_dunk!)
	for style in ["socks", "urban_runner", "canvas_high", "retro_skate", "nike_dunk"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_shoes_cell(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/shoes/shoes_%s.png" % style)

	# Accessories: Backpack (4 directions)
	var bp_sheet: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	for dir in range(ROWS):
		for frame in range(COLS):
			_draw_backpack_cell(bp_sheet, frame * CELL_W, dir * CELL_H, dir, frame)
	_save(bp_sheet, "res://assets/sprites/character_layers/accessories/backpack.png")


func _bob_y(frame: int) -> int:
	if frame == 1 or frame == 3:
		return -1
	return 0

func _stride(frame: int) -> int:
	if frame == 1:
		return -2
	elif frame == 3:
		return 2
	return 0

func _draw_body_cell(img: Image, ox: int, oy: int, dir: int, frame: int, gender: String) -> void:
	var by: int = _bob_y(frame)
	var st: int = _stride(frame)
	var hi: Color = Color(1.0, 0.98, 0.96, 1.0)
	var mid: Color = Color(0.92, 0.88, 0.86, 1.0)
	var sh: Color = Color(0.76, 0.70, 0.68, 1.0)
	var out: Color = Color(0.22, 0.16, 0.16, 1.0)

	# Ground soft shadow (neutral dark alpha)
	_ellipse(img, float(ox + 16), float(oy + 45), 8.0, 2.5, Color(0.05, 0.05, 0.10, 0.34))

	var cell: Image = _new_img(CELL_W, CELL_H)
	var shoulder_w: int = 12 if gender == "male" else (10 if gender == "female" else 11)
	var sx: int = 16 - shoulder_w / 2

	# Head (14x13 crisp JRPG proportions)
	_rect(cell, 9, 6 + by, 14, 13, hi)
	_rect(cell, 10, 5 + by, 12, 1, hi)
	_rect(cell, 10, 19 + by, 12, 1, mid)
	# Subtle chin/side shading
	_rect(cell, 9, 16 + by, 14, 3, mid)
	_rect(cell, 10, 18 + by, 12, 1, sh)
	# Ears
	if dir == 0 or dir == 1:
		_rect(cell, 8, 12 + by, 1, 3, mid)
		_rect(cell, 23, 12 + by, 1, 3, mid)
	# Neck
	_rect(cell, 14, 19 + by, 4, 3, sh)
	# Torso base
	if dir == 0 or dir == 1:
		_rect(cell, sx, 22 + by, shoulder_w, 12, mid)
		# Arms swinging on walk
		var la_y: int = 23 + by + (1 if st > 0 else (-1 if st < 0 else 0))
		var ra_y: int = 23 + by + (-1 if st > 0 else (1 if st < 0 else 0))
		_rect(cell, sx - 2, la_y, 2, 10, hi)
		_rect(cell, sx - 2, la_y + 8, 2, 2, mid) # hand
		_rect(cell, sx + shoulder_w, ra_y, 2, 10, hi)
		_rect(cell, sx + shoulder_w, ra_y + 8, 2, 2, mid) # hand
		# Legs
		var ll_y: int = 34 + (0 if st >= 0 else -1)
		var rl_y: int = 34 + (0 if st <= 0 else -1)
		_rect(cell, 12, ll_y, 3, 9, mid)
		_rect(cell, 17, rl_y, 3, 9, mid)
	else:
		# Side profile (left=2, right=3)
		var face_dir: int = -1 if dir == 2 else 1
		_rect(cell, 12, 22 + by, 8, 12, mid)
		# Side arm swinging
		var arm_x: int = 15 + st
		_rect(cell, arm_x, 23 + by, 3, 10, hi)
		_rect(cell, arm_x, 31 + by, 3, 2, mid)
		# Side legs striding
		_rect(cell, 14 + st, 34, 4, 9, mid)
		_rect(cell, 14 - st, 34, 4, 9, sh)
		# Slight nose profile
		_px(cell, 16 + face_dir * 7, 13 + by, hi)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_face_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	if dir == 1:
		return # Back of head has no face
	var by: int = _bob_y(frame)
	var white: Color = Color(0.98, 0.98, 1.0, 1.0)
	var brow: Color = Color(0.22, 0.16, 0.14, 1.0)
	var mouth: Color = Color(0.58, 0.34, 0.32, 1.0)
	var blush: Color = Color(0.94, 0.56, 0.56, 0.35)

	if dir == 0:
		# Eye whites (sclera)
		_rect(img, ox + 11, oy + 12 + by, 3, 3, white)
		_rect(img, ox + 18, oy + 12 + by, 3, 3, white)
		# Eyebrows
		if style == "determined":
			_rect(img, ox + 11, oy + 10 + by, 3, 1, brow)
			_px(img, ox + 13, oy + 11 + by, brow)
			_rect(img, ox + 18, oy + 10 + by, 3, 1, brow)
			_px(img, ox + 18, oy + 11 + by, brow)
			_rect(img, ox + 15, oy + 17 + by, 3, 1, mouth)
		elif style == "serene":
			_rect(img, ox + 11, oy + 10 + by, 3, 1, brow)
			_rect(img, ox + 18, oy + 10 + by, 3, 1, brow)
			_rect(img, ox + 15, oy + 17 + by, 2, 1, mouth)
		else: # expressive
			_rect(img, ox + 11, oy + 10 + by, 3, 1, brow)
			_rect(img, ox + 18, oy + 10 + by, 3, 1, brow)
			_rect(img, ox + 14, oy + 17 + by, 4, 1, mouth)
			_px(img, ox + 11, oy + 16 + by, blush)
			_px(img, ox + 20, oy + 16 + by, blush)
	else:
		# Side profile face (2=left, 3=right)
		var ex: int = 11 if dir == 2 else 18
		_rect(img, ox + ex, oy + 12 + by, 3, 3, white)
		_rect(img, ox + ex, oy + 10 + by, 3, 1, brow)
		var mx: int = 11 if dir == 2 else 19
		_rect(img, ox + mx, oy + 17 + by, 2, 1, mouth)


func _draw_eyes_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	if dir == 1:
		return
	var by: int = _bob_y(frame)
	# Bright neutral-white iris so modulate tints iris cleanly!
	var iris: Color = Color(0.95, 0.95, 0.98, 1.0)
	var iris_dark: Color = Color(0.55, 0.55, 0.62, 1.0)
	var spec: Color = Color(1.0, 1.0, 1.0, 1.0)
	var h: int = 3 if style == "bright" else (2 if style == "sharp" else 3)
	var top_y: int = 13 + by if style == "sharp" else 12 + by

	if dir == 0:
		for ex in [12, 18]:
			_rect(img, ox + ex, oy + top_y, 2, h, iris)
			_rect(img, ox + ex, oy + top_y, 2, 1, iris_dark)
			_px(img, ox + ex, oy + top_y + 1, spec)
	else:
		var ex: int = 11 if dir == 2 else 19
		_rect(img, ox + ex, oy + top_y, 2, h, iris)
		_rect(img, ox + ex, oy + top_y, 2, 1, iris_dark)
		_px(img, ox + ex, oy + top_y + 1, spec)


func _draw_hair_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob_y(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)
	var hi: Color = Color(1.0, 1.0, 1.0, 1.0)
	var mid: Color = Color(0.84, 0.84, 0.88, 1.0)
	var sh: Color = Color(0.62, 0.62, 0.70, 1.0)
	var out: Color = Color(0.18, 0.18, 0.24, 1.0)

	# Crown base common to all styles
	_rect(cell, 8, 4 + by, 16, 7, mid)
	_rect(cell, 10, 3 + by, 12, 2, hi)
	_rect(cell, 9, 5 + by, 14, 2, hi)

	if dir == 1:
		# Back view covers head
		_rect(cell, 8, 6 + by, 16, 13, mid)
		_rect(cell, 9, 15 + by, 14, 4, sh)
		_rect(cell, 10, 7 + by, 12, 2, hi)
	elif dir == 0:
		# Sideburns / bangs
		_rect(cell, 8, 7 + by, 2, 6, sh)
		_rect(cell, 22, 7 + by, 2, 6, sh)
		_rect(cell, 10, 7 + by, 12, 3, mid)
	else:
		var back_x: int = 16 if dir == 2 else 8
		_rect(cell, back_x, 7 + by, 8, 11, mid)
		_rect(cell, back_x, 14 + by, 8, 4, sh)

	# Style-specific silhouettes
	match style:
		"messy_short":
			_rect(cell, 10, 2 + by, 3, 2, hi)
			_rect(cell, 16, 2 + by, 4, 2, hi)
			_rect(cell, 21, 3 + by, 3, 2, mid)
			if dir == 0:
				_px(cell, 11, 10 + by, sh); _px(cell, 15, 11 + by, sh); _px(cell, 19, 10 + by, sh)
		"anime_bangs":
			_rect(cell, 7, 5 + by, 2, 9, mid)
			_rect(cell, 23, 5 + by, 2, 9, mid)
			if dir == 0:
				_rect(cell, 11, 9 + by, 2, 3, mid)
				_rect(cell, 15, 9 + by, 3, 3, hi)
				_rect(cell, 20, 9 + by, 2, 3, mid)
		"medium_flow":
			_rect(cell, 7, 7 + by, 3, 14, mid)
			_rect(cell, 22, 7 + by, 3, 14, mid)
			if dir == 1:
				_rect(cell, 8, 16 + by, 16, 6, sh)
			elif dir == 2:
				_rect(cell, 17, 13 + by, 7, 9, sh)
			elif dir == 3:
				_rect(cell, 8, 13 + by, 7, 9, sh)
		"high_ponytail":
			if dir == 1:
				_rect(cell, 13, 2 + by, 6, 4, hi)
				_rect(cell, 12, 6 + by, 8, 16, mid)
				_rect(cell, 13, 18 + by, 6, 5, sh)
			elif dir == 2:
				_rect(cell, 22, 6 + by, 5, 14, mid)
				_rect(cell, 23, 16 + by, 4, 5, sh)
			elif dir == 3:
				_rect(cell, 5, 6 + by, 5, 14, mid)
				_rect(cell, 5, 16 + by, 4, 5, sh)
			else:
				_rect(cell, 13, 1 + by, 6, 3, hi)
		"curly_short":
			_ellipse(cell, 16.0, 5.5 + float(by), 9.0, 4.0, hi)
			_ellipse(cell, 10.0, 8.0 + float(by), 3.0, 3.0, mid)
			_ellipse(cell, 22.0, 8.0 + float(by), 3.0, 3.0, mid)
		"long_straight":
			if dir == 1:
				_rect(cell, 8, 12 + by, 16, 17, mid)
				_rect(cell, 9, 24 + by, 14, 5, sh)
			elif dir == 0:
				_rect(cell, 7, 8 + by, 3, 19, mid)
				_rect(cell, 22, 8 + by, 3, 19, mid)
				_rect(cell, 7, 23 + by, 3, 4, sh)
				_rect(cell, 22, 23 + by, 3, 4, sh)
			elif dir == 2:
				_rect(cell, 17, 10 + by, 7, 18, mid)
				_rect(cell, 18, 23 + by, 6, 5, sh)
			else:
				_rect(cell, 8, 10 + by, 7, 18, mid)
				_rect(cell, 8, 23 + by, 6, 5, sh)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_top_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob_y(frame)
	var st: int = _stride(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)
	var hi: Color = Color(1.0, 1.0, 1.0, 1.0)
	var mid: Color = Color(0.86, 0.86, 0.90, 1.0)
	var sh: Color = Color(0.64, 0.64, 0.72, 1.0)
	var out: Color = Color(0.16, 0.16, 0.22, 1.0)

	var long_sleeve: bool = style in ["hoodie", "bomber", "pajama"]
	var sleeve_len: int = 8 if long_sleeve else 4

	if dir == 0 or dir == 1:
		_rect(cell, 10, 21 + by, 12, 13, mid)
		_rect(cell, 11, 21 + by, 10, 3, hi)
		_rect(cell, 10, 31 + by, 12, 3, sh)
		# Sleeves
		var la_y: int = 22 + by + (1 if st > 0 else (-1 if st < 0 else 0))
		var ra_y: int = 22 + by + (-1 if st > 0 else (1 if st < 0 else 0))
		_rect(cell, 8, la_y, 2, sleeve_len, mid)
		_rect(cell, 22, ra_y, 2, sleeve_len, mid)
		if style == "pajama":
			# Subtle horizontal sleep stripes
			for sy in range(23, 33, 3):
				_rect(cell, 10, sy + by, 12, 1, sh)
		elif style == "hoodie":
			# Hood collar & front kangaroo pocket
			_rect(cell, 12, 20 + by, 8, 3, sh)
			if dir == 0:
				_rect(cell, 12, 29 + by, 8, 4, sh)
				_rect(cell, 14, 23 + by, 1, 4, hi) # drawstrings
				_rect(cell, 17, 23 + by, 1, 4, hi)
			else:
				_rect(cell, 11, 20 + by, 10, 5, hi) # hood draped on back
		elif style == "bomber":
			if dir == 0:
				_rect(cell, 14, 22 + by, 4, 11, Color(0.96, 0.96, 0.98, 1.0)) # inner white tee
				_rect(cell, 13, 22 + by, 1, 11, sh)
				_rect(cell, 18, 22 + by, 1, 11, sh)
			_rect(cell, 10, 32 + by, 12, 2, out) # ribbed hem
		elif style == "urban_polo":
			_rect(cell, 13, 21 + by, 6, 2, hi)
			if dir == 0:
				_rect(cell, 15, 22 + by, 2, 4, sh)
		elif style == "nex_tee" and dir == 0:
			# Tiny iconic cyan diamond emblem on chest
			_rect(cell, 15, 25 + by, 2, 2, Color(0.45, 0.94, 1.0, 1.0))
			_px(cell, 14, 26 + by, Color(0.45, 0.94, 1.0, 1.0))
			_px(cell, 17, 26 + by, Color(0.45, 0.94, 1.0, 1.0))
	else:
		# Side torso
		_rect(cell, 11, 21 + by, 10, 13, mid)
		_rect(cell, 12, 21 + by, 8, 3, hi)
		_rect(cell, 11, 31 + by, 10, 3, sh)
		_rect(cell, 14 + st, 22 + by, 4, sleeve_len, hi)
		if style == "pajama":
			for sy in range(23, 33, 3):
				_rect(cell, 11, sy + by, 10, 1, sh)
		elif style == "hoodie":
			var hx: int = 19 if dir == 2 else 9
			_rect(cell, hx, 20 + by, 4, 4, sh)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_bottom_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob_y(frame)
	var st: int = _stride(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)
	var hi: Color = Color(0.94, 0.94, 0.98, 1.0)
	var mid: Color = Color(0.78, 0.78, 0.84, 1.0)
	var sh: Color = Color(0.56, 0.56, 0.64, 1.0)
	var out: Color = Color(0.14, 0.14, 0.20, 1.0)

	var leg_len: int = 5 if style == "shorts" else 9

	if dir == 0 or dir == 1:
		_rect(cell, 11, 33 + by, 10, 3, hi) # waistband
		var ll_y: int = 35 + (0 if st >= 0 else -1)
		var rl_y: int = 35 + (0 if st <= 0 else -1)
		_rect(cell, 11, ll_y, 4, leg_len, mid)
		_rect(cell, 17, rl_y, 4, leg_len, mid)
		_rect(cell, 11, ll_y + leg_len - 2, 4, 2, sh)
		_rect(cell, 17, rl_y + leg_len - 2, 4, 2, sh)
		if style == "cargo":
			_rect(cell, 10, ll_y + 2, 2, 3, sh)
			_rect(cell, 20, rl_y + 2, 2, 3, sh)
		elif style == "pajama":
			_rect(cell, 11, ll_y + 3, 4, 1, sh)
			_rect(cell, 17, rl_y + 3, 4, 1, sh)
	else:
		_rect(cell, 12, 33 + by, 8, 3, hi)
		_rect(cell, 14 - st, 35, 5, leg_len, sh)
		_rect(cell, 14 + st, 35, 5, leg_len, mid)
		if style == "cargo":
			_rect(cell, 15 + st, 37, 3, 3, hi)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_shoes_cell(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var st: int = _stride(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)
	var is_dunk: bool = (style == "nike_dunk")

	var col_base: Color = MASK_BASE if is_dunk else Color(0.96, 0.96, 0.98, 1.0)
	var col_over: Color = MASK_OVERLAY if is_dunk else Color(0.75, 0.78, 0.85, 1.0)
	var col_swoosh: Color = MASK_SWOOSH if is_dunk else Color(0.35, 0.72, 0.96, 1.0)
	var col_sole: Color = MASK_SOLE if is_dunk else Color(0.88, 0.88, 0.92, 1.0)
	var out: Color = MASK_OUTLINE if is_dunk else Color(0.12, 0.12, 0.18, 1.0)

	if style == "socks":
		col_base = Color(0.92, 0.92, 0.96, 1.0)
		col_over = Color(0.78, 0.80, 0.86, 1.0)
		col_sole = Color(0.74, 0.76, 0.82, 1.0)

	if dir == 0 or dir == 1:
		var ll_y: int = 41 + (0 if st >= 0 else -1)
		var rl_y: int = 41 + (0 if st <= 0 else -1)
		for lx in [11, 17]:
			var ly: int = ll_y if lx == 11 else rl_y
			_rect(cell, lx, ly, 4, 3, col_base)
			_rect(cell, lx, ly + 3, 4, 1, col_sole)
			if is_dunk or style == "urban_runner":
				_rect(cell, lx, ly, 4, 1, col_over) # collar/mudguard
				_rect(cell, lx + 1, ly + 1, 2, 1, col_swoosh) # laces / badge
			elif style == "canvas_high":
				_rect(cell, lx, ly - 1, 4, 2, col_over)
	else:
		# Side profile: unmistakable Nike Dunk Low silhouette with Swoosh!
		var fdir: int = -1 if dir == 2 else 1
		for leg_idx in range(2):
			var lx: int = (13 - st) if leg_idx == 0 else (13 + st)
			var ly: int = 41
			var toe_x: int = lx - 1 if fdir < 0 else lx
			_rect(cell, toe_x, ly, 6, 3, col_base)
			_rect(cell, toe_x, ly + 3, 6, 1, col_sole)
			if is_dunk:
				# Toe mudguard + heel overlay
				var mud_x: int = toe_x if fdir < 0 else toe_x + 4
				var heel_x: int = toe_x + 4 if fdir < 0 else toe_x
				_rect(cell, mud_x, ly + 1, 2, 2, col_over)
				_rect(cell, heel_x, ly, 2, 3, col_over)
				# Crisp mini Nike Swoosh along side panel!
				_rect(cell, toe_x + 2, ly + 1, 3, 1, col_swoosh)
			elif style == "canvas_high":
				_rect(cell, lx, ly - 1, 4, 2, col_over)
			elif style == "retro_skate":
				_rect(cell, toe_x + 1, ly + 1, 4, 1, col_swoosh)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_backpack_cell(img: Image, ox: int, oy: int, dir: int, frame: int) -> void:
	var by: int = _bob_y(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)
	var hi: Color = Color(0.95, 0.96, 1.0, 1.0)
	var mid: Color = Color(0.76, 0.80, 0.88, 1.0)
	var sh: Color = Color(0.52, 0.56, 0.66, 1.0)
	var out: Color = Color(0.12, 0.14, 0.20, 1.0)

	if dir == 0:
		# Front view: crisp backpack shoulder straps over the chest!
		_rect(cell, 11, 21 + by, 2, 9, sh)
		_rect(cell, 19, 21 + by, 2, 9, sh)
		_px(cell, 11, 26 + by, hi)
		_px(cell, 19, 26 + by, hi)
	elif dir == 1:
		# Back view: full detailed school backpack!
		_rect(cell, 10, 21 + by, 12, 13, mid)
		_rect(cell, 11, 20 + by, 10, 2, hi)
		_rect(cell, 12, 27 + by, 8, 5, sh)
		_rect(cell, 12, 26 + by, 8, 1, hi) # zipper
		_rect(cell, 15, 27 + by, 2, 2, Color(0.96, 0.78, 0.30, 1.0)) # charm
	elif dir == 2:
		# Facing left: backpack sits on right (back) side
		_rect(cell, 20, 22 + by, 5, 11, mid)
		_rect(cell, 21, 21 + by, 3, 2, hi)
		_rect(cell, 22, 27 + by, 3, 5, sh)
	elif dir == 3:
		# Facing right: backpack sits on left (back) side
		_rect(cell, 7, 22 + by, 5, 11, mid)
		_rect(cell, 8, 21 + by, 3, 2, hi)
		_rect(cell, 7, 27 + by, 3, 5, sh)

	_add_pixel_outline(cell, out)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


# ==============================================================================
# 6. EXTRACT FOREGROUND OCCLUSION & ELEVATOR DOOR OVERLAYS FROM REFERENCE ARTS
# ==============================================================================
func _extract_environment_overlays() -> void:
	# 1. Extract ORONA elevator left & right metallic sliding doors from building_corridor_bg.png (960x360)
	var corr: Image = Image.load_from_file("res://assets/environments/building_corridor_bg.png")
	if corr != null:
		# Measured on 960x360: elevator opening inner doors are x=436..524 (width 88), y=144..287 (height 143)
		var door_l: Image = corr.get_region(Rect2i(436, 144, 44, 143))
		var door_r: Image = corr.get_region(Rect2i(480, 144, 44, 143))
		_save(door_l, "res://assets/sprites/props/elevator_door_left.png")
		_save(door_r, "res://assets/sprites/props/elevator_door_right.png")

	# 2. Extract bedroom gaming chair & bed upper foreground strips for Y-sort occlusion
	var bed_bg: Image = Image.load_from_file("res://assets/environments/bedroom_bg.png")
	if bed_bg != null:
		# Bed headboard & duvet strip at bottom (y=254..360, x=90..410)
		var bed_fg: Image = _new_img(480, 360)
		for y in range(258, 360):
			for x in range(90, 412):
				var c: Color = bed_bg.get_pixel(x, y)
				# Skip warm wood floor grey-beige pixels right above the headboard corners
				var is_floor: bool = (y < 268 and absf(c.r - c.g) < 0.08 and c.b < c.r and c.r > 0.36 and c.r < 0.68)
				if not is_floor:
					bed_fg.set_pixel(x, y, c)
		_save(bed_fg, "res://assets/environments/bedroom_fg_bed.png")

	# 3. Extract exterior street tree canopies (bottom row) & guard booth roof for Y-sort occlusion
	var ext_bg: Image = Image.load_from_file("res://assets/environments/building_exterior_bg.png")
	if ext_bg != null:
		# Guard booth roof & upper cabin (x=318..376, y=382..424)
		var booth_fg: Image = ext_bg.get_region(Rect2i(318, 382, 58, 42))
		_save(booth_fg, "res://assets/environments/building_exterior_fg_booth.png")

		# Bottom street trees foliage (keep green/dark-green leaves only on y=456..518!)
		var trees_fg: Image = _new_img(800, 80)
		for y in range(454, 534):
			for x in range(800):
				var c: Color = ext_bg.get_pixel(x, y)
				# Green canopy detection (g dominates r and b, or dark tree outline adjacent to green)
				if (c.g > c.r * 1.08 and c.g > c.b * 1.15) or (c.g > 0.24 and c.g > c.b * 1.25 and c.r < 0.52):
					trees_fg.set_pixel(x, y - 454, c)
		_save(trees_fg, "res://assets/environments/building_exterior_fg_trees.png")
