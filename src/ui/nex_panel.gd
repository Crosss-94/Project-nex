class_name NexPanel
extends PanelContainer

## Unified NEX pixel-art HUD & Menu panel component.
## Matches ObjectiveCard & IslaA1Minimap visual language:
## - Slate-blue/navy fill (#151f2b..#1b2736) with crisp double metallic bevel
## - Straight pixel-art borders (ZERO rounded corners)
## - Riveted copper/bronze corner brackets
## - Optional pulsing cyan gem on the top-right corner (full panels)
## - Compact variant for micro-HUDs (FPS, [E] prompt, compass pill, bottom bars)

const TEX_FRAME_FULL: String = "res://assets/sprites/ui/nex_panel_frame.png"
const TEX_FRAME_COMPACT: String = "res://assets/sprites/ui/nex_panel_compact.png"
const TEX_BTN_NORMAL: String = "res://assets/sprites/ui/nex_button_normal.png"
const TEX_BTN_HOVER: String = "res://assets/sprites/ui/nex_button_hover.png"
const TEX_BTN_PRESSED: String = "res://assets/sprites/ui/nex_button_pressed.png"
const TEX_BTN_DISABLED: String = "res://assets/sprites/ui/nex_button_disabled.png"
const TEX_CYAN_GEM: String = "res://assets/sprites/ui/objective_cyan_gem.png"
const TEX_GEM_GLOW: String = "res://assets/sprites/ui/objective_gem_glow.png"
const THEME_PATH: String = "res://src/ui/nex_ui_theme.tres"

const COLOR_GOLD: Color = Color(0.949, 0.788, 0.369, 1.0)       # #f2c95e
const COLOR_WHITE: Color = Color(0.945, 0.961, 0.980, 1.0)      # #f1f5fa
const COLOR_CYAN: Color = Color(0.392, 0.902, 1.0, 1.0)         # #64e6ff
const COLOR_SUBTLE: Color = Color(0.659, 0.784, 0.882, 1.0)     # #a8c8e1
const COLOR_BRONZE: Color = Color(0.761, 0.506, 0.239, 1.0)     # #c2813d
const COLOR_OUTLINE: Color = Color(0.047, 0.067, 0.098, 1.0)

static var _cached_theme: Theme = null
static var _tex_cache: Dictionary = {}

@export var compact: bool = false:
	set(v):
		compact = v
		if is_inside_tree():
			_apply_visual_style()

@export var show_gem: bool = true:
	set(v):
		show_gem = v
		if is_inside_tree():
			_sync_gem_nodes()

@export var pad_horizontal: float = -1.0
@export var pad_vertical: float = -1.0

var _gem_overlay: Control = null
var _gem_glow: TextureRect = null
var _gem_icon: TextureRect = null
var _anim_time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_visual_style()
	_sync_gem_nodes()
	resized.connect(_reposition_gem)
	call_deferred("_reposition_gem")


func _process(delta: float) -> void:
	if not visible or _gem_icon == null or not _gem_icon.visible:
		return
	_anim_time += delta
	var breath: float = 0.5 + 0.5 * sin(_anim_time * 2.6)
	if _gem_glow != null:
		_gem_glow.modulate.a = lerpf(0.36, 0.80, breath)
		var s: float = lerpf(0.92, 1.08, breath)
		_gem_glow.scale = Vector2(s, s)
	_gem_icon.self_modulate = Color.WHITE.lerp(Color(1.16, 1.24, 1.30, 1.0), breath)


func _apply_visual_style() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb: StyleBoxTexture = make_panel_stylebox(compact, pad_horizontal, pad_vertical)
	add_theme_stylebox_override("panel", sb)


func _sync_gem_nodes() -> void:
	var want_gem: bool = show_gem and not compact
	if not want_gem:
		if _gem_overlay != null:
			_gem_overlay.visible = false
		set_process(false)
		return

	if _gem_overlay == null:
		_gem_overlay = Control.new()
		_gem_overlay.name = "NexGemOverlay"
		_gem_overlay.top_level = false
		_gem_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gem_overlay.z_index = 2
		add_child(_gem_overlay)

		_gem_glow = TextureRect.new()
		_gem_glow.name = "GemGlow"
		_gem_glow.texture = load_ui_texture(TEX_GEM_GLOW)
		_gem_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gem_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_gem_glow.custom_minimum_size = Vector2(56.0, 56.0)
		_gem_glow.size = Vector2(56.0, 56.0)
		_gem_glow.pivot_offset = Vector2(28.0, 28.0)
		var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_gem_glow.material = add_mat
		_gem_overlay.add_child(_gem_glow)

		_gem_icon = TextureRect.new()
		_gem_icon.name = "CornerGem"
		_gem_icon.texture = load_ui_texture(TEX_CYAN_GEM)
		_gem_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_gem_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_gem_icon.custom_minimum_size = Vector2(24.0, 24.0)
		_gem_icon.size = Vector2(24.0, 24.0)
		_gem_icon.pivot_offset = Vector2(12.0, 12.0)
		_gem_overlay.add_child(_gem_icon)

	_gem_overlay.visible = true
	set_process(true)
	_reposition_gem()


