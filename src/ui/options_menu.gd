extends Control

## Modal Options Menu for NEX (Audio, Display, HD-2D Graphics, Free 3D Camera, Gameplay/HUD).
## Unified with NexPanel & nex_ui_theme.tres (slate-blue, bronze corners, cyan gem).
## Delegates persistence & live application to /root/SaveManager when available.

signal closed
signal settings_saved(cfg: Dictionary)

const SETTINGS_PATH: String = "user://settings.cfg"
const DOF_LABELS: Array[String] = ["Desactivada", "Sutil", "Activada"]

const DEFAULT_CFG: Dictionary = {
	"master_volume": 0.9,
	"sfx_volume": 0.9,
	"music_volume": 0.8,
	"fullscreen": false,
	"dof_mode": 0,
	"volumetric_fog": false,
	"text_speed": "normal",
	"show_fps": false,
	"camera_sensitivity": 0.35,
	"camera_invert_y": false,
	"camera_rmb_only": false,
	"show_minimap": true,
}

@onready var dim_backdrop: ColorRect = $DimBackdrop
@onready var modal_frame: PanelContainer = $Center/OuterFrame

@onready var slider_master: HSlider = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowMaster/ControlBox/SliderMaster
@onready var lbl_master_val: Label = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowMaster/ControlBox/ValMaster

@onready var slider_sfx: HSlider = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowSfx/ControlBox/SliderSfx
@onready var lbl_sfx_val: Label = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowSfx/ControlBox/ValSfx

@onready var slider_music: HSlider = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowMusic/ControlBox/SliderMusic
@onready var lbl_music_val: Label = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowMusic/ControlBox/ValMusic

@onready var btn_fullscreen: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowFullscreen/BtnFullscreen
@onready var btn_dof: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowDof/BtnDof
@onready var btn_fog: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowFog/BtnFog

@onready var slider_cam_sens: HSlider = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowCamSens/ControlBox/SliderCamSens
@onready var lbl_cam_sens_val: Label = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowCamSens/ControlBox/ValCamSens
@onready var btn_cam_invert: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowCamInvert/BtnCamInvert
@onready var btn_cam_rmb: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowCamRmb/BtnCamRmb

@onready var btn_text_speed: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowTextSpeed/BtnTextSpeed
@onready var btn_minimap: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowMinimap/BtnMinimap
@onready var btn_fps: Button = $Center/OuterFrame/Margin/MainVBox/Scroll/Rows/RowFps/BtnFps

@onready var btn_reset: Button = $Center/OuterFrame/Margin/MainVBox/FooterButtons/BtnReset
@onready var btn_close: Button = $Center/OuterFrame/Margin/MainVBox/FooterButtons/BtnClose
@onready var btn_save: Button = $Center/OuterFrame/Margin/MainVBox/FooterButtons/BtnSave

var _is_open: bool = false
var _suppress_signals: bool = false
var _initial_cfg: Dictionary = DEFAULT_CFG.duplicate(true)
var _draft_cfg: Dictionary = DEFAULT_CFG.duplicate(true)
var _saved_this_session: bool = false
var _active_tween: Tween = null
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	theme = NexPanel.get_ui_theme()
	if modal_frame != null:
		NexPanel.apply_to_panel(modal_frame, false, 26.0, 22.0, true)
	visible = false
	modulate.a = 0.0
	_wire_controls()


