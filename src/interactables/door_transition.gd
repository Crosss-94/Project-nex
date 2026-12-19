class_name DoorTransition
extends Interactable

@export_file("*.tscn") var target_scene: String = ""
@export var target_spawn_id: String = "default"
@export var target_facing: String = ""
@export var transition_style: int = 0 # Matches SceneManager.TransitionStyle
@export var trigger_on_enter: bool = false
@export var play_door_sound: bool = true

# Optional prologue gating conditions
@export var require_alarm_silenced: bool = false
@export var require_dressed: bool = false
@export var require_backpack: bool = false
@export var require_shoes: bool = false


func _ready() -> void:
	super._ready()
	if prompt_label == "Examinar":
		set_prompt_label("Salir")


func on_player_entered(player: Player) -> void:
	if trigger_on_enter and enabled and not SceneManager.is_transitioning and not DialogueManager.is_active:
		interact(player)


func interact(player: Player) -> void:
	if not enabled or SceneManager.is_transitioning or DialogueManager.is_active:
		return

	if require_alarm_silenced and not GameState.alarm_silenced:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("bedroom_door_need_alarm")
		return
	if require_dressed and not GameState.is_dressed:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("bedroom_door_need_dressed")
		return
	if require_backpack and not GameState.has_backpack:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("entryway_front_door_need_backpack")
		return
	if require_shoes and not GameState.has_shoes:
		AudioManager.play_ui_cancel()
		DialogueManager.start_dialogue("entryway_front_door_need_shoes")
		return

	super.interact(player)
	if target_scene.is_empty():
		return
	set_highlighted(false)
	if play_door_sound:
		AudioManager.play_door_open()
	SceneManager.change_scene(target_scene, target_spawn_id, transition_style, target_facing)
