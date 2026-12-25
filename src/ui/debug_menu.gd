extends CanvasLayer

## Global Developer & Testing Debug Menu ([O]) for NEX (1080p, Spanish es-ES).
## Styled 100% with NexPanel / nex_ui_theme.tres (slate-blue, bronze corners, cyan accents).
## IMPORTANT: Debug jumps NEVER overwrite user://save_slot_0.json automatically.

signal debug_menu_opened
signal debug_menu_closed

const TITLE_SCENE: String = "res://scenes/title/title_screen.tscn"
const CHAR_SELECT_SCENE: String = "res://scenes/character_creation/spectral_creation.tscn"
const BEDROOM_MARCOS_SCENE: String = "res://scenes/prologue/bedroom_marcos.tscn"
const BEDROOM_HECTOR_SCENE: String = "res://scenes/prologue/bedroom_hector.tscn"
const HALLWAY_SCENE: String = "res://scenes/prologue/hallway.tscn"
const ENTRYWAY_SCENE: String = "res://scenes/prologue/entryway.tscn"
const WINDOW_LOOKOUT_SCENE: String = "res://scenes/prologue/window_lookout.tscn"
const BUILDING_CORRIDOR_SCENE: String = "res://scenes/prologue/building_corridor.tscn"
const BUILDING_EXTERIOR_SCENE: String = "res://scenes/prologue/building_exterior.tscn"
const SCHOOL_ROUTE_01_SCENE: String = "res://scenes/prologue/school_route_01.tscn"
const PLAZA_BK_VIPS_SCENE: String = "res://scenes/prologue/plaza_bk_vips.tscn"
const MERCADONA_STREET_SCENE: String = "res://scenes/prologue/mercadona_street.tscn"
const SCHOOL_ROUTE_03_SCENE: String = "res://scenes/prologue/school_route_03.tscn"
const SCHOOL_EXTERIOR_SCENE: String = "res://scenes/prologue/school_exterior.tscn"
const CLASSROOM_SCENE: String = "res://scenes/prologue/classroom.tscn"
const ALLEY_CORRIDOR_SCENE: String = "res://scenes/prologue/alley_corridor.tscn"
const ALLEY_PLAZA_SCENE: String = "res://scenes/prologue/alley_game_store_plaza.tscn"
const GAME_STORE_SCENE: String = "res://scenes/prologue/game_store_interior.tscn"
const ISLA_A1_OVERWORLD_SCENE: String = "res://scenes/world_a1/isla_a1_overworld.tscn"
const CIUDAD_CENTRAL_SCENE: String = "res://scenes/world_a1/ciudad_central_a1.tscn"