func _wire_controls() -> void:
	slider_master.value_changed.connect(_on_master_changed)
	slider_sfx.value_changed.connect(_on_sfx_changed)
	slider_music.value_changed.connect(_on_music_changed)
	slider_cam_sens.value_changed.connect(_on_cam_sens_changed)

	btn_fullscreen.pressed.connect(_toggle_fullscreen)
	btn_dof.pressed.connect(func() -> void: _cycle_dof(1))
	btn_fog.pressed.connect(_toggle_fog)
	btn_cam_invert.pressed.connect(_toggle_cam_invert)
	btn_cam_rmb.pressed.connect(_toggle_cam_rmb)
	btn_text_speed.pressed.connect(_toggle_text_speed)
	btn_minimap.pressed.connect(_toggle_minimap)
	btn_fps.pressed.connect(_toggle_fps)

	btn_reset.pressed.connect(_on_reset_pressed)
	btn_close.pressed.connect(_on_close_pressed)
	btn_save.pressed.connect(_on_save_pressed)

	dim_backdrop.gui_input.connect(_on_backdrop_gui_input)

	var focusables: Array[Control] = [
		slider_master,
		slider_sfx,
		slider_music,
		btn_fullscreen,
		btn_dof,
		btn_fog,
		slider_cam_sens,
		btn_cam_invert,
		btn_cam_rmb,
		btn_text_speed,
		btn_minimap,
		btn_fps,
		btn_reset,
		btn_close,
		btn_save,
	]
	for ctrl in focusables:
		ctrl.mouse_entered.connect(func() -> void:
			if _is_open:
				_play_hover()
		)
		ctrl.focus_entered.connect(func() -> void:
			if _is_open and not _suppress_signals:
				_play_hover()
		)

	var vertical_chain: Array[Control] = [
		slider_master,
		slider_sfx,
		slider_music,
		btn_fullscreen,
		btn_dof,
		btn_fog,
		slider_cam_sens,
		btn_cam_invert,
		btn_cam_rmb,
		btn_text_speed,
		btn_minimap,
		btn_fps,
		btn_save,
	]
	for i in range(vertical_chain.size()):
		var cur: Control = vertical_chain[i]
		var prev_ctrl: Control = vertical_chain[(i - 1 + vertical_chain.size()) % vertical_chain.size()]
		var next_ctrl: Control = vertical_chain[(i + 1) % vertical_chain.size()]
		cur.focus_neighbor_top = cur.get_path_to(prev_ctrl)
		cur.focus_neighbor_bottom = cur.get_path_to(next_ctrl)

	btn_reset.focus_neighbor_top = btn_reset.get_path_to(btn_fps)
	btn_close.focus_neighbor_top = btn_close.get_path_to(btn_fps)
	btn_save.focus_neighbor_top = btn_save.get_path_to(btn_fps)

	btn_reset.focus_neighbor_bottom = btn_reset.get_path_to(slider_master)
	btn_close.focus_neighbor_bottom = btn_close.get_path_to(slider_master)
	btn_save.focus_neighbor_bottom = btn_save.get_path_to(slider_master)

	btn_reset.focus_neighbor_right = btn_reset.get_path_to(btn_close)
	btn_reset.focus_neighbor_left = btn_reset.get_path_to(btn_save)
	btn_close.focus_neighbor_left = btn_close.get_path_to(btn_reset)
	btn_close.focus_neighbor_right = btn_close.get_path_to(btn_save)
	btn_save.focus_neighbor_left = btn_save.get_path_to(btn_close)
	btn_save.focus_neighbor_right = btn_save.get_path_to(btn_reset)


