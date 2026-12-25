extends CanvasLayer

# Pixel-crisp JRPG ObjectiveCard HUD for NEX (top-left anchored, 1080p native).
# Automatically binds to /root/ObjectiveManager (with safe fallback to /root/GameState).

const PATH_CHECKBOX_EMPTY: String = "res://assets/sprites/ui/objective_checkbox_empty.png"
const PATH_CHECKBOX_CHECKED: String = "res://assets/sprites/ui/objective_checkbox_checked.png"

const BASE_ANCHOR_POS: Vector2 = Vector2(28.0, 24.0)
const MIN_CARD_WIDTH: float = 360.0
const MAX_CARD_WIDTH: float = 620.0
const GEM_CORNER_OFFSET: Vector2 = Vector2(-24.0, -4.0)

const COLOR_COUNTER_ACTIVE: Color = Color(0.392, 0.902, 1.0, 1.0)     # #64e6ff
const COLOR_COUNTER_DONE: Color = Color(0.447, 1.0, 0.784, 1.0)       # #72ffc8
const COLOR_TASK_ACTIVE: Color = Color(0.945, 0.961, 0.980, 1.0)      # #f1f5fa
const COLOR_TASK_DONE: Color = Color(0.840, 0.988, 0.935, 1.0)        # #d6fcef

@onready var slide_container: Control = $SlideContainer
@onready var card_panel: PanelContainer = $SlideContainer/CardPanel
@onready var header_label: Label = $SlideContainer/CardPanel/ContentVBox/HeaderBar/HeaderHBox/HeaderLabel
@onready var sparkle_left: TextureRect = $SlideContainer/CardPanel/ContentVBox/HeaderBar/HeaderHBox/SparkleLeft
@onready var sparkle_right: TextureRect = $SlideContainer/CardPanel/ContentVBox/HeaderBar/HeaderHBox/SparkleRight
@onready var mission_title_label: Label = $SlideContainer/CardPanel/ContentVBox/BodyVBox/MissionTitleLabel
@onready var checkbox_icon: TextureRect = $SlideContainer/CardPanel/ContentVBox/BodyVBox/SubtaskRow/CheckboxIcon
@onready var task_label: Label = $SlideContainer/CardPanel/ContentVBox/BodyVBox/SubtaskRow/TaskLabel
@onready var counter_spacer: Control = $SlideContainer/CardPanel/ContentVBox/BodyVBox/SubtaskRow/CounterSpacer
@onready var counter_label: Label = $SlideContainer/CardPanel/ContentVBox/BodyVBox/SubtaskRow/CounterLabel
@onready var gem_glow: TextureRect = $SlideContainer/GemGlow
@onready var corner_gem: TextureRect = $SlideContainer/CornerGem

var _tex_checkbox_empty: Texture2D = null
var _tex_checkbox_checked: Texture2D = null
var _anim_time: float = 0.0
var _hud_visible: bool = true
var _last_objective_id: String = ""
var _last_completed: bool = false
var _last_current: int = -1
var _update_tween: Tween = null
var _check_tween: Tween = null
var _vis_tween: Tween = null


func _ready() -> void:
	if not is_in_group("objective_card"):
		add_to_group("objective_card")
	_tex_checkbox_empty = _load_ui_texture(PATH_CHECKBOX_EMPTY)
	_tex_checkbox_checked = _load_ui_texture(PATH_CHECKBOX_CHECKED)
	_ensure_scene_textures()
	_setup_bold_typography()
	if slide_container != null:
		slide_container.anchor_left = 0.0
		slide_container.anchor_top = 0.0
		slide_container.anchor_right = 0.0
		slide_container.anchor_bottom = 0.0
		slide_container.grow_horizontal = Control.GROW_DIRECTION_END
		slide_container.grow_vertical = Control.GROW_DIRECTION_END
		slide_container.position = BASE_ANCHOR_POS
	if card_panel != null:
		card_panel.anchor_left = 0.0
		card_panel.anchor_top = 0.0
		card_panel.anchor_right = 0.0
		card_panel.anchor_bottom = 0.0
		card_panel.grow_horizontal = Control.GROW_DIRECTION_END
		card_panel.grow_vertical = Control.GROW_DIRECTION_END
		card_panel.position = Vector2.ZERO
		card_panel.resized.connect(_sync_gem_position)
	if checkbox_icon != null:
		checkbox_icon.pivot_offset = Vector2(12.0, 12.0)
	if gem_glow != null:
		gem_glow.pivot_offset = gem_glow.size * 0.5
	if corner_gem != null:
		corner_gem.pivot_offset = corner_gem.size * 0.5
	if sparkle_left != null:
		sparkle_left.pivot_offset = sparkle_left.size * 0.5
	if sparkle_right != null:
		sparkle_right.pivot_offset = sparkle_right.size * 0.5

	_bind_data_source()


