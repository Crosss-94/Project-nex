extends Control

## Modal Credits Panel for NEX.

signal closed

@onready var dim_backdrop: ColorRect = $DimBackdrop
@onready var modal_frame: PanelContainer = $Center/OuterFrame
@onready var btn_close: Button = $Center/OuterFrame/Margin/MainVBox/FooterRow/BtnClose

var _is_open: bool = false
var _active_tween: Tween = null


func _ready() -> void:
	theme = NexPanel.get_ui_theme()
	if modal_frame != null:
		NexPanel.apply_to_panel(modal_frame, false, 26.0, 22.0, true)
	visible = false
	modulate.a = 0.0
	btn_close.pressed.connect(_on_close_pressed)
	btn_close.mouse_entered.connect(func() -> void:
		if _is_open:
			_play_hover()
	)
	dim_backdrop.gui_input.connect(_on_backdrop_gui_input)


func open() -> void:
	if _is_open:
		return
	_is_open = true
	visible = true
	modulate.a = 0.0
	modal_frame.pivot_offset = modal_frame.size * 0.5
	modal_frame.scale = Vector2(0.96, 0.96)

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween().set_parallel(true)
	_active_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(modal_frame, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	btn_close.grab_focus()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween().set_parallel(true)
	_active_tween.tween_property(self, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_active_tween.tween_property(modal_frame, "scale", Vector2(0.97, 0.97), 0.14)
	_active_tween.finished.connect(func() -> void:
		visible = false
		closed.emit()
	, CONNECT_ONE_SHOT)


func _input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_play_cancel()
		close()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_play_confirm()
		close()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_play_cancel()
			close()


func _on_close_pressed() -> void:
	_play_cancel()
	close()


func _play_hover() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_hover"):
		am.call("play_ui_hover")


func _play_confirm() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_confirm"):
		am.call("play_ui_confirm")


func _play_cancel() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_cancel"):
		am.call("play_ui_cancel")
