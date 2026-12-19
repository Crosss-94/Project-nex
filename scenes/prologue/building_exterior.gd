extends PrologueRoom

@onready var finale_trigger: Area2D = $FinaleTrigger
@onready var gate_blocker: StaticBody2D = $GateBlocker
@onready var gate_interact: Interactable = $YSort/PedestrianGate
@onready var left_gate_leaf: Polygon2D = $PedestrianGateVisuals/LeftGateLeaf
@onready var right_gate_leaf: Polygon2D = $PedestrianGateVisuals/RightGateLeaf
@onready var left_gate_shadow: Polygon2D = $PedestrianGateVisuals/LeftGateShadow
@onready var right_gate_shadow: Polygon2D = $PedestrianGateVisuals/RightGateShadow
@onready var pool_shimmer: ColorRect = $PoolShimmer
@onready var finale_modal: CanvasLayer = $FinaleOverlay
@onready var btn_keep_exploring: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnExplore
@onready var btn_back_title: Button = $FinaleOverlay/Center/Card/Margin/VBox/Buttons/BtnTitle

var _gate_open: bool = false
var _gate_animating: bool = false
var _finale_triggered: bool = false
var _time: float = 0.0

# Exact gate opening coordinates (left pillar hinge x=724, center x=836, right pillar hinge x=948, y=1384..1516)
const GATE_TOP_Y: float = 1384.0
const GATE_BOT_Y: float = 1516.0
const LEFT_HINGE_X: float = 724.0
const RIGHT_HINGE_X: float = 948.0
const LEAF_W: float = 112.0


func _on_room_ready() -> void:
	finale_modal.visible = false
	gate_interact.interacted.connect(_on_gate_toggled)
	finale_trigger.body_entered.connect(_on_finale_body_entered)
	btn_keep_exploring.pressed.connect(_on_keep_exploring)
	btn_back_title.pressed.connect(_on_back_to_title)
	_set_gate_open_amount(0.0)

	if not GameState.exterior_arrival_played:
		GameState.set_flag("exterior_arrival_played", true)
		await get_tree().create_timer(0.45).timeout
		DialogueManager.start_dialogue("exterior_arrival")


func _process(delta: float) -> void:
	_time += delta
	if pool_shimmer != null:
		pool_shimmer.color.a = 0.08 + 0.06 * (sin(_time * 2.4) * 0.5 + 0.5)


# Swings both dark-iron double gate leaves smoothly on their side hinges with perspective depth + shadows!
func _set_gate_open_amount(t: float) -> void:
	var clamped: float = clampf(t, 0.0, 1.0)
	var angle: float = clamped * deg_to_rad(84.0)
	var cos_a: float = cos(angle)
	var sin_a: float = sin(angle)

	# Swinging inward toward the courtyard (negative Y in top-down perspective!)
	var depth_y: float = -62.0 * sin_a
	var proj_x: float = LEAF_W * cos_a

	# Left leaf hinged at LEFT_HINGE_X (724)
	var lx_free: float = LEFT_HINGE_X + proj_x
	left_gate_leaf.polygon = PackedVector2Array([
		Vector2(LEFT_HINGE_X, GATE_TOP_Y),
		Vector2(lx_free, GATE_TOP_Y + depth_y),
		Vector2(lx_free, GATE_BOT_Y + depth_y),
		Vector2(LEFT_HINGE_X, GATE_BOT_Y),
	])
	left_gate_shadow.polygon = PackedVector2Array([
		Vector2(LEFT_HINGE_X, GATE_BOT_Y),
		Vector2(lx_free, GATE_BOT_Y + depth_y),
		Vector2(lx_free + 10.0, GATE_BOT_Y + depth_y + 20.0),
		Vector2(LEFT_HINGE_X + 6.0, GATE_BOT_Y + 18.0),
	])

	# Right leaf hinged at RIGHT_HINGE_X (948)
	var rx_free: float = RIGHT_HINGE_X - proj_x
	right_gate_leaf.polygon = PackedVector2Array([
		Vector2(rx_free, GATE_TOP_Y + depth_y),
		Vector2(RIGHT_HINGE_X, GATE_TOP_Y),
		Vector2(RIGHT_HINGE_X, GATE_BOT_Y),
		Vector2(rx_free, GATE_BOT_Y + depth_y),
	])
	right_gate_shadow.polygon = PackedVector2Array([
		Vector2(rx_free, GATE_BOT_Y + depth_y),
		Vector2(RIGHT_HINGE_X, GATE_BOT_Y),
		Vector2(RIGHT_HINGE_X - 6.0, GATE_BOT_Y + 18.0),
		Vector2(rx_free - 10.0, GATE_BOT_Y + depth_y + 20.0),
	])


func _on_gate_toggled(_p: Player) -> void:
	if _gate_animating:
		return
	_gate_animating = true
	AudioManager.play_gate_creak()

	if not _gate_open:
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate_open_amount, 0.0, 1.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished
		# Disable solid collision ONLY once the metal leaves have visibly swung open!
		gate_blocker.set_collision_layer_value(1, false)
		_gate_open = true
		gate_interact.set_prompt_label("Cerrar puerta peatonal")
	else:
		# Re-enable blocker before closing so player never clips through closing bars
		gate_blocker.set_collision_layer_value(1, true)
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate_open_amount, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		_gate_open = false
		gate_interact.set_prompt_label("Abrir puerta peatonal")

	_gate_animating = false


func _on_finale_body_entered(body: Node2D) -> void:
	if _finale_triggered or body != player:
		return
	_finale_triggered = true
	player.controls_locked = true
	player.set_facing_direction("down")

	await get_tree().create_timer(0.25).timeout
	await DialogueManager.play_and_wait("exterior_finale")

	GameState.set_flag("vertical_slice_completed", true)
	AudioManager.play_arcane_swell()

	finale_modal.visible = true
	btn_keep_exploring.grab_focus()


func _on_keep_exploring() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	player.controls_locked = false


func _on_back_to_title() -> void:
	AudioManager.play_ui_confirm()
	finale_modal.visible = false
	SceneManager.change_scene(
		"res://scenes/title/title_screen.tscn",
		"default",
		SceneManager.TransitionStyle.ARCANE
	)
