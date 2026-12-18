extends PrologueRoom

const DUNK_SHADER: Shader = preload("res://shaders/dunk_recolor.gdshader")

@onready var dunk_pair_sprite: Sprite2D = $YSort/ShoesProp/CustomDunkPair
@onready var intercom_light: PointLight2D = $Lighting/IntercomLight

var _dunk_mat: ShaderMaterial = null
var _time: float = 0.0


func _on_room_ready() -> void:
	_dunk_mat = ShaderMaterial.new()
	_dunk_mat.shader = DUNK_SHADER
	dunk_pair_sprite.material = _dunk_mat
	GameState.state_changed.connect(_sync_dunk_floor_pair)
	_sync_dunk_floor_pair()


func _process(delta: float) -> void:
	_time += delta
	if intercom_light != null:
		intercom_light.energy = 0.38 + 0.08 * sin(_time * 2.2)


func _sync_dunk_floor_pair() -> void:
	if dunk_pair_sprite == null:
		return
	var app: CharacterAppearance = GameState.appearance
	# Show custom Nike Dunk pair on the mat before putting them on!
	dunk_pair_sprite.visible = (not GameState.has_shoes) and (app.shoe_style == "nike_dunk")
	if dunk_pair_sprite.visible and _dunk_mat != null:
		_dunk_mat.set_shader_parameter("base_color", app.dunk_base_color)
		_dunk_mat.set_shader_parameter("overlay_color", app.dunk_overlay_color)
		_dunk_mat.set_shader_parameter("swoosh_color", app.dunk_swoosh_color)
		_dunk_mat.set_shader_parameter("sole_color", app.dunk_sole_color)
