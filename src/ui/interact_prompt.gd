extends Node2D

@onready var badge: Sprite2D = $Badge
@onready var action_label: Label = $ActionLabel

var _time: float = 0.0
var _shown: bool = false


func _ready() -> void:
	visible = false
	modulate.a = 0.0


func set_prompt_text(label_text: String) -> void:
	if action_label != null:
		action_label.text = label_text


func set_active(active: bool) -> void:
	if _shown == active:
		return
	_shown = active
	if active:
		visible = true
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0 if active else 0.0, 0.14)
	if not active:
		tw.tween_callback(func() -> void:
			if not _shown:
				visible = false
		)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta * 4.5
	var bob: float = sin(_time) * 4.0
	badge.position.y = bob
	action_label.position.y = 26.0 + bob
