extends PrologueRoom

# Exterior of I.E.S. Manuel de Falla:
# - Before class (`GameState.class_finished == false`): open right gate leaf -> entering launches classroom.tscn!
# - After class (`GameState.class_finished == true`): swaps background to Nano Banana 3 closed-gate variant
#   (`school_exterior_closed_bg.png`), enables ClosedGateBlocker, and prevents re-entering the high school.

const OPEN_GATE_BG: Texture2D = preload("res://assets/environments/school_exterior_bg.png")
const CLOSED_GATE_BG: Texture2D = preload("res://assets/environments/school_exterior_closed_bg.png")

@onready var background_sprite: Sprite2D = $Background
@onready var closed_gate_blocker: CollisionPolygon2D = $Collisions/ClosedGateBlocker
@onready var school_gate_interact: Interactable = $YSort/SchoolGateEntrance
@onready var school_gate_trigger: Area2D = $SchoolGateTrigger

var _entering_school: bool = false


func _on_room_ready() -> void:
	_sync_gate_state()
	school_gate_interact.interacted.connect(_on_school_gate_interacted)
	school_gate_trigger.body_entered.connect(_on_gate_trigger_body_entered)


func _sync_gate_state() -> void:
	var closed: bool = GameState.class_finished
	if background_sprite != null:
		background_sprite.texture = CLOSED_GATE_BG if closed else OPEN_GATE_BG
	if closed_gate_blocker != null:
		closed_gate_blocker.set_deferred("disabled", not closed)
		closed_gate_blocker.disabled = not closed
	if school_gate_trigger != null:
		school_gate_trigger.monitoring = not closed
	if school_gate_interact != null:
		school_gate_interact.prompt_label = "Verja cerrada" if closed else "Entrar al I.E.S. Manuel de Falla"


func _on_gate_trigger_body_entered(body: Node2D) -> void:
	if body == player and not GameState.class_finished:
		_enter_classroom()


func _on_school_gate_interacted(_p: Player) -> void:
	if SceneManager.is_transitioning or DialogueManager.is_active:
		return
	if GameState.class_finished:
		AudioManager.play_door_knock()
		DialogueManager.start_dialogue("school_gate_closed")
		return
	_enter_classroom()


func _enter_classroom() -> void:
	if _entering_school or SceneManager.is_transitioning or DialogueManager.is_active:
		return
	_entering_school = true
	if player != null:
		player.controls_locked = true
		player.set_facing_direction("up")
	AudioManager.play_door_open()
	await get_tree().create_timer(0.16).timeout
	SceneManager.change_scene(
		"res://scenes/prologue/classroom.tscn",
		"default",
		SceneManager.TransitionStyle.FADE
	)
