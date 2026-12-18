extends Node2D

const TINT_SHADER: Shader = preload("res://shaders/clothing_tint.gdshader")
const DUNK_PREVIEW_TEX: Texture2D = preload("res://assets/sprites/props/nike_dunk_preview.png")
const DUNK_PREVIEW_MASK: Texture2D = preload("res://assets/sprites/props/nike_dunk_preview_mask.png")

@onready var entity_anchor: Node2D = $EntityAnchor
@onready var entity_sprite: Sprite2D = $EntityAnchor/SpectralEntity
@onready var entity_light: PointLight2D = $EntityAnchor/EntityLight
@onready var creator_ui: Control = $UILayer/CreatorRoot

# Left preview column
@onready var preview_composer: SpriteComposer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/StagePanel/SubViewportContainer/SubViewport/PreviewComposer
@onready var dir_bar: HBoxContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/DirBar
@onready var state_bar: HBoxContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/StateBar
@onready var btn_walk_toggle: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/AnimRow/BtnWalk
@onready var btn_backpack_toggle: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/AnimRow/BtnBackpack
@onready var btn_random_all: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/AnimRow/BtnRandomAll
@onready var dunk_showcase_panel: PanelContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/DunkShowcasePanel
@onready var dunk_showcase_rect: TextureRect = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/DunkShowcasePanel/VBox/DunkTexture

# Right customization column
@onready var name_input: LineEdit = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard/Margin/VBox/NameRow/NameInput
@onready var btn_rand_name: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard/Margin/VBox/NameRow/BtnRandName
@onready var tab_bar: HBoxContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard/Margin/VBox/TabBar
@onready var options_scroll: ScrollContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard/Margin/VBox/OptionsScroll
@onready var options_vbox: VBoxContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard/Margin/VBox/OptionsScroll/OptionsVBox

# Fixed bottom bar
@onready var btn_back: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/BottomBar/BtnBack
@onready var btn_confirm: Button = $UILayer/CreatorRoot/OuterMargin/MainVBox/BottomBar/BtnConfirm

var _catalog: Dictionary = {}
var _time: float = 0.0
var _entity_base_y: float = 520.0
var _preview_dir: String = "down"
var _preview_walking: bool = true
var _preview_state: String = "casual" # "casual", "pajamas", "no_shoes"
var _preview_backpack: bool = true
var _walk_accum: float = 0.0
var _idle_accum: float = 0.0
var _current_tab: String = "base"
var _dunk_ui_mat: ShaderMaterial = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _confirming: bool = false


func _ready() -> void:
	_rng.randomize()
	AudioManager.stop_alarm_loop()
	AudioManager.set_ambient("void")

	_catalog = GameState.load_customization_catalog()
	creator_ui.visible = false
	creator_ui.modulate.a = 0.0

	_dunk_ui_mat = ShaderMaterial.new()
	_dunk_ui_mat.shader = TINT_SHADER
	_dunk_ui_mat.set_shader_parameter("use_mask", true)
	_dunk_ui_mat.set_shader_parameter("mask_texture", DUNK_PREVIEW_MASK)
	dunk_showcase_rect.texture = DUNK_PREVIEW_TEX
	dunk_showcase_rect.material = _dunk_ui_mat

	name_input.text = GameState.player_name
	name_input.text_changed.connect(_on_name_changed)
	btn_rand_name.pressed.connect(_on_random_name)
	btn_walk_toggle.pressed.connect(_toggle_preview_walk)
	btn_backpack_toggle.pressed.connect(_toggle_preview_backpack)
	btn_random_all.pressed.connect(_randomize_appearance)
	btn_back.pressed.connect(_on_back_pressed)
	btn_confirm.pressed.connect(_on_confirm_pressed)

	_apply_themed_card_styles()
	_setup_direction_buttons()
	_setup_state_buttons()
	_setup_tabs()
	_refresh_preview()
	_build_tab_contents("base")

	# Opening cinematic dialogue with the Nano Banana Spectral Entity
	entity_anchor.position = Vector2(960.0, _entity_base_y)
	await get_tree().create_timer(0.35).timeout
	await DialogueManager.play_and_wait("intro")
	_open_creator_panel()


