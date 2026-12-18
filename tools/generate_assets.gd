extends SceneTree

# High-resolution 1080p & 64x96 pixel-art asset generator for NEX.
# Run via: HOME=/tmp godot --headless --script res://tools/generate_assets.gd

const CELL_W: int = 64
const CELL_H: int = 96
const COLS: int = 4
const ROWS: int = 4

# Pure ID-Mask colors for clothing_tint.gdshader:
const M_PRIMARY: Color = Color(1.0, 0.0, 0.0, 1.0)    # Red   -> Main cloth / Dunk Base
const M_SECONDARY: Color = Color(0.0, 1.0, 0.0, 1.0)  # Green -> Secondary trim / Dunk Overlay
const M_ACCENT: Color = Color(0.0, 0.0, 1.0, 1.0)     # Blue  -> Accent / Dunk Swoosh & Laces
const M_SOLE: Color = Color(1.0, 1.0, 0.0, 1.0)       # Yellow-> Dunk Outsole
const M_FIXED: Color = Color(0.0, 0.0, 0.0, 1.0)      # Black -> Untinted outline/detail

# High-value neutral shading ramp (lum=0.88 maps to exact 1.0x swatch color!)
const S_SPEC: Color = Color(0.99, 0.99, 1.0, 1.0)
const S_HI: Color = Color(0.94, 0.94, 0.96, 1.0)
const S_MID: Color = Color(0.87, 0.87, 0.89, 1.0)
const S_SHAD: Color = Color(0.68, 0.68, 0.72, 1.0)
const S_DEEP: Color = Color(0.52, 0.52, 0.58, 1.0)
const S_OUT: Color = Color(0.11, 0.10, 0.16, 1.0)


func _init() -> void:
	print("[NEX AssetGen 1080p] Generating high-resolution 64x96 sprites, UI, and 1080p overlays...")
	_generate_lights()
	_generate_ui_assets()
	_generate_nex_logo()
	_generate_props()
	_generate_character_layers()
	_extract_1080p_environment_overlays()
	print("[NEX AssetGen 1080p] Complete!")
	quit(0)


# ==============================================================================
# DRAWING PRIMITIVES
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


func _drect(s_img: Image, m_img: Image, x: int, y: int, w: int, h: int, s_col: Color, m_col: Color) -> void:
	_rect(s_img, x, y, w, h, s_col)
	_rect(m_img, x, y, w, h, m_col)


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


func _dellipse(s_img: Image, m_img: Image, cx: float, cy: float, rx: float, ry: float, s_col: Color, m_col: Color) -> void:
	_ellipse(s_img, cx, cy, rx, ry, s_col)
	_ellipse(m_img, cx, cy, rx, ry, m_col)


func _add_outline(img: Image, outline_col: Color, mask_img: Image = null) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var copy: Image = img.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(h):
		for x in range(w):
			if copy.get_pixel(x, y).a < 0.1:
				for d in dirs:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						if copy.get_pixel(nx, ny).a > 0.5:
							img.set_pixel(x, y, outline_col)
							if mask_img != null:
								mask_img.set_pixel(x, y, M_FIXED)
							break


func _save(img: Image, path: String) -> void:
	var err: Error = img.save_png(path)
	if err != OK:
		push_error("Failed saving PNG: " + path + " err=" + str(err))


func _point_in_quad(p: Vector2, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return _tri_sign(p, a, b) >= 0.0 and _tri_sign(p, b, c) >= 0.0 and _tri_sign(p, c, d) >= 0.0 and _tri_sign(p, d, a) >= 0.0


func _tri_sign(p: Vector2, v1: Vector2, v2: Vector2) -> float:
	return (p.x - v2.x) * (v1.y - v2.y) - (v1.x - v2.x) * (p.y - v2.y)


# ==============================================================================
# 1. LIGHTS & CONTACT SHADOW
# ==============================================================================
func _generate_lights() -> void:
	var rad: Image = _new_img(256, 256)
	for y in range(256):
		for x in range(256):
			var dx: float = (float(x) - 127.5) / 127.5
			var dy: float = (float(y) - 127.5) / 127.5
			var v: float = pow(clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0), 1.9)
			rad.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	_save(rad, "res://assets/lights/radial_light.png")

	var cone: Image = _new_img(256, 256)
	for y in range(256):
		var ty: float = float(y) / 255.0
		var half_w: float = lerpf(0.18, 0.50, ty)
		for x in range(256):
			var tx: float = absf((float(x) / 255.0) - 0.5)
			var horiz: float = clampf(1.0 - tx / maxf(half_w, 0.01), 0.0, 1.0)
			var vert: float = clampf(1.0 - ty, 0.0, 1.0) * smoothstep(0.0, 0.12, ty)
			cone.set_pixel(x, y, Color(1.0, 1.0, 1.0, pow(horiz, 1.6) * pow(vert, 0.85)))
	_save(cone, "res://assets/lights/cone_light.png")

	var led: Image = _new_img(256, 64)
	for y in range(64):
		var vy: float = pow(clampf(1.0 - absf((float(y) / 63.0) - 0.5) * 2.0, 0.0, 1.0), 2.2)
		for x in range(256):
			var vx: float = smoothstep(1.0, 0.82, absf((float(x) / 255.0) - 0.5) * 2.0)
			led.set_pixel(x, y, Color(1.0, 1.0, 1.0, vy * vx))
	_save(led, "res://assets/lights/led_strip_light.png")

	# Soft elliptical ground contact shadow (64x24) anchored directly beneath character feet
	var sh: Image = _new_img(64, 24)
	for y in range(24):
		for x in range(64):
			var dx: float = (float(x) - 31.5) / 26.0
			var dy: float = (float(y) - 11.5) / 9.5
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.65) * 0.48
			sh.set_pixel(x, y, Color(0.04, 0.04, 0.09, a))
	_save(sh, "res://assets/sprites/props/contact_shadow.png")


# ==============================================================================
# 2. HIGH-RES 1080p UI FRAMES & BADGES
# ==============================================================================
func _generate_ui_assets() -> void:
	# 96x96 crisp JRPG dialogue frame (cyan-gold fine double border on deep translucent navy)
	var dlg: Image = _new_img(96, 96)
	var bg_dark: Color = Color(0.045, 0.055, 0.105, 0.94)
	var bg_inner: Color = Color(0.070, 0.085, 0.155, 0.95)
	var b_out: Color = Color(0.02, 0.025, 0.05, 1.0)
	var b_gold: Color = Color(0.84, 0.78, 0.62, 0.96)
	var b_cyan: Color = Color(0.36, 0.82, 0.98, 0.88)
	var b_mid: Color = Color(0.16, 0.22, 0.36, 1.0)

	_rect(dlg, 2, 2, 92, 92, bg_dark)
	_rect(dlg, 7, 7, 82, 82, bg_inner)
	_outline_rect(dlg, 0, 0, 96, 96, b_out)
	_outline_rect(dlg, 1, 1, 94, 94, b_out)
	_outline_rect(dlg, 2, 2, 92, 92, b_gold)
	_outline_rect(dlg, 3, 3, 90, 90, b_gold * Color(0.85, 0.85, 0.9, 1.0))
	_outline_rect(dlg, 4, 4, 88, 88, b_mid)
	_outline_rect(dlg, 5, 5, 86, 86, b_mid)
	_outline_rect(dlg, 6, 6, 84, 84, b_cyan * Color(1, 1, 1, 0.48))
	for c in [Vector2i(7, 7), Vector2i(87, 7), Vector2i(7, 87), Vector2i(87, 87)]:
		_rect(dlg, c.x, c.y, 2, 2, b_cyan)
	_save(dlg, "res://assets/sprites/ui/dialogue_frame.png")

	# 64x64 panel frame
	var pnl: Image = _new_img(64, 64)
	_rect(pnl, 2, 2, 60, 60, Color(0.05, 0.065, 0.12, 0.92))
	_outline_rect(pnl, 0, 0, 64, 64, b_out)
	_outline_rect(pnl, 1, 1, 62, 62, Color(0.42, 0.76, 0.94, 0.82))
	_outline_rect(pnl, 2, 2, 60, 60, Color(0.76, 0.70, 0.54, 0.42))
	_outline_rect(pnl, 3, 3, 58, 58, b_mid)
	_save(pnl, "res://assets/sprites/ui/panel_frame.png")

	# 48x48 crisp [E] keycap badge for 1080p
	var key: Image = _new_img(48, 48)
	_rect(key, 4, 4, 40, 40, Color(0.09, 0.12, 0.21, 0.96))
	_rect(key, 4, 37, 40, 7, Color(0.04, 0.055, 0.10, 1.0))
	_outline_rect(key, 2, 2, 44, 44, Color(0.92, 0.95, 1.0, 1.0))
	_outline_rect(key, 3, 3, 42, 42, Color(0.45, 0.85, 1.0, 0.75))
	_outline_rect(key, 0, 0, 48, 48, b_out)
	_outline_rect(key, 1, 1, 46, 46, b_out)
	var ec: Color = Color(0.55, 0.94, 1.0, 1.0)
	_rect(key, 16, 12, 5, 22, ec)
	_rect(key, 16, 12, 16, 4, ec)
	_rect(key, 16, 21, 13, 4, ec)
	_rect(key, 16, 30, 16, 4, ec)
	_save(key, "res://assets/sprites/ui/prompt_e.png")

	# 28x22 continue arrow
	var arr: Image = _new_img(28, 22)
	for row in range(12):
		var span: int = 24 - row * 2
		var sx: int = 2 + row
		for i in range(span):
			var col: Color = Color(0.48, 0.92, 1.0, 1.0) if row < 6 else Color(0.92, 0.97, 1.0, 1.0)
			_px(arr, sx + i, 4 + row, col)
	_add_outline(arr, b_out)
	_save(arr, "res://assets/sprites/ui/continue_arrow.png")

	# 28x28 diamond objective icon
	var ico: Image = _new_img(28, 28)
	for y in range(28):
		for x in range(28):
			var d: int = abs(x - 13) + abs(y - 13)
			if d <= 8:
				var c: Color = Color(0.96, 0.99, 1.0, 1.0) if d <= 3 else Color(0.42, 0.88, 1.0, 1.0)
				_px(ico, x, y, c)
	_add_outline(ico, b_out)
	_save(ico, "res://assets/sprites/ui/icon_objective.png")


