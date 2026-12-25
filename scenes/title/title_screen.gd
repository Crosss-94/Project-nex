extends Node2D

## NEX Title Screen — Isla A1 Panorama, Live Core/Gem Atmosphere & Main Menu.

const CORE_BEAM_PIXEL_POS: Vector2 = Vector2(1446.0, 510.0)
const NEX_GEM_PIXEL_POS: Vector2 = Vector2(902.0, 266.0)
const BG_CENTER: Vector2 = Vector2(960.0, 540.0)
const BG_SCALE: float = 1.03
const PARALLAX_MAX_OFFSET: Vector2 = Vector2(18.0, 10.0)

const COLOR_BTN_NORMAL: Color = Color(0.84, 0.91, 0.98, 0.92)
const COLOR_BTN_ACTIVE: Color = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_BTN_CONTINUE_READY: Color = Color(0.76, 0.96, 1.0, 0.98)
const COLOR_BTN_DISABLED: Color = Color(0.46, 0.53, 0.62, 0.72)

@onready var parallax_layer: Node2D = $ParallaxLayer
@onready var bg_sprite: Sprite2D = $ParallaxLayer/BackgroundSprite
@onready var core_beam_light: PointLight2D = $ParallaxLayer/CoreBeamLight
@onready var nex_gem_light: PointLight2D = $ParallaxLayer/NexGemLight
@onready var core_sparks: GPUParticles2D = $ParallaxLayer/CoreSparks
@onready var shooting_star: Line2D = $SkyEffectsLayer/ShootingStar

@onready var banner_container: Control = $UILayer/Root/StartBanner
@onready var banner_panel: PanelContainer = $UILayer/Root/StartBanner/BannerHBox/BannerPanel
@onready var banner_label: Label = $UILayer/Root/StartBanner/BannerHBox/BannerPanel/BannerLabel
@onready var banner_left_bracket: Control = $UILayer/Root/StartBanner/BannerHBox/LeftBracket
@onready var banner_right_bracket: Control = $UILayer/Root/StartBanner/BannerHBox/RightBracket

@onready var menu_outer: PanelContainer = $UILayer/Root/MenuPanel
@onready var btn_new_game: Button = $UILayer/Root/MenuPanel/InnerFrame/Margin/MenuVBox/BtnNewGame
@onready var btn_continue: Button = $UILayer/Root/MenuPanel/InnerFrame/Margin/MenuVBox/BtnContinue
@onready var btn_options: Button = $UILayer/Root/MenuPanel/InnerFrame/Margin/MenuVBox/BtnOptions
@onready var btn_credits: Button = $UILayer/Root/MenuPanel/InnerFrame/Margin/MenuVBox/BtnCredits
@onready var btn_quit: Button = $UILayer/Root/MenuPanel/InnerFrame/Margin/MenuVBox/BtnQuit

@onready var crystal_cursor: Control = $UILayer/Root/CrystalCursor
@onready var cursor_glow: TextureRect = $UILayer/Root/CrystalCursor/CursorGlow
@onready var active_arrow: Polygon2D = $UILayer/Root/ActiveArrow

@onready var options_menu: Control = $ModalLayer/OptionsMenu
@onready var credits_panel: Control = $ModalLayer/CreditsPanel

var _buttons: Array[Button] = []
var _selected_index: int = 0
var _menu_focused: bool = false
var _modal_open: bool = false
var _transitioning_out: bool = false
var _input_ready: bool = false
var _save_available: bool = false

var _time: float = 0.0
var _target_parallax: Vector2 = Vector2.ZERO
var _current_parallax: Vector2 = Vector2.ZERO
var _cursor_y: float = 0.0
var _cursor_initialized: bool = false

# Shooting star runtime state
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _star_cooldown: float = 4.2
var _star_active: bool = false
var _star_elapsed: float = 0.0
var _star_duration: float = 0.65
var _star_start: Vector2 = Vector2.ZERO
var _star_dir: Vector2 = Vector2.ZERO
var _star_speed: float = 680.0

var _style_btn_idle: StyleBoxFlat = null
var _style_btn_active: StyleBoxFlat = null


func _ready() -> void:
	_rng.randomize()
	_stop_prologue_audio()
	_ensure_bg_texture()
	_setup_button_styles()

	_buttons = [
		btn_new_game,
		btn_continue,
		btn_options,
		btn_credits,
		btn_quit,
	]

	_refresh_continue_state()
	_selected_index = 1 if _save_available else 0
	_wire_signals()
	_update_menu_visuals()
	_position_bg_lights(Vector2.ZERO)

	shooting_star.visible = false

	# Position cursor on the first valid item immediately after layout
	call_deferred("_snap_cursor_to_selected")

	await get_tree().create_timer(0.18).timeout
	_input_ready = true


