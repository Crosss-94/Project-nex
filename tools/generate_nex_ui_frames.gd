extends SceneTree

## Generates crisp pixel-art 9-patch UI frames matching ObjectiveCard & IslaA1Minimap
## (slate-navy fill, double metallic bevel, riveted copper/bronze corners, ZERO rounded corners)
## and saves the unified res://src/ui/nex_ui_theme.tres Theme resource.
## Run: HOME=/tmp godot --headless --path . --script res://tools/generate_nex_ui_frames.gd

const OUT_DIR: String = "res://assets/sprites/ui/"
const THEME_PATH: String = "res://src/ui/nex_ui_theme.tres"

# Canonical NEX Slate-Bronze-Cyan Pixel-Art UI Palette
const C_OUTLINE: Color = Color(0.035, 0.047, 0.071, 1.0)       # #090c12
const C_STEEL_OUT: Color = Color(0.180, 0.251, 0.329, 1.0)     # #2e4054
const C_STEEL_IN: Color = Color(0.106, 0.153, 0.212, 1.0)      # #1b2736
const C_CYAN_LINE: Color = Color(0.282, 0.565, 0.690, 0.62)    # subtle steel-cyan rim
const C_FILL_TOP: Color = Color(0.106, 0.153, 0.212, 0.96)     # #1b2736
const C_FILL_BOT: Color = Color(0.075, 0.110, 0.157, 0.96)     # #131c28

const C_CU_DARK: Color = Color(0.420, 0.243, 0.102, 1.0)       # #6b3e1a
const C_CU_MID: Color = Color(0.761, 0.506, 0.239, 1.0)        # #c2813d
const C_CU_HI: Color = Color(0.957, 0.776, 0.431, 1.0)         # #f4c66e
const C_CU_RIVET: Color = Color(0.255, 0.145, 0.063, 1.0)

const C_BTN_TOP: Color = Color(0.125, 0.180, 0.247, 0.96)
const C_BTN_BOT: Color = Color(0.086, 0.125, 0.180, 0.96)
const C_BTN_HOV_TOP: Color = Color(0.145, 0.243, 0.341, 0.98)
const C_BTN_HOV_BOT: Color = Color(0.094, 0.165, 0.243, 0.98)
const C_BTN_HOV_EDGE: Color = Color(0.329, 0.878, 0.988, 1.0)
const C_BTN_PRS_TOP: Color = Color(0.063, 0.145, 0.216, 0.98)
const C_BTN_PRS_BOT: Color = Color(0.094, 0.204, 0.286, 0.98)
const C_BTN_DIS_BG: Color = Color(0.086, 0.102, 0.133, 0.86)
const C_BTN_DIS_EDGE: Color = Color(0.212, 0.235, 0.282, 0.85)


func _init() -> void:
	print("[NexUI] Generating crisp pixel-art 9-patch UI textures & nex_ui_theme.tres...")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var img_full: Image = _build_panel_frame(96, 96, false)
	_save_png(img_full, OUT_DIR + "nex_panel_frame.png")

	var img_compact: Image = _build_panel_frame(48, 48, true)
	_save_png(img_compact, OUT_DIR + "nex_panel_compact.png")

	var img_btn_n: Image = _build_button_frame(48, 48, "normal")
	_save_png(img_btn_n, OUT_DIR + "nex_button_normal.png")

	var img_btn_h: Image = _build_button_frame(48, 48, "hover")
	_save_png(img_btn_h, OUT_DIR + "nex_button_hover.png")

	var img_btn_p: Image = _build_button_frame(48, 48, "pressed")
	_save_png(img_btn_p, OUT_DIR + "nex_button_pressed.png")

	var img_btn_d: Image = _build_button_frame(48, 48, "disabled")
	_save_png(img_btn_d, OUT_DIR + "nex_button_disabled.png")

	_build_and_save_theme()
	print("[NexUI] Done!")
	quit(0)


func _save_png(img: Image, res_path: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_p)
	if err != OK:
		push_error("[NexUI] Failed saving %s (err %d)" % [res_path, int(err)])
	else:
		print("  -> Saved %s (%dx%d)" % [res_path, img.get_width(), img.get_height()])