# ==============================================================================
# 3. FULL HD LUMINOUS METALLIC "NEX" TITLE LOGO (540x168)
# ==============================================================================
func _generate_nex_logo() -> void:
	var logo: Image = _new_img(540, 168)
	var letters: Dictionary = {
		"N": [
			"111000000111",
			"111100000111",
			"111110000111",
			"111011000111",
			"111001100111",
			"111000110111",
			"111000011111",
			"111000001111",
			"111000000111",
			"111000000111",
			"111000000111",
		],
		"E": [
			"111111111111",
			"111111111111",
			"111000000000",
			"111000000000",
			"111111111000",
			"111111111000",
			"111000000000",
			"111000000000",
			"111000000000",
			"111111111111",
			"111111111111",
		],
		"X": [
			"111000000111",
			"111100001111",
			"011110011110",
			"001111111100",
			"000111111000",
			"000011110000",
			"000111111000",
			"001111111100",
			"011110011110",
			"111100001111",
			"111000000111",
		]
	}
	var order: Array[String] = ["N", "E", "X"]
	var blk: int = 10
	var start_x: int = 44
	var start_y: int = 24
	for li in range(3):
		var pat: Array = letters[order[li]]
		var ox: int = start_x + li * 166
		for r in range(pat.size()):
			var line: String = pat[r]
			for c in range(line.length()):
				if line[c] == "1":
					var t: float = float(r) / float(pat.size() - 1)
					# Metallic silver-white top -> crisp cyan mid -> electric sapphire-violet base
					var col: Color = Color(0.96, 0.99, 1.0).lerp(Color(0.46, 0.86, 1.0), clampf(t * 1.15, 0.0, 1.0))
					if t > 0.65:
						col = col.lerp(Color(0.54, 0.52, 0.98), (t - 0.65) * 1.4)
					if li == 2 and r >= 4 and r <= 6:
						col = col.lerp(Color(0.88, 0.98, 1.0), 0.45)
					# Deep shadow extrusion
					_rect(logo, ox + c * blk + 5, start_y + r * blk + 6, blk, blk, Color(0.03, 0.04, 0.12, 0.88))
					_rect(logo, ox + c * blk, start_y + r * blk, blk, blk, col)
					# Crisp chrome top specular edge
					if r == 0 or (r > 0 and pat[r - 1][c] == "0"):
						_rect(logo, ox + c * blk, start_y + r * blk, blk, 3, Color(1.0, 1.0, 1.0, 0.98))
	# Sleek luminous horizon bar with central Radiomatic diamond
	_rect(logo, 76, 148, 388, 4, Color(0.38, 0.86, 1.0, 0.92))
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			if abs(dx) + abs(dy) <= 8:
				var dc: Color = Color(1.0, 1.0, 1.0, 1.0) if abs(dx) + abs(dy) <= 4 else Color(0.48, 0.92, 1.0, 1.0)
				_px(logo, 270 + dx, 150 + dy, dc)
	_add_outline(logo, Color(0.03, 0.04, 0.10, 1.0))
	_save(logo, "res://assets/sprites/props/nex_logo.png")