func _ensure_bg_texture() -> void:
	if bg_sprite.texture != null:
		return
	const BG_PATH: String = "res://assets/environments/title_screen_a1_bg.png"
	if FileAccess.file_exists(BG_PATH):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(BG_PATH))
		if img != null and not img.is_empty():
			bg_sprite.texture = ImageTexture.create_from_image(img)


func _stop_prologue_audio() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("stop_alarm_loop"):
			am.call("stop_alarm_loop")
		if am.has_method("set_ambient"):
			am.call("set_ambient", "void")


func _setup_button_styles() -> void:
	_style_btn_idle = StyleBoxFlat.new()
	_style_btn_idle.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_btn_idle.content_margin_left = 44.0
	_style_btn_idle.content_margin_right = 18.0
	_style_btn_idle.content_margin_top = 4.0
	_style_btn_idle.content_margin_bottom = 4.0

	_style_btn_active = StyleBoxFlat.new()
	_style_btn_active.bg_color = Color(0.16, 0.28, 0.38, 0.42)
	_style_btn_active.border_width_left = 3
	_style_btn_active.border_color = NexPanel.COLOR_GOLD
	_style_btn_active.set_corner_radius_all(0)
	_style_btn_active.content_margin_left = 44.0
	_style_btn_active.content_margin_right = 18.0
	_style_btn_active.content_margin_top = 4.0
	_style_btn_active.content_margin_bottom = 4.0
	if banner_panel != null:
		NexPanel.apply_to_panel(banner_panel, true, 24.0, 8.0, false)
	if menu_outer != null:
		NexPanel.apply_to_panel(menu_outer, false, 14.0, 12.0, true)


func _wire_signals() -> void:
	for idx in range(_buttons.size()):
		var btn: Button = _buttons[idx]
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(idx))
		btn.pressed.connect(_on_button_pressed.bind(idx))

	banner_panel.gui_input.connect(_on_banner_gui_input)
	if options_menu.has_signal("closed"):
		options_menu.connect("closed", _on_modal_closed)
	if credits_panel.has_signal("closed"):
		credits_panel.connect("closed", _on_modal_closed)


func _refresh_continue_state() -> void:
	_save_available = _check_has_save()
	btn_continue.disabled = not _save_available
	btn_continue.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if _save_available else Control.CURSOR_ARROW
	)


func _check_has_save() -> bool:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("has_save"):
		return bool(sm.call("has_save"))
	return FileAccess.file_exists("user://save_slot_0.json")


func _process(delta: float) -> void:
	_time += delta

	# 1. Smooth cursor parallax (±18 px X, ±10 px Y; background scaled 1.03 -> 0 black edges)
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0:
		var m_norm: Vector2 = (get_viewport().get_mouse_position() / vp_size) - Vector2(0.5, 0.5)
		_target_parallax = m_norm.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) * 2.0
	_current_parallax = _current_parallax.lerp(_target_parallax, clampf(delta * 4.2, 0.0, 1.0))

	var bg_offset: Vector2 = -Vector2(
		_current_parallax.x * PARALLAX_MAX_OFFSET.x,
		_current_parallax.y * PARALLAX_MAX_OFFSET.y
	)
	bg_sprite.position = BG_CENTER + bg_offset
	_position_bg_lights(bg_offset)

	# 2. Living cyan pulse on Core beam & NEX center blue gem
	core_beam_light.energy = 0.62 + 0.24 * sin(_time * 2.15) + 0.07 * sin(_time * 5.4)
	core_beam_light.texture_scale = 3.15 + 0.14 * sin(_time * 1.6)
	nex_gem_light.energy = 0.58 + 0.26 * sin(_time * 2.65 + 0.9)
	nex_gem_light.texture_scale = 1.52 + 0.08 * sin(_time * 2.65 + 0.9)

	# 3. Periodic shooting star across the upper night sky
	_update_shooting_star(delta)

	# 4. Pulsing cyan banner ("PULSA ENTER PARA COMENZAR")
	var banner_wave: float = 0.5 + 0.5 * sin(_time * 2.8)
	if _menu_focused:
		banner_container.modulate.a = 0.78 + 0.12 * banner_wave
	else:
		banner_container.modulate.a = 0.76 + 0.24 * banner_wave
	banner_label.modulate = Color(
		0.88 + 0.12 * banner_wave,
		0.96 + 0.04 * banner_wave,
		1.0,
		1.0
	)
	var bracket_a: float = 0.65 + 0.35 * banner_wave
	banner_left_bracket.modulate.a = bracket_a
	banner_right_bracket.modulate.a = bracket_a

	# 5. Smooth glowing cyan crystal cursor & playhead arrow tracking
	_update_cursor_tracking(delta)


