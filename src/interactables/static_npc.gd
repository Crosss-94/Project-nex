class_name StaticNPC
extends Interactable

const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const ROUTE_NPCS_PATH: String = "res://data/dialogue/route_npcs.json"

static var _npc_dialogues_cache: Dictionary = {}

@export var sprite_texture: Texture2D = null
@export var dialogue_pool_id: String = "neighbor_man"
@export var npc_scale: float = 0.88
@export var shadow_alpha: float = 0.78
@export var flip_h: bool = false
@export var breath_phase_offset: float = 0.0

var _visual_root: Node2D = null
var _shadow: Sprite2D = null
var _sprite: Sprite2D = null
var _solid_body: StaticBody2D = null
var _last_line_index: int = -1
var _breath_time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func load_npc_dialogues() -> Dictionary:
	if not _npc_dialogues_cache.is_empty():
		return _npc_dialogues_cache
	if not FileAccess.file_exists(ROUTE_NPCS_PATH):
		push_warning("[StaticNPC] Missing dialogue pool file: " + ROUTE_NPCS_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_NPCS_PATH))
	if parsed is Dictionary:
		_npc_dialogues_cache = parsed
	return _npc_dialogues_cache


func _ready() -> void:
	super._ready()
	_rng.randomize()
	_breath_time = breath_phase_offset
	_build_visuals_and_collider()

	var pool: Dictionary = _get_pool()
	var spk: String = str(pool.get("speaker", "Vecino"))
	if prompt_label.is_empty() or prompt_label == "Interactuar":
		prompt_label = "Hablar (%s)" % spk
	prompt_offset = Vector2(0.0, -142.0 * npc_scale)


func _build_visuals_and_collider() -> void:
	_visual_root = Node2D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.scale = Vector2(npc_scale, npc_scale)
	add_child(_visual_root)

	_shadow = Sprite2D.new()
	_shadow.name = "ContactShadow"
	_shadow.texture = CONTACT_SHADOW_TEX
	_shadow.position = Vector2(0.0, -2.0)
	_shadow.scale = Vector2(1.42, 1.32)
	_shadow.modulate.a = shadow_alpha
	_shadow.z_index = -1
	_visual_root.add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.name = "NPCSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = sprite_texture
	_sprite.flip_h = flip_h
	_sprite.offset = Vector2(0.0, -72.0)
	_sprite.z_index = 0
	_visual_root.add_child(_sprite)

	# Compact feet-only solid collider so the player never walks through the NPC
	_solid_body = StaticBody2D.new()
	_solid_body.name = "FeetCollider"
	_solid_body.collision_layer = 1
	_solid_body.collision_mask = 0
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var rect_shape: RectangleShape2D = RectangleShape2D.new()
	rect_shape.size = Vector2(44.0 * npc_scale, 22.0 * npc_scale)
	shape_node.shape = rect_shape
	shape_node.position = Vector2(0.0, -6.0 * npc_scale)
	_solid_body.add_child(shape_node)
	add_child(_solid_body)


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_breath_time += delta
	# Subtle grid-aligned 2px idle breath (snapped cleanly to canonical sprite texel!)
	var breath_step: float = 2.0 if int(floor(_breath_time * 1.15)) % 2 == 1 else 0.0
	_sprite.offset.y = -72.0 + breath_step


func _get_pool() -> Dictionary:
	var all_pools: Dictionary = load_npc_dialogues()
	if all_pools.has(dialogue_pool_id) and all_pools[dialogue_pool_id] is Dictionary:
		return all_pools[dialogue_pool_id]
	return {
		"speaker": "Vecino",
		"voice": "narrator",
		"lines": ["¡Buenos días! Menuda mañana hace hoy por Móstoles."]
	}


func pick_next_random_line() -> Dictionary:
	var pool: Dictionary = _get_pool()
	var raw_lines: Variant = pool.get("lines", [])
	var lines: Array = raw_lines if raw_lines is Array else []
	if lines.is_empty():
		return {
			"speaker": str(pool.get("speaker", "Vecino")),
			"voice": str(pool.get("voice", "narrator")),
			"text": "¡Buenos días!"
		}

	var chosen_idx: int = 0
	if lines.size() == 1:
		chosen_idx = 0
	else:
		# Strictly never repeat the exact same line twice in a row!
		chosen_idx = _rng.randi_range(0, lines.size() - 1)
		if chosen_idx == _last_line_index:
			chosen_idx = (chosen_idx + 1 + _rng.randi_range(0, lines.size() - 2)) % lines.size()
	_last_line_index = chosen_idx

	return {
		"speaker": str(pool.get("speaker", "Vecino")),
		"voice": str(pool.get("voice", "narrator")),
		"text": str(lines[chosen_idx])
	}


func interact(player: Node) -> void:
	if not enabled or DialogueManager.is_active or SceneManager.is_transitioning:
		return
	# Gently face toward the player horizontally if the player speaks from left/right
	if player is Node2D and _sprite != null:
		var dx: float = (player as Node2D).global_position.x - global_position.x
		if absf(dx) > 18.0:
			_sprite.flip_h = (dx < 0.0)
	AudioManager.play_ui_confirm()
	var line_data: Dictionary = pick_next_random_line()
	DialogueManager.start_custom_lines([line_data], "npc_" + dialogue_pool_id)
	interacted.emit(player)