func _set_px_block(img: Image, bx: int, by: int, c: Color, step: int = 2) -> void:
	for dy in range(step):
		for dx in range(step):
			var px: int = bx + dx
			var py: int = by + dy
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, c)


func _fill_rect_step(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y in range(y0, y0 + h):
		if y < 0 or y >= img.get_height():
			continue
		for x in range(x0, x0 + w):
			if x < 0 or x >= img.get_width():
				continue
			img.set_pixel(x, y, c)


func _build_panel_frame(w: int, h: int, compact: bool) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# 2px logical pixel art grid for crisp 1080p scaling
	var p: int = 2

	# 1. Outer dark obsidian outline (straight edges, ZERO rounded corners)
	_fill_rect_step(img, 0, 0, w, h, C_OUTLINE)

	# 2. Outer metallic steel bevel frame
	_fill_rect_step(img, p, p, w - p * 2, h - p * 2, C_STEEL_OUT)
	# Subtle brighter top & left edge on steel bevel
	_fill_rect_step(img, p, p, w - p * 2, p, C_STEEL_OUT.lightened(0.18))
	_fill_rect_step(img, p, p, p, h - p * 2, C_STEEL_OUT.lightened(0.10))
	_fill_rect_step(img, p, h - p * 2, w - p * 2, p, C_STEEL_OUT.darkened(0.25))

	# 3. Inner dark channel
	_fill_rect_step(img, p * 2, p * 2, w - p * 4, h - p * 4, C_OUTLINE)

	# 4. Inner subtle steel-cyan recessed trim
	var trim_col: Color = Color(0.21, 0.34, 0.44, 1.0) if compact else Color(0.24, 0.40, 0.52, 1.0)
	_fill_rect_step(img, p * 3, p * 3, w - p * 6, h - p * 6, trim_col)

	# 5. Vertical slate-blue subtle pixel-stepped body gradient
	var bx0: int = p * 4 if not compact else p * 3 + 1
	var by0: int = p * 4 if not compact else p * 3 + 1
	var bw: int = w - bx0 * 2
	var bh: int = h - by0 * 2
	for y in range(by0, by0 + bh):
		var t: float = float(y - by0) / maxf(float(bh - 1), 1.0)
		var q_t: float = floorf(t * 6.0) / 6.0
		var row_c: Color = C_FILL_TOP.lerp(C_FILL_BOT, q_t)
		for x in range(bx0, bx0 + bw):
			# Very faint top inner sheen
			if y < by0 + p:
				img.set_pixel(x, y, row_c.lightened(0.08))
			else:
				img.set_pixel(x, y, row_c)

	# 6. Copper / Bronze pixel-art riveted L-brackets on all 4 corners
	var arm: int = 10 if compact else 20
	var thick: int = 4 if compact else 6
	_draw_copper_corner(img, 0, 0, 1, 1, arm, thick, compact)
	_draw_copper_corner(img, w - 1, 0, -1, 1, arm, thick, compact)
	_draw_copper_corner(img, 0, h - 1, 1, -1, arm, thick, compact)
	_draw_copper_corner(img, w - 1, h - 1, -1, -1, arm, thick, compact)

	return img


func _draw_copper_corner(img: Image, ox: int, oy: int, dx: int, dy: int, arm: int, thick: int, compact: bool) -> void:
	# Outer obsidian outline behind bracket
	for i in range(arm + 2):
		for j in range(thick + 2):
			_plot_dir(img, ox, oy, dx, dy, i, j, C_OUTLINE)
			_plot_dir(img, ox, oy, dx, dy, j, i, C_OUTLINE)
	# Mid bronze body
	for i in range(2, arm):
		for j in range(2, thick):
			_plot_dir(img, ox, oy, dx, dy, i, j, C_CU_MID)
			_plot_dir(img, ox, oy, dx, dy, j, i, C_CU_MID)
	# Inner dark shadow strip along inside edge of bracket
	for i in range(2, arm):
		_plot_dir(img, ox, oy, dx, dy, i, thick - 1, C_CU_DARK)
		_plot_dir(img, ox, oy, dx, dy, thick - 1, i, C_CU_DARK)
	# Bright gold corner cap
	var cap: int = 4 if compact else 6
	for i in range(2, cap):
		for j in range(2, cap):
			_plot_dir(img, ox, oy, dx, dy, i, j, C_CU_HI)
	# Crisp metallic rivet stud
	if not compact:
		for i in range(10, 12):
			for j in range(3, 5):
				_plot_dir(img, ox, oy, dx, dy, i, j, C_CU_RIVET)
				_plot_dir(img, ox, oy, dx, dy, j, i, C_CU_RIVET)
		_plot_dir(img, ox, oy, dx, dy, 14, 3, C_CU_HI)
		_plot_dir(img, ox, oy, dx, dy, 3, 14, C_CU_HI)


func _plot_dir(img: Image, ox: int, oy: int, dx: int, dy: int, u: int, v: int, c: Color) -> void:
	var px: int = ox + dx * u
	var py: int = oy + dy * v
	if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
		img.set_pixel(px, py, c)


func _build_button_frame(w: int, h: int, state: String) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var p: int = 2

	_fill_rect_step(img, 0, 0, w, h, C_OUTLINE)

	var edge_c: Color = C_STEEL_OUT
	var top_c: Color = C_BTN_TOP
	var bot_c: Color = C_BTN_BOT
	var corner_c: Color = C_CU_MID
	match state:
		"hover":
			edge_c = C_BTN_HOV_EDGE
			top_c = C_BTN_HOV_TOP
			bot_c = C_BTN_HOV_BOT
			corner_c = C_CU_HI
		"pressed":
			edge_c = Color(0.24, 0.72, 0.88, 1.0)
			top_c = C_BTN_PRS_TOP
			bot_c = C_BTN_PRS_BOT
			corner_c = C_CU_MID
		"disabled":
			edge_c = C_BTN_DIS_EDGE
			top_c = C_BTN_DIS_BG
			bot_c = C_BTN_DIS_BG.darkened(0.08)
			corner_c = Color(0.28, 0.30, 0.35, 0.9)

	_fill_rect_step(img, p, p, w - p * 2, h - p * 2, edge_c)
	_fill_rect_step(img, p * 2, p * 2, w - p * 4, h - p * 4, C_OUTLINE)

	var bx0: int = p * 3
	var by0: int = p * 3
	var bw: int = w - bx0 * 2
	var bh: int = h - by0 * 2
	for y in range(by0, by0 + bh):
		var t: float = floorf((float(y - by0) / maxf(float(bh - 1), 1.0)) * 4.0) / 4.0
		var rc: Color = top_c.lerp(bot_c, t)
		for x in range(bx0, bx0 + bw):
			if y < by0 + p and state != "pressed":
				img.set_pixel(x, y, rc.lightened(0.10))
			else:
				img.set_pixel(x, y, rc)

	# 4 small copper/gold corner ticks (straight pixel edges)
	for cx in [p, w - p * 3]:
		for cy in [p, h - p * 3]:
			_fill_rect_step(img, cx, cy, p * 2, p * 2, corner_c)

	return img


func _make_stylebox_tex(tex_path: String, tm: float, cm_h: float, cm_v: float) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex == null:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(tex_path))
		if img != null:
			tex = ImageTexture.create_from_image(img)
	sb.texture = tex
	sb.texture_margin_left = tm
	sb.texture_margin_top = tm
	sb.texture_margin_right = tm
	sb.texture_margin_bottom = tm
	sb.content_margin_left = cm_h
	sb.content_margin_right = cm_h
	sb.content_margin_top = cm_v
	sb.content_margin_bottom = cm_v
	return sb