func _position_bg_lights(bg_offset: Vector2) -> void:
	var core_pos: Vector2 = BG_CENTER + bg_offset + (CORE_BEAM_PIXEL_POS - BG_CENTER) * BG_SCALE
	var gem_pos: Vector2 = BG_CENTER + bg_offset + (NEX_GEM_PIXEL_POS - BG_CENTER) * BG_SCALE
	core_beam_light.position = core_pos
	core_sparks.position = core_pos + Vector2(0.0, 26.0)
	nex_gem_light.position = gem_pos


func _update_shooting_star(delta: float) -> void:
	if not _star_active:
		_star_cooldown -= delta
		if _star_cooldown <= 0.0:
			_star_active = true
			_star_elapsed = 0.0
			_star_duration = _rng.randf_range(0.55, 0.85)
			_star_start = Vector2(_rng.randf_range(120.0, 740.0), _rng.randf_range(34.0, 155.0))
			_star_dir = Vector2(_rng.randf_range(0.86, 0.94), _rng.randf_range(0.32, 0.48)).normalized()
			_star_speed = _rng.randf_range(540.0, 760.0)
			shooting_star.visible = true
		return

	_star_elapsed += delta
	var t: float = _star_elapsed / maxf(_star_duration, 0.01)
	if t >= 1.0:
		_star_active = false
		shooting_star.visible = false
		_star_cooldown = _rng.randf_range(5.5, 11.5)
		return

	var head: Vector2 = _star_start + _star_dir * (_star_speed * _star_elapsed)
	var tail_len: float = lerpf(24.0, 118.0, sin(t * PI))
	var tail: Vector2 = head - _star_dir * tail_len
	shooting_star.points = PackedVector2Array([tail, head])
	shooting_star.modulate.a = sin(t * PI) * 0.88


func _snap_cursor_to_selected() -> void:
	var btn: Button = _get_selected_button()
	if btn == null:
		return
	var target_y: float = btn.global_position.y + btn.size.y * 0.5
	_cursor_y = target_y
	_cursor_initialized = true
	_apply_cursor_positions(target_y)


func _update_cursor_tracking(delta: float) -> void:
	var btn: Button = _get_selected_button()
	if btn == null:
		return
	var target_y: float = btn.global_position.y + btn.size.y * 0.5
	if not _cursor_initialized:
		_cursor_y = target_y
		_cursor_initialized = true
	else:
		_cursor_y = lerpf(_cursor_y, target_y, clampf(delta * 18.0, 0.0, 1.0))
	_apply_cursor_positions(_cursor_y)


func _apply_cursor_positions(center_y: float) -> void:
	var bob_x: float = sin(_time * 4.2) * 3.0
	var shimmer: float = 0.78 + 0.22 * sin(_time * 5.0)
	crystal_cursor.position = Vector2(
		menu_outer.global_position.x - 10.0 + bob_x,
		center_y
	)
	cursor_glow.modulate.a = 0.55 + 0.35 * shimmer
	var c_scale: float = 0.96 + 0.07 * shimmer
	crystal_cursor.scale = Vector2(c_scale, c_scale)

	active_arrow.position = Vector2(
		menu_outer.global_position.x + 36.0 + bob_x * 0.45,
		center_y
	)
	active_arrow.modulate.a = 0.95 if _menu_focused else (0.72 + 0.22 * shimmer)