# ==============================================================================
# 4. HIGH-RES PROPS (ALARM, BACKPACK, NIKE DUNK SHOWCASE & ENTRYWAY PAIR, CABIN)
# ==============================================================================
func _generate_props() -> void:
	# Alarm clock (64x52)
	var clk: Image = _new_img(64, 52)
	_rect(clk, 6, 14, 52, 32, Color(0.16, 0.18, 0.24, 1.0))
	_rect(clk, 8, 12, 48, 4, Color(0.32, 0.36, 0.44, 1.0))
	_rect(clk, 20, 6, 24, 6, Color(0.92, 0.26, 0.22, 1.0))
	_rect(clk, 12, 20, 40, 20, Color(0.05, 0.03, 0.06, 1.0))
	var led_r: Color = Color(1.0, 0.28, 0.20, 1.0)
	# Crisp "7:45" digits
	_rect(clk, 15, 24, 7, 2, led_r); _rect(clk, 20, 24, 2, 12, led_r)
	_rect(clk, 25, 27, 2, 2, led_r); _rect(clk, 25, 32, 2, 2, led_r)
	_rect(clk, 30, 24, 2, 7, led_r); _rect(clk, 30, 29, 7, 2, led_r); _rect(clk, 35, 24, 2, 12, led_r)
	_rect(clk, 40, 24, 7, 2, led_r); _rect(clk, 40, 24, 2, 6, led_r); _rect(clk, 40, 29, 7, 2, led_r)
	_rect(clk, 45, 29, 2, 7, led_r); _rect(clk, 40, 34, 7, 2, led_r)
	_add_outline(clk, S_OUT)
	_save(clk, "res://assets/sprites/props/alarm_clock.png")

	# School backpack prop (76x88)
	var bp: Image = _new_img(76, 88)
	var b_main: Color = Color(0.22, 0.36, 0.60, 1.0)
	var b_hi: Color = Color(0.38, 0.56, 0.80, 1.0)
	var b_dark: Color = Color(0.13, 0.22, 0.38, 1.0)
	_rect(bp, 28, 8, 20, 10, b_dark)
	_rect(bp, 32, 11, 12, 6, Color(0, 0, 0, 0))
	_rect(bp, 14, 18, 48, 58, b_main)
	_rect(bp, 18, 14, 40, 8, b_hi)
	_rect(bp, 14, 62, 48, 14, b_dark)
	_rect(bp, 20, 40, 36, 26, b_hi * Color(0.9, 0.92, 0.96, 1.0))
	_rect(bp, 20, 40, 36, 3, Color(0.88, 0.92, 0.96, 1.0))
	_rect(bp, 35, 43, 6, 8, Color(0.98, 0.78, 0.28, 1.0))
	_add_outline(bp, S_OUT)
	_save(bp, "res://assets/sprites/props/backpack_prop.png")

	# Detailed Nike Dunk Low side showcase (192x108) - Dual Shade + Mask!
	var ds: Image = _new_img(192, 108)
	var dm: Image = _new_img(192, 108)
	# Rubber outsole (SOLE)
	_drect(ds, dm, 16, 86, 160, 11, S_MID, M_SOLE)
	_drect(ds, dm, 18, 93, 156, 4, S_SHAD, M_SOLE)
	# Crisp stitched midsole (BASE)
	_drect(ds, dm, 20, 74, 154, 12, S_HI, M_PRIMARY)
	_drect(ds, dm, 22, 74, 150, 2, S_SPEC, M_PRIMARY)
	# Quarter panel + toe box (BASE)
	_drect(ds, dm, 26, 40, 130, 34, S_MID, M_PRIMARY)
	_drect(ds, dm, 140, 52, 32, 22, S_HI, M_PRIMARY)
	_drect(ds, dm, 26, 24, 52, 20, S_HI, M_PRIMARY) # collar
	_drect(ds, dm, 74, 16, 28, 26, S_SPEC, M_PRIMARY) # tongue
	# Classic Dunk Low OVERLAY panels (Mudguard, Eyestay, Heel Counter, Collar Wrap)
	_drect(ds, dm, 134, 58, 40, 16, S_MID, M_SECONDARY) # front mudguard
	_drect(ds, dm, 146, 52, 24, 8, S_HI, M_SECONDARY)
	_drect(ds, dm, 20, 40, 38, 34, S_MID, M_SECONDARY) # heel counter
	_drect(ds, dm, 22, 26, 32, 16, S_HI, M_SECONDARY) # heel tab
	for st in range(14):
		_drect(ds, dm, 80 + st * 4, 24 + st * 2, 16, 8, S_HI, M_SECONDARY) # eyestay diagonal
	# Laces (ACCENT)
	for lc in range(4):
		_drect(ds, dm, 98 + lc * 10, 28 + lc * 6, 10, 4, S_SPEC, M_ACCENT)
	# Iconic curved NIKE SWOOSH sweeping smoothly from heel across midpanel (ACCENT)
	for sx in range(34, 136):
		var t: float = float(sx - 34) / 102.0
		var sy: int = int(round(56.0 + sin(t * PI) * 14.0 - t * 12.0))
		var thick: int = 10 if (t > 0.20 and t < 0.68) else 7
		_drect(ds, dm, sx, sy, 3, thick, S_HI, M_ACCENT)
		_drect(ds, dm, sx, sy, 3, 2, S_SPEC, M_ACCENT)
	_drect(ds, dm, 26, 50, 14, 9, S_MID, M_ACCENT) # anchored tail
	# Ankle interior lining (FIXED dark)
	_drect(ds, dm, 38, 22, 34, 14, Color(0.18, 0.19, 0.25, 1.0), M_FIXED)
	_add_outline(ds, S_OUT, dm)
	_save(ds, "res://assets/sprites/props/nike_dunk_preview.png")
	_save(dm, "res://assets/sprites/props/nike_dunk_preview_mask.png")

	# Top-down Nike Dunk pair for entryway floor (112x80) - Dual Shade + Mask!
	var ps: Image = _new_img(112, 80)
	var pm: Image = _new_img(112, 80)
	for shoe_i in range(2):
		var sx: int = 8 + shoe_i * 52
		_drect(ps, pm, sx + 4, 8, 38, 64, S_MID, M_SOLE)
		_drect(ps, pm, sx + 8, 12, 30, 54, S_HI, M_PRIMARY)
		_drect(ps, pm, sx + 4, 12, 8, 52, S_MID, M_SECONDARY)
		_drect(ps, pm, sx + 34, 12, 8, 52, S_MID, M_SECONDARY)
		_drect(ps, pm, sx + 8, 8, 30, 12, S_HI, M_SECONDARY)
		_drect(ps, pm, sx + 8, 56, 30, 12, S_SHAD, M_SECONDARY)
		# Crisp laces
		for ly in [24, 32, 40]:
			_drect(ps, pm, sx + 15, ly, 16, 4, S_SPEC, M_ACCENT)
		# Inner ankle opening
		_drect(ps, pm, sx + 15, 48, 16, 14, Color(0.14, 0.15, 0.20, 1.0), M_FIXED)
	_add_outline(ps, S_OUT, pm)
	_save(ps, "res://assets/sprites/props/nike_dunk_pair.png")
	_save(pm, "res://assets/sprites/props/nike_dunk_pair_mask.png")

	# Warm lit ORONA elevator cabin interior (268x438) for 1080p corridor
	var cab: Image = _new_img(268, 438)
	_rect(cab, 0, 0, 268, 438, Color(0.22, 0.23, 0.27, 1.0))
	# Recessed warm LED ceiling panel
	_rect(cab, 26, 10, 216, 32, Color(0.98, 0.94, 0.84, 1.0))
	_rect(cab, 34, 16, 200, 20, Color(1.0, 0.98, 0.92, 1.0))
	# Back stainless steel wall + large mirror
	_rect(cab, 24, 52, 220, 276, Color(0.38, 0.41, 0.48, 1.0))
	_rect(cab, 46, 72, 176, 162, Color(0.62, 0.70, 0.78, 1.0))
	_rect(cab, 54, 78, 34, 148, Color(0.80, 0.88, 0.96, 0.58))
	_rect(cab, 98, 78, 14, 148, Color(0.80, 0.88, 0.96, 0.35))
	# Brushed steel handrail
	_rect(cab, 30, 250, 208, 10, Color(0.80, 0.82, 0.86, 1.0))
	_rect(cab, 30, 260, 208, 4, Color(0.42, 0.44, 0.50, 1.0))
	# Perspective side walls
	_rect(cab, 0, 42, 24, 290, Color(0.30, 0.32, 0.37, 1.0))
	_rect(cab, 244, 42, 24, 290, Color(0.30, 0.32, 0.37, 1.0))
	# Floor tiles
	_rect(cab, 0, 328, 268, 110, Color(0.28, 0.29, 0.34, 1.0))
	for gx in range(0, 268, 44):
		_rect(cab, gx, 328, 2, 110, Color(0.20, 0.21, 0.26, 1.0))
	for gy in range(328, 438, 36):
		_rect(cab, 0, gy, 268, 2, Color(0.20, 0.21, 0.26, 1.0))
	# Button panel on inner right wall
	_rect(cab, 246, 164, 18, 108, Color(0.56, 0.58, 0.64, 1.0))
	for b in range(6):
		var col: Color = Color(1.0, 0.72, 0.28, 1.0) if b == 5 else Color(0.86, 0.88, 0.92, 1.0)
		_rect(cab, 251, 174 + b * 15, 8, 8, col)
	_save(cab, "res://assets/sprites/props/elevator_cabin.png")


