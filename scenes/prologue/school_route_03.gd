extends PrologueRoom

# CaixaBank street & tree-lined school avenue.
# The concrete stairs & ramp between CaixaBank and the ivy-covered brick wall lead to the alley corridor
# once the player has finished class (`GameState.class_finished == true`).

@onready var alley_trigger: Area2D = $AlleyStairsTrigger
@onready var alley_interact: Interactable = $YSort/AlleyStairsInteract

var _handling_alley: bool = false


func _on_room_ready() -> void:
	alley_trigger.body_entered.connect(_on_alley_trigger_entered)
	alley_interact.interacted.connect(_on_alley_interacted)
	alley_interact.prompt_label = "Entrar al callejón" if GameState.class_finished else "Escaleras del callejón"


func _on_alley_trigger_entered(body: Node2D) -> void:
	if body == player:
		_attempt_enter_alley()


func _on_alley_interacted(_p: Player) -> void:
	_attempt_enter_alley()


func _attempt_enter_alley() -> void:
	if _handling_alley or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_handling_alley = true

	if not GameState.class_finished:
		if player != null:
			player.controls_locked = true
			player.set_facing_direction("down")
		AudioManager.play_ui_cancel()
		await DialogueManager.play_and_wait("caixabank_alley_locked")
		if player != null:
			# Gently step back down off the trigger band so it won't immediately re-fire
			player.global_position.y = maxf(player.global_position.y, 636.0)
			player.controls_locked = false
		await get_tree().create_timer(0.25).timeout
		_handling_alley = false
		return

	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")
	GameState.set_flag("visited_alley", true)
	SceneManager.change_scene(
		"res://scenes/prologue/alley_corridor.tscn",
		"from_caixabank",
		SceneManager.TransitionStyle.WIPE_UP,
		"right"
	)
