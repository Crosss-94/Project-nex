extends CanvasLayer

# Reusable fullscreen bedroom window lookout overlay for NEX (1920x1080 native).
# Displays Móstoles skyline & construction cranes with smooth +/-10px parallax,
# drifting pixel clouds, distant birds, morning sunlight, procedural breeze audio,
# and first-time character-specific reaction dialogue (Marcos vs Héctor).

signal lookout_closed

const CLOSE_GUARD_SEC: float = 0.35
const POST_DIALOGUE_GUARD_SEC: float = 0.30
const PARALLAX_MAX_PX: float = 10.0
const PARALLAX_SMOOTH: float = 7.5
const BREEZE_SAMPLE_RATE: int = 22050
const BREEZE_TARGET_DB: float = -21.0

static var _seen_characters: Dictionary = {}

@export var play_first_time_dialogue: bool = true

@onready var root_control: Control = $RootControl
@onready var bg_texture_rect: TextureRect = $RootControl/BackdropLayer/LookoutImage
@onready var sky_ambient_layer: Node2D = $RootControl/SkyAmbientLayer
@onready var cloud_particles: GPUParticles2D = $RootControl/SkyAmbientLayer/CloudParticles
@onready var bird_particles: GPUParticles2D = $RootControl/SkyAmbientLayer/BirdParticles
@onready var sun_bloom: TextureRect = $RootControl/SunOverlayLayer/MorningSunBloom
@onready var sunbeams_rect: ColorRect = $RootControl/SunOverlayLayer/SunbeamsRect
@onready var morning_light: PointLight2D = $RootControl/MorningSunLight
@onready var hint_pill: PanelContainer = $RootControl/HintPill
@onready var breeze_player: AudioStreamPlayer = $BreezePlayer

var _bg_base_pos: Vector2 = Vector2(-20.0, -195.0)
var _parallax_target: Vector2 = Vector2.ZERO
var _parallax_current: Vector2 = Vector2.ZERO
var _open_elapsed: float = 0.0
var _post_dialogue_guard: float = 0.0
var _sun_time: float = 0.0
var _closing: bool = false
var _dialogue_running: bool = false
var _breeze_tween: Tween = null


static func reset_seen_state() -> void:
	_seen_characters.clear()


func _ready() -> void:
	_compute_bg_cover_layout()
	_setup_ambient_particles()
	_setup_breeze_audio()
	_connect_dialogue_signals()

	if root_control != null:
		root_control.modulate.a = 0.0
	if hint_pill != null:
		hint_pill.modulate.a = 0.0

	_animate_open()


func _exit_tree() -> void:
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm != null and dm.has_signal("dialogue_finished"):
		var cb: Callable = Callable(self, "_on_dialogue_finished")
		if dm.is_connected("dialogue_finished", cb):
			dm.disconnect("dialogue_finished", cb)


func _compute_bg_cover_layout() -> void:
	if bg_texture_rect == null:
		return
	if bg_texture_rect.texture == null:
		var abs_path: String = ProjectSettings.globalize_path("res://assets/environments/window_lookout_bg.png")
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				bg_texture_rect.texture = ImageTexture.create_from_image(img)
	if bg_texture_rect.texture == null:
		return
	var tex_size: Vector2 = bg_texture_rect.texture.get_size()
	var vp_size: Vector2 = Vector2(1920.0, 1080.0)
	var min_w: float = vp_size.x + PARALLAX_MAX_PX * 2.0 + 4.0
	var min_h: float = vp_size.y + PARALLAX_MAX_PX * 2.0 + 4.0
	var cover_scale: float = maxf(1.0, maxf(min_w / maxf(tex_size.x, 1.0), min_h / maxf(tex_size.y, 1.0)))
	var display_size: Vector2 = tex_size * cover_scale
	bg_texture_rect.size = display_size
	_bg_base_pos = (vp_size - display_size) * 0.5
	bg_texture_rect.position = _bg_base_pos


func _setup_ambient_particles() -> void:
	if cloud_particles != null:
		cloud_particles.texture = _build_pixel_cloud_texture()
		cloud_particles.emitting = true
	if bird_particles != null:
		bird_particles.texture = _build_pixel_bird_texture()
		bird_particles.emitting = true


