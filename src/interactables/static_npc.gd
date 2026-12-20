class_name StaticNPC
extends Interactable

const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const RADIAL_LIGHT_TEX: Texture2D = preload("res://assets/lights/radial_light.png")
const ROUTE_NPCS_PATH: String = "res://data/dialogue/route_npcs.json"

static var _npc_dialogues_by_path: Dictionary = {}

@export var sprite_texture: Texture2D = null
@export_file("*.json") var dialogue_file_path: String = ROUTE_NPCS_PATH
@export var dialogue_pool_id: String = "neighbor_man"
@export var npc_scale: float = 0.88
@export var shadow_alpha: float = 0.78
@export var flip_h: bool = false
@export var breath_phase_offset: float = 0.0
@export var is_smoking: bool = false
@export var ember_offset: Vector2 = Vector2(-34.0, -80.0)

var _visual_root: Node2D = null
var _shadow: Sprite2D = null
var _sprite: Sprite2D = null
var _solid_body: StaticBody2D = null
var _smoke_anchor: Node2D = null
var _ember_light: PointLight2D = null
var _last_line_index: int = -1
var _breath_time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func load_npc_dialogues(path: String = ROUTE_NPCS_PATH) -> Dictionary:
	var resolved: String = ROUTE_NPCS_PATH if path.is_empty() else path
	if _npc_dialogues_by_path.has(resolved):
		return _npc_dialogues_by_path[resolved]
	if not FileAccess.file_exists(resolved):
		push_warning("[StaticNPC] Missing dialogue pool file: " + resolved)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(resolved))
	if parsed is Dictionary:
		_npc_dialogues_by_path[resolved] = parsed
		return parsed
	return {}


func _ready() -> void:
	super._ready()
	_rng.randomize()
	_breath_time = breath_phase_offset
	_build_visuals_and_collider()
	if is_smoking:
		_build_smoking_fx()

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


func _build_smoking_fx() -> void:
	_smoke_anchor = Node2D.new()
	_smoke_anchor.name = "SmokeAnchor"
	_smoke_anchor.position = Vector2(-ember_offset.x if flip_h else ember_offset.x, ember_offset.y)
	_smoke_anchor.z_index = 0
	_visual_root.add_child(_smoke_anchor)

	# Crisp pixel-art square smoke particles drifting gently upward from the lit joint tip
	var particles: GPUParticles2D = GPUParticles2D.new()
	particles.name = "SmokeParticles"
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.amount = 14
	particles.lifetime = 2.1
	particles.preprocess = 1.0
	particles.z_index = 0

	var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0.22, -1.0, 0.0)
	mat.spread = 22.0
	mat.initial_velocity_min = 10.0
	mat.initial_velocity_max = 22.0
	mat.gravity = Vector3(4.0, -6.0, 0.0)
	mat.scale_min = 2.0
	mat.scale_max = 5.0
	var grad: Gradient = Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.86, 0.88, 0.90, 0.42))
	grad.add_point(0.55, Color(0.78, 0.80, 0.84, 0.24))
	grad.set_offset(grad.get_point_count() - 1, 1.0)
	grad.set_color(grad.get_point_count() - 1, Color(0.72, 0.75, 0.80, 0.0))
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	mat.color_ramp = grad_tex
	particles.process_material = mat
	_smoke_anchor.add_child(particles)

	# Subtle warm pulsing orange ember glow at the tip of the joint
	_ember_light = PointLight2D.new()
	_ember_light.name = "EmberLight"
	_ember_light.texture = RADIAL_LIGHT_TEX
	_ember_light.color = Color(1.0, 0.46, 0.12, 1.0)
	_ember_light.energy = 0.28
	_ember_light.texture_scale = 0.42
	_smoke_anchor.add_child(_ember_light)


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_breath_time += delta
	# Subtle grid-aligned 2px idle breath (snapped cleanly to canonical sprite texel!)
	var breath_step: float = 2.0 if int(floor(_breath_time * 1.15)) % 2 == 1 else 0.0
	_sprite.offset.y = -72.0 + breath_step
	if _smoke_anchor != null:
		_smoke_anchor.position.x = -ember_offset.x if _sprite.flip_h else ember_offset.x
		_smoke_anchor.position.y = ember_offset.y + breath_step
	if _ember_light != null:
		_ember_light.energy = 0.22 + 0.16 * (0.5 + 0.5 * sin(_breath_time * 3.1))


func _get_pool() -> Dictionary:
	var all_pools: Dictionary = load_npc_dialogues(dialogue_file_path)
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
