extends CanvasLayer

@onready var panel: PanelContainer = $PanelContainer
@onready var label: Label = $PanelContainer/HBoxContainer/ObjectiveLabel

const MAX_PANEL_WIDTH: float = 1860.0


func _ready() -> void:
	GameState.objective_changed.connect(_on_objective_changed)
	_on_objective_changed(GameState.get_current_objective(), false)


func _on_objective_changed(text: String, animate: bool = true) -> void:
	if label == null or panel == null:
		return
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = 0.0
	label.text = text

	# Dynamically shrink/expand the panel container to strictly fit the label + icon + padding!
	panel.size = Vector2.ZERO
	panel.reset_size()

	# Safety guard for unusually long strings so the box never clips off the 1920px screen edge
	var min_sz: Vector2 = panel.get_combined_minimum_size()
	if min_sz.x > MAX_PANEL_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MAX_PANEL_WIDTH - 104.0
		panel.size = Vector2.ZERO
		panel.reset_size()

	if animate:
		var tw: Tween = create_tween()
		tw.tween_property(panel, "modulate", Color(1.25, 1.32, 1.4, 1.0), 0.14)
		tw.tween_property(panel, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.28)
