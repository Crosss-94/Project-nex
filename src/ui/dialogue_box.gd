extends Control

signal advance_requested

const NORMAL_FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/nex_panel_frame.png")
const SPEAKER_FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/nex_panel_compact.png")
const SHOUT_FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/shout_dialogue_frame.png")

@onready var box_root: Control = $CenterContainer/BoxRoot
@onready var body_frame: NinePatchRect = $CenterContainer/BoxRoot/BodyFrame
@onready var speaker_panel: NinePatchRect = $CenterContainer/BoxRoot/SpeakerBadge
@onready var speaker_label: Label = $CenterContainer/BoxRoot/SpeakerBadge/SpeakerLabel
@onready var text_label: RichTextLabel = $CenterContainer/BoxRoot/BodyFrame/MarginContainer/TextLabel
@onready var continue_arrow: TextureRect = $CenterContainer/BoxRoot/BodyFrame/ContinueArrow

var _full_text: String = ""
var _visible_chars: float = 0.0
var _is_typing: bool = false
var _voice_type: String = "player"
var _is_shout: bool = false
var _is_rage: bool = false
var _last_blip_char: int = -1
var _arrow_time: float = 0.0
var _arrow_base_y: float = 0.0
var _input_cooldown: float = 0.0
var _shake_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const CHARS_PER_SEC: float = 48.0


func _ready() -> void:
	_rng.randomize()
	_arrow_base_y = continue_arrow.position.y
	continue_arrow.visible = false
	if body_frame != null:
		body_frame.texture = NORMAL_FRAME_TEX
		body_frame.patch_margin_left = 22
		body_frame.patch_margin_top = 22
		body_frame.patch_margin_right = 22
		body_frame.patch_margin_bottom = 22
	if speaker_panel != null:
		speaker_panel.texture = SPEAKER_FRAME_TEX
		speaker_panel.patch_margin_left = 12
		speaker_panel.patch_margin_top = 12
		speaker_panel.patch_margin_right = 12
		speaker_panel.patch_margin_bottom = 12


func show_line(speaker: String, body_text: String, voice_type: String = "player", style: String = "normal") -> void:
	_full_text = body_text
	_voice_type = voice_type
	_is_shout = (style == "shout" or style == "shout_rage")
	_is_rage = (style == "shout_rage")
	_visible_chars = 0.0
	_last_blip_char = -1
	_is_typing = true
	_input_cooldown = 0.12

	# Apply normal vs. comic-expressive spiky shout / intense rage frame!
	if _is_shout:
		body_frame.texture = SHOUT_FRAME_TEX
		body_frame.patch_margin_left = 24
		body_frame.patch_margin_top = 24
		body_frame.patch_margin_right = 24
		body_frame.patch_margin_bottom = 24
		body_frame.modulate = Color(1.25, 0.72, 0.72, 1.0) if _is_rage else Color.WHITE
		speaker_panel.modulate = Color(1.45, 0.40, 0.35, 1.0) if _is_rage else Color(1.25, 0.62, 0.55, 1.0)
		text_label.add_theme_font_size_override("normal_font_size", 42 if _is_rage else 38)
		text_label.add_theme_color_override("default_color", Color(1.0, 0.86, 0.42, 1.0) if _is_rage else Color(1.0, 0.94, 0.72, 1.0))
		_shake_timer = 0.78 if _is_rage else 0.42
		box_root.pivot_offset = box_root.size * 0.5
		box_root.scale = Vector2(1.14, 1.14) if _is_rage else Vector2(1.08, 1.08)
		var tw: Tween = create_tween()
		tw.tween_property(box_root, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		body_frame.texture = NORMAL_FRAME_TEX
		body_frame.patch_margin_left = 22
		body_frame.patch_margin_top = 22
		body_frame.patch_margin_right = 22
		body_frame.patch_margin_bottom = 22
		body_frame.modulate = Color.WHITE
		speaker_panel.modulate = Color.WHITE
		text_label.add_theme_font_size_override("normal_font_size", 32)
		text_label.add_theme_color_override("default_color", Color(0.945, 0.961, 0.980, 1.0))
		_shake_timer = 0.0
		box_root.scale = Vector2.ONE
		body_frame.position.x = 0.0

	if speaker.is_empty():
		speaker_panel.visible = false
	else:
		speaker_panel.visible = true
		speaker_label.text = speaker
		match voice_type:
			"spectral":
				speaker_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
			"npc":
				speaker_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.52))
			"shout":
				speaker_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
			_:
				speaker_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))

	text_label.text = body_text
	text_label.visible_characters = 0
	continue_arrow.visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if _input_cooldown > 0.0:
		_input_cooldown = maxf(0.0, _input_cooldown - delta)

	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var max_t: float = 0.78 if _is_rage else 0.42
		var base_amp: float = 20.0 if _is_rage else 11.0
		var amp: float = base_amp * (_shake_timer / max_t)
		body_frame.position.x = _rng.randf_range(-amp, amp)
	else:
		body_frame.position.x = 0.0

	if _is_typing:
		var speed_mult: float = 1.9 if DialogueManager.text_speed == "fast" else 1.0
		var rate: float = CHARS_PER_SEC * speed_mult * (1.35 if _is_shout else 1.0)
		_visible_chars += rate * delta
		var current_int: int = mini(int(_visible_chars), _full_text.length())
		text_label.visible_characters = current_int
		if current_int > _last_blip_char and current_int > 0:
			var ch: String = _full_text[current_int - 1]
			if ch != " " and ch != "." and ch != "," and (current_int - _last_blip_char >= 2):
				AudioManager.play_voice_blip(_voice_type)
				_last_blip_char = current_int
		if current_int >= _full_text.length():
			_is_typing = false
			continue_arrow.visible = true
	else:
		_arrow_time += delta * 5.2
		continue_arrow.position.y = _arrow_base_y + sin(_arrow_time) * 4.0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_cooldown > 0.0:
		return
	var pressed: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
	if event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		if _is_typing:
			_is_typing = false
			text_label.visible_characters = -1
			continue_arrow.visible = true
		else:
			AudioManager.play_ui_hover()
			advance_requested.emit()
