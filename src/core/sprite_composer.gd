class_name SpriteComposer
extends Node2D

const DUNK_SHADER: Shader = preload("res://shaders/dunk_recolor.gdshader")

@export var preview_mode: bool = false
@export var preview_show_backpack: bool = true

var _layers: Dictionary = {}
var _dunk_material: ShaderMaterial = null
var _dir_row: int = 0 # 0=down, 1=up, 2=left, 3=right
var _frame_col: int = 0
var _tex_cache: Dictionary = {}


func _ready() -> void:
	_ensure_layers()
	_dunk_material = ShaderMaterial.new()
	_dunk_material.shader = DUNK_SHADER
	apply_appearance(GameState.appearance)


func _ensure_layers() -> void:
	if not _layers.is_empty():
		return
	var order: Array[String] = ["body", "bottoms", "shoes", "tops", "face", "eyes", "hair", "backpack"]
	for i in range(order.size()):
		var layer_name: String = order[i]
		var spr: Sprite2D = Sprite2D.new()
		spr.name = layer_name.capitalize()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.hframes = 4
		spr.vframes = 4
		spr.offset = Vector2(0.0, -22.0)
		spr.z_index = i
		add_child(spr)
		_layers[layer_name] = spr


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	push_warning("[SpriteComposer] Missing texture: " + path)
	return null


func apply_appearance(app: CharacterAppearance) -> void:
	_ensure_layers()
	if app == null:
		return

	var dressed: bool = preview_mode or GameState.is_dressed
	var wearing_shoes: bool = preview_mode or GameState.has_shoes
	var wearing_backpack: bool = preview_show_backpack if preview_mode else GameState.has_backpack

	# Body
	var body_spr: Sprite2D = _layers["body"]
	body_spr.texture = _load_tex("res://assets/sprites/character_layers/body/body_%s.png" % app.gender)
	body_spr.modulate = app.skin_color

	# Face
	var face_spr: Sprite2D = _layers["face"]
	face_spr.texture = _load_tex("res://assets/sprites/character_layers/face/face_%s.png" % app.face_style)
	face_spr.modulate = Color.WHITE

	# Eyes
	var eyes_spr: Sprite2D = _layers["eyes"]
	eyes_spr.texture = _load_tex("res://assets/sprites/character_layers/eyes/eyes_%s.png" % app.eye_style)
	eyes_spr.modulate = app.eye_color

	# Hair
	var hair_spr: Sprite2D = _layers["hair"]
	hair_spr.texture = _load_tex("res://assets/sprites/character_layers/hair/hair_%s.png" % app.hair_style)
	hair_spr.modulate = app.hair_color

	# Tops
	var top_spr: Sprite2D = _layers["tops"]
	if dressed:
		top_spr.texture = _load_tex("res://assets/sprites/character_layers/tops/top_%s.png" % app.top_style)
		top_spr.modulate = app.top_color
	else:
		top_spr.texture = _load_tex("res://assets/sprites/character_layers/tops/top_pajama.png")
		top_spr.modulate = Color("#7EA4D8")

	# Bottoms
	var bot_spr: Sprite2D = _layers["bottoms"]
	if dressed:
		bot_spr.texture = _load_tex("res://assets/sprites/character_layers/bottoms/bottom_%s.png" % app.bottom_style)
		bot_spr.modulate = app.bottom_color
	else:
		bot_spr.texture = _load_tex("res://assets/sprites/character_layers/bottoms/bottom_pajama.png")
		bot_spr.modulate = Color("#587CB0")

	# Shoes
	var shoe_spr: Sprite2D = _layers["shoes"]
	if not wearing_shoes:
		shoe_spr.material = null
		shoe_spr.texture = _load_tex("res://assets/sprites/character_layers/shoes/shoes_socks.png")
		shoe_spr.modulate = Color("#ECEFF6")
	elif app.shoe_style == "nike_dunk":
		shoe_spr.texture = _load_tex("res://assets/sprites/character_layers/shoes/shoes_nike_dunk.png")
		shoe_spr.modulate = Color.WHITE
		shoe_spr.material = _dunk_material
		_dunk_material.set_shader_parameter("base_color", app.dunk_base_color)
		_dunk_material.set_shader_parameter("overlay_color", app.dunk_overlay_color)
		_dunk_material.set_shader_parameter("swoosh_color", app.dunk_swoosh_color)
		_dunk_material.set_shader_parameter("sole_color", app.dunk_sole_color)
	else:
		shoe_spr.material = null
		shoe_spr.texture = _load_tex("res://assets/sprites/character_layers/shoes/shoes_%s.png" % app.shoe_style)
		shoe_spr.modulate = app.shoe_color

	# Backpack
	var bp_spr: Sprite2D = _layers["backpack"]
	bp_spr.texture = _load_tex("res://assets/sprites/character_layers/accessories/backpack.png")
	bp_spr.modulate = app.backpack_color
	bp_spr.visible = wearing_backpack

	_apply_frame()


func set_direction_from_name(dir_name: String) -> void:
	match dir_name:
		"up":
			_dir_row = 1
		"left":
			_dir_row = 2
		"right":
			_dir_row = 3
		_:
			_dir_row = 0
	_apply_frame()


func set_direction_vector(vec: Vector2) -> void:
	if vec.length_squared() < 0.01:
		return
	if absf(vec.x) > absf(vec.y):
		_dir_row = 3 if vec.x > 0.0 else 2
	else:
		_dir_row = 0 if vec.y > 0.0 else 1
	_apply_frame()


func set_frame_column(col: int) -> void:
	_frame_col = clampi(col, 0, 3)
	_apply_frame()


func get_direction_name() -> String:
	match _dir_row:
		1:
			return "up"
		2:
			return "left"
		3:
			return "right"
		_:
			return "down"


func _apply_frame() -> void:
	var frame_idx: int = _dir_row * 4 + _frame_col
	for layer_name in _layers.keys():
		var spr: Sprite2D = _layers[layer_name]
		spr.frame = frame_idx
	# Adjust backpack depth order: behind head when facing up? No, backpack sits on back over torso/below hair!
	if _layers.has("backpack"):
		var bp: Sprite2D = _layers["backpack"]
		if _dir_row == 1:
			bp.z_index = 7
		else:
			bp.z_index = 4
