extends PrologueRoom

# Scene 2: Acera del Mercadona (1920x1080)
# The 3 foreground parked cars (FG_CarGrey, FG_CarRed, FG_CarWhite) live inside YSort at y=1040,
# guaranteeing genuine Y-Sort occlusion over Marcos/Hector (and their backpack) as they walk behind
# the cars along the sidewalk (y=668..776)!


func _on_room_ready() -> void:
	use_perspective_scale = false
	if player != null:
		player.enable_perspective_scale = false
		player.base_scale = player_base_scale
		player.apply_scale_immediately()
