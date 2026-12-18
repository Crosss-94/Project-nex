extends Control

signal advance_requested

@onready var speaker_panel: NinePatchRect = $CenterContainer/BoxRoot/SpeakerBadge
@onready var speaker_label: Label = $CenterContainer/BoxRoot/SpeakerBadge/SpeakerLabel
@onready var text_label: RichTextLabel = $CenterContainer/BoxRoot/BodyFrame/MarginContainer/TextLabel
@onready var continue_arrow: TextureRect = $CenterContainer/BoxRoot/BodyFrame/ContinueArrow

var _full_text: String = ""
var _visible_chars: float = 0.0
var _is_typing: bool = false
var _voice_type: String = "player"
var _last_blip_char: int = -1
var _arrow_time: float = 0.0
var _arrow_base_y: float = 0.0
var _input_cooldown: float = 0.0

const CHARS_PER_SEC: float = 46.0


func _ready() -> void:
	_arrow_base_y = continue_arrow.position.y
	continue_arrow.visible = false


func show_line(speaker: String, body_text: String, voice_type: String = "player") -> void:
	_full_text = body_text
	_voice_type = voice_type
	_visible_chars = 0.0
	_last_blip_char = -1
	_is_typing = true
	_input_cooldown = 0.10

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

	if _is_typing:
		_visible_chars += CHARS_PER_SEC * delta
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
		continue_arrow.position.y = _arrow_base_y + sin(_arrow_time) * 2.0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_cooldown > 0.0:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if _is_typing:
			_is_typing = false
			text_label.visible_characters = -1
			continue_arrow.visible = true
		else:
			AudioManager.play_ui_hover()
			advance_requested.emit()
