class_name NPC25D
extends "res://src/world_a1/interactable_3d.gd"

## HD-2D 2.5D Town & World NPC for Isla A1.
## Renders a 64x64 chibi pixel-art Sprite3D billboard (pixel_size = 0.03125 -> 16.0 logical texels/m,
## matching Player25D shoulder-to-shoulder), grounded dark contact shadow mesh, compact StaticBody3D
## cylinder collider, grid-aligned 2px idle breath animation, and non-repeating Spanish dialogue picker
## backed by res://data/dialogue/isla_a1_npcs.json.

const A1_NPCS_DIALOGUE_PATH: String = "res://data/dialogue/isla_a1_npcs.json"
const CONTACT_SHADOW_PATH: String = "res://assets/sprites/props/contact_shadow.png"
const DEFAULT_NPC_SPRITE_PATH: String = "res://assets/sprites/npcs_a1/npc_a1_01.png"
const CANONICAL_PIXEL_SIZE: float = 0.03125
const WORLD_COLLISION_LAYER: int = 1

static var _npc_dialogues_by_path: Dictionary = {}

@export var sprite_texture: Texture2D = null:
	set(value):
		sprite_texture = value
		_apply_sprite_texture()
@export_file("*.png") var sprite_path: String = ""
@export_range(1, 8) var npc_variant: int = 1
@export_file("*.json") var dialogue_file_path: String = A1_NPCS_DIALOGUE_PATH
@export var dialogue_pool_id: String = "town_citizen_1"
@export var display_name: String = ""
@export var npc_scale: float = 1.0
@export var feet_margin_px: float = 4.0
@export var shadow_alpha: float = 0.64
@export var flip_h: bool = false:
	set(value):
		flip_h = value
		if _sprite != null:
			_sprite.flip_h = value
@export var breath_phase_offset: float = 0.0
@export var custom_fallback_lines: PackedStringArray = PackedStringArray()

var _visual_root: Node3D = null
var _sprite: Sprite3D = null
var _shadow_mesh: MeshInstance3D = null
var _solid_body: StaticBody3D = null
var _base_offset_y: float = 28.0
var _breath_time: float = 0.0
var _last_line_index: int = -1
var _has_custom_prompt: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	prompt_label = "Hablar"
	prompt_height_offset = 1.88
	interaction_radius = 2.05
	_keep_process_active = true


static func load_npc_dialogues(path: String = A1_NPCS_DIALOGUE_PATH) -> Dictionary:
	var resolved: String = A1_NPCS_DIALOGUE_PATH if path.is_empty() else path
	if _npc_dialogues_by_path.has(resolved):
		return _npc_dialogues_by_path[resolved]
	if not FileAccess.file_exists(resolved):
		return {}
	var raw: String = FileAccess.get_file_as_string(resolved)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_npc_dialogues_by_path[resolved] = parsed
		return parsed
	return {}


static func get_available_pool_ids(path: String = A1_NPCS_DIALOGUE_PATH) -> PackedStringArray:
	var pools: Dictionary = load_npc_dialogues(path)
	var ids: PackedStringArray = PackedStringArray()
	for k in pools.keys():
		ids.append(str(k))
	return ids


static func clear_dialogue_cache() -> void:
	_npc_dialogues_by_path.clear()


func configure(
	pool_id: String,
	variant_or_path: Variant = 1,
	speaker_override: String = "",
	facing_flip_h: bool = false
) -> void:
	dialogue_pool_id = pool_id
	display_name = speaker_override
	flip_h = facing_flip_h
	if variant_or_path is int:
		npc_variant = clampi(int(variant_or_path), 1, 8)
		sprite_path = "res://assets/sprites/npcs_a1/npc_a1_%02d.png" % npc_variant
		sprite_texture = null
	elif variant_or_path is String:
		sprite_path = str(variant_or_path)
		sprite_texture = null
	elif variant_or_path is Texture2D:
		sprite_texture = variant_or_path as Texture2D

	if is_inside_tree():
		_resolve_sprite_texture()
		_apply_sprite_texture()
		_refresh_speaker_prompt()


