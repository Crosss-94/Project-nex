class_name SpriteComposer
extends Node2D

const TINT_SHADER: Shader = preload("res://shaders/clothing_tint.gdshader")
const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")

@export var preview_mode: bool = false
@export var preview_show_backpack: bool = true
@export var preview_outfit_state: String = "casual" # "casual", "pajamas", "no_shoes"

var _shadow: Sprite2D = null
var _layers: Dictionary = {}
var _materials: Dictionary = {}
var _dir_row: int = 0 # 0=down, 1=up, 2=left, 3=right
var _frame_col: int = 0


func _ready() -> void:
	_ensure_layers()
	apply_appearance(GameState.appearance)


func _ensure_layers() -> void:
	if not _layers.is_empty():
		return

	_shadow = Sprite2D.new()
	_shadow.name = "ContactShadow"
	_shadow.texture = CONTACT_SHADOW_TEX
	_shadow.position = Vector2(0.0, -2.0)
	_shadow.z_index = -1
	add_child(_shadow)

	var order: Array[String] = ["body", "bottoms", "shoes", "tops", "face", "eyes", "hair", "backpack"]
	var shader_layers: Array[String] = ["body", "bottoms", "shoes", "tops", "eyes", "hair", "backpack"]
	for i in range(order.size()):
		var layer_name: String = order[i]
		var spr: Sprite2D = Sprite2D.new()
		spr.name = layer_name.capitalize()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.hframes = 4
		spr.vframes = 4
		spr.offset = Vector2(0.0, -44.0)
		spr.z_index = i
		if layer_name in shader_layers:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = TINT_SHADER
			spr.material = mat
			_materials[layer_name] = mat
		add_child(spr)
		_layers[layer_name] = spr


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	push_warning("[SpriteComposer] Missing texture: " + path)
	return null


func _apply_layer(
	layer_name: String,
	tex_path: String,
	mask_path: String,
	primary: Color,
	secondary: Color = Color(0.95, 0.96, 0.98, 1.0),
	accent: Color = Color(0.30, 0.85, 1.0, 1.0),
	sole: Color = Color(0.92, 0.92, 0.95, 1.0)
) -> void:
	var spr: Sprite2D = _layers[layer_name]
	spr.texture = _load_tex(tex_path)
	spr.modulate = Color.WHITE
	if _materials.has(layer_name):
		var mat: ShaderMaterial = _materials[layer_name]
		var has_mask: bool = (not mask_path.is_empty()) and ResourceLoader.exists(mask_path)
		mat.set_shader_parameter("use_mask", has_mask)
		if has_mask:
			mat.set_shader_parameter("mask_texture", _load_tex(mask_path))
		mat.set_shader_parameter("color_primary", primary)
		mat.set_shader_parameter("color_secondary", secondary)
		mat.set_shader_parameter("color_accent", accent)
		mat.set_shader_parameter("color_sole", sole)


