extends PrologueRoom

@onready var ysort: Node2D = $YSort
@onready var elevator_interact: Interactable = $YSort/OronaElevator
@onready var elevator_clip_mask: Polygon2D = $ElevatorSystem/ElevatorClipMask
@onready var left_door: Sprite2D = $ElevatorSystem/DoorClipMask/LeftDoor
@onready var right_door: Sprite2D = $ElevatorSystem/DoorClipMask/RightDoor
@onready var floor_display: Label = $ElevatorSystem/FloorDisplayBg/FloorLabel
@onready var call_led: ColorRect = $ElevatorSystem/CallButtonLED
@onready var cabin_light: PointLight2D = $ElevatorSystem/CabinLight

var _elevator_busy: bool = false


func _on_room_ready() -> void:
	elevator_interact.interacted.connect(_on_elevator_interacted)
	call_led.visible = false
	cabin_light.energy = 0.0
	floor_display.text = "▲ 5"
	# Guarantee player starts cleanly in YSort outside the elevator clip
	if player != null and player.get_parent() != ysort:
		player.reparent(ysort, true)
		player.z_as_relative = true
		player.z_index = 0
		player.visible = true
		player.visual.set_shadow_visible(true)


func _on_elevator_interacted(_p: Player) -> void:
	if _elevator_busy or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_elevator_busy = true
	elevator_interact.set_highlighted(false)
	elevator_interact.enabled = false
	player.controls_locked = true

	# 1. Press call button -> chime & LED illuminates
	call_led.visible = true
	AudioManager.play_elevator_beep()
	await get_tree().create_timer(0.28).timeout

	await DialogueManager.play_and_wait("corridor_elevator_call")

	# 2. Arrival ding + open 100% opaque stainless steel ORONA doors smoothly to the sides
	AudioManager.play_elevator_ding()
	AudioManager.play_elevator_doors()
	var tw_open: Tween = create_tween().set_parallel(true)
	tw_open.tween_property(left_door, "position:x", 1310.0 - 131.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(right_door, "position:x", 1570.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(cabin_light, "energy", 0.98, 0.48)
	await tw_open.finished

	# 3. Walk player to threshold, then reparent into GPU-clipped ElevatorClipMask (z_as_relative=false, z_index=11)!
	player.set_facing_direction("up")
	player.visual.set_frame_column(2)
	var tw_approach: Tween = create_tween()
	tw_approach.tween_property(player, "global_position", Vector2(1440.0, 882.0), 0.30).set_trans(Tween.TRANS_SINE)
	await tw_approach.finished

	# Reparent strictly into ElevatorClipMask (z=11, clip_children=CLIP_CHILDREN_ONLY)
	# Absolute Z: Shadow=10, Body=11, Backpack=12 -> ALL STRICTLY BEHIND LeftDoor/RightDoor (z=20) & Frame (z=25)!
	player.reparent(elevator_clip_mask, true)
	player.z_as_relative = true
	player.z_index = 0
	var tw_enter: Tween = create_tween().set_parallel(true)
	tw_enter.tween_property(player, "global_position", Vector2(1440.0, 840.0), 0.38).set_trans(Tween.TRANS_SINE)
	tw_enter.tween_property(player, "scale", Vector2(1.96, 1.96), 0.38)
	await tw_enter.finished

	player.set_facing_direction("down")
	player.visual.set_frame_column(0)
	await get_tree().create_timer(0.14).timeout

	# 4. Slide 100% opaque metallic doors shut (z=20, overlapping 4px at center seam) strictly IN FRONT of player (z=11)!
	AudioManager.play_elevator_doors()
	var tw_close: Tween = create_tween().set_parallel(true)
	tw_close.tween_property(left_door, "position:x", 1310.0, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(right_door, "position:x", 1437.0, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(cabin_light, "energy", 0.0, 0.46)
	await tw_close.finished

	# Backup hide player + contact shadow once doors reach 100% closed!
	player.visible = false
	player.visual.set_shadow_visible(false)
	call_led.visible = false

	# 5. Motor hum + live floor countdown 5 -> 4 -> 3 -> 2 -> 1 -> 0!
	AudioManager.play_elevator_hum()
	for fl in ["▼ 4", "▼ 3", "▼ 2", "▼ 1", "● 0"]:
		await get_tree().create_timer(0.28).timeout
		floor_display.text = fl
		AudioManager.play_ui_hover()
	AudioManager.play_elevator_ding()
	await get_tree().create_timer(0.32).timeout

	# 6. Restore clean neutral scale before luminous iris transition into Móstoles exterior!
	player.scale = Vector2.ONE
	SceneManager.change_scene(
		"res://scenes/prologue/building_exterior.tscn",
		"from_portal",
		SceneManager.TransitionStyle.IRIS,
		"down"
	)