const STORY_CHECKPOINTS: Array[Dictionary] = [
	# --- INICIO Y MENÚS ---
	{"section": "INICIO Y MENÚS", "id": "title", "label": "Pantalla de título", "scene": TITLE_SCENE, "spawn": "default", "preset": "title"},
	{"section": "INICIO Y MENÚS", "id": "char_select", "label": "Selección de personaje (Marcos / Héctor)", "scene": CHAR_SELECT_SCENE, "spawn": "default", "preset": "title"},

	# --- MÓSTOLES: CASA Y SALIDA ---
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "wakeup_pajamas", "label": "Despertar en habitación (pijama + alarma)", "scene": "{bedroom}", "spawn": "bed_wakeup", "preset": "wakeup_pajamas"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "bedroom_dressed", "label": "Habitación tras despertar (vestido)", "scene": "{bedroom}", "spawn": "bed_wakeup", "preset": "bedroom_dressed"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "hallway", "label": "Pasillo de casa", "scene": HALLWAY_SCENE, "spawn": "from_bedroom", "preset": "bedroom_dressed"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "entryway", "label": "Recibidor / Entrada de casa", "scene": ENTRYWAY_SCENE, "spawn": "from_hallway", "preset": "bedroom_dressed"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "window_lookout", "label": "Mirador desde la ventana", "scene": WINDOW_LOOKOUT_SCENE, "spawn": "default", "preset": "bedroom_dressed"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "corridor", "label": "Pasillo del edificio (ascensor ORONA)", "scene": BUILDING_CORRIDOR_SCENE, "spawn": "from_apartment", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · CASA Y SALIDA", "id": "building_ext", "label": "Exterior del edificio", "scene": BUILDING_EXTERIOR_SCENE, "spawn": "from_elevator", "preset": "ready_for_school"},

	# --- MÓSTOLES: RUTA AL INSTITUTO Y CLASE ---
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "route_01", "label": "Parque hacia Av. Olímpica", "scene": SCHOOL_ROUTE_01_SCENE, "spawn": "from_building_exterior", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "plaza_bk_vips", "label": "Plaza Burger King / VIPS", "scene": PLAZA_BK_VIPS_SCENE, "spawn": "from_route_01", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "mercadona", "label": "Acera del Mercadona", "scene": MERCADONA_STREET_SCENE, "spawn": "from_plaza_bk_vips", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "route_03", "label": "Calle CaixaBank / Acceso instituto", "scene": SCHOOL_ROUTE_03_SCENE, "spawn": "from_mercadona", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "school_before", "label": "Exterior del instituto (antes de clase)", "scene": SCHOOL_EXTERIOR_SCENE, "spawn": "from_route_03", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "classroom", "label": "Aula / Clase (Integración por partes)", "scene": CLASSROOM_SCENE, "spawn": "default", "preset": "ready_for_school"},
	{"section": "MÓSTOLES · RUTA AL INSTITUTO", "id": "school_after", "label": "Exterior del instituto (puerta cerrada)", "scene": SCHOOL_EXTERIOR_SCENE, "spawn": "from_classroom", "preset": "after_class"},

	# --- MÓSTOLES: CALLEJÓN, TIENDA RETRO Y ABSORCIÓN ---
	{"section": "MÓSTOLES · TIENDA RETRO Y ABSORCIÓN", "id": "alley_corridor", "label": "Pasillo del callejón (NPCs)", "scene": ALLEY_CORRIDOR_SCENE, "spawn": "from_route_03", "preset": "after_class"},
	{"section": "MÓSTOLES · TIENDA RETRO Y ABSORCIÓN", "id": "alley_plaza", "label": "Plaza de la tienda de videojuegos", "scene": ALLEY_PLAZA_SCENE, "spawn": "from_alley_corridor", "preset": "after_class"},
	{"section": "MÓSTOLES · TIENDA RETRO Y ABSORCIÓN", "id": "game_store", "label": "Interior tienda retro (Señor Misterioso)", "scene": GAME_STORE_SCENE, "spawn": "from_plaza", "preset": "after_class"},
	{"section": "MÓSTOLES · TIENDA RETRO Y ABSORCIÓN", "id": "home_with_nex", "label": "Vuelta a casa con NEX (Recibidor)", "scene": ENTRYWAY_SCENE, "spawn": "return_home_with_nex", "preset": "returning_with_nex"},
	{"section": "MÓSTOLES · TIENDA RETRO Y ABSORCIÓN", "id": "pc_insert_nex", "label": "Habitación listo para insertar NEX en PC", "scene": "{bedroom}", "spawn": "from_hallway", "preset": "returning_with_nex"},

	# --- ISLA A1 (2.5D / 3D) ---
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "a1_arrival", "label": "Isla A1 — Cinemática de llegada (Mirador)", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "arrival_clearing", "preset": "isla_a1_arrival", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "a1_overworld", "label": "Isla A1 — Overworld libre (Mirador Sur)", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "arrival_clearing", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "city_plaza", "label": "Ciudad Central — Plaza del Núcleo", "scene": CIUDAD_CENTRAL_SCENE, "spawn": "tp_central", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "city_north", "label": "Ciudad Central — Puerta Norte", "scene": CIUDAD_CENTRAL_SCENE, "spawn": "from_overworld_north", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "city_south", "label": "Ciudad Central — Puerta Sur", "scene": CIUDAD_CENTRAL_SCENE, "spawn": "from_overworld_south", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "city_east", "label": "Ciudad Central — Puerta Este", "scene": CIUDAD_CENTRAL_SCENE, "spawn": "from_overworld_east", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · OVERWORLD Y CIUDAD CENTRAL", "id": "city_west", "label": "Ciudad Central — Puerta Oeste", "scene": CIUDAD_CENTRAL_SCENE, "spawn": "from_overworld_west", "preset": "isla_a1_free", "is_3d": true},

	# --- ISLA A1: PUNTOS CLAVE ---
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "port_nw", "label": "Puerto Noroeste", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "puerto_noroeste", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "port_e", "label": "Puerto Este", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "puerto_este", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "port_s", "label": "Puerto Sur", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "puerto_sur", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "mystery_house", "label": "Casa del Ser Misterioso (Cabo NE)", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "casa_ser_misterioso", "preset": "isla_a1_free", "is_3d": true},
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "cordillera_norte", "label": "Cordillera Norte (1.457 m)", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "arrival_clearing", "preset": "isla_a1_free", "is_3d": true, "pos_3d": Vector3(-406.25, 0.0, -1837.5)},
	{"section": "ISLA A1 · PUERTOS Y CORDILLERAS", "id": "cordillera_oriental", "label": "Cordillera Oriental (1.318 m)", "scene": ISLA_A1_OVERWORLD_SCENE, "spawn": "arrival_clearing", "preset": "isla_a1_free", "is_3d": true, "pos_3d": Vector3(1500.0, 0.0, -300.0)},
]

var is_open: bool = false
var fly_enabled: bool = false
var noclip_enabled: bool = false
var speed_multiplier: float = 1.0

var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _active_tab: int = 0
var _telemetry_accum: float = 0.0
var _status_timer: float = 0.0

var _backdrop: Control = null
var _tab_buttons: Array[Button] = []
var _tab_pages: Array[Control] = []
var _char_marcos_btn: Button = null
var _char_hector_btn: Button = null
var _fly_btn: Button = null
var _noclip_btn: Button = null
var _speed_slider: HSlider = null
var _speed_val_lbl: Label = null
var _tp_x_edit: LineEdit = null
var _tp_z_edit: LineEdit = null
var _dof_btn: Button = null
var _col_btn: Button = null
var _status_lbl: Label = null
var _telemetry_lbl: Label = null


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("debug_menu")
	_build_ui()
	if _backdrop != null:
		_backdrop.visible = false
	is_open = false
	set_process(true)


func _process(delta: float) -> void:
	# Keep active fly / speed multipliers synced after scene transitions
	_sync_modifiers_to_active_player()

	if not is_open:
		return
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0 and _status_lbl != null:
			_status_lbl.text = "Modo seguro activo: los saltos de debug NO sobrescriben tu partida guardada."
			_status_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)

	_telemetry_accum += delta
	if _telemetry_accum >= 0.14:
		_telemetry_accum = 0.0
		_refresh_telemetry()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	# Ignore hotkey while typing inside any LineEdit / TextEdit
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		if ke.keycode == KEY_ESCAPE and is_open:
			focus_owner.release_focus()
			close_menu()
			get_viewport().set_input_as_handled()
		return

	if ke.physical_keycode == KEY_O or ke.keycode == KEY_O or event.is_action_pressed("toggle_debug_menu"):
		var sm: Node = get_node_or_null("/root/SceneManager")
		if sm != null and bool(sm.get("is_transitioning")):
			return
		toggle_menu()
		get_viewport().set_input_as_handled()
		return

	if is_open and ke.keycode == KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()


