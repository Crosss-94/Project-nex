extends CanvasLayer

## Lightweight pixel-styled FPS counter managed by SaveManager.

const UPDATE_INTERVAL: float = 0.25

@onready var panel: PanelContainer = $Anchor/Panel
@onready var fps_label: Label = $Anchor/Panel/HBox/FpsLabel
@onready var ms_label: Label = $Anchor/Panel/HBox/MsLabel

var _enabled: bool = false
var _accum: float = 0.0
var _frames: int = 0


func _ready() -> void:
	layer = 120
	if panel != null:
		NexPanel.apply_to_panel(panel, true, 14.0, 7.0, false)
	visible = _enabled
	set_process(_enabled)
	_refresh_display(Engine.get_frames_per_second(), 16.6)


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	visible = enabled
	set_process(enabled)
	if enabled:
		_accum = 0.0
		_frames = 0
		_refresh_display(Engine.get_frames_per_second(), 1000.0 / maxf(float(Engine.get_frames_per_second()), 1.0))


func is_enabled() -> bool:
	return _enabled


func _process(delta: float) -> void:
	_accum += delta
	_frames += 1
	if _accum >= UPDATE_INTERVAL:
		var avg_ms: float = (_accum / maxf(float(_frames), 1.0)) * 1000.0
		var fps: float = Engine.get_frames_per_second()
		if fps <= 0.0 and avg_ms > 0.0:
			fps = 1000.0 / avg_ms
		_refresh_display(fps, avg_ms)
		_accum = 0.0
		_frames = 0


func _refresh_display(fps: float, ms: float) -> void:
	if fps_label == null or ms_label == null:
		return
	var fps_int: int = int(round(fps))
	fps_label.text = "%d FPS" % fps_int
	ms_label.text = "%.1f ms" % ms
	if fps_int >= 55:
		fps_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
	elif fps_int >= 30:
		fps_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1.0))
	else:
		fps_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42, 1.0))
