extends PrologueRoom

@onready var elevator_interact: Interactable = $YSort/OronaElevator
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


func _on_elevator_interacted(_p: Player) -> void:
	if _elevator_busy or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_elevator_busy = true
	elevator_interact.set_highlighted(false)
	elevator_interact.enabled = false
	player.controls_locked = true

	# 1. Press call button -> chime & LED lights up
	call_led.visible = true
	AudioManager.play_elevator_beep()
	await get_tree().create_timer(0.28).timeout

	await DialogueManager.play_and_wait("corridor_elevator_call")

	# 2. Slide metallic ORONA doors open revealing lit cabin!
	AudioManager.play_elevator_ding()
	AudioManager.play_elevator_doors()
	var tw_open: Tween = create_tween().set_parallel(true)
	tw_open.tween_property(door_left, "position:x", -44.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(door_right, "position:x", 88.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_open.tween_property(cabin_light, "energy", 0.95, 0.45)
	await tw_open.finished

	# 3. Walk player smoothly into elevator cabin
	player.set_facing_direction("up")
	player.composer.set_frame_column(1)
	var tw_walk: Tween = create_tween().set_parallel(true)
	tw_walk.tween_property(player, "global_position", Vector2(480.0, 276.0), 0.52).set_trans(Tween.TRANS_SINE)
	tw_walk.tween_property(player, "scale", Vector2(1.88, 1.88), 0.52)
	await tw_walk.finished
	player.set_facing_direction("down")
	player.composer.set_frame_column(0)
	# Put player behind closing metallic doors cleanly
	player.z_index = -1

	# 4. Slide ORONA doors shut
	AudioManager.play_elevator_doors()
	var tw_close: Tween = create_tween().set_parallel(true)
	tw_close.tween_property(door_left, "position:x", 0.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(door_right, "position:x", 44.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw_close.tween_property(cabin_light, "energy", 0.0, 0.42)
	await tw_close.finished
	player.visible = false
	call_led.visible = false

	# 5. Live LED floor countdown 5 -> 4 -> 3 -> 2 -> 1 -> PB
	AudioManager.play_elevator_hum()
	for fl in ["▼ 4", "▼ 3", "▼ 2", "▼ 1", "● PB"]:
		await get_tree().create_timer(0.28).timeout
		floor_display.text = fl
		AudioManager.play_ui_hover()
	AudioManager.play_elevator_ding()
	await get_tree().create_timer(0.32).timeout

	# 6. Iris transition into the sunny Móstoles exterior!
	SceneManager.change_scene(
		"res://scenes/prologue/building_exterior.tscn",
		"from_portal",
		SceneManager.TransitionStyle.IRIS,
		"down"
	)