func _process(delta: float) -> void:
	_time += delta
	entity_anchor.position.y = _entity_base_y + sin(_time * 1.9) * 14.0
	entity_light.energy = 1.25 + 0.25 * sin(_time * 2.5)

	if creator_ui.visible:
		if _preview_walking:
			_walk_accum += delta * 5.6
			preview_composer.set_frame_column(int(floor(_walk_accum)) % 4)
		else:
			_idle_accum += delta
			preview_composer.set_frame_column(2 if int(floor(_idle_accum * 1.2)) % 2 == 1 else 0)


func _make_card_style(bg: Color, border: Color, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb


func _apply_themed_card_styles() -> void:
	var left_card: PanelContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard
	var right_card: PanelContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/RightCard
	var stage_panel: PanelContainer = $UILayer/CreatorRoot/OuterMargin/MainVBox/Columns/LeftCard/Margin/VBox/StagePanel

	left_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.045, 0.058, 0.115, 0.90), Color(0.45, 0.78, 0.96, 0.72), 2, 10))
	right_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.045, 0.058, 0.115, 0.92), Color(0.84, 0.76, 0.56, 0.68), 2, 10))
	stage_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.025, 0.036, 0.082, 0.94), Color(0.32, 0.76, 0.98, 0.55), 2, 8))
	dunk_showcase_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.03, 0.045, 0.095, 0.92), Color(0.82, 0.75, 0.55, 0.55), 1, 8))


func _style_selectable_button(btn: Button, is_selected: bool) -> void:
	var normal: StyleBoxFlat = _make_card_style(
		Color(0.14, 0.24, 0.42, 0.95) if is_selected else Color(0.08, 0.10, 0.19, 0.90),
		Color(0.45, 0.92, 1.0, 1.0) if is_selected else Color(0.28, 0.36, 0.54, 0.72),
		2 if is_selected else 1,
		6
	)
	var hover: StyleBoxFlat = _make_card_style(
		Color(0.16, 0.28, 0.48, 0.96),
		Color(0.88, 0.80, 0.56, 0.95),
		2,
		6
	)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0) if is_selected else Color(0.82, 0.87, 0.95))


func _open_creator_panel() -> void:
	creator_ui.visible = true
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(entity_anchor, "position:x", 150.0, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(entity_sprite, "modulate:a", 0.32, 0.60)
	tw.tween_property(creator_ui, "modulate:a", 1.0, 0.45)


func _setup_direction_buttons() -> void:
	var dirs: Array[Array] = [
		["down", "Frente"],
		["up", "Espalda"],
		["left", "Izquierda"],
		["right", "Derecha"],
	]
	for child in dir_bar.get_children():
		child.queue_free()
	for pair in dirs:
		var d_id: String = pair[0]
		var d_lbl: String = pair[1]
		var btn: Button = Button.new()
		btn.text = d_lbl
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 42.0)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			_preview_dir = d_id
			_refresh_preview()
			_update_direction_highlights()
		)
		dir_bar.add_child(btn)
	_update_direction_highlights()


func _update_direction_highlights() -> void:
	var ids: Array[String] = ["down", "up", "left", "right"]
	for i in range(dir_bar.get_child_count()):
		var btn: Button = dir_bar.get_child(i) as Button
		if btn != null and i < ids.size():
			_style_selectable_button(btn, ids[i] == _preview_dir)


func _setup_state_buttons() -> void:
	var states: Array[Array] = [
		["casual", "Ropa completa"],
		["pajamas", "Pijama"],
		["no_shoes", "Sin zapatillas"],
	]
	for child in state_bar.get_children():
		child.queue_free()
	for pair in states:
		var s_id: String = pair[0]
		var s_lbl: String = pair[1]
		var btn: Button = Button.new()
		btn.text = s_lbl
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.add_theme_font_size_override("font_size", 17)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			_preview_state = s_id
			_refresh_preview()
			_update_state_highlights()
		)
		state_bar.add_child(btn)
	_update_state_highlights()


func _update_state_highlights() -> void:
	var ids: Array[String] = ["casual", "pajamas", "no_shoes"]
	for i in range(state_bar.get_child_count()):
		var btn: Button = state_bar.get_child(i) as Button
		if btn != null and i < ids.size():
			_style_selectable_button(btn, ids[i] == _preview_state)


func _setup_tabs() -> void:
	var tabs: Array[Array] = [
		["base", "Base"],
		["hair", "Pelo"],
		["clothes", "Ropa"],
		["shoes", "Zapatillas"],
	]
	for child in tab_bar.get_children():
		child.queue_free()
	for pair in tabs:
		var tab_id: String = pair[0]
		var tab_label: String = pair[1]
		var btn: Button = Button.new()
		btn.text = tab_label
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 48.0)
		btn.add_theme_font_size_override("font_size", 22)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			_build_tab_contents(tab_id)
		)
		tab_bar.add_child(btn)


