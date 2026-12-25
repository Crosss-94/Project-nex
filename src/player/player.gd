class_name Player
extends CharacterBody2D

@export var walk_speed: float = 260.0
@export var sprint_multiplier: float = 1.45
@export var footstep_surface: String = "wood"
@export var base_scale: float = 1.0
@export var enable_perspective_scale: bool = false
@export var perspective_y_min: float = 480.0
@export var perspective_y_max: float = 2240.0
@export var perspective_scale_min: float = 2.55
@export var perspective_scale_max: float = 1.85

@onready var visual: CharacterVisual = $CharacterVisual
@onready var interact_area: Area2D = $InteractArea

var controls_locked: bool = false
var debug_speed_multiplier: float = 1.0
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _walk_phase: int = -1
var _facing: Vector2 = Vector2.DOWN
var _nearby_interactables: Array[Interactable] = []
var _active_interactable: Interactable = null


func _ready() -> void:
	add_to_group("player")
	GameState.state_changed.connect(_on_game_state_changed)
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	refresh_appearance()
	apply_scale_immediately()


func refresh_appearance() -> void:
	if visual != null:
		visual.refresh()


func apply_scale_immediately() -> void:
	_update_perspective_scale()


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
	if visual != null:
		visual.set_direction_from_name(dir_name)
		visual.set_frame_column(0)


func is_input_blocked() -> bool:
	var dbg: Node = get_node_or_null("/root/DebugMenu")
	var debug_open: bool = dbg != null and bool(dbg.get("is_open"))
	return controls_locked or DialogueManager.is_active or SceneManager.is_transitioning or debug_open


func _physics_process(delta: float) -> void:
	if is_input_blocked():
		velocity = Vector2.ZERO
		_idle_timer += delta
		visual.set_frame_column(1 if int(floor(_idle_timer * 1.2)) % 2 == 1 else 0)
		_walk_timer = 0.0
		_walk_phase = -1
		_clear_active_prompt()
		return

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_sprinting: bool = Input.is_action_pressed("sprint")
	var speed: float = walk_speed * (sprint_multiplier if is_sprinting else 1.0) * clampf(debug_speed_multiplier, 0.5, 15.0)

	var depth_factor: float = clampf(scale.x / 1.85, 0.55, 1.55)
	velocity = input_vec * speed * depth_factor
	if enable_perspective_scale:
		velocity.y *= 0.90
	move_and_slide()

	if input_vec.length_squared() > 0.01:
		_idle_timer = 0.0
		_facing = input_vec.normalized()
		visual.set_direction_vector(_facing)

		var walk_count: int = visual.get_walk_frame_count()
		# Calibrate FPS directly to frame count + sprint state to eliminate foot sliding!
		# 8-frame cycle (Marcos): 10.8 FPS walk / 15.4 FPS sprint (~2.7 / 3.85 footsteps/sec)
		# 4-frame cycle (Hector):  7.6 FPS walk / 11.2 FPS sprint
		var anim_fps: float = 0.0
		if walk_count >= 8:
			anim_fps = 15.4 if is_sprinting else 10.8
		else:
			anim_fps = 11.2 if is_sprinting else 7.6

		_walk_timer += delta * anim_fps
		var next_phase: int = int(floor(_walk_timer)) % walk_count
		if next_phase != _walk_phase:
			_walk_phase = next_phase
			visual.set_frame_column(2 + _walk_phase)
			var half_cycle: int = maxi(1, walk_count / 2)
			if _walk_phase == 0 or _walk_phase == half_cycle:
				AudioManager.play_footstep(footstep_surface)
	else:
		_walk_timer = 0.0
		_walk_phase = -1
		_idle_timer += delta
		var breath_col: int = 1 if int(floor(_idle_timer * 1.2)) % 2 == 1 else 0
		visual.set_frame_column(breath_col)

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
		if dist > 2.0:
			var dot_v: float = _facing.dot(delta_pos.normalized())
			align_bonus = (1.0 - dot_v) * 42.0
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
