extends PrologueRoom

@onready var ysort: Node2D = $YSort
@onready var elevator_interact: Interactable = $YSort/OronaElevator
@onready var cabin_player_clip: Control = $ElevatorVisuals/CabinPlayerClip
@onready var door_left: Sprite2D = $ElevatorVisuals/DoorClip/DoorLeft
@onready var door_right: Sprite2D = $ElevatorVisuals/DoorClip/DoorRight
@onready var floor_display: Label = $ElevatorVisuals/FloorDisplayBg/FloorLabel
@onready var call_led: ColorRect = $ElevatorVisuals/CallButtonLED
@onready var cabin_light: PointLight2D = $ElevatorVisuals/CabinLight

var _elevator_busy: bool = false


func _on_room_ready() -> void:
	elevator_interact.interacted.connect(_on_elevator_interacted)
	call_led.visible = false
	cabin_light.energy = 0.0
	floor_display.text = "▲ 5"
	# Ensure player starts cleanly in YSort outside the elevator clip
	if player != null and player.get_parent() != ysort:
		player.reparent(ysort, true)
		player.z_index = 0
		player.visible = true


func _on_elevator_interacted(_p: Player) -> void:
	if _elevator_busy or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_elevator_busy = true
	elevator_interact.set_highlighted(false)
	elevator_interact.enabled = false
	player.controls_locked = true

	# 1. Press call button -> beep & illuminated call LED
	call_led.visible = true
	AudioManager.play_elevator_beep()
	await get_tree().create_timer(0.28).timeout

	await DialogueManager.play_and_wait("corridor_elevator_call")

	# 2. Arrival ding + open opaque stainless steel ORONA doors cleanly to the sides
	AudioManager.play_elevator_ding()
	AudioManager.play_elevator_doors()
	var tw_open: Tween = create_tween().set_parallel(true)
	tw_open.tween_property(door_left, "position:x", -131.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(door_right, "position:x", 260.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(cabin_light, "energy", 0.98, 0.48)
	await tw_open.finished

	# 3. Walk player smoothly to elevator threshold, then reparent into CabinPlayerClip (Layer 1, z=-4)!
	player.set_facing_direction("up")
	player.composer.set_frame_column(1)
	var tw_approach: Tween = create_tween()
	tw_approach.tween_property(player, "global_position", Vector2(1440.0, 882.0), 0.30).set_trans(Tween.TRANS_SINE)
	await tw_approach.finished

	# Reparent inside hardware-clipped cabin aperture (strictly BEHIND opaque DoorClip z=-2 and ORONA frame z=0!)
	player.reparent(cabin_player_clip, true)
	player.z_index = 0
	var tw_enter: Tween = create_tween().set_parallel(true)
	tw_enter.tween_property(player, "global_position", Vector2(1440.0, 838.0), 0.38).set_trans(Tween.TRANS_SINE)
	tw_enter.tween_property(player, "scale", Vector2(2.58, 2.58), 0.38)
	await tw_enter.finished

	player.set_facing_direction("down")
	player.composer.set_frame_column(0)
	await get_tree().create_timer(0.14).timeout

	# 4. Slide opaque metallic doors shut STRICTLY IN FRONT of the clipped player (0 pixels clipping!)
	AudioManager.play_elevator_doors()
	var tw_close: Tween = create_tween().set_parallel(true)
	tw_close.tween_property(door_left, "position:x", 0.0, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(door_right, "position:x", 129.0, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(cabin_light, "energy", 0.0, 0.46)
	await tw_close.finished
	call_led.visible = false

	# 5. Motor hum + live floor countdown 5 -> 4 -> 3 -> 2 -> 1 -> 0!
	AudioManager.play_elevator_hum()
	for fl in ["▼ 4", "▼ 3", "▼ 2", "▼ 1", "● 0"]:
		await get_tree().create_timer(0.28).timeout
		floor_display.text = fl
		AudioManager.play_ui_hover()
	AudioManager.play_elevator_ding()
	await get_tree().create_timer(0.32).timeout

	# 6. Luminous iris transition into the sunny Móstoles exterior!
	SceneManager.change_scene(
		"res://scenes/prologue/building_exterior.tscn",
		"from_portal",
		SceneManager.TransitionStyle.IRIS,
		"down"
	)
