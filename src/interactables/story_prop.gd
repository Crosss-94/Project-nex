class_name StoryProp
extends Interactable

signal state_toggled(flag_name: String)

@export var dialogue_id: String = ""
@export var sets_flag: String = ""
@export var dialogue_before_id: String = ""
@export var dialogue_after_id: String = ""
@export var sfx_action: String = "" # "alarm_stop", "cloth", "backpack", "shoes", "ui_confirm"
@export var hide_after_flag: bool = false
@export var label_after_flag: String = ""


func _ready() -> void:
	super._ready()
	GameState.state_changed.connect(_sync_visual_state)
	_sync_visual_state()


func _is_flag_set() -> bool:
	if sets_flag.is_empty():
		return false
	match sets_flag:
		"alarm_silenced":
			return GameState.alarm_silenced
		"is_dressed":
			return GameState.is_dressed
		"has_backpack":
			return GameState.has_backpack
		"has_shoes":
			return GameState.has_shoes
		_:
			return false


func _sync_visual_state() -> void:
	if _is_flag_set():
		if hide_after_flag:
			enabled = false
			visible = false
			set_highlighted(false)
		elif not label_after_flag.is_empty():
			set_prompt_label(label_after_flag)


func interact(player: Player) -> void:
	if not enabled or DialogueManager.is_active or SceneManager.is_transitioning:
		return
	super.interact(player)

	if not sets_flag.is_empty():
		if not _is_flag_set():
			_play_action_sfx()
			GameState.set_flag(sets_flag, true)
			state_toggled.emit(sets_flag)
			if not dialogue_before_id.is_empty():
				DialogueManager.start_dialogue(dialogue_before_id)
		else:
			if not dialogue_after_id.is_empty():
				DialogueManager.start_dialogue(dialogue_after_id)
	elif not dialogue_id.is_empty():
		DialogueManager.start_dialogue(dialogue_id)


func _play_action_sfx() -> void:
	match sfx_action:
		"alarm_stop":
			AudioManager.stop_alarm_loop()
			AudioManager.play_ui_confirm()
		"cloth":
			AudioManager.play_cloth_rustle()
		"backpack":
			AudioManager.play_backpack_zip()
		"shoes":
			AudioManager.play_shoes_equip()
		"ui_confirm":
			AudioManager.play_ui_confirm()
