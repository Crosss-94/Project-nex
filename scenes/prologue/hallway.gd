extends PrologueRoom

const BG_MARCOS: Texture2D = preload("res://assets/environments/hallway_marcos_bg.png")
const BG_HECTOR: Texture2D = preload("res://assets/environments/hallway_hector_bg.png")

@export_group("Hallway Depth Scale")
@export var scale_at_far_end: float = 2.55
@export var scale_at_entryway: float = 1.88

@onready var bg_sprite: Sprite2D = $Background
@onready var marcos_closed_door_patch: Sprite2D = $MarcosClosedDoorPatch
@onready var bullet_hole_sprite: Sprite2D = $EasterEggFX/BulletHole
@onready var muzzle_flash_light: PointLight2D = $EasterEggFX/MuzzleFlashLight
@onready var wood_splinters: GPUParticles2D = $EasterEggFX/WoodSplinters
@onready var gun_smoke: GPUParticles2D = $EasterEggFX/GunSmoke
@onready var flash_overlay: ColorRect = $CutsceneOverlay/FlashOverlay
@onready var marcos_room_door: Interactable = $YSort/MarcosRoomDoor
@onready var hector_room_door: Interactable = $YSort/HectorRoomDoor
@onready var bedroom_spill_light: PointLight2D = $Lighting/BedroomSpillLight
@onready var sun_spill_overlay: ColorRect = $Lighting/SunSpillOverlay

var _time: float = 0.0
var _knock_busy: bool = false


func _on_room_ready() -> void:
	# Apply configured hallway depth scale curve synchronously before first visible frame!
	perspective_scale_min = scale_at_far_end
	perspective_scale_max = scale_at_entryway
	if player != null:
		player.perspective_scale_min = scale_at_far_end
		player.perspective_scale_max = scale_at_entryway
		player.apply_scale_immediately()

	var is_hector: bool = (GameState.selected_character == "hector")
	bg_sprite.texture = BG_HECTOR if is_hector else BG_MARCOS
	marcos_closed_door_patch.visible = is_hector
	bullet_hole_sprite.visible = false
	muzzle_flash_light.energy = 0.0
	flash_overlay.color.a = 0.0

	if is_hector:
		marcos_room_door.set_prompt_label("Cuarto de Marcos")
		hector_room_door.set_prompt_label("Mi habitación")
		bedroom_spill_light.position = Vector2(760.0, 560.0)
		sun_spill_overlay.position = Vector2(580.0, 260.0)
	else:
		marcos_room_door.set_prompt_label("Mi habitación")
		hector_room_door.set_prompt_label("Cuarto de Héctor")
		bedroom_spill_light.position = Vector2(710.0, 1390.0)
		sun_spill_overlay.position = Vector2(520.0, 1060.0)

	marcos_room_door.interacted.connect(_on_marcos_door_interacted)
	hector_room_door.interacted.connect(_on_hector_door_interacted)


func _process(delta: float) -> void:
	_time += delta
	if bedroom_spill_light != null:
		bedroom_spill_light.energy = 0.72 + 0.05 * sin(_time * 1.4)


func _on_marcos_door_interacted(_p: Player) -> void:
	if _knock_busy or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if GameState.selected_character == "marcos":
		AudioManager.play_door_open()
		SceneManager.change_scene(
			"res://scenes/prologue/bedroom_marcos.tscn",
			"from_hallway",
			SceneManager.TransitionStyle.WIPE_LEFT,
			"left"
		)
		return

	# Hector knocking on Marcos's closed room -> 3-stage Easter Egg!
	_knock_busy = true
	var knocks: int = GameState.increment_marcos_door_knocks()

	if knocks == 1:
		AudioManager.play_door_knock()
		_rattle_marcos_door(7.0)
		await get_tree().create_timer(0.14).timeout
		await DialogueManager.play_and_wait("hallway_marcos_shout_1")
		_knock_busy = false
	elif knocks == 2:
		AudioManager.play_door_knock()
		_rattle_marcos_door(13.0)
		shake_camera(14.0, 0.34)
		await get_tree().create_timer(0.16).timeout
		AudioManager.play_door_knock()
		await get_tree().create_timer(0.12).timeout
		await DialogueManager.play_and_wait("hallway_marcos_shout_2")
		_knock_busy = false
	else:
		await _run_marcos_discord_gameover_cutscene()