func _build_pixel_cloud_texture() -> ImageTexture:
	# Crisp 2x pixel-art wispy morning cloud (logical 42x14 -> final 84x28)
	var lw: int = 42
	var lh: int = 14
	var low: Image = Image.create(lw, lh, false, Image.FORMAT_RGBA8)
	low.fill(Color(0.0, 0.0, 0.0, 0.0))

	var puffs: Array[Vector3] = [
		Vector3(11.0, 9.5, 6.2),
		Vector3(18.0, 6.8, 6.5),
		Vector3(26.0, 7.6, 5.8),
		Vector3(32.5, 9.8, 4.8),
		Vector3(21.0, 10.2, 8.5),
	]
	for y in range(lh):
		for x in range(lw):
			var inside: bool = false
			for p in puffs:
				var dx: float = (float(x) + 0.5 - p.x) / (p.z * 1.15)
				var dy: float = (float(y) + 0.5 - p.y) / (p.z * 0.62)
				if dx * dx + dy * dy <= 1.0:
					inside = true
					break
			if inside and y <= 11:
				var col: Color = Color(0.98, 0.99, 1.0, 0.88)
				if y >= 10:
					col = Color(0.84, 0.93, 0.98, 0.72)
				elif y == 9:
					col = Color(0.92, 0.97, 1.0, 0.82)
				low.set_pixel(x, y, col)

	var hi: Image = Image.create(lw * 2, lh * 2, false, Image.FORMAT_RGBA8)
	for y in range(lh):
		for x in range(lw):
			var c: Color = low.get_pixel(x, y)
			hi.set_pixel(x * 2, y * 2, c)
			hi.set_pixel(x * 2 + 1, y * 2, c)
			hi.set_pixel(x * 2, y * 2 + 1, c)
			hi.set_pixel(x * 2 + 1, y * 2 + 1, c)
	return ImageTexture.create_from_image(hi)


