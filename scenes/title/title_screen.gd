extends Node2D

@onready var core_bg: Sprite2D = $ParallaxLayer/CoreBackground
@onready var core_light: PointLight2D = $ParallaxLayer/CoreLight
@onready var logo_anchor: Node2D = $LogoAnchor
@onready var logo_sprite: Sprite2D = $LogoAnchor/NexLogo
@onready var pulse_diamond: Polygon2D = $LogoAnchor/PulseDiamond

var _time: float = 0.0
var _starting: bool = false
var _input_ready: bool = false
var _target_parallax: Vector2 = Vector2.ZERO
var _current_parallax: Vector2 = Vector2.ZERO
var _core_base_pos: Vector2 = Vector2(960.0, 540.0)
var _logo_base_pos: Vector2 = Vector2(960.0, 500.0)


func _ready() -> void:
	AudioManager.stop_alarm_loop()
	AudioManager.set_ambient("void")
	_core_base_pos = core_bg.position
	_logo_base_pos = logo_anchor.position
	await get_tree().create_timer(0.28).timeout
	_input_ready = true


func _process(delta: float) -> void:
	_time += delta

	# Gentle cursor parallax for living depth
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0:
		var m_norm: Vector2 = (get_viewport().get_mouse_position() / vp_size) - Vector2(0.5, 0.5)
		_target_parallax = m_norm.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_current_parallax = _current_parallax.lerp(_target_parallax, clampf(delta * 4.5, 0.0, 1.0))

	core_bg.position = _core_base_pos - _current_parallax * Vector2(28.0, 18.0)
	core_light.position = core_bg.position
	core_light.energy = 1.15 + 0.35 * sin(_time * 1.9)

	logo_anchor.position = _logo_base_pos + _current_parallax * Vector2(14.0, 9.0) + Vector2(0.0, sin(_time * 1.6) * 7.0)
	logo_sprite.modulate = Color(1.0, 1.0, 1.0, 0.96 + 0.04 * sin(_time * 2.4))

	# Minimalist subtle pulsing crystal indicator (zero text!)
	var pulse: float = 0.38 + 0.55 * (sin(_time * 3.0) * 0.5 + 0.5)
	pulse_diamond.modulate.a = pulse
	var s: float = 0.9 + 0.16 * (sin(_time * 3.0) * 0.5 + 0.5)
	pulse_diamond.scale = Vector2(s, s)


func _unhandled_input(event: InputEvent) -> void:
	if not _input_ready or _starting or SceneManager.is_transitioning:
		return
	var triggered: bool = false
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode != KEY_ESCAPE and kev.keycode != KEY_F3:
			triggered = true
	elif event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			triggered = true
	elif event is InputEventJoypadButton:
		var jev: InputEventJoypadButton = event as InputEventJoypadButton
		if jev.pressed:
			triggered = true

	if triggered:
		get_viewport().set_input_as_handled()
		_begin_journey()


func _begin_journey() -> void:
	_starting = true
	AudioManager.play_ui_confirm()
	GameState.reset_new_game()
	SceneManager.change_scene(
		"res://scenes/character_creation/spectral_creation.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)
