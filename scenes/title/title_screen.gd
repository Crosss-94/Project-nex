extends Control

@onready var logo_rect: TextureRect = $CenterOverlay/VBox/LogoContainer/LogoRect
@onready var fox_emblem: TextureRect = $FoxEmblem
@onready var btn_new: Button = $CenterOverlay/VBox/MenuPanel/MenuVBox/BtnNewGame
@onready var btn_continue: Button = $CenterOverlay/VBox/MenuPanel/MenuVBox/BtnContinue
@onready var btn_controls: Button = $CenterOverlay/VBox/MenuPanel/MenuVBox/BtnControls
@onready var btn_quit: Button = $CenterOverlay/VBox/MenuPanel/MenuVBox/BtnQuit
@onready var controls_modal: PanelContainer = $ControlsModal
@onready var btn_close_controls: Button = $ControlsModal/Margin/VBox/BtnCloseControls
@onready var stars_container: Node2D = $ParallaxStars

var _time: float = 0.0
var _logo_base_y: float = 0.0
var _stars: Array[Dictionary] = []


func _ready() -> void:
	AudioManager.stop_alarm_loop()
	AudioManager.set_ambient("void")

	_logo_base_y = logo_rect.position.y
	controls_modal.visible = false

	btn_continue.disabled = not GameState.has_save()
	btn_new.pressed.connect(_on_new_game_pressed)
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_controls.pressed.connect(_on_controls_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	btn_close_controls.pressed.connect(_on_close_controls)

	for btn in [btn_new, btn_continue, btn_controls, btn_quit, btn_close_controls]:
		btn.mouse_entered.connect(func() -> void: AudioManager.play_ui_hover())
		btn.focus_entered.connect(func() -> void: AudioManager.play_ui_hover())

	_spawn_arcane_motes()
	btn_new.grab_focus()


func _spawn_arcane_motes() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 25025 # 25x25 km Radiomatic lore nod
	for _i in range(42):
		var dot: ColorRect = ColorRect.new()
		var sz: float = 2.0 if rng.randf() > 0.35 else 1.0
		dot.size = Vector2(sz, sz)
		var is_cyan: bool = rng.randf() > 0.45
		dot.color = Color(0.45, 0.90, 1.0, rng.randf_range(0.35, 0.85)) if is_cyan else Color(0.75, 0.56, 1.0, rng.randf_range(0.30, 0.75))
		var start_pos: Vector2 = Vector2(rng.randf_range(0.0, 640.0), rng.randf_range(0.0, 360.0))
		dot.position = start_pos
		stars_container.add_child(dot)
		_stars.append({
			"node": dot,
			"speed": rng.randf_range(6.0, 20.0),
			"phase": rng.randf_range(0.0, TAU),
			"base_x": start_pos.x,
		})


func _process(delta: float) -> void:
	_time += delta
	logo_rect.position.y = _logo_base_y + sin(_time * 1.9) * 3.0
	fox_emblem.modulate.a = 0.24 + 0.08 * sin(_time * 1.4)

	for item in _stars:
		var n: ColorRect = item["node"]
		n.position.y -= float(item["speed"]) * delta
		n.position.x = float(item["base_x"]) + sin(_time * 1.3 + float(item["phase"])) * 5.0
		if n.position.y < -4.0:
			n.position.y = 364.0


func _unhandled_input(event: InputEvent) -> void:
	if controls_modal.visible and event.is_action_pressed("cancel"):
		_on_close_controls()
		get_viewport().set_input_as_handled()


func _on_new_game_pressed() -> void:
	if SceneManager.is_transitioning:
		return
	AudioManager.play_ui_confirm()
	GameState.reset_new_game()
	SceneManager.change_scene(
		"res://scenes/character_creation/spectral_creation.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)


func _on_continue_pressed() -> void:
	if SceneManager.is_transitioning:
		return
	if GameState.load_game():
		AudioManager.play_ui_confirm()
		SceneManager.change_scene(
			GameState.current_scene_path,
			GameState.last_spawn_id,
			SceneManager.TransitionStyle.ARCANE
		)


func _on_controls_pressed() -> void:
	AudioManager.play_ui_confirm()
	controls_modal.visible = true
	btn_close_controls.grab_focus()


func _on_close_controls() -> void:
	AudioManager.play_ui_cancel()
	controls_modal.visible = false
	btn_controls.grab_focus()


func _on_quit_pressed() -> void:
	AudioManager.play_ui_cancel()
	get_tree().quit()
