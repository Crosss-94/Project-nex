extends Node2D

const DUNK_SHADER: Shader = preload("res://shaders/dunk_recolor.gdshader")
const DUNK_PREVIEW_TEX: Texture2D = preload("res://assets/sprites/props/nike_dunk_preview.png")

@onready var entity_sprite: Sprite2D = $EntityAnchor/SpectralEntity
@onready var entity_anchor: Node2D = $EntityAnchor
@onready var entity_light: PointLight2D = $EntityAnchor/EntityLight
@onready var creator_ui: Control = $UILayer/CreatorRoot
@onready var name_input: LineEdit = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/NameRow/NameInput
@onready var btn_rand_name: Button = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/NameRow/BtnRandName
@onready var tab_bar_buttons: HBoxContainer = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/TabBar
@onready var options_scroll: ScrollContainer = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/OptionsScroll
@onready var options_vbox: VBoxContainer = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/OptionsScroll/OptionsVBox
@onready var btn_random_all: Button = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/ActionRow/BtnRandomAll
@onready var btn_confirm: Button = $UILayer/CreatorRoot/Layout/RightPanel/Margin/VBox/ActionRow/BtnConfirm
@onready var preview_composer: SpriteComposer = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/PreviewStage/SubViewportContainer/SubViewport/PreviewComposer
@onready var btn_rot_left: Button = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/PreviewControls/BtnRotLeft
@onready var btn_walk_toggle: Button = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/PreviewControls/BtnWalk
@onready var btn_rot_right: Button = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/PreviewControls/BtnRotRight
@onready var dunk_showcase_box: VBoxContainer = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/DunkShowcase
@onready var dunk_showcase_rect: TextureRect = $UILayer/CreatorRoot/Layout/LeftPreview/VBox/DunkShowcase/DunkTexture

var _catalog: Dictionary = {}
var _time: float = 0.0
var _entity_base_y: float = 178.0
var _preview_dir_idx: int = 0
var _preview_dirs: Array[String] = ["down", "right", "up", "left"]
var _preview_walking: bool = true
var _walk_accum: float = 0.0
var _current_tab: String = "identity"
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
	_dunk_ui_mat.shader = DUNK_SHADER
	dunk_showcase_rect.texture = DUNK_PREVIEW_TEX
	dunk_showcase_rect.material = _dunk_ui_mat

	name_input.text = GameState.player_name
	name_input.text_changed.connect(_on_name_changed)
	btn_rand_name.pressed.connect(_on_random_name)
	btn_rot_left.pressed.connect(func() -> void: _rotate_preview(-1))
	btn_rot_right.pressed.connect(func() -> void: _rotate_preview(1))
	btn_walk_toggle.pressed.connect(_toggle_preview_walk)
	btn_random_all.pressed.connect(_randomize_appearance)
	btn_confirm.pressed.connect(_on_confirm_pressed)

	_setup_tabs()
	_refresh_preview()
	_build_tab_contents("identity")

	# Opening cinematic dialogue with the Spectral Entity
	entity_anchor.position = Vector2(320.0, _entity_base_y)
	await get_tree().create_timer(0.35).timeout
	await DialogueManager.play_and_wait("intro")
	_open_creator_panel()


func _process(delta: float) -> void:
	_time += delta
	entity_anchor.position.y = _entity_base_y + sin(_time * 2.1) * 6.0
	entity_light.energy = 1.15 + 0.18 * sin(_time * 2.8)

	if creator_ui.visible and _preview_walking:
		_walk_accum += delta * 5.2
		preview_composer.set_frame_column(int(floor(_walk_accum)) % 4)


func _open_creator_panel() -> void:
	creator_ui.visible = true
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(entity_anchor, "position:x", 64.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(entity_sprite, "modulate:a", 0.55, 0.55)
	tw.tween_property(creator_ui, "modulate:a", 1.0, 0.45)


func _setup_tabs() -> void:
	var tabs: Array[Array] = [
		["identity", "Identidad"],
		["hair", "Cabello"],
		["clothes", "Ropa"],
		["shoes", "Zapatillas"],
	]
	for child in tab_bar_buttons.get_children():
		child.queue_free()
	for pair in tabs:
		var tab_id: String = pair[0]
		var tab_label: String = pair[1]
		var btn: Button = Button.new()
		btn.text = tab_label
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 10)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			_build_tab_contents(tab_id)
		)
		tab_bar_buttons.add_child(btn)


func _highlight_active_tab() -> void:
	var order: Array[String] = ["identity", "hair", "clothes", "shoes"]
	for i in range(tab_bar_buttons.get_child_count()):
		var btn: Button = tab_bar_buttons.get_child(i) as Button
		if btn != null and i < order.size():
			btn.modulate = Color(0.68, 0.94, 1.0) if order[i] == _current_tab else Color(0.85, 0.88, 0.95)