func _ready() -> void:
	super._ready()
	add_to_group("npc_25d")
	_has_custom_prompt = not (prompt_label.is_empty() or prompt_label == "Hablar" or prompt_label == "Examinar")
	_rng.randomize()
	if is_zero_approx(breath_phase_offset):
		breath_phase_offset = _rng.randf_range(0.0, TAU)
	_breath_time = breath_phase_offset

	_resolve_sprite_texture()
	_build_visuals_and_collider()
	_refresh_speaker_prompt()
	set_process(true)


func _exit_tree() -> void:
	set_process(false)
	super._exit_tree()


func _resolve_sprite_texture() -> void:
	if sprite_texture != null:
		return
	var candidate: String = sprite_path
	if candidate.is_empty():
		candidate = "res://assets/sprites/npcs_a1/npc_a1_%02d.png" % clampi(npc_variant, 1, 8)
	if ResourceLoader.exists(candidate):
		var loaded: Resource = ResourceLoader.load(candidate)
		if loaded is Texture2D:
			sprite_texture = loaded as Texture2D
			return
	if ResourceLoader.exists(DEFAULT_NPC_SPRITE_PATH):
		var fallback_res: Resource = ResourceLoader.load(DEFAULT_NPC_SPRITE_PATH)
		if fallback_res is Texture2D:
			sprite_texture = fallback_res as Texture2D