func apply_appearance(app: CharacterAppearance) -> void:
	_ensure_layers()
	if app == null:
		return

	var dressed: bool = GameState.is_dressed
	var wearing_shoes: bool = GameState.has_shoes
	var wearing_backpack: bool = GameState.has_backpack

	if preview_mode:
		wearing_backpack = preview_show_backpack
		match preview_outfit_state:
			"pajamas":
				dressed = false
				wearing_shoes = false
			"no_shoes":
				dressed = true
				wearing_shoes = false
			_:
				dressed = true
				wearing_shoes = true

	# 1. Body (unmasked high-value skin tone)
	_apply_layer(
		"body",
		"res://assets/sprites/character_layers/body/body_%s.png" % app.gender,
		"",
		app.skin_color
	)

	# 2. Face (untinted sclera, eyebrows, expression)
	var face_spr: Sprite2D = _layers["face"]
	face_spr.texture = _load_tex("res://assets/sprites/character_layers/face/face_%s.png" % app.face_style)
	face_spr.modulate = Color.WHITE

	# 3. Eyes (exact iris color)
	_apply_layer(
		"eyes",
		"res://assets/sprites/character_layers/eyes/eyes_%s.png" % app.eye_style,
		"",
		app.eye_color
	)

	# 4. Hair (exact hair color, specular sheen preserved)
	_apply_layer(
		"hair",
		"res://assets/sprites/character_layers/hair/hair_%s.png" % app.hair_style,
		"",
		app.hair_color
	)

	# 5. Tops (paired Shade + ID-Mask: Zone R = top_color, Zone G = pure crisp white trim/inner tee, Zone B = NEX cyan)
	if dressed:
		_apply_layer(
			"tops",
			"res://assets/sprites/character_layers/tops/top_%s.png" % app.top_style,
			"res://assets/sprites/character_layers/tops/top_%s_mask.png" % app.top_style,
			app.top_color,
			Color(0.95, 0.96, 0.98, 1.0),
			Color(0.28, 0.88, 1.0, 1.0)
		)
	else:
		_apply_layer(
			"tops",
			"res://assets/sprites/character_layers/tops/top_pajama.png",
			"res://assets/sprites/character_layers/tops/top_pajama_mask.png",
			Color("#5E86C2"),
			Color("#EEF4FF")
		)

	# 6. Bottoms (paired Shade + ID-Mask: Zone R = bottom_color, Zone G = white stripes/cuffs)
	if dressed:
		_apply_layer(
			"bottoms",
			"res://assets/sprites/character_layers/bottoms/bottom_%s.png" % app.bottom_style,
			"res://assets/sprites/character_layers/bottoms/bottom_%s_mask.png" % app.bottom_style,
			app.bottom_color,
			Color(0.93, 0.95, 0.98, 1.0)
		)
	else:
		_apply_layer(
			"bottoms",
			"res://assets/sprites/character_layers/bottoms/bottom_pajama.png",
			"res://assets/sprites/character_layers/bottoms/bottom_pajama_mask.png",
			Color("#4A6EA6"),
			Color("#DCE8FA")
		)

	# 7. Shoes (100% exact swatch colors via Shade + ID-Mask for ALL models!)
	if not wearing_shoes:
		_apply_layer(
			"shoes",
			"res://assets/sprites/character_layers/shoes/shoes_socks.png",
			"res://assets/sprites/character_layers/shoes/shoes_socks_mask.png",
			Color("#F0F2F8")
		)
	elif app.shoe_style == "nike_dunk":
		_apply_layer(
			"shoes",
			"res://assets/sprites/character_layers/shoes/shoes_nike_dunk.png",
			"res://assets/sprites/character_layers/shoes/shoes_nike_dunk_mask.png",
			app.dunk_base_color,
			app.dunk_overlay_color,
			app.dunk_swoosh_color,
			app.dunk_sole_color
		)
	else:
		# Standard sneakers: primary = chosen shoe_color, secondary = clean white rubber sole/cap, accent = subtle contrast
		var accent_col: Color = Color("#F5F7FA") if app.shoe_color.get_luminance() < 0.55 else Color("#242834")
		_apply_layer(
			"shoes",
			"res://assets/sprites/character_layers/shoes/shoes_%s.png" % app.shoe_style,
			"res://assets/sprites/character_layers/shoes/shoes_%s_mask.png" % app.shoe_style,
			app.shoe_color,
			Color("#F4F6FA"),
			accent_col
		)

	# 8. Backpack
	var bp_spr: Sprite2D = _layers["backpack"]
	_apply_layer(
		"backpack",
		"res://assets/sprites/character_layers/accessories/backpack.png",
		"res://assets/sprites/character_layers/accessories/backpack_mask.png",
		app.backpack_color,
		Color("#DCE3EE")
	)
	bp_spr.visible = wearing_backpack

	_apply_frame()


func set_shadow_alpha(alpha_val: float) -> void:
	if _shadow != null:
		_shadow.modulate.a = clampf(alpha_val, 0.0, 1.0)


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

	# Subtle contact shadow stretch during walk stride
	if _shadow != null:
		if _frame_col == 1 or _frame_col == 3:
			_shadow.scale = Vector2(0.92, 0.90)
		else:
			_shadow.scale = Vector2(1.0, 1.0)

	# Keep backpack naturally layered over back when facing up, straps over torso when facing down
	if _layers.has("backpack"):
		var bp: Sprite2D = _layers["backpack"]
		bp.z_index = 7 if _dir_row == 1 else 4