func toggle_menu() -> void:
	if is_open:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	if is_open:
		return
	is_open = true
	if DisplayServer.get_name() != "headless":
		_prev_mouse_mode = Input.get_mouse_mode()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _backdrop != null:
		_backdrop.visible = true
	_refresh_controls_state()
	_refresh_telemetry()
	_play_sfx("play_ui_confirm")
	debug_menu_opened.emit()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	if _backdrop != null:
		_backdrop.visible = false
	if DisplayServer.get_name() != "headless":
		# Only restore captured mode if a 3D player is active and no other modal is open
		var p3: Node = _find_player_3d()
		if p3 != null and not bool(p3.call("is_input_blocked")):
			Input.set_mouse_mode(_prev_mouse_mode)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_play_sfx("play_ui_cancel")
	debug_menu_closed.emit()


# =============================================================================
# UI CONSTRUCTION (100% NexPanel / nex_ui_theme.tres)
# =============================================================================

func _build_ui() -> void:
	var ui_theme: Theme = NexPanel.get_ui_theme()

	_backdrop = Control.new()
	_backdrop.name = "DebugMenuBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.theme = ui_theme
	add_child(_backdrop)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.014, 0.022, 0.042, 0.78)
	_backdrop.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "DebugMainPanel"
	main_panel.custom_minimum_size = Vector2(1260.0, 840.0)
	main_panel.theme = ui_theme
	NexPanel.apply_to_panel(main_panel, false, 24.0, 20.0, true)
	center.add_child(main_panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	main_panel.add_child(root_vb)

	# --- HEADER ---
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	root_vb.add_child(header_row)

	var title_lbl: Label = Label.new()
	title_lbl.text = "✦  MENÚ DE DEBUG NEX  [O]  ✦"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	title_lbl.add_theme_color_override("font_outline_color", NexPanel.COLOR_OUTLINE)
	title_lbl.add_theme_constant_override("outline_size", 4)
	header_row.add_child(title_lbl)

	# Quick live character switch right in the header!
	var char_lbl: Label = Label.new()
	char_lbl.text = "Personaje:"
	char_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	char_lbl.add_theme_font_size_override("font_size", 15)
	char_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	header_row.add_child(char_lbl)

	_char_marcos_btn = _make_btn("Marcos (2.º Bach.)", _switch_character.bind("marcos"))
	header_row.add_child(_char_marcos_btn)

	_char_hector_btn = _make_btn("Héctor (2.º ESO)", _switch_character.bind("hector"))
	header_row.add_child(_char_hector_btn)

	var close_btn: Button = _make_btn("✕  Cerrar  [O / Esc]", close_menu)
	header_row.add_child(close_btn)

	# --- NAVIGATION TABS ---
	var tabs_row: HBoxContainer = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(tabs_row)

	var tab_names: Array[String] = [
		"1 · HISTORIA / ESCENAS",
		"2 · MOVIMIENTO / VUELO",
		"3 · HERRAMIENTAS / ESTADO",
	]
	_tab_buttons.clear()
	for idx in range(tab_names.size()):
		var tb: Button = _make_btn(tab_names[idx], _select_tab.bind(idx))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 42.0)
		tabs_row.add_child(tb)
		_tab_buttons.append(tb)

	# --- TAB CONTENT HOLDER ---
	var body_panel: PanelContainer = PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	NexPanel.apply_to_panel(body_panel, true, 16.0, 14.0, false)
	root_vb.add_child(body_panel)

	var body_stack: Control = Control.new()
	body_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_child(body_stack)

	_tab_pages.clear()
	var p1: Control = _build_tab_story()
	var p2: Control = _build_tab_movement()
	var p3: Control = _build_tab_tools()
	for page in [p1, p2, p3]:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		body_stack.add_child(page)
		_tab_pages.append(page)

	# --- STATUS MESSAGE ---
	_status_lbl = Label.new()
	_status_lbl.text = "Modo seguro activo: los saltos de debug NO sobrescriben tu partida guardada."
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	root_vb.add_child(_status_lbl)

	# --- FIXED TELEMETRY FOOTER ---
	var foot_panel: PanelContainer = PanelContainer.new()
	NexPanel.apply_to_panel(foot_panel, true, 14.0, 8.0, false)
	root_vb.add_child(foot_panel)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.text = "Escena: --  |  Personaje: --  |  Pos: (0, 0, 0)  |  FPS: --"
	_telemetry_lbl.add_theme_font_size_override("font_size", 14)
	_telemetry_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	foot_panel.add_child(_telemetry_lbl)

	_select_tab(0)


func _build_tab_story() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)

	var current_section: String = ""
	var grid: GridContainer = null
	for entry in STORY_CHECKPOINTS:
		var sec: String = str(entry["section"])
		if sec != current_section:
			current_section = sec
			var hdr: Label = Label.new()
			hdr.text = "✦  " + sec
			hdr.add_theme_font_size_override("font_size", 16)
			hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
			vb.add_child(hdr)

			grid = GridContainer.new()
			grid.columns = 3
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 7)
			vb.add_child(grid)

		var btn: Button = _make_btn(str(entry["label"]), _jump_to_checkpoint.bind(entry))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(btn)

	return scroll


