extends PrologueRoom

# Retro Game Store Interior ("Tienda Retro") with Señor Misterioso behind the curved counter,
# perspective-sliced 3D Y-Sort across all 3 central aisles, yellow "NUEVO HOY / LANZAMIENTO" NEX display,
# 30 EUR exact checkout, wallet badge, and direct cinematic return to entryway.tscn.

const NEX_BOX_TEX: Texture2D = preload("res://assets/sprites/props/nex_game_box.png")
const NEX_BANNER_TEX: Texture2D = preload("res://assets/sprites/ui/nex_banner.png")

@export_group("Store Perspective Depth")
@export var scale_at_back: float = 1.48
@export var scale_at_front: float = 1.84
@export var back_y_limit: float = 602.0
@export var front_y_limit: float = 1044.0

@onready var nex_kiosk_interact: Interactable = $YSort/NexDisplayStand
@onready var clerk_interact: Interactable = $YSort/MysteriousClerk
@onready var exit_door_interact: Interactable = $YSort/StoreExitDoor
@onready var taken_box_cover: ColorRect = $TakenBoxCover
@onready var nex_display_light: PointLight2D = $Lighting/NexDisplayGlow
@onready var nex_poster_light: PointLight2D = $Lighting/NexPosterGlow
@onready var arcade_lights: Array[PointLight2D] = [
	$Lighting/ArcadeBlueLight,
	$Lighting/ArcadeYellowLight,
	$Lighting/ArcadePurpleLight,
	$Lighting/CRTTVLight,
]
@onready var wallet_label: Label = $WalletHUD/WalletPanel/HBox/MoneyLabel
@onready var wallet_panel: PanelContainer = $WalletHUD/WalletPanel
@onready var pickup_modal: CanvasLayer = $NexPickupOverlay

var _time: float = 0.0
var _welcome_played: bool = false
var _exiting_store: bool = false


func _on_room_ready() -> void:
	use_perspective_scale = true
	perspective_y_min = back_y_limit
	perspective_y_max = front_y_limit
	perspective_scale_min = scale_at_back
	perspective_scale_max = scale_at_front

	if player != null:
		player.enable_perspective_scale = true
		player.perspective_y_min = back_y_limit
		player.perspective_y_max = front_y_limit
		player.perspective_scale_min = scale_at_back
		player.perspective_scale_max = scale_at_front
		player.apply_scale_immediately()

	pickup_modal.visible = false
	nex_kiosk_interact.interacted.connect(_on_nex_kiosk_interacted)
	clerk_interact.interacted.connect(_on_clerk_interacted)
	exit_door_interact.interacted.connect(_on_exit_door_interacted)
	GameState.state_changed.connect(_sync_store_state)
	_sync_store_state()

	if not _welcome_played and not GameState.has_nex_game and not GameState.nex_paid:
		_welcome_played = true
		_run_welcome_sequence()


func _process(delta: float) -> void:
	_time += delta
	if nex_display_light != null:
		var boost: float = 0.52 if not GameState.has_nex_game else 0.24
		nex_display_light.energy = boost + 0.16 * sin(_time * 3.4)
	if nex_poster_light != null:
		nex_poster_light.energy = 0.34 + 0.08 * cos(_time * 2.2)
	for i in range(arcade_lights.size()):
		if arcade_lights[i] != null:
			arcade_lights[i].energy = 0.28 + 0.08 * sin(_time * (4.5 + float(i) * 1.4))


func _sync_store_state() -> void:
	if wallet_label != null:
		wallet_label.text = "%d €" % GameState.money_eur
	if taken_box_cover != null:
		taken_box_cover.visible = GameState.has_nex_game
	if nex_kiosk_interact != null:
		nex_kiosk_interact.prompt_label = "Expositor NUEVO HOY" if GameState.has_nex_game else "Coger NEX"
	if clerk_interact != null:
		if GameState.has_nex_game and not GameState.nex_paid:
			clerk_interact.prompt_label = "Pagar NEX (30 €)"
		else:
			clerk_interact.prompt_label = "Hablar (Señor Misterioso)"
	if exit_door_interact != null:
		exit_door_interact.prompt_label = "Salir y volver a casa" if GameState.nex_paid else "Salir de la tienda"


func _run_welcome_sequence() -> void:
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("left")
	await get_tree().create_timer(0.38).timeout
	await DialogueManager.play_and_wait("store_welcome")
	if player != null:
		player.controls_locked = false


func _on_nex_kiosk_interacted(_p: Player) -> void:
	if SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if GameState.has_nex_game:
		DialogueManager.start_dialogue("store_pickup_nex_already")
		return

	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")
	AudioManager.play_ui_confirm()
	GameState.set_flag("has_nex_game", true)

	# Show sleek pickup showcase card with NEX box icon & cover art while player reacts!
	pickup_modal.visible = true
	await DialogueManager.play_and_wait("store_pickup_nex")
	pickup_modal.visible = false

	if player != null:
		player.controls_locked = false


func _on_clerk_interacted(_p: Player) -> void:
	if SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if not GameState.has_nex_game:
		DialogueManager.start_dialogue("store_mysterious_hint")
		return
	if GameState.nex_paid:
		DialogueManager.start_dialogue("store_mysterious_after")
		return

	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")
	await DialogueManager.play_and_wait("store_mysterious_pay")

	GameState.pay_for_nex(30)
	AudioManager.play_cash_register()
	if wallet_panel != null:
		var tw: Tween = create_tween()
		tw.tween_property(wallet_panel, "modulate", Color(1.5, 1.35, 0.7, 1.0), 0.14)
		tw.tween_property(wallet_panel, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.36)

	if player != null:
		player.controls_locked = false


func _on_exit_door_interacted(_p: Player) -> void:
	if _exiting_store or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if not GameState.has_nex_game:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("store_exit_need_nex")
		return
	if not GameState.nex_paid:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("store_exit_need_pay")
		return

	_exiting_store = true
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("right")
	AudioManager.play_store_bell()
	AudioManager.play_door_open()
	GameState.set_flag("returning_home_with_nex", true)
	await get_tree().create_timer(0.26).timeout

	# Direct cinematic transition returning home to entryway.tscn (inside 5F armored door facing left!)
	SceneManager.change_scene(
		"res://scenes/prologue/entryway.tscn",
		"from_corridor",
		SceneManager.TransitionStyle.FADE,
		"left"
	)
