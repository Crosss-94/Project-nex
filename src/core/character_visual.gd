class_name CharacterVisual
extends Node2D

const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const SHEET_COLS: int = 6 # 0=idle_0, 1=idle_breathe, 2=walk_L, 3=walk_pass_1, 4=walk_R, 5=walk_pass_2
const SHEET_ROWS: int = 4 # 0=down, 1=up, 2=left, 3=right

@export var preview_character_id: String = "" # Empty = follow GameState.selected_character
@export var preview_outfit_state: String = "" # Empty = follow GameState.get_outfit_state()
@export var preview_show_backpack: bool = false

var _shadow: Sprite2D = null
var _body_sprite: Sprite2D = null
var _backpack_sprite: Sprite2D = null
var _dir_row: int = 0
var _frame_col: int = 0
var _tex_cache: Dictionary = {}


func _ready() -> void:
	_ensure_nodes()
	refresh()


func _ensure_nodes() -> void:
	if _body_sprite != null:
		return

	_shadow = Sprite2D.new()
	_shadow.name = "ContactShadow"
	_shadow.texture = CONTACT_SHADOW_TEX
	_shadow.position = Vector2(0.0, -2.0)
	_shadow.scale = Vector2(1.45, 1.35)
	_shadow.z_index = -1
	add_child(_shadow)

	_body_sprite = Sprite2D.new()
	_body_sprite.name = "BodySprite"
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_sprite.hframes = SHEET_COLS
	_body_sprite.vframes = SHEET_ROWS
	_body_sprite.offset = Vector2(0.0, -72.0)
	_body_sprite.z_index = 0
	add_child(_body_sprite)

	_backpack_sprite = Sprite2D.new()
	_backpack_sprite.name = "BackpackSprite"
	_backpack_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backpack_sprite.hframes = SHEET_COLS
	_backpack_sprite.vframes = SHEET_ROWS
	_backpack_sprite.offset = Vector2(0.0, -72.0)
	_backpack_sprite.z_index = 1
	add_child(_backpack_sprite)


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = ResourceLoader.load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	push_warning("[CharacterVisual] Missing texture: " + path)
	return null


func refresh() -> void:
	_ensure_nodes()
	var char_id: String = GameState.selected_character if preview_character_id.is_empty() else preview_character_id
	var outfit: String = GameState.get_outfit_state() if preview_outfit_state.is_empty() else preview_outfit_state
	var show_bp: bool = GameState.has_backpack if preview_character_id.is_empty() else preview_show_backpack
	var sprite_dir: String = GameState.get_character_sprite_dir(char_id)

	_body_sprite.texture = _load_tex("%s/%s.png" % [sprite_dir, outfit])
	_backpack_sprite.texture = _load_tex("%s/backpack_overlay.png" % sprite_dir)
	_backpack_sprite.visible = show_bp
	_apply_frame()


func set_shadow_alpha(alpha_val: float) -> void:
	_ensure_nodes()
	_shadow.modulate.a = clampf(alpha_val, 0.0, 1.0)


func set_shadow_visible(vis: bool) -> void:
	_ensure_nodes()
	_shadow.visible = vis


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
	_frame_col = clampi(col, 0, SHEET_COLS - 1)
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
	_ensure_nodes()
	var frame_idx: int = _dir_row * SHEET_COLS + _frame_col
	_body_sprite.frame = frame_idx
	_backpack_sprite.frame = frame_idx

	if _frame_col == 2 or _frame_col == 4:
		_shadow.scale = Vector2(1.32, 1.22)
	else:
		_shadow.scale = Vector2(1.45, 1.35)