func _build_tab_movement() -> Control:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)

	# 1. Fly & NoClip
	var fly_hdr: Label = Label.new()
	fly_hdr.text = "✦  VUELO LIBRE Y NOCLIP (ISLA A1 / CIUDAD CENTRAL)"
	fly_hdr.add_theme_font_size_override("font_size", 17)
	fly_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(fly_hdr)

	var fly_row: HBoxContainer = HBoxContainer.new()
	fly_row.add_theme_constant_override("separation", 12)
	vb.add_child(fly_row)

	_fly_btn = _make_btn("Modo Vuelo (Fly): DESACTIVADO", _on_toggle_fly)
	_fly_btn.custom_minimum_size = Vector2(360.0, 44.0)
	fly_row.add_child(_fly_btn)

	_noclip_btn = _make_btn("Atravesar colisiones (NoClip): DESACTIVADO", _on_toggle_noclip)
	_noclip_btn.custom_minimum_size = Vector2(400.0, 44.0)
	fly_row.add_child(_noclip_btn)

	var fly_hint: Label = Label.new()
	fly_hint.text = "Controles en vuelo: [WASD] desplazarse según cámara · [Espacio] subir · [Ctrl / C] bajar · [Shift] turbo. Al desactivar, te devuelve seguro sobre el terreno."
	fly_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fly_hint.add_theme_font_size_override("font_size", 14)
	fly_hint.add_theme_color_override("font_color", NexPanel.COLOR_SUBTLE)
	vb.add_child(fly_hint)

	vb.add_child(HSeparator.new())

	# 2. Speed Multiplier (2D & 3D)
	var spd_hdr: Label = Label.new()
	spd_hdr.text = "✦  MULTIPLICADOR DE VELOCIDAD (2D MÓSTOLES Y 3D ISLA A1)"
	spd_hdr.add_theme_font_size_override("font_size", 17)
	spd_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(spd_hdr)

	var slider_row: HBoxContainer = HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 14)
	vb.add_child(slider_row)

	_speed_slider = HSlider.new()
	_speed_slider.min_value = 0.5
	_speed_slider.max_value = 15.0
	_speed_slider.step = 0.25
	_speed_slider.value = speed_multiplier
	_speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_slider.custom_minimum_size = Vector2(0.0, 28.0)
	_speed_slider.value_changed.connect(_on_speed_slider_changed)
	slider_row.add_child(_speed_slider)

	_speed_val_lbl = Label.new()
	_speed_val_lbl.text = "1,00×"
	_speed_val_lbl.custom_minimum_size = Vector2(84.0, 0.0)
	_speed_val_lbl.add_theme_font_size_override("font_size", 18)
	_speed_val_lbl.add_theme_color_override("font_color", NexPanel.COLOR_CYAN)
	slider_row.add_child(_speed_val_lbl)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 10)
	vb.add_child(preset_row)
	for pair in [["0,5×", 0.5], ["1× Normal", 1.0], ["2×", 2.0], ["5×", 5.0], ["10×", 10.0], ["15× Máx", 15.0]]:
		var pb: Button = _make_btn(str(pair[0]), _set_speed_multiplier.bind(float(pair[1])))
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 38.0)
		preset_row.add_child(pb)

	vb.add_child(HSeparator.new())

	# 3. Manual Coordinate Teleport & Waypoint Jump
	var tp_hdr: Label = Label.new()
	tp_hdr.text = "✦  TELETRANSPORTE RÁPIDO EN ISLA A1 / CIUDAD CENTRAL"
	tp_hdr.add_theme_font_size_override("font_size", 17)
	tp_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(tp_hdr)

	var tp_row: HBoxContainer = HBoxContainer.new()
	tp_row.add_theme_constant_override("separation", 10)
	vb.add_child(tp_row)

	var xl: Label = Label.new()
	xl.text = "X (m):"
	xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tp_row.add_child(xl)

	_tp_x_edit = LineEdit.new()
	_tp_x_edit.placeholder_text = "0"
	_tp_x_edit.text = "0"
	_tp_x_edit.custom_minimum_size = Vector2(140.0, 38.0)
	tp_row.add_child(_tp_x_edit)

	var zl: Label = Label.new()
	zl.text = "Z (m):"
	zl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tp_row.add_child(zl)

	_tp_z_edit = LineEdit.new()
	_tp_z_edit.placeholder_text = "720"
	_tp_z_edit.text = "720"
	_tp_z_edit.custom_minimum_size = Vector2(140.0, 38.0)
	tp_row.add_child(_tp_z_edit)

	var tp_go_btn: Button = _make_btn("Teletransportar a (X, Z)", _on_teleport_coords)
	tp_go_btn.custom_minimum_size = Vector2(240.0, 38.0)
	tp_row.add_child(tp_go_btn)

	var wp_go_btn: Button = _make_btn("◆  Ir al marcador del mapa [M]", _on_teleport_to_waypoint)
	wp_go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wp_go_btn.custom_minimum_size = Vector2(0.0, 38.0)
	tp_row.add_child(wp_go_btn)

	return vb


func _build_tab_tools() -> Control:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)

	# 1. Map & Exploration Tools
	var map_hdr: Label = Label.new()
	map_hdr.text = "✦  MAPA 3D [M] Y PROGRESO DE EXPLORACIÓN"
	map_hdr.add_theme_font_size_override("font_size", 17)
	map_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(map_hdr)

	var map_row: HBoxContainer = HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 10)
	vb.add_child(map_row)

	for pair in [
		["Revelar todo el mapa [M]", _on_reveal_all_map],
		["Resetear niebla del mapa [M]", _on_reset_fog_map],
		["Desbloquear 4/4 Teletransportes", _on_unlock_all_teleports],
	]:
		var b: Button = _make_btn(str(pair[0]), pair[1] as Callable)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 42.0)
		map_row.add_child(b)

	# 2. HUD, Rendering & Collisions
	var vis_hdr: Label = Label.new()
	vis_hdr.text = "✦  VISUALIZACIÓN, HUD Y RENDER"
	vis_hdr.add_theme_font_size_override("font_size", 17)
	vis_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(vis_hdr)

	var vis_grid: GridContainer = GridContainer.new()
	vis_grid.columns = 3
	vis_grid.add_theme_constant_override("h_separation", 10)
	vis_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(vis_grid)

	_col_btn = _make_btn("Colisiones visibles (F3): OFF", _on_toggle_collisions)
	_col_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col_btn.custom_minimum_size = Vector2(0.0, 42.0)
	vis_grid.add_child(_col_btn)

	_dof_btn = _make_btn("Blur horizonte (DoF): Desactivado", _on_cycle_dof)
	_dof_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dof_btn.custom_minimum_size = Vector2(0.0, 42.0)
	vis_grid.add_child(_dof_btn)

	var fps_btn: Button = _make_btn("Alternar contador FPS", _on_toggle_fps)
	fps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_btn.custom_minimum_size = Vector2(0.0, 42.0)
	vis_grid.add_child(fps_btn)

	var obj_btn: Button = _make_btn("Alternar ObjectiveCard", _on_toggle_objective_card)
	obj_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj_btn.custom_minimum_size = Vector2(0.0, 42.0)
	vis_grid.add_child(obj_btn)

	var mm_btn: Button = _make_btn("Alternar Minimapa", _on_toggle_minimap)
	mm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm_btn.custom_minimum_size = Vector2(0.0, 42.0)
	vis_grid.add_child(mm_btn)

	var money_row: HBoxContainer = HBoxContainer.new()
	money_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_row.add_theme_constant_override("separation", 6)
	var m30: Button = _make_btn("Dinero: 30 €", _set_money.bind(30))
	m30.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m0: Button = _make_btn("Dinero: 0 €", _set_money.bind(0))
	m0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_row.add_child(m30)
	money_row.add_child(m0)
	vis_grid.add_child(money_row)

	vb.add_child(HSeparator.new())

	# 3. Session & Explicit Save Actions (never triggered automatically!)
	var ses_hdr: Label = Label.new()
	ses_hdr.text = "✦  SESIÓN Y GUARDADO MANUAL DE PRUEBAS"
	ses_hdr.add_theme_font_size_override("font_size", 17)
	ses_hdr.add_theme_color_override("font_color", NexPanel.COLOR_GOLD)
	vb.add_child(ses_hdr)

	var ses_row: HBoxContainer = HBoxContainer.new()
	ses_row.add_theme_constant_override("separation", 10)
	vb.add_child(ses_row)

	for pair in [
		["Reiniciar escena actual", _on_reload_current_scene],
		["Resetear estado de partida", _on_reset_game_state],
		["Guardar partida de prueba", _on_manual_save_game],
		["Borrar guardado real", _on_delete_save],
	]:
		var b: Button = _make_btn(str(pair[0]), pair[1] as Callable)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 42.0)
		ses_row.add_child(b)

	return vb