func _run_marcos_discord_gameover_cutscene() -> void:
	# 1. Lock controls immediately & orient Hector toward Marcos's closed door
	player.controls_locked = true
	marcos_room_door.enabled = false
	marcos_room_door.set_highlighted(false)
	player.set_facing_direction("left")

	# 2. Sudden eerie silence + tense pause + furious footsteps & door slam behind door!
	AudioManager.set_ambient("none")
	await get_tree().create_timer(0.48).timeout
	AudioManager.play_heavy_steps_slam()
	_rattle_marcos_door(20.0)
	shake_camera(18.0, 0.45)
	await get_tree().create_timer(0.55).timeout

	# 3. Super-angry rage shout from Marcos!
	await DialogueManager.play_and_wait("hallway_marcos_shout_3")
	await get_tree().create_timer(0.12).timeout

	# 4. Dramatic stylized gunshot through the closed door!
	AudioManager.play_gunshot_wood()
	bullet_hole_sprite.visible = true
	muzzle_flash_light.energy = 3.8
	wood_splinters.restart()
	wood_splinters.emitting = true
	gun_smoke.restart()
	gun_smoke.emitting = true
	_rattle_marcos_door(26.0)

	# Brief crimson flash + dramatic hitstop (0.08s)
	flash_overlay.color = Color(0.95, 0.14, 0.10, 0.68)
	var tw_flash: Tween = create_tween().set_parallel(true)
	tw_flash.tween_property(muzzle_flash_light, "energy", 0.0, 0.20)
	tw_flash.tween_property(flash_overlay, "color:a", 0.0, 0.32)

	await get_tree().create_timer(0.08).timeout
	shake_camera(30.0, 0.52)

	# 5. Hector knockback & collapse onto the hallway wood floor + dramatic camera zoom!
	var knock_target: Vector2 = Vector2(minf(player.global_position.x + 150.0, 1140.0), player.global_position.y + 24.0)
	var tw_fall: Tween = create_tween().set_parallel(true)
	tw_fall.tween_property(player, "global_position", knock_target, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_fall.tween_property(player, "rotation_degrees", 88.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if camera != null:
		tw_fall.tween_property(camera, "zoom", Vector2(1.24, 1.24), 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.32).timeout
	AudioManager.play_body_thud()

	# Fade darkness cleanly into FIN DEL JUEGO screen!
	await get_tree().create_timer(0.65).timeout
	flash_overlay.color = Color(0.02, 0.01, 0.03, 0.0)
	var tw_dark: Tween = create_tween()
	tw_dark.tween_property(flash_overlay, "color:a", 0.92, 0.72)
	await tw_dark.finished

	SceneManager.change_scene(
		"res://scenes/ui/game_over.tscn",
		"default",
		SceneManager.TransitionStyle.FADE
	)


func _on_hector_door_interacted(_p: Player) -> void:
	if _knock_busy or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if GameState.selected_character == "hector":
		AudioManager.play_door_open()
		SceneManager.change_scene(
			"res://scenes/prologue/bedroom_hector.tscn",
			"from_hallway",
			SceneManager.TransitionStyle.WIPE_LEFT,
			"right"
		)
	else:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("hallway_hector_door_closed")


func _rattle_marcos_door(strength: float = 8.0) -> void:
	var base_pos: Vector2 = marcos_closed_door_patch.position
	var tw: Tween = create_tween()
	tw.tween_property(marcos_closed_door_patch, "position:x", base_pos.x + strength, 0.04)
	tw.tween_property(marcos_closed_door_patch, "position:x", base_pos.x - strength * 0.85, 0.04)
	tw.tween_property(marcos_closed_door_patch, "position:x", base_pos.x + strength * 0.6, 0.04)
	tw.tween_property(marcos_closed_door_patch, "position:x", base_pos.x - strength * 0.35, 0.04)
	tw.tween_property(marcos_closed_door_patch, "position:x", base_pos.x, 0.04)