func _build_and_save_theme() -> void:
	var theme: Theme = Theme.new()

	# PanelContainer & Panel
	var sb_panel: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_panel_frame.png", 22.0, 22.0, 18.0)
	theme.set_stylebox("panel", "PanelContainer", sb_panel)
	theme.set_stylebox("panel", "Panel", sb_panel)

	# Buttons (normal, hover, focus, pressed, disabled)
	var sb_bn: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_button_normal.png", 10.0, 18.0, 10.0)
	var sb_bh: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_button_hover.png", 10.0, 18.0, 10.0)
	var sb_bp: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_button_pressed.png", 10.0, 18.0, 10.0)
	var sb_bd: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_button_disabled.png", 10.0, 18.0, 10.0)
	theme.set_stylebox("normal", "Button", sb_bn)
	theme.set_stylebox("hover", "Button", sb_bh)
	theme.set_stylebox("focus", "Button", sb_bh)
	theme.set_stylebox("pressed", "Button", sb_bp)
	theme.set_stylebox("disabled", "Button", sb_bd)

	theme.set_color("font_color", "Button", Color(0.945, 0.961, 0.980, 1.0))
	theme.set_color("font_hover_color", "Button", Color(0.976, 0.855, 0.451, 1.0))
	theme.set_color("font_focus_color", "Button", Color(0.976, 0.855, 0.451, 1.0))
	theme.set_color("font_pressed_color", "Button", Color(0.392, 0.922, 1.0, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.459, 0.510, 0.588, 0.85))
	theme.set_color("font_outline_color", "Button", Color(0.047, 0.067, 0.098, 1.0))
	theme.set_constant("outline_size", "Button", 3)

	# Labels
	theme.set_color("font_color", "Label", Color(0.945, 0.961, 0.980, 1.0))
	theme.set_color("font_outline_color", "Label", Color(0.047, 0.067, 0.098, 0.95))
	theme.set_color("font_shadow_color", "Label", Color(0.027, 0.043, 0.067, 0.80))
	theme.set_constant("outline_size", "Label", 3)
	theme.set_constant("shadow_offset_y", "Label", 2)

	# RichTextLabel
	theme.set_color("default_color", "RichTextLabel", Color(0.945, 0.961, 0.980, 1.0))
	theme.set_color("font_outline_color", "RichTextLabel", Color(0.047, 0.067, 0.098, 0.95))
	theme.set_constant("outline_size", "RichTextLabel", 2)

	# HSlider (straight pixel-art track & bronze/cyan fill — ZERO rounded corners)
	var sl_bg: StyleBoxFlat = StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.055, 0.078, 0.118, 0.96)
	sl_bg.border_color = Color(0.243, 0.341, 0.439, 0.95)
	sl_bg.set_border_width_all(2)
	sl_bg.set_corner_radius_all(0)
	sl_bg.content_margin_top = 5.0
	sl_bg.content_margin_bottom = 5.0
	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = Color(0.290, 0.839, 0.969, 0.95)
	sl_fill.border_color = Color(0.761, 0.506, 0.239, 0.95)
	sl_fill.set_border_width_all(1)
	sl_fill.set_corner_radius_all(0)
	theme.set_stylebox("slider", "HSlider", sl_bg)
	theme.set_stylebox("grabber_area", "HSlider", sl_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", sl_fill)

	# TooltipPanel (straight pixel-art slate-bronze)
	var sb_tip: StyleBoxTexture = _make_stylebox_tex(OUT_DIR + "nex_panel_compact.png", 12.0, 12.0, 8.0)
	theme.set_stylebox("panel", "TooltipPanel", sb_tip)
	theme.set_color("font_color", "TooltipLabel", Color(0.945, 0.961, 0.980, 1.0))

	# Separator
	var sep_sb: StyleBoxFlat = StyleBoxFlat.new()
	sep_sb.bg_color = Color(0.761, 0.506, 0.239, 0.72)
	sep_sb.content_margin_top = 1.0
	sep_sb.content_margin_bottom = 1.0
	theme.set_stylebox("separator", "HSeparator", sep_sb)

	var err: Error = ResourceSaver.save(theme, THEME_PATH)
	if err != OK:
		push_error("[NexUI] Failed saving Theme %s (err %d)" % [THEME_PATH, int(err)])
	else:
		print("  -> Saved Theme: %s" % THEME_PATH)
