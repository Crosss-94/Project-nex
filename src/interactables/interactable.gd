class_name Interactable
extends Area2D

signal interacted(player: Player)

const PROMPT_SCENE: PackedScene = preload("res://src/ui/interact_prompt.tscn")

@export var prompt_label: String = "Examinar"
@export var prompt_offset: Vector2 = Vector2(0.0, -28.0)
@export var enabled: bool = true

var _prompt: Node2D = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	_prompt = PROMPT_SCENE.instantiate()
	_prompt.position = prompt_offset
	add_child(_prompt)
	_prompt.set_prompt_text(prompt_label)


func set_prompt_label(new_label: String) -> void:
	prompt_label = new_label
	if _prompt != null:
		_prompt.set_prompt_text(prompt_label)


func set_highlighted(highlighted: bool) -> void:
	if _prompt != null:
		_prompt.set_active(highlighted and enabled)


func interact(player: Player) -> void:
	if not enabled:
		return
	interacted.emit(player)
