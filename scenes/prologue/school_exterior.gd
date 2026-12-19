extends PrologueRoom

# Modular high school exterior destination (I.E.S. Manuel de Falla).
# Leaving `next_interior_scene` empty plays the "Fin de esta parte — Continuará" demo finale;
# assigning a future `school_interior.tscn` turns SchoolGateEntrance into a seamless interior transition!
@export_file("*.tscn") var next_interior_scene: String = ""

@onready var school_gate_interact: Interactable = $YSort/SchoolGateEntrance
@onready var school_gate_trigger: Area2D = $SchoolGateTrigger
@onready var finale_modal: CanvasLayer = $FinaleOverlay
@onready var btn_keep_exploring: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnExplore
@onready var btn_back_title: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnTitle

var _finale_triggered: bool = false


func _on_room_ready() -> void:
	finale_modal.visible = false
	school_gate_interact.interacted.connect(_on_school_gate_entered)
	school_gate_trigger.body_entered.connect(_on_gate_trigger_body_entered)
	btn_keep_exploring.pressed.connect(_on_keep_exploring)
	btn_back_title.pressed.connect(_on_back_to_title)


func _on_gate_trigger_body_entered(body: Node2D) -> void:
	if body == player:
		_trigger_school_arrival()


func _on_school_gate_entered(_p: Player) -> void:
	_trigger_school_arrival()


func _trigger_school_arrival() -> void:
	if _finale_triggered or SceneManager.is_transitioning or DialogueManager.is_active:
		return

	if not next_interior_scene.is_empty():
		AudioManager.play_door_open()
		SceneManager.change_scene(
			next_interior_scene,
			"from_exterior",
			SceneManager.TransitionStyle.WIPE_UP,
			"up"
		)
		return

	_finale_triggered = true
	player.controls_locked = true
	player.set_facing_direction("up")

	await get_tree().create_timer(0.22).timeout
	await DialogueManager.play_and_wait("school_gate_finale")

	GameState.set_flag("vertical_slice_completed", true)
	AudioManager.play_arcane_swell()

	finale_modal.visible = true
	btn_keep_exploring.grab_focus()


func _on_keep_exploring() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	player.controls_locked = false
	# Allow re-opening the finale card if the player steps back out and interacts again
	await get_tree().create_timer(1.0).timeout
	_finale_triggered = false


func _on_back_to_title() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	SceneManager.change_scene(
		"res://scenes/title/title_screen.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)