func _build_pixel_bird_texture() -> ImageTexture:
	# Tiny distant gliding pixel-art bird silhouette (logical 9x5 -> final 18x10)
	var art: Array[String] = [
		".XX...XX.",
		"X..X.X..X",
		"....X....",
		".........",
	]
	var lw: int = 9
	var lh: int = art.size()
	var img: Image = Image.create(lw * 2, lh * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var col_wing: Color = Color(0.20, 0.30, 0.39, 0.86)
	var col_core: Color = Color(0.14, 0.22, 0.30, 0.92)
	for r in range(lh):
		var row: String = art[r]
		for c in range(lw):
			if row[c] == "X":
				var px_col: Color = col_core if c == 4 else col_wing
				img.set_pixel(c * 2, r * 2, px_col)
				img.set_pixel(c * 2 + 1, r * 2, px_col)
				img.set_pixel(c * 2, r * 2 + 1, px_col)
				img.set_pixel(c * 2 + 1, r * 2 + 1, px_col)
	return ImageTexture.create_from_image(img)


func _setup_breeze_audio() -> void:
	if breeze_player == null:
		return
	breeze_player.stream = _make_morning_breeze_wav()
	breeze_player.volume_db = -42.0
	breeze_player.play()
	_breeze_tween = create_tween()
	_breeze_tween.tween_property(breeze_player, "volume_db", BREEZE_TARGET_DB, 0.65).set_trans(Tween.TRANS_SINE)


func _make_morning_breeze_wav() -> AudioStreamWAV:
	# Seamless 3.5s soft filtered morning breeze bed (self-contained, zero AudioManager edits)
	var duration: float = 3.5
	var count: int = int(duration * float(BREEZE_SAMPLE_RATE))
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 420817
	var lp1: float = 0.0
	var lp2: float = 0.0
	var lp3: float = 0.0
	for i in range(count):
		var n: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.055)
		lp2 = lerpf(lp2, lp1, 0.045)
		lp3 = lerpf(lp3, lp2, 0.09)
		var sec: float = float(i) / float(BREEZE_SAMPLE_RATE)
		var swell: float = 0.68 + 0.32 * sin(TAU * sec / duration)
		var air_shimmer: float = sin(TAU * (round(310.0 * duration) / duration) * sec) * 0.015 * swell
		raw[i] = clampf((lp2 * 1.9 + lp3 * 1.4) * swell + air_shimmer, -0.85, 0.85)

	# Crossfade last 12% into start for click-free seamless loop
	var fade_len: int = int(float(count) * 0.12)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s: float = raw[i]
		if i < fade_len:
			var w: float = float(i) / float(fade_len)
			s = lerpf(raw[count - fade_len + i], raw[i], w)
		var pcm: int = clampi(int(round(s * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BREEZE_SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


func _connect_dialogue_signals() -> void:
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm != null and dm.has_signal("dialogue_finished"):
		var cb: Callable = Callable(self, "_on_dialogue_finished")
		if not dm.is_connected("dialogue_finished", cb):
			dm.connect("dialogue_finished", cb)


func _animate_open() -> void:
	var tw: Tween = create_tween()
	if root_control != null:
		tw.tween_property(root_control, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	if _closing or not is_inside_tree():
		return

	var started_dialogue: bool = _maybe_play_first_time_reaction()
	if not started_dialogue and hint_pill != null:
		var tw_hint: Tween = create_tween()
		tw_hint.tween_property(hint_pill, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _maybe_play_first_time_reaction() -> bool:
	if not play_first_time_dialogue:
		return false
	var gs: Node = get_node_or_null("/root/GameState")
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm == null or not dm.has_method("start_custom_lines"):
		return false
	if bool(dm.get("is_active")):
		return false

	var char_id: String = "marcos"
	if gs != null:
		if bool(gs.get("window_lookout_seen")):
			return false
		var raw_id: Variant = gs.get("selected_character")
		if raw_id is String and not (raw_id as String).is_empty():
			char_id = raw_id as String
	else:
		if bool(_seen_characters.get(char_id, false)):
			return false

	_seen_characters[char_id] = true
	if gs != null and gs.has_method("set_flag"):
		gs.call("set_flag", "window_lookout_seen", true)

	var lines: Array = []
	if char_id == "hector":
		lines = [
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "¡Desde aquí se ve hasta el campo de fútbol y las dos grúas gigantes de la obra! Qué despejado hace hoy en Móstoles.",
			},
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "Ojalá pasen volando las clases de {course} para bajar corriendo a la tienda a por NEX.",
			},
		]
	else:
		lines = [
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "Vaya vistas de buena mañana... Las grúas de la obra de enfrente llevan meses sin parar, y el campo de fútbol ahí abajo sigue vacío a estas horas.",
			},
			{
				"speaker": "{player_name}",
				"voice": "player",
				"text": "Qué despejado está Móstoles hoy... Con lo pesado que es {course}, menos mal que esta tarde por fin sale NEX.",
			},
		]

	_dialogue_running = true
	if hint_pill != null:
		hint_pill.modulate.a = 0.0
	dm.call("start_custom_lines", lines, "window_lookout_reaction")
	return true


func _on_dialogue_finished(dialogue_id: String) -> void:
	if dialogue_id == "window_lookout_reaction" or _dialogue_running:
		_dialogue_running = false
		_post_dialogue_guard = POST_DIALOGUE_GUARD_SEC
		if not _closing and hint_pill != null:
			var tw: Tween = create_tween()
			tw.tween_property(hint_pill, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_open_elapsed += delta
	_sun_time += delta
	if _post_dialogue_guard > 0.0:
		_post_dialogue_guard = maxf(0.0, _post_dialogue_guard - delta)

	# Smooth +/-10px parallax driven by movement keys or mouse cursor
	var move_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_vec.length_squared() > 0.01:
		_parallax_target = -move_vec.limit_length(1.0) * PARALLAX_MAX_PX

	_parallax_current = _parallax_current.lerp(_parallax_target, 1.0 - exp(-PARALLAX_SMOOTH * delta))

	if bg_texture_rect != null:
		bg_texture_rect.position = _bg_base_pos + _parallax_current
	if sky_ambient_layer != null:
		sky_ambient_layer.position = _parallax_current * 0.55
	if sunbeams_rect != null:
		sunbeams_rect.position = _parallax_current * 1.15

	# Gentle morning sunlight breathing glow
	var sun_wave: float = 0.5 + 0.5 * sin(_sun_time * 1.15)
	if morning_light != null:
		morning_light.energy = lerpf(0.28, 0.40, sun_wave)
	if sun_bloom != null:
		sun_bloom.modulate.a = lerpf(0.14, 0.23, sun_wave)


func _input(event: InputEvent) -> void:
	if _closing:
		return

	if event is InputEventMouseMotion:
		var vp: Viewport = get_viewport()
		if vp != null:
			var vp_size: Vector2 = vp.get_visible_rect().size
			if vp_size.x > 1.0 and vp_size.y > 1.0:
				var norm: Vector2 = ((event as InputEventMouseMotion).position / vp_size - Vector2(0.5, 0.5)) * 2.0
				norm.x = clampf(norm.x, -1.0, 1.0)
				norm.y = clampf(norm.y, -1.0, 1.0)
				_parallax_target = -norm * PARALLAX_MAX_PX
		return

	# Never close while first-time dialogue is active or inside input guards
	if _is_dialogue_blocking():
		return
	if _open_elapsed < CLOSE_GUARD_SEC or _post_dialogue_guard > 0.0:
		return

	var wants_close: bool = false
	if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
		wants_close = true
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_E or key_ev.keycode == KEY_ESCAPE or key_ev.keycode == KEY_SPACE:
				wants_close = true
	elif event is InputEventMouseButton:
		var mb_ev: InputEventMouseButton = event as InputEventMouseButton
		if mb_ev.pressed and mb_ev.button_index == MOUSE_BUTTON_LEFT:
			wants_close = true

	if wants_close:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		close_lookout()


func _is_dialogue_blocking() -> bool:
	if _dialogue_running:
		return true
	var dm: Node = get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.get("is_active")):
		return true
	return false


func close_lookout() -> void:
	if _closing:
		return
	_closing = true

	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_cancel"):
		am.call("play_ui_cancel")

	if _breeze_tween != null and _breeze_tween.is_valid():
		_breeze_tween.kill()
	if breeze_player != null and breeze_player.playing:
		_breeze_tween = create_tween()
		_breeze_tween.tween_property(breeze_player, "volume_db", -46.0, 0.22)

	var tw: Tween = create_tween()
	if root_control != null:
		tw.tween_property(root_control, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished

	if breeze_player != null:
		breeze_player.stop()
	lookout_closed.emit()
	queue_free()