func _build_tab_contents(tab_id: String) -> void:
	_current_tab = tab_id
	_highlight_active_tab()
	for child in options_vbox.get_children():
		child.queue_free()
	options_scroll.scroll_vertical = 0

	var app: CharacterAppearance = GameState.appearance
	match tab_id:
		"identity":
			_add_cycle_row("Silueta", _catalog.get("genders", []), app.gender, func(val: String) -> void:
				app.gender = val; _refresh_preview()
			)
			_add_color_row("Tono de piel", _catalog.get("skin_tones", []), app.skin_color, func(col: Color) -> void:
				app.skin_color = col; _refresh_preview()
			)
			_add_cycle_row("Expresión facial", _catalog.get("face_styles", []), app.face_style, func(val: String) -> void:
				app.face_style = val; _refresh_preview()
			)
			_add_cycle_row("Estilo de ojos", _catalog.get("eye_styles", []), app.eye_style, func(val: String) -> void:
				app.eye_style = val; _refresh_preview()
			)
			_add_color_row("Color de ojos", _catalog.get("eye_colors", []), app.eye_color, func(col: Color) -> void:
				app.eye_color = col; _refresh_preview()
			)
		"hair":
			_add_cycle_row("Peinado", _catalog.get("hair_styles", []), app.hair_style, func(val: String) -> void:
				app.hair_style = val; _refresh_preview()
			)
			_add_color_row("Color de cabello", _catalog.get("hair_colors", []), app.hair_color, func(col: Color) -> void:
				app.hair_color = col; _refresh_preview()
			)
		"clothes":
			_add_cycle_row("Parte de arriba", _catalog.get("tops", []), app.top_style, func(val: String) -> void:
				app.top_style = val; _refresh_preview()
			)
			_add_color_row("Color superior", _catalog.get("top_colors", []), app.top_color, func(col: Color) -> void:
				app.top_color = col; _refresh_preview()
			)
			_add_cycle_row("Pantalón", _catalog.get("bottoms", []), app.bottom_style, func(val: String) -> void:
				app.bottom_style = val; _refresh_preview()
			)
			_add_color_row("Color pantalón", _catalog.get("bottom_colors", []), app.bottom_color, func(col: Color) -> void:
				app.bottom_color = col; _refresh_preview()
			)
			_add_color_row("Mochila escolar", _catalog.get("backpack_colors", []), app.backpack_color, func(col: Color) -> void:
				app.backpack_color = col; _refresh_preview()
			)
		"shoes":
			_add_cycle_row("Modelo", _catalog.get("shoes", []), app.shoe_style, func(val: String) -> void:
				app.shoe_style = val
				_refresh_preview()
				_build_tab_contents("shoes")
			)
			if app.shoe_style == "nike_dunk":
				_add_dunk_presets_row()
				var shoe_palette: Array = _catalog.get("shoe_colors", [])
				_add_color_row("Dunk · Base piel", shoe_palette, app.dunk_base_color, func(col: Color) -> void:
					app.dunk_base_color = col; _refresh_preview()
				)
				_add_color_row("Dunk · Paneles", shoe_palette, app.dunk_overlay_color, func(col: Color) -> void:
					app.dunk_overlay_color = col; _refresh_preview()
				)
				_add_color_row("Dunk · Swoosh", shoe_palette, app.dunk_swoosh_color, func(col: Color) -> void:
					app.dunk_swoosh_color = col; _refresh_preview()
				)
				_add_color_row("Dunk · Suela", shoe_palette, app.dunk_sole_color, func(col: Color) -> void:
					app.dunk_sole_color = col; _refresh_preview()
				)
			else:
				_add_color_row("Color zapatillas", _catalog.get("shoe_colors", []), app.shoe_color, func(col: Color) -> void:
					app.shoe_color = col; _refresh_preview()
				)


func _add_cycle_row(title: String, items: Array, current_id: String, on_select: Callable) -> void:
	if items.is_empty():
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(104.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color(0.76, 0.85, 0.96))
	row.add_child(lbl)

	var idx: int = 0
	for i in range(items.size()):
		if str(items[i].get("id", "")) == current_id:
			idx = i
			break

	var btn_prev: Button = Button.new()
	btn_prev.text = "◀"
	btn_prev.custom_minimum_size = Vector2(24.0, 22.0)
	btn_prev.add_theme_font_size_override("font_size", 9)

	var val_lbl: Label = Label.new()
	val_lbl.text = str(items[idx].get("label", current_id))
	val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.add_theme_font_size_override("font_size", 10)

	var btn_next: Button = Button.new()
	btn_next.text = "▶"
	btn_next.custom_minimum_size = Vector2(24.0, 22.0)
	btn_next.add_theme_font_size_override("font_size", 9)

	var state: Array[int] = [idx]
	btn_prev.pressed.connect(func() -> void:
		AudioManager.play_ui_hover()
		state[0] = (state[0] - 1 + items.size()) % items.size()
		val_lbl.text = str(items[state[0]].get("label", ""))
		on_select.call(str(items[state[0]].get("id", "")))
	)
	btn_next.pressed.connect(func() -> void:
		AudioManager.play_ui_hover()
		state[0] = (state[0] + 1) % items.size()
		val_lbl.text = str(items[state[0]].get("label", ""))
		on_select.call(str(items[state[0]].get("id", "")))
	)

	row.add_child(btn_prev)
	row.add_child(val_lbl)
	row.add_child(btn_next)
	options_vbox.add_child(row)