func _unhandled_input(event: InputEvent) -> void:
	if not _input_ready or _modal_open or _transitioning_out:
		return
	var sm_scene: Node = get_node_or_null("/root/SceneManager")
	if sm_scene != null and bool(sm_scene.get("is_transitioning")):
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode == KEY_UP or kev.keycode == KEY_W:
			get_viewport().set_input_as_handled()
			_activate_menu(false)
			_move_selection(-1)
		elif kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
			get_viewport().set_input_as_handled()
			_activate_menu(false)
			_move_selection(1)
		elif kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			if not _menu_focused:
				_activate_menu(true)
			else:
				_execute_button(_selected_index)
		elif kev.keycode == KEY_ESCAPE:
			if _menu_focused:
				get_viewport().set_input_as_handled()
				_menu_focused = false
				_play_cancel()
				_update_menu_visuals()
	elif event is InputEventJoypadButton:
		var jev: InputEventJoypadButton = event as InputEventJoypadButton
		if not jev.pressed:
			return
		if jev.button_index == JOY_BUTTON_DPAD_UP:
			get_viewport().set_input_as_handled()
			_activate_menu(false)
			_move_selection(-1)
		elif jev.button_index == JOY_BUTTON_DPAD_DOWN:
			get_viewport().set_input_as_handled()
			_activate_menu(false)
			_move_selection(1)
		elif jev.button_index == JOY_BUTTON_A or jev.button_index == JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			if not _menu_focused:
				_activate_menu(true)
			else:
				_execute_button(_selected_index)


func _on_banner_gui_input(event: InputEvent) -> void:
	if not _input_ready or _modal_open or _transitioning_out:
		return
	if event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			if not _menu_focused:
				_activate_menu(true)
			else:
				_execute_button(_selected_index)


