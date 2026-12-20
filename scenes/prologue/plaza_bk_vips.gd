extends PrologueRoom

@export_group("Plaza Perspective Depth")
@export var scale_at_bottom: float = 1.50
@export var scale_at_top: float = 0.56
@export var top_y_limit: float = 616.0
@export var bottom_y_limit: float = 1020.0


func _on_room_ready() -> void:
	use_perspective_scale = true
	perspective_y_min = top_y_limit
	perspective_y_max = bottom_y_limit
	perspective_scale_min = scale_at_top
	perspective_scale_max = scale_at_bottom

	if player != null:
		player.enable_perspective_scale = true
		player.perspective_y_min = top_y_limit
		player.perspective_y_max = bottom_y_limit
		player.perspective_scale_min = scale_at_top
		player.perspective_scale_max = scale_at_bottom
		player.global_position.y = clampf(player.global_position.y, top_y_limit, bottom_y_limit)
		player.apply_scale_immediately()


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	# Hard vertical safety clamp guaranteeing the player NEVER floats up into roofs/sky!
	if player.global_position.y < top_y_limit:
		player.global_position.y = top_y_limit
		player.apply_scale_immediately()
	elif player.global_position.y > bottom_y_limit + 44.0:
		player.global_position.y = bottom_y_limit + 44.0
		player.apply_scale_immediately()
