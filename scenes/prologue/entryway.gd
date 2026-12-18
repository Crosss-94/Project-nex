extends PrologueRoom

const TINT_SHADER: Shader = preload("res://shaders/clothing_tint.gdshader")
const DUNK_PAIR_MASK: Texture2D = preload("res://assets/sprites/props/nike_dunk_pair_mask.png")

@onready var dunk_pair_sprite: Sprite2D = $YSort/ShoesProp/CustomDunkPair
@onready var intercom_light: PointLight2D = $Lighting/IntercomLight
@onready var corridor_led_light: PointLight2D = $Lighting/CorridorLEDLight
@onready var front_door_pivot: Node2D = $FrontDoorPivot
@onready var front_door_blocker: StaticBody2D = $FrontDoorBlocker
@onready var front_door_interact: Interactable = $YSort/FrontDoor5F

var _dunk_mat: ShaderMaterial = null
var _time: float = 0.0
var _door_animating: bool = false


func _on_room_ready() -> void:
	_dunk_mat = ShaderMaterial.new()
	_dunk_mat.shader = TINT_SHADER
	_dunk_mat.set_shader_parameter("use_mask", true)
	_dunk_mat.set_shader_parameter("mask_texture", DUNK_PAIR_MASK)
	dunk_pair_sprite.material = _dunk_mat

	corridor_led_light.energy = 0.0
	front_door_interact.interacted.connect(_on_front_door_interacted)

	GameState.state_changed.connect(_sync_dunk_floor_pair)
	_sync_dunk_floor_pair()


func _process(delta: float) -> void:
	_time += delta
	if intercom_light != null and not _door_animating:
		intercom_light.energy = 0.40 + 0.08 * sin(_time * 2.2)


func _sync_dunk_floor_pair() -> void:
	if dunk_pair_sprite == null:
		return
	var app: CharacterAppearance = GameState.appearance
	dunk_pair_sprite.visible = (not GameState.has_shoes) and (app.shoe_style == "nike_dunk")
	if dunk_pair_sprite.visible and _dunk_mat != null:
		_dunk_mat.set_shader_parameter("color_primary", app.dunk_base_color)
		_dunk_mat.set_shader_parameter("color_secondary", app.dunk_overlay_color)
		_dunk_mat.set_shader_parameter("color_accent", app.dunk_swoosh_color)
		_dunk_mat.set_shader_parameter("color_sole", app.dunk_sole_color)


func _on_front_door_interacted(_p: Player) -> void:
	if _door_animating or SceneManager.is_transitioning or DialogueManager.is_active:
		return

	# Check all required prologue conditions while keeping door SOLID & CLOSED if unmet!
	if not GameState.is_dressed:
		_rattle_closed_door()
		DialogueManager.start_dialogue("bedroom_door_need_dressed")
		return
	if not GameState.has_backpack:
		_rattle_closed_door()
		DialogueManager.start_dialogue("bedroom_door_need_backpack")
		return
	if not GameState.has_shoes:
		_rattle_closed_door()
		DialogueManager.start_dialogue("entryway_front_door_need_shoes")
		return

	# Requirements met: animated opening -> walk into 5F threshold -> closing behind player!
	_door_animating = true
	front_door_interact.enabled = false
	front_door_interact.set_highlighted(false)
	player.controls_locked = true

	# 1. Unlock latch + swing perspective armored door open revealing bright 5F LED light
	AudioManager.play_door_open()
	intercom_light.energy = 0.0
	var tw_open: Tween = create_tween().set_parallel(true)
	tw_open.tween_property(front_door_pivot, "scale:x", 0.12, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(front_door_pivot, "skew", -0.18, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(corridor_led_light, "energy", 0.92, 0.45)
	await tw_open.finished

	# 2. Disable physical door collision ONLY after door is fully open!
	front_door_blocker.set_collision_layer_value(1, false)

	# 3. Walk player physically through the open doorway toward landing 5F
	player.set_facing_direction("right")
	player.composer.set_frame_column(1)
	var tw_walk: Tween = create_tween().set_parallel(true)
	tw_walk.tween_property(player, "global_position", Vector2(1596.0, 770.0), 0.46).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(player, "modulate:a", 0.0, 0.42).set_delay(0.14)
	await tw_walk.finished

	# 4. Animate front door swinging shut behind protagonist + transition to 5F landing!
	AudioManager.play_door_open()
	var tw_close: Tween = create_tween().set_parallel(true)
	tw_close.tween_property(front_door_pivot, "scale:x", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_close.tween_property(front_door_pivot, "skew", 0.0, 0.34)
	tw_close.tween_property(corridor_led_light, "energy", 0.0, 0.30)
	await tw_close.finished

	SceneManager.change_scene(
		"res://scenes/prologue/building_corridor.tscn",
		"from_5f",
		SceneManager.TransitionStyle.WIPE_RIGHT,
		"left"
	)


func _rattle_closed_door() -> void:
	AudioManager.play_ui_cancel()
	var orig_x: float = front_door_pivot.position.x
	var tw: Tween = create_tween()
	tw.tween_property(front_door_pivot, "position:x", orig_x + 5.0, 0.05)
	tw.tween_property(front_door_pivot, "position:x", orig_x - 4.0, 0.05)
	tw.tween_property(front_door_pivot, "position:x", orig_x, 0.05)
