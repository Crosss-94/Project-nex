extends PrologueRoom

# Updated U-shaped brick courtyard plaza with wooden storefront under the "VIDEOJUEGOS" neon sign.
# Preserves perspective depth-scaling (`1.38 -> 0.72`) and hard `top_y_limit = 828.0` sky clamp,
# and connects the wooden door / ENTRADA doormat directly into `game_store_interior.tscn`.

@export_group("Plaza Perspective Depth")
@export var scale_at_bottom: float = 1.38
@export var scale_at_top: float = 0.72
@export var top_y_limit: float = 828.0
@export var bottom_y_limit: float = 1050.0

@export_group("Store Destination")
@export_file("*.tscn") var next_store_interior_scene: String = "res://scenes/prologue/game_store_interior.tscn"

@onready var store_door_interact: Interactable = $YSort/GameStoreDoor
@onready var store_door_trigger: Area2D = $GameStoreDoorTrigger
@onready var neon_sign_light: PointLight2D = $Lighting/NeonSignCyanLight
@onready var window_warm_light: PointLight2D = $Lighting/RetroWindowWarmLight
@onready var open_door_light: PointLight2D = $Lighting/OpenDoorWarmLight
@onready var arcade_screen_light: PointLight2D = $Lighting/ArcadeScreenLight

var _entering_store: bool = false
var _neon_time: float = 0.0


func _on_room_ready() -> void:
	use_perspective_scale = true
	perspective_y_min = top_y_limit
	perspective_y_max = bottom_y_limit
	perspective_scale_min = scale_at_top
	perspective_scale_max = scale_at_bottom

	if player != null:
		player.enable_perspective_scale = true
		player.perspective_y_min = top_y_limit
		player.perspective_y_max = bottom_y_limit
		player.perspective_scale_min = scale_at_top
		player.perspective_scale_max = scale_at_bottom
		player.global_position.y = clampf(player.global_position.y, top_y_limit, bottom_y_limit)
		player.apply_scale_immediately()

	store_door_interact.interacted.connect(_on_store_door_interacted)
	store_door_trigger.body_entered.connect(_on_store_door_trigger_entered)


func _process(delta: float) -> void:
	_neon_time += delta
	if neon_sign_light != null:
		neon_sign_light.energy = 0.64 + 0.14 * sin(_neon_time * 3.4) + 0.04 * sin(_neon_time * 17.0)
	if window_warm_light != null:
		window_warm_light.energy = 0.54 + 0.08 * cos(_neon_time * 2.3)
	if open_door_light != null:
		open_door_light.energy = 0.62 + 0.08 * sin(_neon_time * 1.9)
	if arcade_screen_light != null:
		arcade_screen_light.energy = 0.36 + 0.10 * sin(_neon_time * 7.2)


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	# Hard vertical safety clamp guaranteeing the player NEVER climbs onto the back brick facade or sky!
	if player.global_position.y < top_y_limit:
		player.global_position.y = top_y_limit
		player.apply_scale_immediately()
	elif player.global_position.y > bottom_y_limit + 28.0:
		player.global_position.y = bottom_y_limit + 28.0
		player.apply_scale_immediately()


func _on_store_door_trigger_entered(body: Node2D) -> void:
	if body == player:
		_enter_game_store()


func _on_store_door_interacted(_p: Player) -> void:
	_enter_game_store()


func _enter_game_store() -> void:
	if _entering_store or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_entering_store = true
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")
	AudioManager.play_door_open()
	AudioManager.play_store_bell()
	await get_tree().create_timer(0.16).timeout
	SceneManager.change_scene(
		next_store_interior_scene,
		"from_plaza",
		SceneManager.TransitionStyle.WIPE_UP,
		"left"
	)