func _make_btn(label: String, callback: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 14)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	NexPanel.apply_to_button(btn, 12.0, 6.0)
	btn.pressed.connect(callback)
	return btn


func _select_tab(idx: int) -> void:
	_active_tab = clampi(idx, 0, _tab_pages.size() - 1)
	for i in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == _active_tab)
		if i < _tab_buttons.size():
			_tab_buttons[i].add_theme_color_override(
				"font_color",
				NexPanel.COLOR_GOLD if i == _active_tab else NexPanel.COLOR_WHITE
			)
	_play_sfx("play_ui_move")


# =============================================================================
# CHECKPOINT JUMP LOGIC (NEVER AUTO-SAVES!)
# =============================================================================

func _jump_to_checkpoint(entry: Dictionary) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var sm: Node = get_node_or_null("/root/SceneManager")
	if gs == null or sm == null:
		return
	if bool(sm.get("is_transitioning")):
		return

	var preset: String = str(entry.get("preset", "ready_for_school"))
	_apply_story_preset(gs, preset)

	var scene_path: String = str(entry.get("scene", TITLE_SCENE))
	if scene_path == "{bedroom}":
		scene_path = BEDROOM_HECTOR_SCENE if str(gs.get("selected_character")) == "hector" else BEDROOM_MARCOS_SCENE

	if not ResourceLoader.exists(scene_path):
		_set_status("Error: escena no encontrada en disco (%s)." % scene_path, Color(1.0, 0.45, 0.45))
		return

	var spawn_id: String = str(entry.get("spawn", "default"))
	var is_3d: bool = bool(entry.get("is_3d", false))
	var use_pos_3d: bool = entry.has("pos_3d")
	var pos_3d: Vector3 = entry.get("pos_3d", Vector3.ZERO) as Vector3

	# Ensure Debug jumps NEVER overwrite user://save_slot_0.json!
	sm.set("suppress_autosave_once", true)
	var obj_mgr: Node = get_node_or_null("/root/ObjectiveManager")
	if obj_mgr != null and obj_mgr.has_method("sync_from_game_state"):
		obj_mgr.call("sync_from_game_state")

	close_menu()
	if is_3d and sm.has_method("change_scene_3d"):
		sm.call("change_scene_3d", scene_path, spawn_id, pos_3d, use_pos_3d, 5, "down")
	elif sm.has_method("change_scene"):
		sm.call("change_scene", scene_path, spawn_id, 5, "down")


