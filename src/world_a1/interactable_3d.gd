class_name Interactable3D
extends Area3D

## Base 3D interactable volume for Isla A1 (HD-2D 2.5D world).
## Lives on physics layer 3 (bitmask = 4) with mask 0 so Player25D's InteractArea detects it cleanly.

signal interacted(player: Node)
signal highlight_changed(highlighted: bool)

const PROMPT_KEY_TEXTURE_PATH: String = "res://assets/sprites/ui/prompt_e.png"
const INTERACTABLE_COLLISION_LAYER: int = 4

@export var prompt_label: String = "Hablar":
	set(value):
		prompt_label = value
		_refresh_prompt_text()
@export var prompt_height_offset: float = 2.0:
	set(value):
		prompt_height_offset = value
		if _prompt_root != null:
			_prompt_root.position = Vector3(0.0, prompt_height_offset, 0.0)
## Synced alias read by Player25D's projected 1080p HUD prompt (`prompt_offset_y`).
var prompt_offset_y: float:
	get:
		return prompt_height_offset
	set(value):
		prompt_height_offset = value
@export var dialogue_id: String = ""
@export var enabled: bool = true:
	set(value):
		enabled = value
		monitorable = value
		if not value:
			set_highlighted(false)
@export var interaction_radius: float = 2.2:
	set(value):
		interaction_radius = value
		if _default_sphere_shape != null:
			_default_sphere_shape.radius = maxf(interaction_radius, 0.75)
@export var show_floating_prompt: bool = true
@export var force_3d_prompt: bool = false

## Optional Spanish fallback lines used ONLY when dialogue_id is not yet loaded in DialogueManager.
var fallback_dialogue_lines: Array[Dictionary] = []

var _default_sphere_shape: SphereShape3D = null
var _prompt_root: Node3D = null
var _prompt_label_3d: Label3D = null
var _prompt_badge: Sprite3D = null
var _highlighted: bool = false
var _prompt_alpha: float = 0.0
var _prompt_time: float = 0.0
var _prompt_tween: Tween = null
var _keep_process_active: bool = false


func _ready() -> void:
	collision_layer = INTERACTABLE_COLLISION_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = enabled
	add_to_group("interactable_3d")

	_ensure_collision_shape()
	if show_floating_prompt:
		_build_floating_prompt()
	set_process(_keep_process_active)


func _exit_tree() -> void:
	if _prompt_tween != null and _prompt_tween.is_running():
		_prompt_tween.kill()
	_prompt_tween = null


func _ensure_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			return
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "InteractShape"
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = maxf(interaction_radius, 0.75)
	_default_sphere_shape = sphere
	shape_node.shape = sphere
	shape_node.position = Vector3(0.0, 1.0, 0.0)
	add_child(shape_node)


func _build_floating_prompt() -> void:
	_prompt_root = Node3D.new()
	_prompt_root.name = "FloatingPrompt3D"
	_prompt_root.position = Vector3(0.0, prompt_height_offset, 0.0)
	_prompt_root.visible = false
	add_child(_prompt_root)

	if ResourceLoader.exists(PROMPT_KEY_TEXTURE_PATH):
		var key_tex: Resource = ResourceLoader.load(PROMPT_KEY_TEXTURE_PATH)
		if key_tex is Texture2D:
			_prompt_badge = Sprite3D.new()
			_prompt_badge.name = "KeyBadge"
			_prompt_badge.texture = key_tex as Texture2D
			_prompt_badge.pixel_size = 0.014
			_prompt_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_prompt_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_prompt_badge.no_depth_test = true
			_prompt_badge.shaded = false
			_prompt_badge.render_priority = 12
			_prompt_badge.position = Vector3(0.0, 0.38, 0.0)
			_prompt_badge.modulate = Color(1.0, 1.0, 1.0, 0.0)
			_prompt_root.add_child(_prompt_badge)

	_prompt_label_3d = Label3D.new()
	_prompt_label_3d.name = "PromptLabel3D"
	_prompt_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label_3d.no_depth_test = true
	_prompt_label_3d.shaded = false
	_prompt_label_3d.render_priority = 13
	_prompt_label_3d.pixel_size = 0.0082
	_prompt_label_3d.font_size = 34
	_prompt_label_3d.outline_size = 11
	_prompt_label_3d.modulate = Color(0.95, 0.98, 1.0, 0.0)
	_prompt_label_3d.outline_modulate = Color(0.03, 0.05, 0.11, 0.0)
	_prompt_label_3d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label_3d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_root.add_child(_prompt_label_3d)
	_refresh_prompt_text()