func _load_ui_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _ensure_scene_textures() -> void:
	if card_panel != null:
		var sb: StyleBox = card_panel.get_theme_stylebox("panel")
		if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture == null:
			(sb as StyleBoxTexture).texture = _load_ui_texture("res://assets/sprites/ui/objective_card_frame.png")
	if sparkle_left != null and sparkle_left.texture == null:
		sparkle_left.texture = _load_ui_texture("res://assets/sprites/ui/objective_sparkle.png")
	if sparkle_right != null and sparkle_right.texture == null:
		sparkle_right.texture = _load_ui_texture("res://assets/sprites/ui/objective_sparkle.png")
	if gem_glow != null and gem_glow.texture == null:
		gem_glow.texture = _load_ui_texture("res://assets/sprites/ui/objective_gem_glow.png")
	if corner_gem != null and corner_gem.texture == null:
		corner_gem.texture = _load_ui_texture("res://assets/sprites/ui/objective_cyan_gem.png")
	if checkbox_icon != null and checkbox_icon.texture == null:
		checkbox_icon.texture = _tex_checkbox_empty


func _setup_bold_typography() -> void:
	# Apply crisp emboldened FontVariations at runtime for authoritative RPG headers at 1080p
	if header_label != null:
		var base_font: Font = header_label.get_theme_font("font")
		if base_font != null:
			var fv_hdr: FontVariation = FontVariation.new()
			fv_hdr.base_font = base_font
			fv_hdr.variation_embolden = 0.45
			fv_hdr.spacing_glyph = 2
			header_label.add_theme_font_override("font", fv_hdr)

	if mission_title_label != null:
		var base_title: Font = mission_title_label.get_theme_font("font")
		if base_title != null:
			var fv_title: FontVariation = FontVariation.new()
			fv_title.base_font = base_title
			fv_title.variation_embolden = 0.36
			fv_title.spacing_glyph = 1
			mission_title_label.add_theme_font_override("font", fv_title)

	if counter_label != null:
		var base_cnt: Font = counter_label.get_theme_font("font")
		if base_cnt != null:
			var fv_cnt: FontVariation = FontVariation.new()
			fv_cnt.base_font = base_cnt
			fv_cnt.variation_embolden = 0.28
			counter_label.add_theme_font_override("font", fv_cnt)


func _bind_data_source() -> void:
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_signal("objective_changed"):
		var cb: Callable = Callable(self, "_on_objective_manager_changed")
		if not obj_mgr.is_connected("objective_changed", cb):
			obj_mgr.connect("objective_changed", cb)
		if obj_mgr.has_method("get_active_objective"):
			var initial_v: Variant = obj_mgr.call("get_active_objective")
			if initial_v is Dictionary and not (initial_v as Dictionary).is_empty():
				apply_objective_data(initial_v as Dictionary, false)
				return

	# Graceful fallback if ObjectiveManager is not yet mounted in project.godot
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("objective_changed"):
		var cb_gs: Callable = Callable(self, "_on_legacy_game_state_objective")
		if not gs.is_connected("objective_changed", cb_gs):
			gs.connect("objective_changed", cb_gs)
		if gs.has_method("get_current_objective"):
			_on_legacy_game_state_objective(str(gs.call("get_current_objective")), false)


