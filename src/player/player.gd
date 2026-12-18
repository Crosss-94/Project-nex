class_name Player
extends CharacterBody2D

@export var walk_speed: float = 82.0
@export var sprint_multiplier: float = 1.42
@export var footstep_surface: String = "wood"
@export var base_scale: float = 1.0
@export var enable_perspective_scale: bool = false
@export var perspective_y_min: float = 120.0
@export var perspective_y_max: float = 480.0
@export var perspective_scale_min: float = 0.72
@export var perspective_scale_max: float = 1.25

@onready var composer: SpriteComposer = $SpriteComposer
@onready var interact_area: Area2D = $InteractArea

var controls_locked: bool = false
var _walk_timer: float = 0.0
var _walk_step_index: int = 0
var _facing: Vector2 = Vector2.DOWN
var _nearby_interactables: Array[Interactable] = []
var _active_interactable: Interactable = null


func _ready() -> void:
	add_to_group("player")
	GameState.state_changed.connect(_on_game_state_changed)
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	refresh_appearance()
	_update_perspective_scale()


func refresh_appearance() -> void:
	if composer != null:
		composer.apply_appearance(GameState.appearance)


func set_facing_direction(dir_name: String) -> void:
	match dir_name:
		"up":
			_facing = Vector2.UP
		"left":
			_facing = Vector2.LEFT
		"right":
			_facing = Vector2.RIGHT
		_:
			_facing = Vector2.DOWN
	if composer != null:
		composer.set_direction_from_name(dir_name)
		composer.set_frame_column(0)


func is_input_blocked() -> bool:
	return controls_locked or DialogueManager.is_active or SceneManager.is_transitioning


func _physics_process(delta: float) -> void:
	if is_input_blocked():
		velocity = Vector2.ZERO
		composer.set_frame_column(0)
		_walk_timer = 0.0
		_clear_active_prompt()
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed: float = walk_speed
	if Input.is_action_pressed("sprint"):
		speed *= sprint_multiplier

	# Scale movement slightly with room visual scale so stride feels consistent
	var move_scale: float = clampf(scale.x, 0.72, 1.8)
	velocity = input_vec * speed * move_scale
	move_and_slide()

	if input_vec.length_squared() > 0.01:
		_facing = input_vec.normalized()
		composer.set_direction_vector(_facing)
		var anim_rate: float = 7.6 if Input.is_action_pressed("sprint") else 5.6
		_walk_timer += delta * anim_rate
		var next_step: int = int(floor(_walk_timer)) % 4
		if next_step != _walk_step_index:
			_walk_step_index = next_step
			composer.set_frame_column(_walk_step_index)
			if _walk_step_index == 1 or _walk_step_index == 3:
				AudioManager.play_footstep(footstep_surface)
	else:
		_walk_timer = 0.0
		_walk_step_index = 0
		composer.set_frame_column(0)

	_update_perspective_scale()
	_update_active_interactable()


func _unhandled_input(event: InputEvent) -> void:
	if is_input_blocked():
		return
	if event.is_action_pressed("interact") and _active_interactable != null:
		if _active_interactable.enabled:
			get_viewport().set_input_as_handled()
			_active_interactable.interact(self)


func _update_perspective_scale() -> void:
	if enable_perspective_scale:
		var t: float = inverse_lerp(perspective_y_min, perspective_y_max, global_position.y)
		var s: float = lerpf(perspective_scale_min, perspective_scale_max, clampf(t, 0.0, 1.0))
		scale = Vector2(s, s)
	else:
		scale = Vector2(base_scale, base_scale)


func _update_active_interactable() -> void:
	# Clean freed or disabled entries
	var best: Interactable = null
	var best_score: float = INF
	for i in range(_nearby_interactables.size() - 1, -1, -1):
		var item: Interactable = _nearby_interactables[i]
		if not is_instance_valid(item):
			_nearby_interactables.remove_at(i)
			continue
		if not item.enabled or not item.visible:
			continue
		var delta_pos: Vector2 = item.global_position - global_position
		var dist: float = delta_pos.length()
		var align_bonus: float = 0.0
		if dist > 1.0:
			var dot_v: float = _facing.dot(delta_pos.normalized())
			align_bonus = (1.0 - dot_v) * 14.0
		var score: float = dist + align_bonus
		if score < best_score:
			best_score = score
			best = item

	if best != _active_interactable:
		if is_instance_valid(_active_interactable):
			_active_interactable.set_highlighted(false)
		_active_interactable = best
		if is_instance_valid(_active_interactable):
			_active_interactable.set_highlighted(true)


func _clear_active_prompt() -> void:
	if is_instance_valid(_active_interactable):
		_active_interactable.set_highlighted(false)
		_active_interactable = null


func _on_interact_area_entered(area: Area2D) -> void:
	if area is Interactable:
		var inter: Interactable = area as Interactable
		if not _nearby_interactables.has(inter):
			_nearby_interactables.append(inter)
		if inter.has_method("on_player_entered"):
			inter.call("on_player_entered", self)


func _on_interact_area_exited(area: Area2D) -> void:
	if area is Interactable:
		var inter: Interactable = area as Interactable
		_nearby_interactables.erase(inter)
		if _active_interactable == inter:
			inter.set_highlighted(false)
			_active_interactable = null


func _on_game_state_changed() -> void:
	refresh_appearance()
