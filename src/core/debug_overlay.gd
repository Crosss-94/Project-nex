class_name DebugCollisionOverlay
extends Node2D

# Toggle with F3 in any PrologueRoom to visualize exact hitboxes, Interactables, SpawnPoints, and Player Y-Sort!
# Disabled by default during normal gameplay.

var enabled: bool = false
var _room: Node = null


func setup(room: Node) -> void:
	_room = room
	z_index = 95
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_collisions"):
		enabled = not enabled
		visible = enabled
		queue_redraw()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if enabled:
		queue_redraw()


func _draw() -> void:
	if not enabled or _room == null:
		return
	_draw_tree(_room)


func _draw_tree(node: Node) -> void:
	if node is CollisionPolygon2D:
		var cp: CollisionPolygon2D = node as CollisionPolygon2D
		if not cp.disabled and cp.polygon.size() >= 3:
			var pts: PackedVector2Array = PackedVector2Array()
			for p in cp.polygon:
				pts.append(cp.to_global(p))
			var fill_col: Color = Color(1.0, 0.22, 0.28, 0.24)
			var line_col: Color = Color(1.0, 0.35, 0.40, 0.90)
			if cp.get_parent() is StaticBody2D:
				var sb: StaticBody2D = cp.get_parent() as StaticBody2D
				if not sb.get_collision_layer_value(1):
					fill_col = Color(0.25, 0.9, 0.45, 0.16)
					line_col = Color(0.3, 0.95, 0.5, 0.7)
			draw_colored_polygon(pts, fill_col)
			var closed: PackedVector2Array = pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, line_col, 2.5)
	elif node is CollisionShape2D:
		var cs: CollisionShape2D = node as CollisionShape2D
		if not cs.disabled and cs.shape != null:
			var parent_node: Node = cs.get_parent()
			var col: Color = Color(1.0, 0.25, 0.30, 0.85)
			var fill: Color = Color(1.0, 0.25, 0.30, 0.22)
			if parent_node is Interactable:
				col = Color(0.25, 0.88, 1.0, 0.85)
				fill = Color(0.25, 0.88, 1.0, 0.14)
			elif parent_node is Player:
				col = Color(0.35, 1.0, 0.45, 0.95)
				fill = Color(0.35, 1.0, 0.45, 0.28)
			var pos: Vector2 = cs.global_position
			var scl: Vector2 = cs.global_scale
			if cs.shape is RectangleShape2D:
				var sz: Vector2 = (cs.shape as RectangleShape2D).size * scl
				var r: Rect2 = Rect2(pos - sz * 0.5, sz)
				draw_rect(r, fill, true)
				draw_rect(r, col, false, 2.5)
			elif cs.shape is CircleShape2D:
				var rad: float = (cs.shape as CircleShape2D).radius * maxf(scl.x, scl.y)
				draw_circle(pos, rad, fill)
				draw_arc(pos, rad, 0.0, TAU, 28, col, 2.5)
	elif node is Marker2D and node.get_parent() != null and node.get_parent().name == "SpawnPoints":
		var mp: Vector2 = (node as Marker2D).global_position
		draw_circle(mp, 8.0, Color(1.0, 0.86, 0.22, 0.85))
		draw_line(mp - Vector2(14, 0), mp + Vector2(14, 0), Color(1.0, 0.95, 0.4), 2.0)
		draw_line(mp - Vector2(0, 14), mp + Vector2(0, 14), Color(1.0, 0.95, 0.4), 2.0)

	for child in node.get_children():
		_draw_tree(child)