func _add_color_row(title: String, items: Array, _current_color: Color, on_select: Callable) -> void:
	if items.is_empty():
		return
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.70, 0.80, 0.94))
	box.add_child(lbl)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)

	for entry in items:
		var col: Color = Color(str(entry.get("hex", "#FFFFFF")))
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(20.0, 16.0)
		btn.tooltip_text = str(entry.get("label", ""))
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.95, 0.97, 1.0, 0.75)
		sb.corner_radius_top_left = 2
		sb.corner_radius_top_right = 2
		sb.corner_radius_bottom_left = 2
		sb.corner_radius_bottom_right = 2
		btn.add_theme_stylebox_override("normal", sb)
		var sb_hi: StyleBoxFlat = sb.duplicate()
		sb_hi.border_color = Color(0.45, 0.94, 1.0, 1.0)
		sb_hi.border_width_left = 2
		sb_hi.border_width_top = 2
		sb_hi.border_width_right = 2
		sb_hi.border_width_bottom = 2
		btn.add_theme_stylebox_override("hover", sb_hi)
		btn.add_theme_stylebox_override("pressed", sb_hi)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_hover()
			on_select.call(col)
		)
		flow.add_child(btn)

	box.add_child(flow)
	options_vbox.add_child(box)


func _add_dunk_presets_row() -> void:
	var presets: Array = _catalog.get("nike_dunk_presets", [])
	if presets.is_empty():
		return
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)

	var lbl: Label = Label.new()
	lbl.text = "Ediciones Nike Dunk"
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	box.add_child(lbl)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	for preset in presets:
		var btn: Button = Button.new()
		btn.text = str(preset.get("label", ""))
		btn.add_theme_font_size_override("font_size", 9)
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_confirm()
			var app: CharacterAppearance = GameState.appearance
			app.dunk_base_color = Color(str(preset.get("base", "#F2F4F8")))
			app.dunk_overlay_color = Color(str(preset.get("overlay", "#1E2028")))
			app.dunk_swoosh_color = Color(str(preset.get("swoosh", "#1E2028")))
			app.dunk_sole_color = Color(str(preset.get("sole", "#1E2028")))
			_refresh_preview()
		)
		flow.add_child(btn)

	box.add_child(flow)
	options_vbox.add_child(box)


func _refresh_preview() -> void:
	var app: CharacterAppearance = GameState.appearance
	preview_composer.preview_mode = true
	preview_composer.preview_show_backpack = true
	preview_composer.apply_appearance(app)
	preview_composer.set_direction_from_name(_preview_dirs[_preview_dir_idx])

	var is_dunk: bool = (app.shoe_style == "nike_dunk")
	dunk_showcase_box.visible = is_dunk
	if is_dunk and _dunk_ui_mat != null:
		_dunk_ui_mat.set_shader_parameter("base_color", app.dunk_base_color)
		_dunk_ui_mat.set_shader_parameter("overlay_color", app.dunk_overlay_color)
		_dunk_ui_mat.set_shader_parameter("swoosh_color", app.dunk_swoosh_color)
		_dunk_ui_mat.set_shader_parameter("sole_color", app.dunk_sole_color)


func _rotate_preview(delta_dir: int) -> void:
	AudioManager.play_ui_hover()
	_preview_dir_idx = (_preview_dir_idx + delta_dir + _preview_dirs.size()) % _preview_dirs.size()
	preview_composer.set_direction_from_name(_preview_dirs[_preview_dir_idx])


func _toggle_preview_walk() -> void:
	AudioManager.play_ui_hover()
	_preview_walking = not _preview_walking
	btn_walk_toggle.text = "Quieto" if _preview_walking else "Caminar"
	if not _preview_walking:
		preview_composer.set_frame_column(0)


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


func _on_confirm_pressed() -> void:
	if _confirming or SceneManager.is_transitioning:
		return
	_confirming = true
	AudioManager.play_ui_confirm()
	_on_name_changed(name_input.text)
	GameState.save_game()

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(creator_ui, "modulate:a", 0.0, 0.35)
	tw.tween_property(entity_anchor, "position:x", 320.0, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
