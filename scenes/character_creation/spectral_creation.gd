extends Node2D

@onready var entity_anchor: Node2D = $EntityAnchor
@onready var entity_sprite: Sprite2D = $EntityAnchor/SpectralEntity
@onready var entity_light: PointLight2D = $EntityAnchor/EntityLight
@onready var select_root: Control = $UILayer/SelectRoot

@onready var card_marcos: PanelContainer = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardMarcos
@onready var card_hector: PanelContainer = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardHector
@onready var btn_pick_marcos: Button = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardMarcos/Margin/VBox/BtnPickMarcos
@onready var btn_pick_hector: Button = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardHector/Margin/VBox/BtnPickHector
@onready var marcos_visual: CharacterVisual = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardMarcos/Margin/VBox/MediaRow/SpriteBox/SubViewportContainer/SubViewport/MarcosVisual
@onready var hector_visual: CharacterVisual = $UILayer/SelectRoot/Margin/MainVBox/CardsRow/CardHector/Margin/VBox/MediaRow/SpriteBox/SubViewportContainer/SubViewport/HectorVisual
@onready var btn_back: Button = $UILayer/SelectRoot/Margin/MainVBox/BottomRow/BtnBack
@onready var btn_confirm: Button = $UILayer/SelectRoot/Margin/MainVBox/BottomRow/BtnConfirm

var _time: float = 0.0
var _entity_base_y: float = 520.0
var _selected_id: String = "marcos"
var _selection_open: bool = false
var _confirming: bool = false
var _anim_accum: float = 0.0
var _dir_accum: float = 0.0
var _dirs: Array[String] = ["down", "right", "up", "left"]


func _ready() -> void:
	AudioManager.stop_alarm_loop()
	AudioManager.set_ambient("void")

	select_root.visible = false
	select_root.modulate.a = 0.0

	marcos_visual.preview_character_id = "marcos"
	marcos_visual.preview_outfit_state = "dressed_with_shoes"
	marcos_visual.preview_show_backpack = false
	marcos_visual.refresh()

	hector_visual.preview_character_id = "hector"
	hector_visual.preview_outfit_state = "dressed_with_shoes"
	hector_visual.preview_show_backpack = false
	hector_visual.refresh()

	btn_pick_marcos.pressed.connect(func() -> void: _select_card("marcos"))
	btn_pick_hector.pressed.connect(func() -> void: _select_card("hector"))
	card_marcos.gui_input.connect(func(ev: InputEvent) -> void: _on_card_gui_input(ev, "marcos"))
	card_hector.gui_input.connect(func(ev: InputEvent) -> void: _on_card_gui_input(ev, "hector"))
	btn_back.pressed.connect(_on_back_pressed)
	btn_confirm.pressed.connect(_on_confirm_pressed)

	_update_card_styles()

	entity_anchor.position = Vector2(960.0, _entity_base_y)
	await get_tree().create_timer(0.35).timeout
	await DialogueManager.play_and_wait("intro")
	_open_selection_ui()


func _process(delta: float) -> void:
	_time += delta
	entity_anchor.position.y = _entity_base_y + sin(_time * 1.9) * 14.0
	entity_light.energy = 1.25 + 0.25 * sin(_time * 2.5)

	if _selection_open:
		_dir_accum += delta * 0.42
		var col_idle: int = 1 if int(floor(_time * 1.2)) % 2 == 1 else 0
		var rot_dir: String = _dirs[int(floor(_dir_accum)) % _dirs.size()]

		if _selected_id == "marcos":
			var m_count: int = marcos_visual.get_walk_frame_count()
			_anim_accum += delta * (10.5 if m_count >= 8 else 7.2)
			marcos_visual.set_direction_from_name(rot_dir)
			marcos_visual.set_frame_column(2 + (int(floor(_anim_accum)) % m_count))
			hector_visual.set_direction_from_name("down")
			hector_visual.set_frame_column(col_idle)
		else:
			var h_count: int = hector_visual.get_walk_frame_count()
			_anim_accum += delta * (10.5 if h_count >= 8 else 7.2)
			hector_visual.set_direction_from_name(rot_dir)
			hector_visual.set_frame_column(2 + (int(floor(_anim_accum)) % h_count))
			marcos_visual.set_direction_from_name("down")
			marcos_visual.set_frame_column(col_idle)


func _unhandled_input(event: InputEvent) -> void:
	if not _selection_open or _confirming or DialogueManager.is_active or SceneManager.is_transitioning:
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		_select_card("marcos")
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_select_card("hector")
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_confirm_pressed()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_card_gui_input(event: InputEvent, char_id: String) -> void:
	if event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			if mev.double_click:
				_select_card(char_id)
				_on_confirm_pressed()
			else:
				_select_card(char_id)


func _open_selection_ui() -> void:
	_selection_open = true
	select_root.visible = true
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(entity_anchor, "position:y", 176.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(entity_sprite, "scale", Vector2(0.82, 0.82), 0.55).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(entity_sprite, "modulate:a", 0.72, 0.55)
	tw.tween_property(select_root, "modulate:a", 1.0, 0.45)
	_entity_base_y = 176.0


func _select_card(char_id: String) -> void:
	if _selected_id == char_id:
		return
	_selected_id = char_id
	AudioManager.play_ui_hover()
	_update_card_styles()


func _make_card_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.065, 0.095, 0.19, 0.94) if selected else Color(0.04, 0.052, 0.105, 0.88)
	sb.border_color = Color(0.42, 0.92, 1.0, 1.0) if selected else Color(0.32, 0.40, 0.58, 0.65)
	sb.border_width_left = 4 if selected else 2
	sb.border_width_top = 4 if selected else 2
	sb.border_width_right = 4 if selected else 2
	sb.border_width_bottom = 4 if selected else 2
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	return sb


func _update_card_styles() -> void:
	var m_sel: bool = (_selected_id == "marcos")
	card_marcos.add_theme_stylebox_override("panel", _make_card_style(m_sel))
	card_hector.add_theme_stylebox_override("panel", _make_card_style(not m_sel))
	btn_pick_marcos.text = "✓ Marcos seleccionado" if m_sel else "Elegir a Marcos"
	btn_pick_hector.text = "✓ Héctor seleccionado" if (not m_sel) else "Elegir a Héctor"
	var chosen_name: String = "Marcos" if m_sel else "Héctor"
	btn_confirm.text = "Despertar como %s →" % chosen_name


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
	_selection_open = false
	AudioManager.play_ui_confirm()

	GameState.select_character(_selected_id)
	GameState.save_game()

	_entity_base_y = 520.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(select_root, "modulate:a", 0.0, 0.35)
	tw.tween_property(entity_anchor, "position:y", 520.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(entity_sprite, "scale", Vector2(1.55, 1.55), 0.55)
	tw.tween_property(entity_sprite, "modulate:a", 1.0, 0.45)
	await tw.finished
	select_root.visible = false

	await DialogueManager.play_and_wait("outro")
	AudioManager.play_arcane_swell()
	SceneManager.change_scene(
		GameState.get_starting_bedroom_scene(),
		"bed_wakeup",
		SceneManager.TransitionStyle.FADE,
		"down"
	)