func _highlight_active_tab() -> void:
	var order: Array[String] = ["base", "hair", "clothes", "shoes"]
	for i in range(tab_bar.get_child_count()):
		var btn: Button = tab_bar.get_child(i) as Button
		if btn != null and i < order.size():
			_style_selectable_button(btn, order[i] == _current_tab)


func _build_tab_contents(tab_id: String) -> void:
	_current_tab = tab_id
	_highlight_active_tab()
	for child in options_vbox.get_children():
		child.queue_free()
	options_scroll.scroll_vertical = 0

	var app: CharacterAppearance = GameState.appearance
	match tab_id:
		"base":
			_add_style_cards("Silueta", _catalog.get("genders", []), app.gender, func(val: String) -> void:
				app.gender = val; _refresh_preview(); _build_tab_contents("base")
			)
			_add_color_swatches("Tono de piel", _catalog.get("skin_tones", []), app.skin_color, func(col: Color) -> void:
				app.skin_color = col; _refresh_preview(); _build_tab_contents("base")
			)
			_add_style_cards("Expresión facial", _catalog.get("face_styles", []), app.face_style, func(val: String) -> void:
				app.face_style = val; _refresh_preview(); _build_tab_contents("base")
			)
			_add_style_cards("Estilo de ojos", _catalog.get("eye_styles", []), app.eye_style, func(val: String) -> void:
				app.eye_style = val; _refresh_preview(); _build_tab_contents("base")
			)
			_add_color_swatches("Color de ojos", _catalog.get("eye_colors", []), app.eye_color, func(col: Color) -> void:
				app.eye_color = col; _refresh_preview(); _build_tab_contents("base")
			)
		"hair":
			_add_style_cards("Peinado", _catalog.get("hair_styles", []), app.hair_style, func(val: String) -> void:
				app.hair_style = val; _refresh_preview(); _build_tab_contents("hair")
			)
			_add_color_swatches("Color de pelo", _catalog.get("hair_colors", []), app.hair_color, func(col: Color) -> void:
				app.hair_color = col; _refresh_preview(); _build_tab_contents("hair")
			)
		"clothes":
			if _preview_state == "pajamas":
				_preview_state = "casual"
				_update_state_highlights()
			_add_style_cards("Parte superior (camisetas / sudaderas)", _catalog.get("tops", []), app.top_style, func(val: String) -> void:
				app.top_style = val; _refresh_preview(); _build_tab_contents("clothes")
			)
			_add_color_swatches("Color parte superior", _catalog.get("top_colors", []), app.top_color, func(col: Color) -> void:
				app.top_color = col; _refresh_preview(); _build_tab_contents("clothes")
			)
			_add_style_cards("Pantalones", _catalog.get("bottoms", []), app.bottom_style, func(val: String) -> void:
				app.bottom_style = val; _refresh_preview(); _build_tab_contents("clothes")
			)
			_add_color_swatches("Color pantalones", _catalog.get("bottom_colors", []), app.bottom_color, func(col: Color) -> void:
				app.bottom_color = col; _refresh_preview(); _build_tab_contents("clothes")
			)
			_add_color_swatches("Color de mochila escolar", _catalog.get("backpack_colors", []), app.backpack_color, func(col: Color) -> void:
				app.backpack_color = col; _refresh_preview(); _build_tab_contents("clothes")
			)
		"shoes":
			if _preview_state != "casual":
				_preview_state = "casual"
				_update_state_highlights()
			_add_style_cards("Modelo de zapatillas", _catalog.get("shoes", []), app.shoe_style, func(val: String) -> void:
				app.shoe_style = val; _refresh_preview(); _build_tab_contents("shoes")
			)
			if app.shoe_style == "nike_dunk":
				_add_dunk_presets_section()
				var shoe_palette: Array = _catalog.get("shoe_colors", [])
				_add_color_swatches("Nike Dunk · Base piel", shoe_palette, app.dunk_base_color, func(col: Color) -> void:
					app.dunk_base_color = col; _refresh_preview(); _build_tab_contents("shoes")
				)
				_add_color_swatches("Nike Dunk · Paneles / Overlay", shoe_palette, app.dunk_overlay_color, func(col: Color) -> void:
					app.dunk_overlay_color = col; _refresh_preview(); _build_tab_contents("shoes")
				)
				_add_color_swatches("Nike Dunk · Swoosh y cordones", shoe_palette, app.dunk_swoosh_color, func(col: Color) -> void:
					app.dunk_swoosh_color = col; _refresh_preview(); _build_tab_contents("shoes")
				)
				_add_color_swatches("Nike Dunk · Suela", shoe_palette, app.dunk_sole_color, func(col: Color) -> void:
					app.dunk_sole_color = col; _refresh_preview(); _build_tab_contents("shoes")
				)
			else:
				_add_color_swatches("Color de zapatillas", _catalog.get("shoe_colors", []), app.shoe_color, func(col: Color) -> void:
					app.shoe_color = col; _refresh_preview(); _build_tab_contents("shoes")
				)