# ==============================================================================
# 5. HIGH-RESOLUTION 64x96 3/4 TOP-DOWN CHARACTER LAYERS (256x384)
# ==============================================================================
func _generate_character_layers() -> void:
	# Bodies (3 silhouettes, unmasked high-value skin shading)
	for gender in ["male", "female", "neutral"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_body_64(img, frame * CELL_W, dir * CELL_H, dir, frame, gender)
		_save(img, "res://assets/sprites/character_layers/body/body_%s.png" % gender)

	# Faces (3 styles, includes natural eye-blink hint & warm depth)
	for style in ["expressive", "serene", "determined"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_face_64(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/face/face_%s.png" % style)

	# Eyes (3 styles, pure white-shaded iris for exact eye_color tinting)
	for style in ["classic", "sharp", "bright"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_eyes_64(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/eyes/eyes_%s.png" % style)

	# Hairstyles (6 rich 3/4 styles)
	for style in ["messy_short", "anime_bangs", "medium_flow", "high_ponytail", "curly_short", "long_straight"]:
		var img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_hair_64(img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(img, "res://assets/sprites/character_layers/hair/hair_%s.png" % style)

	# Tops (6 DRAMATICALLY DISTINCT styles + paired ID-Mask!)
	for style in ["pajama", "tshirt", "hoodie", "urban_polo", "bomber", "nex_tee"]:
		var s_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		var m_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_top_64(s_img, m_img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(s_img, "res://assets/sprites/character_layers/tops/top_%s.png" % style)
		_save(m_img, "res://assets/sprites/character_layers/tops/top_%s_mask.png" % style)

	# Bottoms (5 DRAMATICALLY DISTINCT styles + paired ID-Mask!)
	for style in ["pajama", "jeans", "joggers", "cargo", "shorts"]:
		var s_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		var m_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_bottom_64(s_img, m_img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(s_img, "res://assets/sprites/character_layers/bottoms/bottom_%s.png" % style)
		_save(m_img, "res://assets/sprites/character_layers/bottoms/bottom_%s_mask.png" % style)

	# Shoes (socks + 3 standard + Nike Dunk Low, ALL with dual Shade + ID-Mask for 100% accurate colors!)
	for style in ["socks", "urban_runner", "canvas_high", "retro_skate", "nike_dunk"]:
		var s_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		var m_img: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
		for dir in range(ROWS):
			for frame in range(COLS):
				_draw_shoes_64(s_img, m_img, frame * CELL_W, dir * CELL_H, dir, frame, style)
		_save(s_img, "res://assets/sprites/character_layers/shoes/shoes_%s.png" % style)
		_save(m_img, "res://assets/sprites/character_layers/shoes/shoes_%s_mask.png" % style)

	# Accessories: Backpack (4 directions + paired ID-Mask)
	var bp_s: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	var bp_m: Image = _new_img(CELL_W * COLS, CELL_H * ROWS)
	for dir in range(ROWS):
		for frame in range(COLS):
			_draw_backpack_64(bp_s, bp_m, frame * CELL_W, dir * CELL_H, dir, frame)
	_save(bp_s, "res://assets/sprites/character_layers/accessories/backpack.png")
	_save(bp_m, "res://assets/sprites/character_layers/accessories/backpack_mask.png")


func _bob(frame: int) -> int:
	if frame == 1 or frame == 3:
		return -2
	elif frame == 2:
		return 1 # subtle natural breathing settle!
	return 0


func _stride(frame: int) -> int:
	if frame == 1:
		return -5
	elif frame == 3:
		return 5
	return 0


func _draw_body_64(img: Image, ox: int, oy: int, dir: int, frame: int, gender: String) -> void:
	var by: int = _bob(frame)
	var st: int = _stride(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)

	var sw: int = 24 if gender == "male" else (20 if gender == "female" else 22)
	var sx: int = 32 - sw / 2

	# 3/4 top-down volumetric head (28x27)
	_ellipse(cell, 32.0, 24.0 + float(by), 14.0, 13.5, S_HI)
	_rect(cell, 19, 17 + by, 26, 17, S_HI)
	_rect(cell, 20, 31 + by, 24, 5, S_MID) # chin depth
	_rect(cell, 22, 35 + by, 20, 2, S_SHAD)
	# Ears
	if dir == 0 or dir == 1:
		_rect(cell, 16, 23 + by, 3, 6, S_MID)
		_rect(cell, 45, 23 + by, 3, 6, S_MID)
	# Neck with cast shadow under chin
	_rect(cell, 28, 36 + by, 8, 7, S_SHAD)
	_rect(cell, 29, 39 + by, 6, 4, S_MID)

	if dir == 0 or dir == 1:
		# Torso
		_rect(cell, sx, 42 + by, sw, 24, S_MID)
		_rect(cell, sx + 2, 42 + by, sw - 4, 8, S_HI)
		# Arms swinging in natural opposition to legs!
		var la_dy: int = 3 if st > 0 else (-3 if st < 0 else 0)
		var ra_dy: int = -3 if st > 0 else (3 if st < 0 else 0)
		_rect(cell, sx - 5, 44 + by + la_dy, 5, 21, S_HI)
		_rect(cell, sx - 5, 61 + by + la_dy, 5, 5, S_MID) # left hand
		_rect(cell, sx + sw, 44 + by + ra_dy, 5, 21, S_HI)
		_rect(cell, sx + sw, 61 + by + ra_dy, 5, 5, S_MID) # right hand
		# Legs (calves visible if wearing shorts!)
		var ll_y: int = 66 + (0 if st >= 0 else -3)
		var rl_y: int = 66 + (0 if st <= 0 else -3)
		_rect(cell, 23, ll_y, 7, 19, S_MID)
		_rect(cell, 24, ll_y + 2, 4, 15, S_HI)
		_rect(cell, 34, rl_y, 7, 19, S_MID)
		_rect(cell, 35, rl_y + 2, 4, 15, S_HI)
	else:
		# Side profile (left=2, right=3) with 3/4 depth
		var fdir: int = -1 if dir == 2 else 1
		_rect(cell, 23, 42 + by, 18, 24, S_MID)
		_rect(cell, 25, 42 + by, 14, 8, S_HI)
		# Back leg (slightly darker depth)
		_rect(cell, 27 - st, 66, 9, 19, S_SHAD)
		# Front leg
		_rect(cell, 27 + st, 66, 9, 19, S_MID)
		_rect(cell, 29 + st, 68, 4, 15, S_HI)
		# Opposing arm swing
		var arm_x: int = 29 - st
		_rect(cell, arm_x, 44 + by, 6, 21, S_HI)
		_rect(cell, arm_x, 61 + by, 6, 5, S_MID)
		# Slight nose silhouette
		_rect(cell, 32 + fdir * 14, 26 + by, 2, 3, S_HI)

	_add_outline(cell, S_OUT)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_face_64(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	if dir == 1:
		return
	var by: int = _bob(frame)
	var sclera: Color = Color(0.99, 0.99, 1.0, 1.0)
	var lash: Color = Color(0.14, 0.12, 0.18, 1.0)
	var brow: Color = Color(0.24, 0.18, 0.16, 1.0)
	var mouth: Color = Color(0.62, 0.34, 0.32, 1.0)
	var blush: Color = Color(0.96, 0.56, 0.56, 0.32)

	if dir == 0:
		# Crisp JRPG eye whites & upper lash line
		_rect(img, ox + 21, oy + 23 + by, 7, 6, sclera)
		_rect(img, ox + 36, oy + 23 + by, 7, 6, sclera)
		_rect(img, ox + 21, oy + 22 + by, 7, 2, lash)
		_rect(img, ox + 36, oy + 22 + by, 7, 2, lash)
		# Subtle nose dot
		_rect(img, ox + 31, oy + 29 + by, 2, 2, Color(0.62, 0.52, 0.48, 0.45))

		if style == "determined":
			_rect(img, ox + 21, oy + 19 + by, 6, 2, brow)
			_rect(img, ox + 26, oy + 20 + by, 2, 2, brow)
			_rect(img, ox + 37, oy + 19 + by, 6, 2, brow)
			_rect(img, ox + 36, oy + 20 + by, 2, 2, brow)
			_rect(img, ox + 29, oy + 33 + by, 6, 2, mouth)
		elif style == "serene":
			_rect(img, ox + 21, oy + 19 + by, 7, 2, brow)
			_rect(img, ox + 36, oy + 19 + by, 7, 2, brow)
			_rect(img, ox + 30, oy + 33 + by, 4, 2, mouth)
		else:
			_rect(img, ox + 21, oy + 19 + by, 7, 2, brow)
			_rect(img, ox + 36, oy + 19 + by, 7, 2, brow)
			_rect(img, ox + 28, oy + 33 + by, 8, 2, mouth)
			_px(img, ox + 27, oy + 32 + by, mouth)
			_px(img, ox + 36, oy + 32 + by, mouth)
			_rect(img, ox + 19, oy + 30 + by, 4, 2, blush)
			_rect(img, ox + 41, oy + 30 + by, 4, 2, blush)
	else:
		var ex: int = 21 if dir == 2 else 36
		_rect(img, ox + ex, oy + 23 + by, 6, 6, sclera)
		_rect(img, ox + ex, oy + 22 + by, 6, 2, lash)
		_rect(img, ox + ex, oy + 19 + by, 6, 2, brow)
		var mx: int = 22 if dir == 2 else 38
		_rect(img, ox + mx, oy + 33 + by, 4, 2, mouth)


func _draw_eyes_64(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	if dir == 1:
		return
	var by: int = _bob(frame)
	var h: int = 5 if style == "bright" else (4 if style == "sharp" else 5)
	var top_y: int = 25 + by if style == "sharp" else 24 + by

	if dir == 0:
		for ex in [23, 37]:
			_rect(img, ox + ex, oy + top_y, 4, h, S_HI)
			_rect(img, ox + ex, oy + top_y, 4, 2, S_SHAD)
			_rect(img, ox + ex + 1, oy + top_y + 2, 2, 2, S_DEEP)
			_rect(img, ox + ex, oy + top_y + 1, 2, 2, S_SPEC)
	else:
		var ex: int = 21 if dir == 2 else 38
		_rect(img, ox + ex, oy + top_y, 4, h, S_HI)
		_rect(img, ox + ex, oy + top_y, 4, 2, S_SHAD)
		_rect(img, ox + ex, oy + top_y + 1, 2, 2, S_SPEC)


func _draw_hair_64(img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob(frame)
	var cell: Image = _new_img(CELL_W, CELL_H)

	# 3/4 volumetric crown
	_ellipse(cell, 32.0, 15.0 + float(by), 16.5, 9.0, S_MID)
	_ellipse(cell, 32.0, 13.0 + float(by), 14.0, 6.0, S_HI)
	_rect(cell, 21, 12 + by, 22, 3, S_SPEC) # anime hair sheen band!

	if dir == 1:
		_rect(cell, 16, 14 + by, 32, 25, S_MID)
		_rect(cell, 18, 30 + by, 28, 9, S_SHAD)
		_rect(cell, 20, 16 + by, 24, 4, S_HI)
	elif dir == 0:
		_rect(cell, 16, 15 + by, 4, 14, S_SHAD)
		_rect(cell, 44, 15 + by, 4, 14, S_SHAD)
		_rect(cell, 19, 15 + by, 26, 6, S_MID)
	else:
		var back_x: int = 31 if dir == 2 else 16
		_rect(cell, back_x, 14 + by, 17, 23, S_MID)
		_rect(cell, back_x + 1, 28 + by, 15, 9, S_SHAD)

	match style:
		"messy_short":
			_rect(cell, 18, 6 + by, 7, 5, S_HI)
			_rect(cell, 29, 5 + by, 9, 5, S_SPEC)
			_rect(cell, 40, 7 + by, 7, 5, S_MID)
			if dir == 0:
				_rect(cell, 21, 19 + by, 4, 5, S_MID)
				_rect(cell, 29, 19 + by, 6, 6, S_HI)
				_rect(cell, 39, 19 + by, 4, 5, S_MID)
		"anime_bangs":
			_rect(cell, 14, 12 + by, 5, 22, S_MID)
			_rect(cell, 45, 12 + by, 5, 22, S_MID)
			if dir == 0:
				_rect(cell, 20, 18 + by, 6, 8, S_MID)
				_rect(cell, 28, 17 + by, 8, 9, S_HI)
				_rect(cell, 38, 18 + by, 6, 8, S_MID)
		"medium_flow":
			_rect(cell, 14, 14 + by, 6, 28, S_MID)
			_rect(cell, 44, 14 + by, 6, 28, S_MID)
			if dir == 1:
				_rect(cell, 16, 32 + by, 32, 13, S_SHAD)
			elif dir == 2:
				_rect(cell, 34, 24 + by, 15, 20, S_SHAD)
			elif dir == 3:
				_rect(cell, 15, 24 + by, 15, 20, S_SHAD)
		"high_ponytail":
			if dir == 1:
				_rect(cell, 26, 4 + by, 12, 9, S_SPEC)
				_rect(cell, 24, 13 + by, 16, 33, S_MID)
				_rect(cell, 26, 36 + by, 12, 10, S_SHAD)
			elif dir == 2:
				_rect(cell, 43, 12 + by, 11, 30, S_MID)
				_rect(cell, 45, 34 + by, 9, 10, S_SHAD)
			elif dir == 3:
				_rect(cell, 10, 12 + by, 11, 30, S_MID)
				_rect(cell, 10, 34 + by, 9, 10, S_SHAD)
			else:
				_rect(cell, 26, 3 + by, 12, 7, S_SPEC)
		"curly_short":
			_ellipse(cell, 32.0, 12.0 + float(by), 18.0, 8.5, S_HI)
			_ellipse(cell, 18.0, 17.0 + float(by), 6.0, 6.0, S_MID)
			_ellipse(cell, 46.0, 17.0 + float(by), 6.0, 6.0, S_MID)
			_ellipse(cell, 25.0, 9.0 + float(by), 5.0, 4.0, S_SPEC)
			_ellipse(cell, 39.0, 9.0 + float(by), 5.0, 4.0, S_SPEC)
		"long_straight":
			if dir == 1:
				_rect(cell, 15, 22 + by, 34, 38, S_MID)
				_rect(cell, 17, 48 + by, 30, 12, S_SHAD)
			elif dir == 0:
				_rect(cell, 13, 15 + by, 7, 42, S_MID)
				_rect(cell, 44, 15 + by, 7, 42, S_MID)
				_rect(cell, 13, 47 + by, 7, 10, S_SHAD)
				_rect(cell, 44, 47 + by, 7, 10, S_SHAD)
			elif dir == 2:
				_rect(cell, 34, 18 + by, 15, 40, S_MID)
				_rect(cell, 36, 48 + by, 13, 10, S_SHAD)
			else:
				_rect(cell, 15, 18 + by, 15, 40, S_MID)
				_rect(cell, 15, 48 + by, 13, 10, S_SHAD)

	_add_outline(cell, S_OUT)
	img.blit_rect_mask(cell, cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


# DRAMATICALLY DISTINCT 64x96 TOPS WITH DUAL SHADE + ID-MASK!
func _draw_top_64(s_img: Image, m_img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob(frame)
	var st: int = _stride(frame)
	var sc: Image = _new_img(CELL_W, CELL_H)
	var mc: Image = _new_img(CELL_W, CELL_H)

	var long_sleeve: bool = style in ["hoodie", "bomber", "pajama"]
	var bulky: bool = style in ["hoodie", "bomber"]
	var torso_w: int = 28 if bulky else 24
	var tx: int = 32 - torso_w / 2
	var torso_h: int = 27 if style in ["hoodie", "nex_tee"] else 24
	var sleeve_len: int = 18 if long_sleeve else 9
	var sleeve_w: int = 7 if bulky else 6

	if dir == 0 or dir == 1:
		# Main torso garment (PRIMARY)
		_drect(sc, mc, tx, 41 + by, torso_w, torso_h, S_MID, M_PRIMARY)
		_drect(sc, mc, tx + 2, 41 + by, torso_w - 4, 7, S_HI, M_PRIMARY)
		_drect(sc, mc, tx, 41 + torso_h - 5 + by, torso_w, 5, S_SHAD, M_PRIMARY)

		# Sleeves synced to opposing arm swing!
		var la_dy: int = 3 if st > 0 else (-3 if st < 0 else 0)
		var ra_dy: int = -3 if st > 0 else (3 if st < 0 else 0)
		_drect(sc, mc, tx - sleeve_w + 1, 42 + by + la_dy, sleeve_w, sleeve_len, S_MID, M_PRIMARY)
		_drect(sc, mc, tx + torso_w - 1, 42 + by + ra_dy, sleeve_w, sleeve_len, S_MID, M_PRIMARY)

		match style:
			"pajama":
				# Wide crisp horizontal stripes (SECONDARY white!) + notched sleep collar
				for sy in range(44, 65, 5):
					_drect(sc, mc, tx, sy + by, torso_w, 2, S_SPEC, M_SECONDARY)
				if dir == 0:
					_drect(sc, mc, 28, 41 + by, 8, 5, S_SPEC, M_SECONDARY)
					_drect(sc, mc, 31, 46 + by, 2, 18, S_SHAD, M_SECONDARY)
			"tshirt":
				# Clean crew neck trim + sporty horizontal chest band (SECONDARY)
				_drect(sc, mc, 26, 40 + by, 12, 3, S_SPEC, M_SECONDARY)
				_drect(sc, mc, tx - sleeve_w + 1, 49 + by + la_dy, sleeve_w, 2, S_HI, M_SECONDARY)
				_drect(sc, mc, tx + torso_w - 1, 49 + by + ra_dy, sleeve_w, 2, S_HI, M_SECONDARY)
			"hoodie":
				# Chunky hood collar + ribbed cuffs & hem + white drawstrings + kangaroo pocket!
				_drect(sc, mc, 21, 37 + by, 22, 7, S_HI, M_PRIMARY)
				_drect(sc, mc, tx, 64 + by, torso_w, 4, S_SHAD, M_PRIMARY) # ribbed waistband
				_drect(sc, mc, tx - sleeve_w + 1, 57 + by + la_dy, sleeve_w, 3, S_HI, M_SECONDARY) # cuff
				_drect(sc, mc, tx + torso_w - 1, 57 + by + ra_dy, sleeve_w, 3, S_HI, M_SECONDARY)
				if dir == 0:
					# Kangaroo pouch pocket
					_drect(sc, mc, 22, 55 + by, 20, 9, S_SHAD, M_PRIMARY)
					_drect(sc, mc, 23, 55 + by, 18, 2, S_HI, M_PRIMARY)
					# Prominent white hood drawstrings!
					_drect(sc, mc, 27, 43 + by, 2, 10, S_SPEC, M_SECONDARY)
					_drect(sc, mc, 35, 43 + by, 2, 10, S_SPEC, M_SECONDARY)
				else:
					# Big draped hood on back!
					_drect(sc, mc, 20, 38 + by, 24, 14, S_HI, M_PRIMARY)
					_drect(sc, mc, 22, 48 + by, 20, 4, S_SHAD, M_PRIMARY)
			"bomber":
				# Open varsity bomber jacket: PURE WHITE inner tee (SECONDARY) + varsity contrast sleeves/cuffs!
				_drect(sc, mc, tx - sleeve_w + 1, 42 + by + la_dy, sleeve_w, sleeve_len, S_HI, M_SECONDARY)
				_drect(sc, mc, tx + torso_w - 1, 42 + by + ra_dy, sleeve_w, sleeve_len, S_HI, M_SECONDARY)
				_drect(sc, mc, tx - sleeve_w + 1, 57 + by + la_dy, sleeve_w, 3, S_SHAD, M_PRIMARY)
				_drect(sc, mc, tx + torso_w - 1, 57 + by + ra_dy, sleeve_w, 3, S_SHAD, M_PRIMARY)
				_drect(sc, mc, tx, 62 + by, torso_w, 4, S_SPEC, M_SECONDARY) # striped waist rib
				if dir == 0:
					# Pure white inner t-shirt down center + metallic zipper lines!
					_drect(sc, mc, 27, 41 + by, 10, 23, S_SPEC, M_SECONDARY)
					_drect(sc, mc, 25, 41 + by, 2, 23, S_DEEP, M_FIXED)
					_drect(sc, mc, 37, 41 + by, 2, 23, S_DEEP, M_FIXED)
			"urban_polo":
				# Sharp folded white polo collar + 2-button placket + cuff stripes
				_drect(sc, mc, 23, 39 + by, 18, 5, S_SPEC, M_SECONDARY)
				if dir == 0:
					_drect(sc, mc, 29, 43 + by, 6, 9, S_SPEC, M_SECONDARY)
					_drect(sc, mc, 31, 45 + by, 2, 2, S_DEEP, M_FIXED)
					_drect(sc, mc, 31, 49 + by, 2, 2, S_DEEP, M_FIXED)
				_drect(sc, mc, tx - sleeve_w + 1, 49 + by + la_dy, sleeve_w, 2, S_SPEC, M_SECONDARY)
				_drect(sc, mc, tx + torso_w - 1, 49 + by + ra_dy, sleeve_w, 2, S_SPEC, M_SECONDARY)
			"nex_tee":
				# Oversized streetwear drop-shoulder tee with glowing CYAN NEX diamond crest!
				_drect(sc, mc, 25, 40 + by, 14, 3, S_SPEC, M_ACCENT)
				if dir == 0:
					# Bold cyan NEX diamond emblem on chest
					for dy in range(-5, 6):
						for dx in range(-5, 6):
							if abs(dx) + abs(dy) <= 5:
								var cc: Color = S_SPEC if abs(dx) + abs(dy) <= 2 else S_HI
								_px(sc, 32 + dx, 52 + dy + by, cc)
								_px(mc, 32 + dx, 52 + dy + by, M_ACCENT)
				else:
					# Large glowing back diamond graphic!
					for dy in range(-6, 7):
						for dx in range(-6, 7):
							if abs(dx) + abs(dy) <= 6 and abs(dx) + abs(dy) >= 3:
								_px(sc, 32 + dx, 53 + dy + by, S_SPEC)
								_px(mc, 32 + dx, 53 + dy + by, M_ACCENT)
	else:
		# Side profile (left=2, right=3)
		var sw_side: int = 22 if bulky else 18
		var sx_side: int = 32 - sw_side / 2
		_drect(sc, mc, sx_side, 41 + by, sw_side, torso_h, S_MID, M_PRIMARY)
		_drect(sc, mc, sx_side + 2, 41 + by, sw_side - 4, 7, S_HI, M_PRIMARY)
		_drect(sc, mc, sx_side, 41 + torso_h - 5 + by, sw_side, 5, S_SHAD, M_PRIMARY)
		var arm_x: int = 28 - st
		var sl_mask: Color = M_SECONDARY if style == "bomber" else M_PRIMARY
		_drect(sc, mc, arm_x, 42 + by, 8, sleeve_len, S_HI, sl_mask)
		if style == "hoodie":
			var hx: int = 38 if dir == 2 else 16
			_drect(sc, mc, hx, 37 + by, 10, 12, S_HI, M_PRIMARY)
			_drect(sc, mc, arm_x, 57 + by, 8, 3, S_SPEC, M_SECONDARY)
		elif style == "pajama":
			for sy in range(44, 64, 5):
				_drect(sc, mc, sx_side, sy + by, sw_side, 2, S_SPEC, M_SECONDARY)
		elif style == "bomber":
			_drect(sc, mc, sx_side, 62 + by, sw_side, 4, S_SPEC, M_SECONDARY)
		elif style == "urban_polo":
			_drect(sc, mc, 24, 39 + by, 16, 4, S_SPEC, M_SECONDARY)
		elif style == "nex_tee":
			_drect(sc, mc, arm_x, 48 + by, 8, 2, S_SPEC, M_ACCENT)

	_add_outline(sc, S_OUT, mc)
	s_img.blit_rect_mask(sc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))
	m_img.blit_rect_mask(mc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


# DRAMATICALLY DISTINCT 64x96 BOTTOMS WITH DUAL SHADE + ID-MASK!
func _draw_bottom_64(s_img: Image, m_img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var by: int = _bob(frame)
	var st: int = _stride(frame)
	var sc: Image = _new_img(CELL_W, CELL_H)
	var mc: Image = _new_img(CELL_W, CELL_H)

	var leg_len: int = 10 if style == "shorts" else 19
	var leg_w: int = 9 if style == "cargo" else (8 if style in ["jeans", "pajama", "shorts"] else 7)

	if dir == 0 or dir == 1:
		# Waistband
		_drect(sc, mc, 21, 64 + by, 22, 6, S_HI, M_PRIMARY)
		var ll_y: int = 68 + (0 if st >= 0 else -3)
		var rl_y: int = 68 + (0 if st <= 0 else -3)
		var lx: int = 22 if leg_w <= 8 else 21
		var rx: int = 34 if leg_w <= 8 else 34
		_drect(sc, mc, lx, ll_y, leg_w, leg_len, S_MID, M_PRIMARY)
		_drect(sc, mc, rx, rl_y, leg_w, leg_len, S_MID, M_PRIMARY)
		_drect(sc, mc, lx + 1, ll_y + 1, leg_w - 3, leg_len - 4, S_HI, M_PRIMARY)
		_drect(sc, mc, rx + 1, rl_y + 1, leg_w - 3, leg_len - 4, S_HI, M_PRIMARY)

		match style:
			"jeans":
				# Dark belt + bright brass buckle + turned-up denim cuffs!
				_drect(sc, mc, 21, 64 + by, 22, 3, Color(0.22, 0.16, 0.14, 1.0), M_FIXED)
				if dir == 0:
					_drect(sc, mc, 30, 64 + by, 4, 3, Color(0.92, 0.80, 0.36, 1.0), M_FIXED)
				_drect(sc, mc, lx, ll_y + leg_len - 3, leg_w, 3, S_SPEC, M_SECONDARY)
				_drect(sc, mc, rx, rl_y + leg_len - 3, leg_w, 3, S_SPEC, M_SECONDARY)
			"joggers":
				# White drawstring + bold white athletic side stripes + snug ankle cuffs!
				if dir == 0:
					_drect(sc, mc, 29, 66 + by, 2, 5, S_SPEC, M_SECONDARY)
					_drect(sc, mc, 33, 66 + by, 2, 5, S_SPEC, M_SECONDARY)
				_drect(sc, mc, lx, ll_y, 2, leg_len - 2, S_SPEC, M_SECONDARY)
				_drect(sc, mc, rx + leg_w - 2, rl_y, 2, leg_len - 2, S_SPEC, M_SECONDARY)
				_drect(sc, mc, lx + 1, ll_y + leg_len - 3, leg_w - 2, 3, S_SHAD, M_PRIMARY)
				_drect(sc, mc, rx + 1, rl_y + leg_len - 3, leg_w - 2, 3, S_SHAD, M_PRIMARY)
			"cargo":
				# Prominent 3D protruding cargo thigh pockets with flaps on outer sides!
				_drect(sc, mc, lx - 3, ll_y + 4, 5, 8, S_SHAD, M_PRIMARY)
				_drect(sc, mc, lx - 3, ll_y + 4, 5, 2, S_SPEC, M_PRIMARY)
				_drect(sc, mc, rx + leg_w - 2, rl_y + 4, 5, 8, S_SHAD, M_PRIMARY)
				_drect(sc, mc, rx + leg_w - 2, rl_y + 4, 5, 2, S_SPEC, M_PRIMARY)
			"shorts":
				# Athletic white hem trim clearly above the knees (exposing bare skin calves below!)
				_drect(sc, mc, lx, ll_y + leg_len - 2, leg_w, 2, S_SPEC, M_SECONDARY)
				_drect(sc, mc, rx, rl_y + leg_len - 2, leg_w, 2, S_SPEC, M_SECONDARY)
			"pajama":
				for sy in [5, 11]:
					_drect(sc, mc, lx, ll_y + sy, leg_w, 2, S_SPEC, M_SECONDARY)
					_drect(sc, mc, rx, rl_y + sy, leg_w, 2, S_SPEC, M_SECONDARY)
	else:
		# Side profile
		_drect(sc, mc, 23, 64 + by, 18, 6, S_HI, M_PRIMARY)
		var sw_leg: int = 11 if style == "cargo" else 10
		# Back leg
		_drect(sc, mc, 27 - st, 68, sw_leg, leg_len, S_SHAD, M_PRIMARY)
		# Front leg
		_drect(sc, mc, 27 + st, 68, sw_leg, leg_len, S_MID, M_PRIMARY)
		_drect(sc, mc, 29 + st, 69, 4, leg_len - 3, S_HI, M_PRIMARY)
		match style:
			"joggers":
				_drect(sc, mc, 31 + st, 68, 2, leg_len - 2, S_SPEC, M_SECONDARY)
			"cargo":
				_drect(sc, mc, 29 + st, 72, 6, 7, S_HI, M_PRIMARY)
				_drect(sc, mc, 29 + st, 72, 6, 2, S_SPEC, M_PRIMARY)
			"jeans":
				_drect(sc, mc, 23, 64 + by, 18, 3, Color(0.22, 0.16, 0.14, 1.0), M_FIXED)
				_drect(sc, mc, 27 + st, 68 + leg_len - 3, sw_leg, 3, S_SPEC, M_SECONDARY)
			"shorts":
				_drect(sc, mc, 27 + st, 68 + leg_len - 2, sw_leg, 2, S_SPEC, M_SECONDARY)
			"pajama":
				_drect(sc, mc, 27 + st, 74, sw_leg, 2, S_SPEC, M_SECONDARY)

	_add_outline(sc, S_OUT, mc)
	s_img.blit_rect_mask(sc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))
	m_img.blit_rect_mask(mc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


# HIGH-RES 64x96 SHOES & NIKE DUNK LOW WITH 100% EXACT ID-MASK ZONES!
func _draw_shoes_64(s_img: Image, m_img: Image, ox: int, oy: int, dir: int, frame: int, style: String) -> void:
	var st: int = _stride(frame)
	var sc: Image = _new_img(CELL_W, CELL_H)
	var mc: Image = _new_img(CELL_W, CELL_H)

	if dir == 0 or dir == 1:
		var ll_y: int = 83 + (0 if st >= 0 else -3)
		var rl_y: int = 83 + (0 if st <= 0 else -3)
		for lx in [21, 34]:
			var ly: int = ll_y if lx == 21 else rl_y
			if style == "socks":
				_drect(sc, mc, lx + 1, ly - 1, 7, 7, S_HI, M_PRIMARY)
				_drect(sc, mc, lx + 1, ly + 4, 7, 2, S_SHAD, M_PRIMARY)
			elif style == "nike_dunk":
				# Crisp 3/4 Nike Dunk Low front/back: clear Base toe box, Overlay mudguard, Accent laces, Sole!
				_drect(sc, mc, lx, ly + 5, 9, 3, S_MID, M_SOLE)         # outsole
				_drect(sc, mc, lx, ly + 3, 9, 2, S_SPEC, M_PRIMARY)     # white midsole
				_drect(sc, mc, lx + 1, ly, 7, 4, S_HI, M_PRIMARY)       # base leather toebox/tongue
				_drect(sc, mc, lx, ly + 1, 2, 3, S_MID, M_SECONDARY)    # left mudguard wrap
				_drect(sc, mc, lx + 7, ly + 1, 2, 3, S_MID, M_SECONDARY)# right mudguard wrap
				_drect(sc, mc, lx + 1, ly - 1, 7, 2, S_HI, M_SECONDARY) # collar overlay
				if dir == 0:
					_drect(sc, mc, lx + 2, ly + 1, 5, 2, S_SPEC, M_ACCENT) # crisp laces/swoosh accent
			elif style == "canvas_high":
				_drect(sc, mc, lx, ly + 5, 9, 3, S_SPEC, M_SECONDARY)   # white rubber sole
				_drect(sc, mc, lx + 1, ly - 3, 7, 8, S_MID, M_PRIMARY)  # high-top canvas shaft
				if dir == 0:
					_drect(sc, mc, lx + 2, ly + 3, 5, 2, S_SPEC, M_SECONDARY) # rubber toe cap
			elif style == "urban_runner":
				_drect(sc, mc, lx, ly + 4, 9, 4, S_SPEC, M_SECONDARY)   # chunky sporty midsole
				_drect(sc, mc, lx, ly, 9, 4, S_HI, M_PRIMARY)           # breathable mesh upper
				_drect(sc, mc, lx + 2, ly + 1, 5, 1, S_SPEC, M_ACCENT)  # runner accent
			else: # retro_skate
				_drect(sc, mc, lx, ly + 5, 9, 3, S_SPEC, M_SECONDARY)
				_drect(sc, mc, lx, ly, 9, 5, S_MID, M_PRIMARY)
				_drect(sc, mc, lx + 2, ly + 2, 5, 1, S_SPEC, M_ACCENT)
	else:
		# Side profile (left=2, right=3): UNMISTAKABLE Nike Dunk Low & shoe silhouettes!
		var fdir: int = -1 if dir == 2 else 1
		for leg_idx in range(2):
			var lx: int = (26 - st) if leg_idx == 0 else (26 + st)
			var ly: int = 83
			var toe_x: int = lx - 4 if fdir < 0 else lx
			var shoe_w: int = 14
			if style == "socks":
				_drect(sc, mc, toe_x + 1, ly, 11, 7, S_HI, M_PRIMARY)
			elif style == "nike_dunk":
				_drect(sc, mc, toe_x, ly + 6, shoe_w, 2, S_MID, M_SOLE)         # rubber outsole
				_drect(sc, mc, toe_x, ly + 4, shoe_w, 2, S_SPEC, M_PRIMARY)     # midsole
				_drect(sc, mc, toe_x + 1, ly, shoe_w - 2, 5, S_HI, M_PRIMARY)   # base leather quarter
				var mud_x: int = toe_x if fdir < 0 else toe_x + shoe_w - 4
				var heel_x: int = toe_x + shoe_w - 4 if fdir < 0 else toe_x
				_drect(sc, mc, mud_x, ly + 2, 4, 3, S_MID, M_SECONDARY)         # toe mudguard
				_drect(sc, mc, heel_x, ly - 1, 4, 6, S_MID, M_SECONDARY)        # heel counter & collar
				# Crisp horizontal/curved side NIKE SWOOSH!
				_drect(sc, mc, toe_x + 4, ly + 2, 6, 2, S_SPEC, M_ACCENT)
				_px(sc, toe_x + (9 if fdir < 0 else 3), ly + 1, S_SPEC)
				_px(mc, toe_x + (9 if fdir < 0 else 3), ly + 1, M_ACCENT)
			elif style == "canvas_high":
				_drect(sc, mc, toe_x, ly + 5, shoe_w, 3, S_SPEC, M_SECONDARY)
				_drect(sc, mc, toe_x + 1, ly - 3, shoe_w - 2, 8, S_MID, M_PRIMARY)
				var cap_x: int = toe_x if fdir < 0 else toe_x + shoe_w - 4
				_drect(sc, mc, cap_x, ly + 2, 4, 3, S_SPEC, M_SECONDARY)
			elif style == "urban_runner":
				_drect(sc, mc, toe_x, ly + 4, shoe_w, 4, S_SPEC, M_SECONDARY)
				_drect(sc, mc, toe_x + 1, ly, shoe_w - 2, 4, S_HI, M_PRIMARY)
				_drect(sc, mc, toe_x + 4, ly + 1, 6, 2, S_SPEC, M_ACCENT)
			else: # retro_skate
				_drect(sc, mc, toe_x, ly + 5, shoe_w, 3, S_SPEC, M_SECONDARY)
				_drect(sc, mc, toe_x + 1, ly, shoe_w - 2, 5, S_MID, M_PRIMARY)
				_drect(sc, mc, toe_x + 3, ly + 2, 8, 2, S_SPEC, M_ACCENT)

	_add_outline(sc, S_OUT, mc)
	s_img.blit_rect_mask(sc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))
	m_img.blit_rect_mask(mc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


func _draw_backpack_64(s_img: Image, m_img: Image, ox: int, oy: int, dir: int, frame: int) -> void:
	var by: int = _bob(frame)
	var sc: Image = _new_img(CELL_W, CELL_H)
	var mc: Image = _new_img(CELL_W, CELL_H)

	if dir == 0:
		# Front view: crisp shoulder straps over chest
		_drect(sc, mc, 21, 41 + by, 4, 18, S_SHAD, M_PRIMARY)
		_drect(sc, mc, 39, 41 + by, 4, 18, S_SHAD, M_PRIMARY)
		_drect(sc, mc, 21, 51 + by, 4, 3, S_SPEC, M_SECONDARY) # buckle clips
		_drect(sc, mc, 39, 51 + by, 4, 3, S_SPEC, M_SECONDARY)
	elif dir == 1:
		# Back view: full sculpted 3D school backpack!
		_drect(sc, mc, 20, 41 + by, 24, 25, S_MID, M_PRIMARY)
		_drect(sc, mc, 22, 39 + by, 20, 5, S_HI, M_PRIMARY)
		_drect(sc, mc, 23, 52 + by, 18, 12, S_SHAD, M_PRIMARY) # lower pocket
		_drect(sc, mc, 23, 51 + by, 18, 2, S_SPEC, M_SECONDARY) # zipper
		_drect(sc, mc, 30, 53 + by, 4, 4, Color(0.98, 0.80, 0.28, 1.0), M_FIXED) # golden charm
	elif dir == 2:
		_drect(sc, mc, 40, 42 + by, 10, 23, S_MID, M_PRIMARY)
		_drect(sc, mc, 41, 40 + by, 7, 4, S_HI, M_PRIMARY)
		_drect(sc, mc, 43, 52 + by, 7, 11, S_SHAD, M_PRIMARY)
		_drect(sc, mc, 43, 51 + by, 7, 2, S_SPEC, M_SECONDARY)
	else:
		_drect(sc, mc, 14, 42 + by, 10, 23, S_MID, M_PRIMARY)
		_drect(sc, mc, 16, 40 + by, 7, 4, S_HI, M_PRIMARY)
		_drect(sc, mc, 14, 52 + by, 7, 11, S_SHAD, M_PRIMARY)
		_drect(sc, mc, 14, 51 + by, 7, 2, S_SPEC, M_SECONDARY)

	_add_outline(sc, S_OUT, mc)
	s_img.blit_rect_mask(sc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))
	m_img.blit_rect_mask(mc, sc, Rect2i(0, 0, CELL_W, CELL_H), Vector2i(ox, oy))


# ==============================================================================
# 6. EXTRACT 1080p ENVIRONMENT OVERLAYS, ORONA APERTURE & ENTRYWAY FRONT DOOR
# ==============================================================================
func _extract_1080p_environment_overlays() -> void:
	# 1. ORONA Elevator (2880x1080): extract opaque doors & punch transparent aperture in corridor bg!
	var corr: Image = Image.load_from_file("res://assets/environments/building_corridor_bg.png")
	if corr != null and corr.get_width() == 2880:
		# Exact inner elevator opening: x=1310..1570 (w=260), y=432..862 (h=430)
		var door_l: Image = corr.get_region(Rect2i(1310, 432, 131, 430))
		var door_r: Image = corr.get_region(Rect2i(1439, 432, 131, 430))
		_save(door_l, "res://assets/sprites/props/elevator_door_left.png")
		_save(door_r, "res://assets/sprites/props/elevator_door_right.png")

		# Punch exact alpha=0 window inside the ORONA frame so frame sits strictly IN FRONT of doors & clipped player!
		for y in range(432, 862):
			for x in range(1310, 1570):
				corr.set_pixel(x, y, Color(0, 0, 0, 0))
		_save(corr, "res://assets/environments/building_corridor_bg.png")

	# 2. Entryway Front Door (1920x1440): extract right-wall trapezoidal door leaf & paint bright 5F corridor cavity!
	var entry: Image = Image.load_from_file("res://assets/environments/entryway_bg.png")
	if entry != null and entry.get_width() == 1920:
		# Exact inner quad of armored front door (clockwise):
		var qa: Vector2 = Vector2(1498.0, 636.0) # upper-left (hinge top)
		var qb: Vector2 = Vector2(1744.0, 326.0) # upper-right (latch top)
		var qc: Vector2 = Vector2(1844.0, 646.0) # lower-right (latch bottom)
		var qd: Vector2 = Vector2(1546.0, 902.0) # lower-left (hinge bottom)

		# Extract door into bounding box (1494..1850, 322..908 -> 356x586)
		var bx: int = 1494
		var by_off: int = 322
		var bw: int = 356
		var bh: int = 586
		var door_img: Image = _new_img(bw, bh)
		for y in range(by_off, by_off + bh):
			for x in range(bx, bx + bw):
				if _point_in_quad(Vector2(float(x), float(y)), qa, qb, qc, qd):
					door_img.set_pixel(x - bx, y - by_off, entry.get_pixel(x, y))
					# Paint gleaming cool-white 5F corridor cavity into entryway_bg behind the door!
					var t_vert: float = clampf((float(y) - 326.0) / 576.0, 0.0, 1.0)
					var t_horz: float = clampf((float(x) - 1498.0) / 346.0, 0.0, 1.0)
					var cav_col: Color
					if t_vert > 0.72:
						# Light speckled terrazzo hallway floor!
						var speck: float = 0.04 if ((x + y * 3) % 19 == 0) else 0.0
						cav_col = Color(0.84 - speck, 0.85 - speck, 0.88 - speck, 1.0)
					else:
						# Gleaming white LED corridor wall with warm ceiling glow!
						cav_col = Color(0.95, 0.96, 0.98, 1.0).lerp(Color(0.86, 0.89, 0.94, 1.0), t_vert)
					# Crisp interior jamb shadow along edges
					if t_horz < 0.08 or t_vert < 0.06:
						cav_col = cav_col.darkened(0.28)
					entry.set_pixel(x, y, cav_col)
		_save(door_img, "res://assets/sprites/props/entryway_front_door.png")
		_save(entry, "res://assets/environments/entryway_bg.png")

	# 3. Bedroom Y-Sort Foreground Bed (1920x1440)
	var bed_bg: Image = Image.load_from_file("res://assets/environments/bedroom_bg.png")
	if bed_bg != null and bed_bg.get_width() == 1920:
		var bed_fg: Image = _new_img(1920, 1440)
		for y in range(1030, 1440):
			for x in range(350, 1650):
				var c: Color = bed_bg.get_pixel(x, y)
				var is_floor: bool = (y < 1072 and absf(c.r - c.g) < 0.08 and c.b < c.r and c.r > 0.36 and c.r < 0.68)
				if not is_floor:
					bed_fg.set_pixel(x, y, c)
		_save(bed_fg, "res://assets/environments/bedroom_fg_bed.png")

	# 4. Exterior Y-Sort Foreground Booth Roof & Street Trees (2400x1800)
	var ext_bg: Image = Image.load_from_file("res://assets/environments/building_exterior_bg.png")
	if ext_bg != null and ext_bg.get_width() == 2400:
		var booth_fg: Image = ext_bg.get_region(Rect2i(954, 1146, 174, 126))
		_save(booth_fg, "res://assets/environments/building_exterior_fg_booth.png")

		var trees_fg: Image = _new_img(2400, 250)
		for y in range(1360, 1610):
			for x in range(2400):
				var c: Color = ext_bg.get_pixel(x, y)
				if (c.g > c.r * 1.08 and c.g > c.b * 1.15) or (c.g > 0.24 and c.g > c.b * 1.25 and c.r < 0.52):
					trees_fg.set_pixel(x, y - 1360, c)
		_save(trees_fg, "res://assets/environments/building_exterior_fg_trees.png")