func _apply_story_preset(gs: Node, preset: String) -> void:
	var keep_char: String = str(gs.get("selected_character"))
	if keep_char != "marcos" and keep_char != "hector":
		keep_char = "marcos"

	# Reset transient cutscene flags cleanly
	gs.set("pending_lightning_cutscene", false)
	gs.set("returning_from_lightning_cutscene", false)
	gs.set("marcos_door_knocks", 0)

	match preset:
		"title":
			gs.set("is_in_isla_a1", false)
		"wakeup_pajamas":
			gs.set("alarm_silenced", false)
			gs.set("is_dressed", false)
			gs.set("has_shoes", false)
			gs.set("has_backpack", false)
			gs.set("wakeup_played", false)
			gs.set("class_finished", false)
			gs.set("visited_alley", false)
			gs.set("money_eur", 30)
			gs.set("has_nex_game", false)
			gs.set("nex_paid", false)
			gs.set("returning_home_with_nex", false)
			gs.set("entered_home_with_nex_dialogue_done", false)
			gs.set("absorption_cutscene_done", false)
			gs.set("is_in_isla_a1", false)
			gs.set("a1_arrival_played", false)
		"bedroom_dressed":
			gs.set("alarm_silenced", true)
			gs.set("is_dressed", true)
			gs.set("has_shoes", false)
			gs.set("has_backpack", false)
			gs.set("wakeup_played", true)
			gs.set("class_finished", false)
			gs.set("visited_alley", false)
			gs.set("money_eur", 30)
			gs.set("has_nex_game", false)
			gs.set("nex_paid", false)
			gs.set("returning_home_with_nex", false)
			gs.set("absorption_cutscene_done", false)
			gs.set("is_in_isla_a1", false)
		"ready_for_school":
			gs.set("alarm_silenced", true)
			gs.set("is_dressed", true)
			gs.set("has_shoes", true)
			gs.set("has_backpack", true)
			gs.set("wakeup_played", true)
			gs.set("exterior_arrival_played", true)
			gs.set("class_finished", false)
			gs.set("visited_alley", false)
			gs.set("money_eur", 30)
			gs.set("has_nex_game", false)
			gs.set("nex_paid", false)
			gs.set("returning_home_with_nex", false)
			gs.set("absorption_cutscene_done", false)
			gs.set("is_in_isla_a1", false)
		"after_class":
			gs.set("alarm_silenced", true)
			gs.set("is_dressed", true)
			gs.set("has_shoes", true)
			gs.set("has_backpack", true)
			gs.set("wakeup_played", true)
			gs.set("exterior_arrival_played", true)
			gs.set("class_finished", true)
			gs.set("visited_alley", false)
			gs.set("money_eur", 30)
			gs.set("has_nex_game", false)
			gs.set("nex_paid", false)
			gs.set("returning_home_with_nex", false)
			gs.set("absorption_cutscene_done", false)
			gs.set("is_in_isla_a1", false)
		"returning_with_nex":
			gs.set("alarm_silenced", true)
			gs.set("is_dressed", true)
			gs.set("has_shoes", true)
			gs.set("has_backpack", true)
			gs.set("wakeup_played", true)
			gs.set("exterior_arrival_played", true)
			gs.set("class_finished", true)
			gs.set("visited_alley", true)
			gs.set("money_eur", 0)
			gs.set("has_nex_game", true)
			gs.set("nex_paid", true)
			gs.set("returning_home_with_nex", true)
			gs.set("entered_home_with_nex_dialogue_done", false)
			gs.set("absorption_cutscene_done", false)
			gs.set("is_in_isla_a1", false)
		"isla_a1_arrival", "isla_a1_free":
			gs.set("alarm_silenced", true)
			gs.set("is_dressed", true)
			gs.set("has_shoes", true)
			gs.set("has_backpack", true)
			gs.set("wakeup_played", true)
			gs.set("exterior_arrival_played", true)
			gs.set("class_finished", true)
			gs.set("visited_alley", true)
			gs.set("money_eur", 0)
			gs.set("has_nex_game", true)
			gs.set("nex_paid", true)
			gs.set("returning_home_with_nex", false)
			gs.set("absorption_cutscene_done", true)
			gs.set("is_in_isla_a1", true)
			gs.set("a1_arrival_played", preset == "isla_a1_free")
			if gs.has_method("unlock_teleport"):
				gs.call("unlock_teleport", "tp_central")

	if gs.has_method("select_character"):
		gs.call("select_character", keep_char)
	if gs.has_method("emit_state_changed"):
		gs.call("emit_state_changed")


func _switch_character(char_id: String) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.has_method("select_character"):
		gs.call("select_character", char_id)
	var p3: Node = _find_player_3d()
	if p3 != null and p3.has_method("refresh_character"):
		p3.call("refresh_character")
	var p2: Node = _find_player_2d()
	if p2 != null and p2.has_method("refresh_appearance"):
		p2.call("refresh_appearance")
	_refresh_controls_state()
	_refresh_telemetry()
	_set_status("Personaje cambiado a %s (%s)." % [str(gs.get("player_name")), str(gs.call("get_course_label"))], NexPanel.COLOR_CYAN)


# =============================================================================
# MOVEMENT, FLY, NOCLIP, SPEED & TELEPORT TOOLS
# =============================================================================

func _on_toggle_fly() -> void:
	fly_enabled = not fly_enabled
	if not fly_enabled:
		noclip_enabled = false
	_sync_modifiers_to_active_player()
	_refresh_controls_state()
	_set_status("Modo Vuelo %s." % ("ACTIVADO (Espacio sube / Ctrl baja)" if fly_enabled else "DESACTIVADO"), NexPanel.COLOR_CYAN)


func _on_toggle_noclip() -> void:
	noclip_enabled = not noclip_enabled
	if noclip_enabled and not fly_enabled:
		fly_enabled = true
	_sync_modifiers_to_active_player()
	_refresh_controls_state()
	_set_status("NoClip %s." % ("ACTIVADO" if noclip_enabled else "DESACTIVADO"), NexPanel.COLOR_CYAN)


func _on_speed_slider_changed(val: float) -> void:
	speed_multiplier = clampf(val, 0.5, 15.0)
	_sync_modifiers_to_active_player()
	_refresh_controls_state()


func _set_speed_multiplier(val: float) -> void:
	speed_multiplier = clampf(val, 0.5, 15.0)
	if _speed_slider != null:
		_speed_slider.set_value_no_signal(speed_multiplier)
	_sync_modifiers_to_active_player()
	_refresh_controls_state()
	_set_status("Multiplicador de velocidad fijado en %.2f×." % speed_multiplier, NexPanel.COLOR_CYAN)


func _on_teleport_coords() -> void:
	var p3: Node3D = _find_player_3d()
	if p3 == null:
		_set_status("El teletransporte por (X, Z) requiere estar en Isla A1 o Ciudad Central.", Color(1.0, 0.72, 0.36))
		return
	var tx: float = float(_tp_x_edit.text.replace(",", ".")) if _tp_x_edit != null else 0.0
	var tz: float = float(_tp_z_edit.text.replace(",", ".")) if _tp_z_edit != null else 0.0
	_teleport_3d_player_to_xz(p3, tx, tz)