func _add_section_header(title: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var lbl: Label = Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(0.74, 0.88, 1.0))
	box.add_child(lbl)
	options_vbox.add_child(box)
	return box


func _add_style_cards(title: String, items: Array, current_id: String, on_select: Callable) -> void:
	if items.is_empty():
		return
	var box: VBoxContainer = _add_section_header(title)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	for entry in items:
		var item_id: String = str(entry.get("id", ""))
		var item_lbl: String = str(entry.get("label", item_id))
		var btn: Button = Button.new()
		btn.text = item_lbl
		btn.custom_minimum_size = Vector2(168.0, 46.0)
		btn.add_theme_font_size_override("font_size", 18)
		_style_selectable_button(btn, item_id == current_id)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			on_select.call(item_id)
		)
		flow.add_child(btn)
	box.add_child(flow)


func _add_color_swatches(title: String, items: Array, current_color: Color, on_select: Callable) -> void:
	if items.is_empty():
		return
	var box: VBoxContainer = _add_section_header(title)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)

	for entry in items:
		var col: Color = Color(str(entry.get("hex", "#FFFFFF")))
		var is_sel: bool = current_color.is_equal_approx(col)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(48.0, 38.0)
		btn.tooltip_text = str(entry.get("label", ""))
		var sb: StyleBoxFlat = _make_card_style(
			col,
			Color(0.45, 0.96, 1.0, 1.0) if is_sel else Color(0.92, 0.95, 1.0, 0.45),
			4 if is_sel else 1,
			6
		)
		var sb_hover: StyleBoxFlat = _make_card_style(col, Color(1.0, 0.92, 0.56, 1.0), 3, 6)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb_hover)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			on_select.call(col)
		)
		flow.add_child(btn)
	box.add_child(flow)


func _add_dunk_presets_section() -> void:
	var presets: Array = _catalog.get("nike_dunk_presets", [])
	if presets.is_empty():
		return
	var box: VBoxContainer = _add_section_header("Ediciones clásicas Nike Dunk Low")
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	for preset in presets:
		var btn: Button = Button.new()
		btn.text = str(preset.get("label", ""))
		btn.custom_minimum_size = Vector2(142.0, 42.0)
		btn.add_theme_font_size_override("font_size", 18)
		_style_selectable_button(btn, false)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_confirm()
			var app: CharacterAppearance = GameState.appearance
			app.dunk_base_color = Color(str(preset.get("base", "#F2F4F8")))
			app.dunk_overlay_color = Color(str(preset.get("overlay", "#1E2028")))
			app.dunk_swoosh_color = Color(str(preset.get("swoosh", "#1E2028")))
			app.dunk_sole_color = Color(str(preset.get("sole", "#1E2028")))
			_refresh_preview()
			_build_tab_contents("shoes")
		)
		flow.add_child(btn)
	box.add_child(flow)


func _refresh_preview() -> void:
	var app: CharacterAppearance = GameState.appearance
	preview_composer.preview_mode = true
	preview_composer.preview_outfit_state = _preview_state
	preview_composer.preview_show_backpack = _preview_backpack
	preview_composer.apply_appearance(app)
	preview_composer.set_direction_from_name(_preview_dir)

	var is_dunk: bool = (app.shoe_style == "nike_dunk")
	dunk_showcase_panel.visible = is_dunk
	if is_dunk and _dunk_ui_mat != null:
		_dunk_ui_mat.set_shader_parameter("color_primary", app.dunk_base_color)
		_dunk_ui_mat.set_shader_parameter("color_secondary", app.dunk_overlay_color)
		_dunk_ui_mat.set_shader_parameter("color_accent", app.dunk_swoosh_color)
		_dunk_ui_mat.set_shader_parameter("color_sole", app.dunk_sole_color)