func _build_visuals_and_collider() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.scale = Vector3.ONE * npc_scale
	add_child(_visual_root)

	# 1. Grounded dark contact shadow mesh slightly above floor to prevent z-fighting
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "ContactShadow"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.06, 0.78)
	_shadow_mesh.mesh = quad
	_shadow_mesh.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_shadow_mesh.position = Vector3(0.0, 0.008, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.albedo_texture = _get_contact_shadow_texture()
	shadow_mat.albedo_color = Color(0.04, 0.05, 0.10, clampf(shadow_alpha, 0.0, 1.0))
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.render_priority = -1
	_shadow_mesh.material_override = shadow_mat
	_visual_root.add_child(_shadow_mesh)

	# 2. HD-2D Billboard Sprite3D (exact 20.0 logical texels/m matching Player25D)
	_sprite = Sprite3D.new()
	_sprite.name = "NPCSprite"
	_sprite.centered = true
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.alpha_scissor_threshold = 0.5
	_sprite.shaded = true
	_sprite.pixel_size = CANONICAL_PIXEL_SIZE
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.flip_h = flip_h
	_visual_root.add_child(_sprite)
	_apply_sprite_texture()

	# 3. Compact StaticBody3D cylinder collider so Player25D never clips through NPCs
	_solid_body = StaticBody3D.new()
	_solid_body.name = "BodyCollider"
	_solid_body.collision_layer = WORLD_COLLISION_LAYER
	_solid_body.collision_mask = 0
	var col_shape: CollisionShape3D = CollisionShape3D.new()
	col_shape.name = "CylinderShape"
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.36 * npc_scale
	cyl.height = 1.38 * npc_scale
	col_shape.shape = cyl
	col_shape.position = Vector3(0.0, 0.69 * npc_scale, 0.0)
	_solid_body.add_child(col_shape)
	add_child(_solid_body)


func _apply_sprite_texture() -> void:
	if _sprite == null:
		return
	_sprite.texture = sprite_texture
	if sprite_texture != null:
		var tex_h: float = float(sprite_texture.get_height())
		# +0.5 px (+1.56 cm) keeps opaque shoe soles cleanly above y=0.0 cobbles & y=0.008 shadow (0 px sunk!)
		_base_offset_y = (tex_h * 0.5) - feet_margin_px + 0.5
	else:
		_base_offset_y = 28.5
	_sprite.offset = Vector2(0.0, _base_offset_y)


func _refresh_speaker_prompt() -> void:
	var pool: Dictionary = _get_pool()
	var spk: String = display_name if not display_name.is_empty() else str(pool.get("speaker", "Habitante"))
	if not _has_custom_prompt:
		set_prompt_label("Hablar (%s)" % spk)
	prompt_height_offset = 1.88 * npc_scale


static func _get_contact_shadow_texture() -> Texture2D:
	if ResourceLoader.exists(CONTACT_SHADOW_PATH):
		var loaded: Resource = ResourceLoader.load(CONTACT_SHADOW_PATH)
		if loaded is Texture2D:
			return loaded as Texture2D

	# Procedural crisp soft-elliptical contact shadow fallback (32x32 RGBA8)
	var size: int = 32
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(float(size - 1) * 0.5, float(size - 1) * 0.5)
	var max_r: float = float(size) * 0.46
	for y in range(size):
		for x in range(size):
			var d: float = Vector2(float(x), float(y)).distance_to(center) / max_r
			var a: float = clampf(1.0 - d * d, 0.0, 1.0)
			a = a * a * 0.88
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_update_floating_prompt(delta)
	if _sprite == null:
		return
	_breath_time += delta
	# Smooth subtle idle breath bob (0.0..1.4 px = 0..3.5 cm), keeping feet grounded over contact shadow
	var breath_px: float = (0.5 + 0.5 * sin(_breath_time * 2.2)) * 1.4
	_sprite.offset.y = _base_offset_y + breath_px


func _get_pool() -> Dictionary:
	var all_pools: Dictionary = load_npc_dialogues(dialogue_file_path)
	if all_pools.has(dialogue_pool_id) and all_pools[dialogue_pool_id] is Dictionary:
		return all_pools[dialogue_pool_id] as Dictionary

	var fallback_spk: String = display_name if not display_name.is_empty() else "Habitante de Isla A1"
	var lines_arr: Array = []
	if not custom_fallback_lines.is_empty():
		for line in custom_fallback_lines:
			lines_arr.append(line)
	else:
		lines_arr = [
			"¡Bienvenido a Ciudad Central, viajero! Mientras el Núcleo brille sobre la plaza, Isla A1 seguirá en paz.",
			"Si piensas explorar más allá de las murallas circulares, activa los obeliscos de teletransporte para volver en un instante.",
			"Últimamente corre una brisa muy extraña desde las cordilleras... Ten cuidado si te acercas a la costa norte.",
		]
	return {
		"speaker": fallback_spk,
		"voice": "npc",
		"lines": lines_arr,
	}


func pick_next_random_line() -> Dictionary:
	var pool: Dictionary = _get_pool()
	var spk: String = display_name if not display_name.is_empty() else str(pool.get("speaker", "Habitante"))
	var voice: String = str(pool.get("voice", "npc"))
	var raw_lines: Variant = pool.get("lines", [])
	var lines: Array = raw_lines if raw_lines is Array else []
	if lines.is_empty():
		return {
			"speaker": spk,
			"voice": voice,
			"text": "Que el Núcleo guíe tus pasos por Isla A1.",
		}

	var chosen_idx: int = 0
	if lines.size() == 1:
		chosen_idx = 0
	else:
		chosen_idx = _rng.randi_range(0, lines.size() - 1)
		if chosen_idx == _last_line_index:
			chosen_idx = (chosen_idx + 1 + _rng.randi_range(0, lines.size() - 2)) % lines.size()
	_last_line_index = chosen_idx

	return {
		"speaker": spk,
		"voice": voice,
		"text": str(lines[chosen_idx]),
	}


func interact(player: Node) -> void:
	if not enabled:
		return
	var dm: Node = get_node_or_null("/root/DialogueManager")
	var sm: Node = get_node_or_null("/root/SceneManager")
	var am: Node = get_node_or_null("/root/AudioManager")
	if (dm != null and bool(dm.get("is_active"))) or (sm != null and bool(sm.get("is_transitioning"))):
		return

	# Gently turn billboard horizontally toward the player relative to active camera right axis
	if player is Node3D and _sprite != null:
		var delta_pos: Vector3 = (player as Node3D).global_position - global_position
		var cam: Camera3D = get_viewport().get_camera_3d()
		var lateral: float = delta_pos.dot(cam.global_basis.x) if cam != null else delta_pos.x
		if absf(lateral) > 0.35:
			_sprite.flip_h = (lateral < 0.0)

	if am != null and am.has_method("play_ui_confirm"):
		am.call("play_ui_confirm")
	var line_data: Dictionary = pick_next_random_line()
	if dm != null and dm.has_method("start_custom_lines"):
		dm.call("start_custom_lines", [line_data], "npc_a1_" + dialogue_pool_id)
	interacted.emit(player)