func _on_teleport_to_waypoint() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null or not bool(gs.get("has_custom_waypoint")):
		_set_status("No hay ningún marcador colocado en el mapa [M]. Pon uno con [X] primero.", Color(1.0, 0.72, 0.36))
		return
	var wp: Vector2 = gs.get("custom_waypoint_world") as Vector2
	var p3: Node3D = _find_player_3d()
	if p3 != null and get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("isla_a1_overworld.tscn"):
		_teleport_3d_player_to_xz(p3, wp.x, wp.y)
		return
	# Jump to Isla A1 overworld directly at the custom waypoint without autosaving!
	var sm: Node = get_node_or_null("/root/SceneManager")
	if sm != null and sm.has_method("change_scene_3d"):
		sm.set("suppress_autosave_once", true)
		close_menu()
		sm.call("change_scene_3d", ISLA_A1_OVERWORLD_SCENE, "arrival_clearing", Vector3(wp.x, 0.0, wp.y), true, 5, "down")


func _teleport_3d_player_to_xz(p3: Node3D, tx: float, tz: float) -> void:
	var ty: float = p3.global_position.y
	if not fly_enabled:
		var cs: Node = get_tree().current_scene
		if cs != null and cs.has_method("get_height_at"):
			ty = float(cs.call("get_height_at", tx, tz)) + 0.18
		else:
			ty = 0.12
	p3.global_position = Vector3(tx, ty, tz)
	if p3 is CharacterBody3D:
		(p3 as CharacterBody3D).velocity = Vector3.ZERO
	if p3.has_method("snap_camera_to_player"):
		p3.call("snap_camera_to_player")
	_set_status("Teletransportado a (%.1f, %.1f, %.1f) m." % [tx, ty, tz], NexPanel.COLOR_GOLD)
	close_menu()


# =============================================================================
# WORLD, RENDER & SESSION TOOLS
# =============================================================================

func _on_reveal_all_map() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reveal_all_a1_fog"):
		gs.call("reveal_all_a1_fog")
	_set_status("Mapa 3D [M] de Isla A1 revelado al 100 %.", NexPanel.COLOR_GOLD)


func _on_reset_fog_map() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reset_a1_fog"):
		gs.call("reset_a1_fog")
	_set_status("Niebla de guerra del mapa [M] reiniciada.", NexPanel.COLOR_CYAN)


func _on_unlock_all_teleports() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("unlock_teleport"):
		for tp_id in ["tp_central", "tp_noroeste", "tp_este", "tp_sur"]:
			gs.call("unlock_teleport", tp_id)
	_set_status("Los 4 obeliscos de teletransporte están desbloqueados (4/4).", NexPanel.COLOR_GOLD)


func _on_toggle_collisions() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.debug_collisions_hint = not tree.debug_collisions_hint
	_refresh_controls_state()
	_set_status("Colisiones de depuración (F3): %s." % ("VISIBLES" if tree.debug_collisions_hint else "OCULTAS"), NexPanel.COLOR_CYAN)


func _on_cycle_dof() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	var cur: int = 0
	if sm != null and sm.has_method("get_settings"):
		var cfg: Dictionary = (sm.call("get_settings") as Dictionary).duplicate(true)
		cur = (int(cfg.get("dof_mode", 0)) + 1) % 3
		cfg["dof_mode"] = cur
		if sm.has_method("save_settings"):
			sm.call("save_settings", cfg)
	for node in get_tree().get_nodes_in_group("hd2d_environment"):
		if is_instance_valid(node) and node.has_method("set_dof_mode"):
			node.call("set_dof_mode", cur)
	var p3: Node = _find_player_3d()
	if p3 != null and p3.has_method("_on_settings_changed"):
		p3.call("_on_settings_changed", {"dof_mode": cur})
	_refresh_controls_state()
	var names: Array[String] = ["Desactivado", "Sutil", "Activado"]
	_set_status("Desenfoque de horizonte (DoF): %s." % names[cur], NexPanel.COLOR_CYAN)


func _on_toggle_fps() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("get_settings") and sm.has_method("save_settings"):
		var cfg: Dictionary = (sm.call("get_settings") as Dictionary).duplicate(true)
		cfg["show_fps"] = not bool(cfg.get("show_fps", false))
		sm.call("save_settings", cfg)
		_set_status("Contador FPS: %s." % ("ACTIVADO" if bool(cfg["show_fps"]) else "DESACTIVADO"), NexPanel.COLOR_CYAN)


func _on_toggle_objective_card() -> void:
	var cs: Node = get_tree().current_scene
	if cs == null:
		return
	var card: Node = cs.find_child("ObjectiveCard", true, false)
	if card == null:
		card = cs.find_child("ObjectiveHint", true, false)
	if card is CanvasLayer:
		(card as CanvasLayer).visible = not (card as CanvasLayer).visible
		_set_status("ObjectiveCard: %s." % ("VISIBLE" if (card as CanvasLayer).visible else "OCULTO"), NexPanel.COLOR_CYAN)


func _on_toggle_minimap() -> void:
	for mm in get_tree().get_nodes_in_group("a1_minimap"):
		if is_instance_valid(mm) and mm.has_method("set_hud_visible") and mm.has_method("is_hud_visible"):
			var next_v: bool = not bool(mm.call("is_hud_visible"))
			mm.call("set_hud_visible", next_v, true)
			_set_status("Minimapa: %s." % ("VISIBLE" if next_v else "OCULTO"), NexPanel.COLOR_CYAN)
			return
	_set_status("El minimapa solo está presente en Isla A1 / Ciudad Central.", NexPanel.COLOR_SUBTLE)


func _set_money(amount: int) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("money_eur", amount)
		if gs.has_method("emit_state_changed"):
			gs.call("emit_state_changed")
	_set_status("Dinero del jugador ajustado a %d €." % amount, NexPanel.COLOR_GOLD)


func _on_reload_current_scene() -> void:
	var cs: Node = get_tree().current_scene
	var sm: Node = get_node_or_null("/root/SceneManager")
	if cs == null or cs.scene_file_path.is_empty():
		return
	if sm != null:
		sm.set("suppress_autosave_once", true)
	close_menu()
	get_tree().reload_current_scene()