func _toggle_preview_walk() -> void:
	AudioManager.play_ui_hover()
	_preview_walking = not _preview_walking
	btn_walk_toggle.text = "Caminar: Sí" if _preview_walking else "Caminar: No"
	if not _preview_walking:
		preview_composer.set_frame_column(0)


func _toggle_preview_backpack() -> void:
	AudioManager.play_ui_hover()
	_preview_backpack = not _preview_backpack
	btn_backpack_toggle.text = "Mochila: Sí" if _preview_backpack else "Mochila: No"
	_refresh_preview()


func _on_name_changed(new_text: String) -> void:
	var clean: String = new_text.strip_edges()
	GameState.player_name = clean if not clean.is_empty() else "Álex"


func _on_random_name() -> void:
	AudioManager.play_ui_hover()
	var names: Array = _catalog.get("suggested_names", ["Álex", "Lucía", "Hugo", "Nora"])
	var pick: String = str(names[_rng.randi() % names.size()])
	name_input.text = pick
	GameState.player_name = pick


func _pick_id(arr: Array, fallback: String) -> String:
	if arr.is_empty():
		return fallback
	return str(arr[_rng.randi() % arr.size()].get("id", fallback))


func _pick_color(arr: Array, fallback: Color) -> Color:
	if arr.is_empty():
		return fallback
	return Color(str(arr[_rng.randi() % arr.size()].get("hex", "#FFFFFF")))


func _randomize_appearance() -> void:
	AudioManager.play_ui_confirm()
	var app: CharacterAppearance = GameState.appearance
	app.gender = _pick_id(_catalog.get("genders", []), "male")
	app.skin_color = _pick_color(_catalog.get("skin_tones", []), app.skin_color)
	app.face_style = _pick_id(_catalog.get("face_styles", []), "expressive")
	app.eye_style = _pick_id(_catalog.get("eye_styles", []), "classic")
	app.eye_color = _pick_color(_catalog.get("eye_colors", []), app.eye_color)
	app.hair_style = _pick_id(_catalog.get("hair_styles", []), "messy_short")
	app.hair_color = _pick_color(_catalog.get("hair_colors", []), app.hair_color)
	app.top_style = _pick_id(_catalog.get("tops", []), "hoodie")
	app.top_color = _pick_color(_catalog.get("top_colors", []), app.top_color)
	app.bottom_style = _pick_id(_catalog.get("bottoms", []), "jeans")
	app.bottom_color = _pick_color(_catalog.get("bottom_colors", []), app.bottom_color)
	app.backpack_color = _pick_color(_catalog.get("backpack_colors", []), app.backpack_color)
	app.shoe_style = "nike_dunk"
	var presets: Array = _catalog.get("nike_dunk_presets", [])
	if not presets.is_empty():
		var p: Dictionary = presets[_rng.randi() % presets.size()]
		app.dunk_base_color = Color(str(p.get("base", "#F2F4F8")))
		app.dunk_overlay_color = Color(str(p.get("overlay", "#1E2028")))
		app.dunk_swoosh_color = Color(str(p.get("swoosh", "#1E2028")))
		app.dunk_sole_color = Color(str(p.get("sole", "#1E2028")))
	_refresh_preview()
	_build_tab_contents(_current_tab)


func _on_back_pressed() -> void:
	if _confirming or SceneManager.is_transitioning:
		return
	AudioManager.play_ui_cancel()
	SceneManager.change_scene(
		"res://scenes/title/title_screen.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)


func _on_confirm_pressed() -> void:
	if _confirming or SceneManager.is_transitioning:
		return
	_confirming = true
	AudioManager.play_ui_confirm()
	_on_name_changed(name_input.text)
	GameState.save_game()

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(creator_ui, "modulate:a", 0.0, 0.35)
	tw.tween_property(entity_anchor, "position:x", 960.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(entity_sprite, "modulate:a", 1.0, 0.45)
	await tw.finished
	creator_ui.visible = false

	await DialogueManager.play_and_wait("outro")
	AudioManager.play_arcane_swell()
	SceneManager.change_scene(
		"res://scenes/prologue/bedroom.tscn",
		"bed_wakeup",
		SceneManager.TransitionStyle.FADE,
		"down"
	)
