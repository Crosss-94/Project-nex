extends PrologueRoom

@onready var intercom_light: PointLight2D = $Lighting/IntercomLight
@onready var doorway_glow_rect: ColorRect = $DoorwayLightMask/CorridorGlowRect
@onready var front_door_poly: Polygon2D = $FrontDoorNode/FrontDoorPoly
@onready var front_door_edge: Polygon2D = $FrontDoorNode/FrontDoorEdge
@onready var front_door_blocker: StaticBody2D = $FrontDoorBlocker
@onready var front_door_interact: Interactable = $YSort/FrontDoor5F

# Exact pixel coordinates of the right-wall perspective armored front door:
# Vertical far/back hinge axis (stays 100% FIXED while swinging!):
const H_BOT: Vector2 = Vector2(1498.0, 636.0)
const H_TOP: Vector2 = Vector2(1744.0, 326.0)
# Vertical near/latch edge (with brass handle):
const L_BOT_CLOSED: Vector2 = Vector2(1546.0, 902.0)
const L_TOP_CLOSED: Vector2 = Vector2(1844.0, 646.0)
# Inward horizontal swing vectors into the entryway (ZERO clipping past right wall or screen border!):
const N_BOT_IN: Vector2 = Vector2(-172.0, 34.0)
const N_TOP_IN: Vector2 = Vector2(-150.0, 14.0)

var _time: float = 0.0
var _door_animating: bool = false
var _door_open_t: float = 0.0


func _on_room_ready() -> void:
	doorway_glow_rect.modulate.a = 0.0
	front_door_interact.interacted.connect(_on_front_door_interacted)
	_set_front_door_open_amount(0.0)

	if GameState.returning_home_with_nex:
		# Ensure morning state remains complete (DRESSED_WITH_SHOES + backpack, alarm off)
		GameState.wakeup_played = true
		GameState.alarm_silenced = true
		GameState.is_dressed = true
		GameState.has_shoes = true
		GameState.has_backpack = true
		if player != null and player.visual != null:
			player.visual.refresh()
		front_door_interact.prompt_label = "Puerta principal (5F)"
		if not GameState.entered_home_with_nex_dialogue_done:
			_play_home_return_dialogue()


func _play_home_return_dialogue() -> void:
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("left")
	await get_tree().create_timer(0.36).timeout
	await DialogueManager.play_and_wait("home_return_with_nex")
	GameState.set_flag("entered_home_with_nex_dialogue_done", true)
	if player != null:
		player.controls_locked = false


func _process(delta: float) -> void:
	_time += delta
	if intercom_light != null and not _door_animating:
		intercom_light.energy = 0.36 + 0.07 * sin(_time * 2.2)


# Pivots the armored door HORIZONTALLY INWARD on its vertical hinges (H_BOT..H_TOP).
# Keeps every vertex strictly inside the entryway bounds (x <= 1844) with ZERO edge clipping!
func _set_front_door_open_amount(t: float) -> void:
	_door_open_t = clampf(t, 0.0, 1.0)
	var theta: float = _door_open_t * deg_to_rad(74.0)
	var cos_a: float = cos(theta)
	var sin_a: float = sin(theta)

	var w_bot: Vector2 = L_BOT_CLOSED - H_BOT
	var w_top: Vector2 = L_TOP_CLOSED - H_TOP

	var l_bot: Vector2 = H_BOT + w_bot * cos_a + N_BOT_IN * sin_a
	var l_top: Vector2 = H_TOP + w_top * cos_a + N_TOP_IN * sin_a

	front_door_poly.polygon = PackedVector2Array([H_BOT, H_TOP, l_top, l_bot])

	# Crisp 3D wooden/metallic edge along the swinging latch side
	var edge_thick: float = 16.0 * sin_a
	if edge_thick > 0.8:
		front_door_edge.visible = true
		var off: Vector2 = Vector2(edge_thick, edge_thick * 0.25)
		front_door_edge.polygon = PackedVector2Array([l_bot, l_top, l_top + off, l_bot + off])
	else:
		front_door_edge.visible = false

	# Strictly clipped cool-white 5F landing glow inside the doorway opening only!
	if doorway_glow_rect != null:
		doorway_glow_rect.modulate.a = _door_open_t * 0.62


func _on_front_door_interacted(_p: Player) -> void:
	if _door_animating or SceneManager.is_transitioning or DialogueManager.is_active:
		return

	if GameState.returning_home_with_nex:
		_rattle_closed_door()
		DialogueManager.start_dialogue("entryway_door_stay_home")
		return

	if not GameState.is_dressed:
		_rattle_closed_door()
		DialogueManager.start_dialogue("bedroom_door_need_dressed")
		return
	if not GameState.has_shoes:
		_rattle_closed_door()
		DialogueManager.start_dialogue("entryway_front_door_need_shoes")
		return
	if not GameState.has_backpack:
		_rattle_closed_door()
		DialogueManager.start_dialogue("entryway_front_door_need_backpack")
		return

	_door_animating = true
	front_door_interact.enabled = false
	front_door_interact.set_highlighted(false)
	player.controls_locked = true

	# 1. Unlock latch + swing armored door HORIZONTALLY INWARD on its vertical hinges!
	AudioManager.play_door_open()
	intercom_light.energy = 0.0
	var tw_open: Tween = create_tween()
	tw_open.tween_method(_set_front_door_open_amount, 0.0, 1.0, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_open.finished

	# 2. Disable solid blocker ONLY once the door is visibly open!
	front_door_blocker.set_collision_layer_value(1, false)

	# 3. Walk player cleanly across the open doorway threshold into 5F!
	player.set_facing_direction("right")
	player.visual.set_frame_column(2)
	var tw_walk: Tween = create_tween().set_parallel(true)
	tw_walk.tween_property(player, "global_position", Vector2(1590.0, 770.0), 0.48).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(player, "modulate:a", 0.0, 0.36).set_delay(0.16)
	await tw_walk.finished

	# 4. Swing door shut smoothly behind protagonist + transition to 5F landing!
	AudioManager.play_door_open()
	var tw_close: Tween = create_tween()
	tw_close.tween_method(_set_front_door_open_amount, 1.0, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_close.finished

	SceneManager.change_scene(
		"res://scenes/prologue/building_corridor.tscn",
		"from_5f",
		SceneManager.TransitionStyle.WIPE_RIGHT,
		"left"
	)


func _rattle_closed_door() -> void:
	AudioManager.play_ui_cancel()
	var tw: Tween = create_tween()
	tw.tween_method(_set_front_door_open_amount, 0.0, 0.04, 0.05)
	tw.tween_method(_set_front_door_open_amount, 0.04, 0.0, 0.05)
	tw.tween_method(_set_front_door_open_amount, 0.0, 0.03, 0.05)
	tw.tween_method(_set_front_door_open_amount, 0.03, 0.0, 0.05)
