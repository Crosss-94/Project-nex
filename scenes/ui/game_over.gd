extends Control

@onready var btn_restart: Button = $Center/Card/Margin/VBox/BtnRestart
@onready var card: PanelContainer = $Center/Card

var _input_enabled: bool = false
var _restarting: bool = false


func _ready() -> void:
	AudioManager.stop_alarm_loop()
	AudioManager.set_ambient("none")
	AudioManager.play_game_over_sting()

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.032, 0.055, 0.95)
	sb.border_color = Color(0.92, 0.24, 0.26, 0.90)
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 3
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	card.add_theme_stylebox_override("panel", sb)

	btn_restart.pressed.connect(_on_restart_pressed)
	btn_restart.disabled = true

	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.50).set_trans(Tween.TRANS_CUBIC)
	await tw.finished

	# Brief anti-accidental-press guard (~0.55s) before enabling Restart
	await get_tree().create_timer(0.35).timeout
	_input_enabled = true
	btn_restart.disabled = false
	btn_restart.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _input_enabled or _restarting or SceneManager.is_transitioning:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_restart_pressed()


func _on_restart_pressed() -> void:
	if _restarting or SceneManager.is_transitioning:
		return
	_restarting = true
	AudioManager.play_ui_confirm()
	GameState.reset_new_game()
	SceneManager.change_scene(
		"res://scenes/title/title_screen.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)