func open() -> void:
	if _is_open:
		return
	_is_open = true
	_saved_this_session = false
	if DisplayServer.get_name() != "headless":
		_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_initial_cfg = _load_current_settings()
	_draft_cfg = _initial_cfg.duplicate(true)
	_sync_ui_from_draft()

	visible = true
	modulate.a = 0.0
	modal_frame.pivot_offset = modal_frame.size * 0.5
	modal_frame.scale = Vector2(0.96, 0.96)

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween().set_parallel(true)
	_active_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(modal_frame, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_suppress_signals = true
	slider_master.grab_focus()
	_suppress_signals = false


func close(revert_if_unsaved: bool = true) -> void:
	if not _is_open:
		return
	_is_open = false
	if revert_if_unsaved and not _saved_this_session:
		_apply_preview(_initial_cfg)

	if DisplayServer.get_name() != "headless" and _prev_mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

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
		close(true)
		return

	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null:
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed:
			var is_slider: bool = focused is HSlider
			if not kev.echo and kev.keycode == KEY_W:
				_move_focus(focused, SIDE_TOP)
				get_viewport().set_input_as_handled()
				return
			elif not kev.echo and kev.keycode == KEY_S:
				_move_focus(focused, SIDE_BOTTOM)
				get_viewport().set_input_as_handled()
				return
			elif (is_slider or not kev.echo) and (kev.keycode == KEY_A or kev.keycode == KEY_LEFT):
				if _handle_horizontal_adjust(focused, -1):
					get_viewport().set_input_as_handled()
					return
			elif (is_slider or not kev.echo) and (kev.keycode == KEY_D or kev.keycode == KEY_RIGHT):
				if _handle_horizontal_adjust(focused, 1):
					get_viewport().set_input_as_handled()
					return


func _move_focus(focused: Control, side: Side) -> void:
	var target_path: NodePath = NodePath()
	match side:
		SIDE_TOP:
			target_path = focused.focus_neighbor_top
		SIDE_BOTTOM:
			target_path = focused.focus_neighbor_bottom
		SIDE_LEFT:
			target_path = focused.focus_neighbor_left
		SIDE_RIGHT:
			target_path = focused.focus_neighbor_right
	if not target_path.is_empty():
		var target: Node = focused.get_node_or_null(target_path)
		if target is Control:
			(target as Control).grab_focus()


func _handle_horizontal_adjust(focused: Control, delta_dir: int) -> bool:
	if focused == slider_master or focused == slider_sfx or focused == slider_music or focused == slider_cam_sens:
		var sl: HSlider = focused as HSlider
		sl.value = clampf(sl.value + float(delta_dir) * 5.0, sl.min_value, sl.max_value)
		return true
	if focused == btn_fullscreen:
		_toggle_fullscreen()
		return true
	if focused == btn_dof:
		_cycle_dof(delta_dir)
		return true
	if focused == btn_fog:
		_toggle_fog()
		return true
	if focused == btn_cam_invert:
		_toggle_cam_invert()
		return true
	if focused == btn_cam_rmb:
		_toggle_cam_rmb()
		return true
	if focused == btn_text_speed:
		_toggle_text_speed()
		return true
	if focused == btn_minimap:
		_toggle_minimap()
		return true
	if focused == btn_fps:
		_toggle_fps()
		return true
	if focused == btn_reset or focused == btn_close or focused == btn_save:
		_move_focus(focused, SIDE_RIGHT if delta_dir > 0 else SIDE_LEFT)
		return true
	return false


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton:
		var mev: InputEventMouseButton = event as InputEventMouseButton
		if mev.pressed and mev.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_play_cancel()
			close(true)


func _on_master_changed(val: float) -> void:
	if _suppress_signals:
		return
	_draft_cfg["master_volume"] = clampf(val / 100.0, 0.0, 1.0)
	lbl_master_val.text = "%d %%" % int(round(val))
	_apply_preview(_draft_cfg)


func _on_sfx_changed(val: float) -> void:
	if _suppress_signals:
		return
	_draft_cfg["sfx_volume"] = clampf(val / 100.0, 0.0, 1.0)
	lbl_sfx_val.text = "%d %%" % int(round(val))
	_apply_preview(_draft_cfg)


func _on_music_changed(val: float) -> void:
	if _suppress_signals:
		return
	_draft_cfg["music_volume"] = clampf(val / 100.0, 0.0, 1.0)
	lbl_music_val.text = "%d %%" % int(round(val))
	_apply_preview(_draft_cfg)


func _on_cam_sens_changed(val: float) -> void:
	if _suppress_signals:
		return
	_draft_cfg["camera_sensitivity"] = clampf(val / 100.0, 0.10, 1.50)
	lbl_cam_sens_val.text = "%d %%" % int(round(val))
	_apply_preview(_draft_cfg)


func _toggle_fullscreen() -> void:
	_draft_cfg["fullscreen"] = not bool(_draft_cfg.get("fullscreen", false))
	_play_confirm()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _cycle_dof(step: int) -> void:
	var cur: int = int(_draft_cfg.get("dof_mode", 1))
	_draft_cfg["dof_mode"] = posmod(cur + step, DOF_LABELS.size())
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_fog() -> void:
	_draft_cfg["volumetric_fog"] = not bool(_draft_cfg.get("volumetric_fog", true))
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_cam_invert() -> void:
	_draft_cfg["camera_invert_y"] = not bool(_draft_cfg.get("camera_invert_y", false))
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_cam_rmb() -> void:
	_draft_cfg["camera_rmb_only"] = not bool(_draft_cfg.get("camera_rmb_only", false))
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_text_speed() -> void:
	var cur: String = str(_draft_cfg.get("text_speed", "normal"))
	_draft_cfg["text_speed"] = "fast" if cur != "fast" else "normal"
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_minimap() -> void:
	_draft_cfg["show_minimap"] = not bool(_draft_cfg.get("show_minimap", true))
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _toggle_fps() -> void:
	_draft_cfg["show_fps"] = not bool(_draft_cfg.get("show_fps", false))
	_play_hover()
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _on_reset_pressed() -> void:
	_play_cancel()
	_draft_cfg = DEFAULT_CFG.duplicate(true)
	_sync_ui_from_draft()
	_apply_preview(_draft_cfg)


func _on_close_pressed() -> void:
	_play_cancel()
	close(true)


func _on_save_pressed() -> void:
	_play_confirm()
	_persist_settings(_draft_cfg)
	_initial_cfg = _draft_cfg.duplicate(true)
	_saved_this_session = true
	settings_saved.emit(_draft_cfg.duplicate(true))
	close(false)


func _sync_ui_from_draft() -> void:
	_suppress_signals = true
	var m_pct: int = int(round(clampf(float(_draft_cfg.get("master_volume", 0.9)), 0.0, 1.0) * 100.0))
	var s_pct: int = int(round(clampf(float(_draft_cfg.get("sfx_volume", 0.9)), 0.0, 1.0) * 100.0))
	var mu_pct: int = int(round(clampf(float(_draft_cfg.get("music_volume", 0.8)), 0.0, 1.0) * 100.0))
	var cs_pct: int = int(round(clampf(float(_draft_cfg.get("camera_sensitivity", 0.35)), 0.10, 1.50) * 100.0))

	slider_master.value = float(m_pct)
	lbl_master_val.text = "%d %%" % m_pct
	slider_sfx.value = float(s_pct)
	lbl_sfx_val.text = "%d %%" % s_pct
	slider_music.value = float(mu_pct)
	lbl_music_val.text = "%d %%" % mu_pct
	slider_cam_sens.value = float(cs_pct)
	lbl_cam_sens_val.text = "%d %%" % cs_pct

	var is_fs: bool = bool(_draft_cfg.get("fullscreen", false))
	btn_fullscreen.text = "◄  Activada  ►" if is_fs else "◄  Desactivada  ►"
	_style_value_button(btn_fullscreen, is_fs)

	var dof_idx: int = clampi(int(_draft_cfg.get("dof_mode", 1)), 0, DOF_LABELS.size() - 1)
	btn_dof.text = "◄  %s  ►" % DOF_LABELS[dof_idx]
	_style_value_button(btn_dof, dof_idx > 0)

	var fog_on: bool = bool(_draft_cfg.get("volumetric_fog", true))
	btn_fog.text = "◄  Activada  ►" if fog_on else "◄  Desactivada  ►"
	_style_value_button(btn_fog, fog_on)

	var inv_on: bool = bool(_draft_cfg.get("camera_invert_y", false))
	btn_cam_invert.text = "◄  Activado  ►" if inv_on else "◄  Desactivado  ►"
	_style_value_button(btn_cam_invert, inv_on)

	var rmb_on: bool = bool(_draft_cfg.get("camera_rmb_only", false))
	btn_cam_rmb.text = "◄  Activado  ►" if rmb_on else "◄  Desactivado  ►"
	_style_value_button(btn_cam_rmb, rmb_on)

	var is_fast: bool = str(_draft_cfg.get("text_speed", "normal")) == "fast"
	btn_text_speed.text = "◄  Rápida  ►" if is_fast else "◄  Normal  ►"
	_style_value_button(btn_text_speed, true)

	var mm_on: bool = bool(_draft_cfg.get("show_minimap", true))
	btn_minimap.text = "◄  Activado  ►" if mm_on else "◄  Desactivado  ►"
	_style_value_button(btn_minimap, mm_on)

	var fps_on: bool = bool(_draft_cfg.get("show_fps", false))
	btn_fps.text = "◄  Activado  ►" if fps_on else "◄  Desactivado  ►"
	_style_value_button(btn_fps, fps_on)
	_suppress_signals = false


func _style_value_button(btn: Button, active_tint: bool) -> void:
	var col: Color = NexPanel.COLOR_CYAN if active_tint else NexPanel.COLOR_SUBTLE
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_color_override("font_hover_color", NexPanel.COLOR_GOLD)
	btn.add_theme_color_override("font_focus_color", NexPanel.COLOR_GOLD)


func _load_current_settings() -> Dictionary:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("load_settings"):
		var loaded: Variant = sm.call("load_settings")
		if loaded is Dictionary:
			return (loaded as Dictionary).duplicate(true)

	var cfg: Dictionary = DEFAULT_CFG.duplicate(true)
	var file: ConfigFile = ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK:
		cfg["master_volume"] = float(file.get_value("audio", "master_volume", cfg["master_volume"]))
		cfg["sfx_volume"] = float(file.get_value("audio", "sfx_volume", cfg["sfx_volume"]))
		cfg["music_volume"] = float(file.get_value("audio", "music_volume", cfg["music_volume"]))
		cfg["fullscreen"] = bool(file.get_value("video", "fullscreen", cfg["fullscreen"]))
		cfg["dof_mode"] = clampi(int(file.get_value("video", "dof_mode", cfg["dof_mode"])), 0, 2)
		cfg["volumetric_fog"] = bool(file.get_value("video", "volumetric_fog", cfg["volumetric_fog"]))
		cfg["show_fps"] = bool(file.get_value("video", "show_fps", cfg["show_fps"]))
		cfg["text_speed"] = str(file.get_value("gameplay", "text_speed", cfg["text_speed"]))
		cfg["camera_sensitivity"] = float(file.get_value("camera", "sensitivity", cfg["camera_sensitivity"]))
		cfg["camera_invert_y"] = bool(file.get_value("camera", "invert_y", cfg["camera_invert_y"]))
		cfg["camera_rmb_only"] = bool(file.get_value("camera", "rmb_only", cfg["camera_rmb_only"]))
		cfg["show_minimap"] = bool(file.get_value("hud", "show_minimap", cfg["show_minimap"]))
	return cfg


func _apply_preview(cfg: Dictionary) -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("apply_settings"):
		sm.call("apply_settings", cfg)
		return
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var vol: float = clampf(float(cfg.get("master_volume", 0.9)), 0.0, 1.0)
		AudioServer.set_bus_mute(master_idx, vol <= 0.001)
		AudioServer.set_bus_volume_db(master_idx, -80.0 if vol <= 0.001 else linear_to_db(vol))


func _persist_settings(cfg: Dictionary) -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("save_settings"):
		sm.call("save_settings", cfg)
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value("audio", "master_volume", float(cfg.get("master_volume", 0.9)))
	file.set_value("audio", "sfx_volume", float(cfg.get("sfx_volume", 0.9)))
	file.set_value("audio", "music_volume", float(cfg.get("music_volume", 0.8)))
	file.set_value("video", "fullscreen", bool(cfg.get("fullscreen", false)))
	file.set_value("video", "dof_mode", int(cfg.get("dof_mode", 1)))
	file.set_value("video", "volumetric_fog", bool(cfg.get("volumetric_fog", true)))
	file.set_value("video", "show_fps", bool(cfg.get("show_fps", false)))
	file.set_value("gameplay", "text_speed", str(cfg.get("text_speed", "normal")))
	file.set_value("camera", "sensitivity", float(cfg.get("camera_sensitivity", 0.35)))
	file.set_value("camera", "invert_y", bool(cfg.get("camera_invert_y", false)))
	file.set_value("camera", "rmb_only", bool(cfg.get("camera_rmb_only", false)))
	file.set_value("hud", "show_minimap", bool(cfg.get("show_minimap", true)))
	file.save(SETTINGS_PATH)
	_apply_preview(cfg)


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
