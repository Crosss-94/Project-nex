extends PrologueRoom

@onready var bedroom_spill_light: PointLight2D = $Lighting/BedroomSpillLight

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	if bedroom_spill_light != null:
		bedroom_spill_light.energy = 0.72 + 0.05 * sin(_time * 1.4)