func _refresh_prompt_text() -> void:
	if _prompt_label_3d == null:
		return
	if _prompt_badge != null:
		_prompt_label_3d.text = prompt_label
	else:
		_prompt_label_3d.text = "[E] " + prompt_label


func set_prompt_label(new_label: String) -> void:
	prompt_label = new_label


func get_prompt_label() -> String:
	return prompt_label


func get_prompt_world_position() -> Vector3:
	return global_position + Vector3(0.0, prompt_height_offset, 0.0)


func set_enabled(value: bool) -> void:
	enabled = value


func is_highlighted() -> bool:
	return _highlighted


func _has_active_player_hud_prompt() -> bool:
	if force_3d_prompt or not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var player_node: Node = tree.get_first_node_in_group("player_25d")
	if player_node == null:
		return false
	var hud_layer: Variant = player_node.get("prompt_layer")
	return hud_layer is CanvasLayer and (hud_layer as CanvasLayer).visible


func set_highlighted(highlighted: bool) -> void:
	var target_state: bool = highlighted and enabled
	if _highlighted == target_state:
		return
	_highlighted = target_state
	highlight_changed.emit(_highlighted)
	if _prompt_root == null:
		return

	if _prompt_tween != null and _prompt_tween.is_running():
		_prompt_tween.kill()

	# Avoid overlapping Player25D's crisp 1080p projected [E] HUD pill when active.
	var show_3d: bool = _highlighted and show_floating_prompt and not _has_active_player_hud_prompt()
	if not is_inside_tree():
		_apply_prompt_alpha(1.0 if show_3d else 0.0)
		_prompt_root.visible = show_3d
		return

	if show_3d:
		_prompt_root.visible = true
		set_process(true)

	_prompt_tween = create_tween()
	_prompt_tween.tween_method(_apply_prompt_alpha, _prompt_alpha, 1.0 if show_3d else 0.0, 0.14)
	if not show_3d:
		_prompt_tween.tween_callback(func() -> void:
			if not (_highlighted and show_floating_prompt and not _has_active_player_hud_prompt()) and _prompt_root != null:
				_prompt_root.visible = false
				if not _keep_process_active:
					set_process(false)
		)


func _apply_prompt_alpha(alpha: float) -> void:
	_prompt_alpha = clampf(alpha, 0.0, 1.0)
	if _prompt_label_3d != null:
		_prompt_label_3d.modulate = Color(0.95, 0.98, 1.0, _prompt_alpha)
		_prompt_label_3d.outline_modulate = Color(0.03, 0.05, 0.11, _prompt_alpha * 0.96)
	if _prompt_badge != null:
		_prompt_badge.modulate = Color(1.0, 1.0, 1.0, _prompt_alpha)


func _process(delta: float) -> void:
	_update_floating_prompt(delta)


func _update_floating_prompt(delta: float) -> void:
	if _prompt_root == null or not _prompt_root.visible:
		if not _keep_process_active:
			set_process(false)
		return
	_prompt_time += delta * 4.2
	var bob_y: float = sin(_prompt_time) * 0.08
	_prompt_root.position = Vector3(0.0, prompt_height_offset + bob_y, 0.0)


func _get_dialogue_manager() -> Node:
	return get_node_or_null("/root/DialogueManager")


func _get_scene_manager() -> Node:
	return get_node_or_null("/root/SceneManager")


func interact(player: Node) -> void:
	if not enabled:
		return
	var dlg: Node = _get_dialogue_manager()
	if dlg != null and bool(dlg.get("is_active")):
		return
	var sm: Node = _get_scene_manager()
	if sm != null and bool(sm.get("is_transitioning")):
		return
	interacted.emit(player)
	if not dialogue_id.is_empty():
		_trigger_dialogue(dialogue_id)
	elif not fallback_dialogue_lines.is_empty() and dlg != null and dlg.has_method("start_custom_lines"):
		dlg.call("start_custom_lines", fallback_dialogue_lines, name.to_snake_case())


func _trigger_dialogue(target_id: String) -> void:
	if target_id.is_empty():
		return
	var dlg: Node = _get_dialogue_manager()
	if dlg == null:
		return
	var dialogue_exists: bool = false
	if dlg.has_method("has_dialogue"):
		dialogue_exists = bool(dlg.call("has_dialogue", target_id))
	else:
		var entries_var: Variant = dlg.get("_entries")
		if entries_var is Dictionary:
			dialogue_exists = (entries_var as Dictionary).has(target_id)

	if dialogue_exists and dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", target_id)
	elif not fallback_dialogue_lines.is_empty() and dlg.has_method("start_custom_lines"):
		dlg.call("start_custom_lines", fallback_dialogue_lines, target_id)
	elif dlg.has_method("start_dialogue"):
		dlg.call("start_dialogue", target_id)