func _on_objective_manager_changed(data: Dictionary) -> void:
	apply_objective_data(data, true)


func _on_legacy_game_state_objective(text: String, animate: bool = true) -> void:
	apply_objective_data({
		"id": "legacy",
		"title": "MISIÓN ACTUAL",
		"task": text,
		"current": 0,
		"total": 0,
		"completed": false,
	}, animate)


func apply_objective_data(data: Dictionary, animate: bool = true) -> void:
	if card_panel == null or mission_title_label == null or task_label == null:
		return

	var obj_id: String = str(data.get("id", ""))
	var title: String = str(data.get("title", "OBJETIVO")).to_upper()
	var task: String = str(data.get("task", ""))
	var current: int = int(data.get("current", 0))
	var total: int = int(data.get("total", 0))
	var completed: bool = bool(data.get("completed", false))

	var mission_changed: bool = (not _last_objective_id.is_empty()) and (obj_id != _last_objective_id)
	var just_completed: bool = completed and not _last_completed
	var counter_advanced: bool = (total > 0) and (_last_current >= 0) and (current > _last_current) and (obj_id == _last_objective_id)

	mission_title_label.text = title
	task_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	task_label.custom_minimum_size.x = 0.0
	task_label.text = task
	task_label.add_theme_color_override("font_color", COLOR_TASK_DONE if completed else COLOR_TASK_ACTIVE)

	if checkbox_icon != null:
		checkbox_icon.texture = _tex_checkbox_checked if completed else _tex_checkbox_empty

	var show_counter: bool = total > 0
	if counter_label != null:
		counter_label.visible = show_counter
		counter_label.text = "[%d/%d]" % [current, total] if show_counter else ""
		counter_label.add_theme_color_override("font_color", COLOR_COUNTER_DONE if completed else COLOR_COUNTER_ACTIVE)
	if counter_spacer != null:
		counter_spacer.visible = show_counter

	_refit_card_size()

	_last_objective_id = obj_id
	_last_completed = completed
	_last_current = current

	if animate and _hud_visible:
		_play_update_animation(mission_changed, just_completed, counter_advanced)


func _refit_card_size() -> void:
	card_panel.position = Vector2.ZERO
	card_panel.custom_minimum_size = Vector2(MIN_CARD_WIDTH, 0.0)
	card_panel.size = Vector2.ZERO
	card_panel.reset_size()

	var min_sz: Vector2 = card_panel.get_combined_minimum_size()
	if min_sz.x > MAX_CARD_WIDTH:
		var reserved: float = 32.0 + 34.0 + 24.0 + 12.0
		if counter_label != null and counter_label.visible:
			reserved += counter_label.get_combined_minimum_size().x + 30.0
		var max_task_w: float = maxf(240.0, MAX_CARD_WIDTH - reserved)
		task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		task_label.custom_minimum_size.x = max_task_w
		card_panel.size = Vector2.ZERO
		card_panel.reset_size()
		min_sz = card_panel.get_combined_minimum_size()

	var final_w: float = clampf(maxf(min_sz.x, MIN_CARD_WIDTH), MIN_CARD_WIDTH, MAX_CARD_WIDTH)
	card_panel.size = Vector2(final_w, min_sz.y)
	card_panel.position = Vector2.ZERO
	if slide_container != null:
		slide_container.position.x = maxf(slide_container.position.x, BASE_ANCHOR_POS.x)
		slide_container.size = Vector2(final_w + 16.0, min_sz.y + 12.0)
	_sync_gem_position()


func _sync_gem_position() -> void:
	if card_panel == null:
		return
	var panel_w: float = card_panel.size.x
	if panel_w <= 1.0:
		panel_w = card_panel.get_combined_minimum_size().x
	var gem_pos: Vector2 = Vector2(panel_w + GEM_CORNER_OFFSET.x, GEM_CORNER_OFFSET.y)
	if corner_gem != null:
		corner_gem.position = gem_pos
	if gem_glow != null and corner_gem != null:
		gem_glow.position = gem_pos + (corner_gem.size - gem_glow.size) * 0.5


