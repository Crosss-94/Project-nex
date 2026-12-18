extends CanvasLayer

@onready var frame: NinePatchRect = $MarginContainer/Frame
@onready var label: Label = $MarginContainer/Frame/HBoxContainer/ObjectiveLabel


func _ready() -> void:
	GameState.objective_changed.connect(_on_objective_changed)
	_on_objective_changed(GameState.get_current_objective(), false)


func _on_objective_changed(text: String, animate: bool = true) -> void:
	if label == null:
		return
	label.text = text
	if animate and frame != null:
		var tw: Tween = create_tween()
		tw.tween_property(frame, "modulate", Color(1.25, 1.32, 1.4, 1.0), 0.14)
		tw.tween_property(frame, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.28)
