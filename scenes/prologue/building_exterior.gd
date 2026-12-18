extends PrologueRoom

@onready var finale_trigger: Area2D = $FinaleTrigger
@onready var gate_blocker: StaticBody2D = $GateBlocker
@onready var gate_interact: Interactable = $YSort/PedestrianGate
@onready var pool_shimmer: ColorRect = $PoolShimmer
@onready var finale_modal: CanvasLayer = $FinaleOverlay
@onready var btn_keep_exploring: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnExplore
@onready var btn_back_title: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnTitle

var _gate_opened: bool = false
var _finale_triggered: bool = false
var _time: float = 0.0


func _on_room_ready() -> void:
	finale_modal.visible = false
	gate_interact.interacted.connect(_on_gate_opened)
	finale_trigger.body_entered.connect(_on_finale_body_entered)
	btn_keep_exploring.pressed.connect(_on_keep_exploring)
	btn_back_title.pressed.connect(_on_back_to_title)

	if not GameState.exterior_arrival_played:
		GameState.set_flag("exterior_arrival_played", true)
		await get_tree().create_timer(0.45).timeout
		DialogueManager.start_dialogue("exterior_arrival")


func _process(delta: float) -> void:
	_time += delta
	if pool_shimmer != null:
		pool_shimmer.color.a = 0.08 + 0.06 * (sin(_time * 2.4) * 0.5 + 0.5)


func _on_gate_opened(_p: Player) -> void:
	if _gate_opened:
		return
	_gate_opened = true
	AudioManager.play_door_open()
	gate_interact.enabled = false
	gate_interact.set_highlighted(false)
	gate_blocker.set_collision_layer_value(1, false)
	# Subtle visual opening feedback
	var flash: ColorRect = ColorRect.new()
	flash.position = Vector2(246.0, 460.0)
	flash.size = Vector2(68.0, 46.0)
	flash.color = Color(1.0, 0.96, 0.85, 0.35)
	add_child(flash)
	var tw: Tween = create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.35)
	tw.tween_callback(flash.queue_free)


func _on_finale_body_entered(body: Node2D) -> void:
	if _finale_triggered or body != player:
		return
	_finale_triggered = true
	player.controls_locked = true
	player.set_facing_direction("down")

	await get_tree().create_timer(0.25).timeout
	await DialogueManager.play_and_wait("exterior_finale")

	GameState.set_flag("vertical_slice_completed", true)
	AudioManager.play_arcane_swell()

	finale_modal.visible = true
	btn_keep_exploring.grab_focus()


func _on_keep_exploring() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	player.controls_locked = false


func _on_back_to_title() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	SceneManager.change_scene(
		"res://scenes/title/title_screen.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)
