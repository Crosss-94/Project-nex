class_name CharacterVisual
extends Node2D

const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const CELL_W: int = 128
const SHEET_ROWS: int = 4 # 0=down, 1=up, 2=left, 3=right

@export var preview_character_id: String = "" # Empty = follow GameState.selected_character
@export var preview_outfit_state: String = "" # Empty = follow GameState.get_outfit_state_enum()
@export var preview_show_backpack: bool = false

var _shadow: Sprite2D = null
var _body_sprite: Sprite2D = null
var _backpack_sprite: Sprite2D = null
var _sheet_cols: int = 10 # Auto-detected per sheet (10 for 8-frame walk cycles)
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
	_shadow.z_as_relative = true
	add_child(_shadow)

	_body_sprite = Sprite2D.new()
	_body_sprite.name = "BodySprite"
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_sprite.hframes = _sheet_cols
	_body_sprite.vframes = SHEET_ROWS
	_body_sprite.offset = Vector2(0.0, -72.0)
	_body_sprite.z_index = 0
	_body_sprite.z_as_relative = true
	add_child(_body_sprite)

	# CRITICAL: z_index = 0 & z_as_relative = true so BackpackSprite NEVER breaks out of Player's Y-Sort!
	_backpack_sprite = Sprite2D.new()
	_backpack_sprite.name = "BackpackSprite"
	_backpack_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backpack_sprite.hframes = _sheet_cols
	_backpack_sprite.vframes = SHEET_ROWS
	_backpack_sprite.offset = Vector2(0.0, -72.0)
	_backpack_sprite.z_index = 0
	_backpack_sprite.z_as_relative = true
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


func _resolve_outfit_enum() -> GameState.OutfitState:
	if preview_outfit_state.is_empty():
		return GameState.get_outfit_state_enum()
	match preview_outfit_state:
		"pajamas":
			return GameState.OutfitState.PAJAMAS
		"dressed_no_shoes":
			return GameState.OutfitState.DRESSED_NO_SHOES
		_:
			return GameState.OutfitState.DRESSED_WITH_SHOES


func refresh() -> void:
	_ensure_nodes()
	var char_id: String = GameState.selected_character if preview_character_id.is_empty() else preview_character_id
	var outfit_enum: GameState.OutfitState = _resolve_outfit_enum()
	var show_bp: bool = GameState.has_backpack if preview_character_id.is_empty() else preview_show_backpack
	var sprite_dir: String = GameState.get_character_sprite_dir(char_id)

	var body_tex: Texture2D = null
	var use_overlay_bp: bool = false

	# Strictly mutually exclusive OutfitState rendering (zero mixing of pajamas + street clothes!)
	match outfit_enum:
		GameState.OutfitState.PAJAMAS:
			body_tex = _load_tex("%s/pajamas.png" % sprite_dir)
			use_overlay_bp = false
		GameState.OutfitState.DRESSED_NO_SHOES:
			body_tex = _load_tex("%s/dressed_no_shoes.png" % sprite_dir)
			use_overlay_bp = show_bp
		GameState.OutfitState.DRESSED_WITH_SHOES:
			if show_bp and ResourceLoader.exists("%s/dressed_with_shoes_backpack.png" % sprite_dir):
				# Single pre-composited texture guarantees 100% unified Y-Sort behind poles, bins, cars & trees!
				body_tex = _load_tex("%s/dressed_with_shoes_backpack.png" % sprite_dir)
				use_overlay_bp = false
			else:
				body_tex = _load_tex("%s/dressed_with_shoes.png" % sprite_dir)
				use_overlay_bp = show_bp

	if body_tex != null:
		_sheet_cols = maxi(2, int(body_tex.get_width() / CELL_W))
	else:
		_sheet_cols = 10

	_body_sprite.hframes = _sheet_cols
	_body_sprite.vframes = SHEET_ROWS
	_body_sprite.texture = body_tex

	if use_overlay_bp:
		var bp_tex: Texture2D = _load_tex("%s/backpack_overlay.png" % sprite_dir)
		var bp_cols: int = _sheet_cols
		if bp_tex != null:
			bp_cols = maxi(2, int(bp_tex.get_width() / CELL_W))
		_backpack_sprite.hframes = bp_cols
		_backpack_sprite.vframes = SHEET_ROWS
		_backpack_sprite.texture = bp_tex
		_backpack_sprite.visible = true
	else:
		_backpack_sprite.texture = null
		_backpack_sprite.visible = false

	_frame_col = clampi(_frame_col, 0, _sheet_cols - 1)
	_apply_frame()


func get_sheet_cols() -> int:
	return _sheet_cols


func get_walk_frame_count() -> int:
	return maxi(1, _sheet_cols - 2)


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
	_frame_col = clampi(col, 0, _sheet_cols - 1)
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
	var frame_idx: int = _dir_row * _sheet_cols + _frame_col
	_body_sprite.frame = frame_idx

	if _backpack_sprite.visible:
		var bp_col: int = clampi(_frame_col, 0, _backpack_sprite.hframes - 1)
		_backpack_sprite.frame = _dir_row * _backpack_sprite.hframes + bp_col

	# Subtle grounded contact-shadow breath/stride pulse
	var is_stride_contact: bool = false
	if _sheet_cols >= 10:
		is_stride_contact = (_frame_col == 3 or _frame_col == 4 or _frame_col == 7 or _frame_col == 8)
	else:
		is_stride_contact = (_frame_col == 2 or _frame_col == 4)

	if is_stride_contact:
		_shadow.scale = Vector2(1.32, 1.22)
	else:
		_shadow.scale = Vector2(1.45, 1.35)