func _reposition_gem() -> void:
	if _gem_overlay == null or not _gem_overlay.visible:
		return
	var w: float = size.x
	if w <= 1.0:
		w = get_combined_minimum_size().x
	var gem_pos: Vector2 = Vector2(w - 20.0, -4.0)
	if _gem_icon != null:
		_gem_icon.position = gem_pos
	if _gem_glow != null and _gem_icon != null:
		_gem_glow.position = gem_pos + (_gem_icon.size - _gem_glow.size) * 0.5


# =============================================================================
# STATIC HELPERS — Zero-friction unification for any PanelContainer / Button / Menu
# =============================================================================

static func load_ui_texture(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[res_path] = tex
	return tex


static func get_ui_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	if ResourceLoader.exists(THEME_PATH):
		var res: Resource = ResourceLoader.load(THEME_PATH)
		if res is Theme:
			_cached_theme = res as Theme
			return _cached_theme
	# Runtime fallback Theme if .tres was not loaded yet
	var t: Theme = Theme.new()
	t.set_stylebox("panel", "PanelContainer", make_panel_stylebox(false))
	t.set_stylebox("normal", "Button", make_button_stylebox("normal"))
	t.set_stylebox("hover", "Button", make_button_stylebox("hover"))
	t.set_stylebox("focus", "Button", make_button_stylebox("hover"))
	t.set_stylebox("pressed", "Button", make_button_stylebox("pressed"))
	t.set_stylebox("disabled", "Button", make_button_stylebox("disabled"))
	_cached_theme = t
	return t


static func make_panel_stylebox(is_compact: bool = false, pad_h: float = -1.0, pad_v: float = -1.0) -> StyleBoxTexture:
	var tex_path: String = TEX_FRAME_COMPACT if is_compact else TEX_FRAME_FULL
	var tm: float = 12.0 if is_compact else 22.0
	var default_h: float = 14.0 if is_compact else 24.0
	var default_v: float = 8.0 if is_compact else 16.0
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = load_ui_texture(tex_path)
	sb.texture_margin_left = tm
	sb.texture_margin_top = tm
	sb.texture_margin_right = tm
	sb.texture_margin_bottom = tm
	sb.content_margin_left = pad_h if pad_h >= 0.0 else default_h
	sb.content_margin_right = pad_h if pad_h >= 0.0 else default_h
	sb.content_margin_top = pad_v if pad_v >= 0.0 else default_v
	sb.content_margin_bottom = pad_v if pad_v >= 0.0 else default_v
	return sb


static func make_button_stylebox(state: String = "normal", pad_h: float = 16.0, pad_v: float = 9.0) -> StyleBoxTexture:
	var path: String = TEX_BTN_NORMAL
	match state:
		"hover", "focus":
			path = TEX_BTN_HOVER
		"pressed":
			path = TEX_BTN_PRESSED
		"disabled":
			path = TEX_BTN_DISABLED
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = load_ui_texture(path)
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = 10.0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func apply_to_panel(
	panel: PanelContainer,
	is_compact: bool = false,
	pad_h: float = -1.0,
	pad_v: float = -1.0,
	attach_gem: bool = false
) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", make_panel_stylebox(is_compact, pad_h, pad_v))
	if attach_gem and not is_compact and panel.get_node_or_null("NexCornerGem") == null:
		var gem_wrap: Control = Control.new()
		gem_wrap.name = "NexCornerGem"
		gem_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gem_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		gem_wrap.z_index = 2
		panel.add_child(gem_wrap)

		var glow: TextureRect = TextureRect.new()
		glow.texture = load_ui_texture(TEX_GEM_GLOW)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.custom_minimum_size = Vector2(52.0, 52.0)
		glow.size = Vector2(52.0, 52.0)
		glow.position = Vector2(-34.0, -18.0)
		glow.modulate = Color(1.0, 1.0, 1.0, 0.58)
		var mat: CanvasItemMaterial = CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat
		gem_wrap.add_child(glow)

		var icon: TextureRect = TextureRect.new()
		icon.texture = load_ui_texture(TEX_CYAN_GEM)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2(22.0, 22.0)
		icon.size = Vector2(22.0, 22.0)
		icon.position = Vector2(-19.0, -3.0)
		gem_wrap.add_child(icon)


static func apply_to_button(btn: Button, pad_h: float = 16.0, pad_v: float = 9.0) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", make_button_stylebox("normal", pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", make_button_stylebox("hover", pad_h, pad_v))
	btn.add_theme_stylebox_override("focus", make_button_stylebox("hover", pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", make_button_stylebox("pressed", pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", make_button_stylebox("disabled", pad_h, pad_v))
	btn.add_theme_color_override("font_color", COLOR_WHITE)
	btn.add_theme_color_override("font_hover_color", COLOR_GOLD)
	btn.add_theme_color_override("font_focus_color", COLOR_GOLD)
	btn.add_theme_color_override("font_pressed_color", COLOR_CYAN)
	btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.51, 0.59, 0.85))
	btn.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	btn.add_theme_constant_override("outline_size", 3)