func _activate_menu(play_sfx: bool) -> void:
	if _menu_focused:
		return
	_menu_focused = true
	if play_sfx:
		_play_confirm()
	_update_menu_visuals()
	var tw: Tween = create_tween()
	menu_outer.pivot_offset = menu_outer.size * 0.5
	tw.tween_property(menu_outer, "scale", Vector2(1.02, 1.02), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(menu_outer, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _move_selection(dir: int) -> void:
	var count: int = _buttons.size()
	var next_idx: int = _selected_index
	for _step in range(count):
		next_idx = posmod(next_idx + dir, count)
		if not _buttons[next_idx].disabled:
			break
	if next_idx != _selected_index:
		_selected_index = next_idx
		_play_hover()
		_update_menu_visuals()


func _on_button_mouse_entered(idx: int) -> void:
	if _modal_open or _transitioning_out:
		return
	if idx < 0 or idx >= _buttons.size() or _buttons[idx].disabled:
		return
	_menu_focused = true
	if _selected_index != idx:
		_selected_index = idx
		_play_hover()
	_update_menu_visuals()


func _on_button_pressed(idx: int) -> void:
	if not _input_ready or _modal_open or _transitioning_out:
		return
	if idx < 0 or idx >= _buttons.size() or _buttons[idx].disabled:
		return
	_menu_focused = true
	_selected_index = idx
	_update_menu_visuals()
	_execute_button(idx)


func _get_selected_button() -> Button:
	if _selected_index >= 0 and _selected_index < _buttons.size():
		return _buttons[_selected_index]
	return btn_new_game


func _update_menu_visuals() -> void:
	for idx in range(_buttons.size()):
		var btn: Button = _buttons[idx]
		var is_sel: bool = (idx == _selected_index) and not btn.disabled

		if btn.disabled:
			btn.add_theme_stylebox_override("normal", _style_btn_idle)
			btn.add_theme_stylebox_override("hover", _style_btn_idle)
			btn.add_theme_stylebox_override("pressed", _style_btn_idle)
			btn.add_theme_stylebox_override("disabled", _style_btn_idle)
			btn.add_theme_color_override("font_disabled_color", COLOR_BTN_DISABLED)
			continue

		var active_style: StyleBoxFlat = _style_btn_active if is_sel else _style_btn_idle
		btn.add_theme_stylebox_override("normal", active_style)
		btn.add_theme_stylebox_override("hover", _style_btn_active)
		btn.add_theme_stylebox_override("pressed", _style_btn_active)

		var base_col: Color = COLOR_BTN_CONTINUE_READY if idx == 1 else COLOR_BTN_NORMAL
		var col: Color = COLOR_BTN_ACTIVE if is_sel else base_col
		btn.add_theme_color_override("font_color", col)
		btn.add_theme_color_override("font_hover_color", COLOR_BTN_ACTIVE)
		btn.add_theme_color_override("font_pressed_color", Color(0.68, 0.96, 1.0, 1.0))


func _execute_button(idx: int) -> void:
	match idx:
		0:
			_action_new_game()
		1:
			_action_continue()
		2:
			_action_open_options()
		3:
			_action_open_credits()
		4:
			_action_quit()


func _get_arcane_transition_style(scene_mgr: Node) -> int:
	if scene_mgr != null:
		var scr: Script = scene_mgr.get_script() as Script
		if scr != null:
			var cmap: Dictionary = scr.get_script_constant_map()
			var ts: Variant = cmap.get("TransitionStyle", null)
			if ts is Dictionary and (ts as Dictionary).has("ARCANE"):
				return int((ts as Dictionary)["ARCANE"])
	return 6


func _action_new_game() -> void:
	if _transitioning_out:
		return
	_transitioning_out = true
	_play_confirm()
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reset_new_game"):
		gs.call("reset_new_game")
	var om: Node = get_node_or_null("/root/ObjectiveManager")
	if om != null and om.has_method("reset"):
		om.call("reset")
	var scene_mgr: Node = get_node_or_null("/root/SceneManager")
	if scene_mgr != null and scene_mgr.has_method("change_scene"):
		scene_mgr.call(
			"change_scene",
			"res://scenes/character_creation/spectral_creation.tscn",
			"default",
			_get_arcane_transition_style(scene_mgr)
		)


func _action_continue() -> void:
	if _transitioning_out or not _save_available:
		return
	var gs: Node = get_node_or_null("/root/GameState")
	var sm: Node = get_node_or_null("/root/SaveManager")
	var payload: Dictionary = { "ok": false }
	if sm != null and sm.has_method("load_game"):
		var res: Variant = sm.call("load_game")
		if res is Dictionary:
			payload = res as Dictionary
	elif gs != null and gs.has_method("load_game") and bool(gs.call("load_game")):
		var gs_path: String = str(gs.get("current_scene_path"))
		var gs_spawn: String = str(gs.get("last_spawn_id"))
		payload = {
			"ok": true,
			"scene_path": gs_path,
			"spawn_id": gs_spawn,
			"is_3d": gs_path.contains("/world_a1/"),
			"player_pos_3d": Vector3.ZERO,
			"has_pos_3d": false,
			"facing": "down",
		}

	if not bool(payload.get("ok", false)):
		_play_cancel()
		_refresh_continue_state()
		_selected_index = 0
		_update_menu_visuals()
		return

	_transitioning_out = true
	_play_confirm()

	var scene_path: String = str(payload.get("scene_path", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		if gs != null and gs.has_method("get_starting_bedroom_scene"):
			scene_path = str(gs.call("get_starting_bedroom_scene"))
		else:
			scene_path = "res://scenes/prologue/bedroom_marcos.tscn"
	var spawn_id: String = str(payload.get("spawn_id", "default"))
	var facing: String = str(payload.get("facing", "down"))
	var is_3d: bool = bool(payload.get("is_3d", scene_path.contains("/world_a1/")))
	var pos_3d: Vector3 = payload.get("player_pos_3d", Vector3.ZERO) as Vector3 if payload.get("player_pos_3d") is Vector3 else Vector3.ZERO
	var has_pos_3d: bool = bool(payload.get("has_pos_3d", false))

	var scene_mgr: Node = get_node_or_null("/root/SceneManager")
	if scene_mgr != null:
		var arcane_style: int = _get_arcane_transition_style(scene_mgr)
		if is_3d and scene_mgr.has_method("change_scene_3d"):
			scene_mgr.call(
				"change_scene_3d",
				scene_path,
				spawn_id,
				pos_3d,
				has_pos_3d,
				arcane_style,
				facing
			)
		elif scene_mgr.has_method("change_scene"):
			scene_mgr.call(
				"change_scene",
				scene_path,
				spawn_id,
				arcane_style,
				facing
			)


func _action_open_options() -> void:
	if _modal_open:
		return
	_modal_open = true
	_play_confirm()
	if options_menu.has_method("open"):
		options_menu.call("open")


func _action_open_credits() -> void:
	if _modal_open:
		return
	_modal_open = true
	_play_confirm()
	if credits_panel.has_method("open"):
		credits_panel.call("open")


func _on_modal_closed() -> void:
	_modal_open = false
	_refresh_continue_state()
	if _buttons[_selected_index].disabled:
		_selected_index = 0
	_update_menu_visuals()


func _action_quit() -> void:
	if _transitioning_out:
		return
	_transitioning_out = true
	_play_cancel()
	await get_tree().create_timer(0.14).timeout
	get_tree().quit()


func _play_hover() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_hover"):
		am.call("play_ui_hover")


func _play_confirm() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_confirm"):
		am.call("play_ui_confirm")


func _play_cancel() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_cancel"):
		am.call("play_ui_cancel")