func _on_reset_game_state() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("reset_for_new_game"):
		gs.call("reset_for_new_game")
	_set_status("Estado de partida en memoria reseteado (guardado en disco intacto).", NexPanel.COLOR_GOLD)


func _on_manual_save_game() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("save_game"):
		gs.call("save_game")
	_set_status("Partida de prueba guardada manualmente en disco.", NexPanel.COLOR_GOLD)


func _on_delete_save() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("delete_save"):
		sm.call("delete_save")
	if FileAccess.file_exists("user://save_nex.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_nex.json"))
	_set_status("Archivo de partida guardada eliminado.", Color(1.0, 0.62, 0.40))


# =============================================================================
# SYNC & LIVE TELEMETRY
# =============================================================================

func _sync_modifiers_to_active_player() -> void:
	var p3: Node = _find_player_3d()
	if p3 != null:
		if bool(p3.get("debug_fly_enabled")) != fly_enabled or bool(p3.get("debug_noclip_enabled")) != (fly_enabled and noclip_enabled):
			if p3.has_method("set_debug_fly"):
				p3.call("set_debug_fly", fly_enabled, noclip_enabled)
		if absf(float(p3.get("debug_speed_multiplier")) - speed_multiplier) > 0.001:
			if p3.has_method("set_debug_speed_multiplier"):
				p3.call("set_debug_speed_multiplier", speed_multiplier)
	var p2: Node = _find_player_2d()
	if p2 != null:
		if absf(float(p2.get("debug_speed_multiplier")) - speed_multiplier) > 0.001:
			p2.set("debug_speed_multiplier", speed_multiplier)


func _refresh_controls_state() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var sel: String = str(gs.get("selected_character")) if gs != null else "marcos"
	if _char_marcos_btn != null:
		_char_marcos_btn.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if sel == "marcos" else NexPanel.COLOR_WHITE)
	if _char_hector_btn != null:
		_char_hector_btn.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if sel == "hector" else NexPanel.COLOR_WHITE)
	if _fly_btn != null:
		_fly_btn.text = "Modo Vuelo (Fly): %s" % ("ACTIVADO" if fly_enabled else "DESACTIVADO")
		_fly_btn.add_theme_color_override("font_color", NexPanel.COLOR_CYAN if fly_enabled else NexPanel.COLOR_WHITE)
	if _noclip_btn != null:
		_noclip_btn.text = "Atravesar colisiones (NoClip): %s" % ("ACTIVADO" if noclip_enabled else "DESACTIVADO")
		_noclip_btn.add_theme_color_override("font_color", NexPanel.COLOR_GOLD if noclip_enabled else NexPanel.COLOR_WHITE)
	if _speed_val_lbl != null:
		_speed_val_lbl.text = ("%.2f×" % speed_multiplier).replace(".", ",")
	if _speed_slider != null:
		_speed_slider.set_value_no_signal(speed_multiplier)
	if _col_btn != null and get_tree() != null:
		_col_btn.text = "Colisiones visibles (F3): %s" % ("ON" if get_tree().debug_collisions_hint else "OFF")
	if _dof_btn != null:
		var sm: Node = get_node_or_null("/root/SaveManager")
		var mode: int = 0
		if sm != null and sm.has_method("get_settings"):
			var cfg: Variant = sm.call("get_settings")
			if cfg is Dictionary:
				mode = clampi(int((cfg as Dictionary).get("dof_mode", 0)), 0, 2)
		var names: Array[String] = ["Desactivado", "Sutil", "Activado"]
		_dof_btn.text = "Blur horizonte (DoF): %s" % names[mode]


func _refresh_telemetry() -> void:
	if _telemetry_lbl == null:
		return
	var cs: Node = get_tree().current_scene if get_tree() != null else null
	var scene_name: String = cs.scene_file_path.get_file() if (cs != null and not cs.scene_file_path.is_empty()) else "sin escena"
	var gs: Node = get_node_or_null("/root/GameState")
	var char_str: String = "%s (%s)" % [str(gs.get("player_name")), str(gs.call("get_course_label"))] if gs != null else "Marcos"
	var fps: int = int(Engine.get_frames_per_second())
	var ms: float = 1000.0 / maxf(float(fps), 1.0)

	var pos_str: String = "2D/Menú"
	var p3: Node3D = _find_player_3d()
	if p3 != null:
		var p: Vector3 = p3.global_position
		var alt_m: float = 65.0
		var km_str: String = ""
		if cs != null and cs.has_method("get_real_altitude_m"):
			alt_m = float(cs.call("get_real_altitude_m", p.x, p.z))
		if cs != null and cs.has_method("world_to_km"):
			var km: Vector2 = cs.call("world_to_km", p) as Vector2
			km_str = " · %.2f, %.2f km" % [km.x, km.y]
		pos_str = "(%.1f, %.1f, %.1f) m%s · Alt %d m" % [p.x, p.y, p.z, km_str, int(round(alt_m))]
	else:
		var p2: Node2D = _find_player_2d()
		if p2 != null:
			pos_str = "(%.0f, %.0f) px" % [p2.global_position.x, p2.global_position.y]

	var fly_tag: String = "FLY+NOCLIP" if (fly_enabled and noclip_enabled) else ("FLY" if fly_enabled else "PIE")
	_telemetry_lbl.text = "%s  |  %s  |  %s  |  %s %.2f×  |  %d FPS (%.1f ms)" % [
		scene_name, char_str, pos_str, fly_tag, speed_multiplier, fps, ms
	]


func _find_player_3d() -> Node3D:
	if get_tree() == null:
		return null
	var p: Node = get_tree().get_first_node_in_group("player_25d")
	return p as Node3D if p is Node3D else null


func _find_player_2d() -> Node2D:
	if get_tree() == null:
		return null
	var p: Node = get_tree().get_first_node_in_group("player")
	return p as Node2D if p is Node2D else null


func _set_status(msg: String, col: Color) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", col)
	_status_timer = 3.5


func _play_sfx(method_name: String) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method(method_name):
		am.call(method_name)