func _play_update_animation(mission_changed: bool, just_completed: bool, counter_advanced: bool) -> void:
	if _update_tween != null and _update_tween.is_valid():
		_update_tween.kill()
	_update_tween = create_tween()

	if mission_changed and slide_container != null:
		# Subtle vertical entrance — NEVER shifts left of BASE_ANCHOR_POS.x!
		slide_container.position = BASE_ANCHOR_POS + Vector2(0.0, -10.0)
		slide_container.modulate = Color(1.30, 1.18, 0.88, 0.85)
		_update_tween.set_parallel(true)
		_update_tween.tween_property(slide_container, "position", BASE_ANCHOR_POS, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_update_tween.tween_property(slide_container, "modulate", Color.WHITE, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	elif card_panel != null:
		card_panel.modulate = Color(1.26, 1.18, 0.94, 1.0)
		_update_tween.tween_property(card_panel, "modulate", Color.WHITE, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if (just_completed or counter_advanced) and checkbox_icon != null:
		if _check_tween != null and _check_tween.is_valid():
			_check_tween.kill()
		checkbox_icon.pivot_offset = checkbox_icon.size * 0.5
		checkbox_icon.scale = Vector2(1.38, 1.38)
		checkbox_icon.modulate = Color(1.20, 1.65, 1.45, 1.0)
		_check_tween = create_tween()
		_check_tween.set_parallel(true)
		_check_tween.tween_property(checkbox_icon, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_check_tween.tween_property(checkbox_icon, "modulate", Color.WHITE, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if counter_label != null and counter_label.visible:
			counter_label.pivot_offset = counter_label.size * 0.5
			counter_label.scale = Vector2(1.22, 1.22)
			_check_tween.tween_property(counter_label, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_hud_visible(vis: bool, instant: bool = false) -> void:
	_hud_visible = vis
	if slide_container == null:
		visible = vis
		return
	if _vis_tween != null and _vis_tween.is_valid():
		_vis_tween.kill()
	if instant:
		visible = vis
		slide_container.modulate.a = 1.0 if vis else 0.0
		slide_container.position = BASE_ANCHOR_POS
		return

	if vis:
		visible = true
		slide_container.position = BASE_ANCHOR_POS + Vector2(0.0, -10.0)
		slide_container.modulate.a = 0.0
		_vis_tween = create_tween()
		_vis_tween.set_parallel(true)
		_vis_tween.tween_property(slide_container, "position", BASE_ANCHOR_POS, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_vis_tween.tween_property(slide_container, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_vis_tween = create_tween()
		_vis_tween.set_parallel(true)
		_vis_tween.tween_property(slide_container, "position", BASE_ANCHOR_POS + Vector2(0.0, -10.0), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_vis_tween.tween_property(slide_container, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_vis_tween.chain().tween_callback(func() -> void:
			if not _hud_visible:
				visible = false
		)


func is_hud_visible() -> bool:
	return _hud_visible


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	var breath: float = 0.5 + 0.5 * sin(_anim_time * 2.6)

	if gem_glow != null:
		gem_glow.modulate.a = lerpf(0.42, 0.86, breath)
		var gs: float = lerpf(0.92, 1.10, breath)
		gem_glow.scale = Vector2(gs, gs)

	if corner_gem != null:
		corner_gem.self_modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.16, 1.24, 1.30, 1.0), breath)

	if sparkle_left != null:
		var s1: float = 0.84 + 0.16 * (0.5 + 0.5 * sin(_anim_time * 3.4))
		sparkle_left.modulate.a = s1
		sparkle_left.scale = Vector2.ONE * lerpf(0.94, 1.04, (s1 - 0.84) / 0.16)

	if sparkle_right != null:
		var s2: float = 0.84 + 0.16 * (0.5 + 0.5 * sin(_anim_time * 3.4 + 1.4))
		sparkle_right.modulate.a = s2
		sparkle_right.scale = Vector2.ONE * lerpf(0.94, 1.04, (s2 - 0.84) / 0.16)
