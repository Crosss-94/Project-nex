extends Node

# Self-contained procedural AudioStreamWAV synthesizer for NEX.
# Generates clean retro-modern JRPG SFX & ambient beds at runtime.

const SAMPLE_RATE: int = 22050

var _sfx_pool: Array[AudioStreamPlayer] = []
var _alarm_player: AudioStreamPlayer = null
var _ambient_player: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _current_ambient: String = ""
var _sfx_volume_linear: float = 0.9
var _music_volume_linear: float = 0.8
var _ambient_base_db: float = -21.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for _i in range(8):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)

	_alarm_player = AudioStreamPlayer.new()
	_alarm_player.volume_db = -8.0
	add_child(_alarm_player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.volume_db = -20.0
	add_child(_ambient_player)

	_build_all_sounds()


func _exit_tree() -> void:
	for p in _sfx_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if _alarm_player != null and is_instance_valid(_alarm_player):
		_alarm_player.stop()
		_alarm_player.stream = null
	if _ambient_player != null and is_instance_valid(_ambient_player):
		_ambient_player.stop()
		_ambient_player.stream = null
	_streams.clear()


func _build_all_sounds() -> void:
	_streams["ui_hover"] = _make_tone(640.0, 740.0, 0.045, 0.22, "sine")
	_streams["ui_confirm"] = _make_chord([523.25, 659.25, 783.99], 0.14, 0.26)
	_streams["ui_cancel"] = _make_tone(360.0, 220.0, 0.09, 0.24, "triangle")
	_streams["arcane_swell"] = _make_arcane_swell()
	_streams["voice_player"] = _make_tone(460.0, 510.0, 0.032, 0.16, "triangle")
	_streams["voice_spectral"] = _make_chord([293.66, 440.0, 587.33], 0.065, 0.14)
	_streams["voice_npc"] = _make_tone(340.0, 380.0, 0.035, 0.16, "sine")
	_streams["voice_shout"] = _make_tone(290.0, 420.0, 0.045, 0.24, "saw")
	_streams["door_knock"] = _make_door_knock_sfx()
	_streams["gate_creak"] = _make_gate_creak_sfx()
	_streams["heavy_steps_slam"] = _make_heavy_steps_slam_sfx()
	_streams["gunshot_wood"] = _make_gunshot_wood_sfx()
	_streams["body_thud"] = _make_body_thud_sfx()
	_streams["game_over_sting"] = _make_chord([146.83, 174.61, 220.0, 261.63], 1.35, 0.28)
	_streams["step_wood"] = _make_noise_perc(0.055, 0.22, 0.62)
	_streams["step_tile"] = _make_noise_perc(0.040, 0.20, 0.88)
	_streams["step_stone"] = _make_noise_perc(0.050, 0.24, 0.72)
	_streams["step_grass"] = _make_noise_perc(0.070, 0.16, 0.35)
	_streams["step_sand"] = _make_noise_perc(0.085, 0.18, 0.25)
	_streams["door_open"] = _make_door_sfx()
	_streams["cloth_rustle"] = _make_noise_perc(0.18, 0.18, 0.45)
	_streams["backpack_zip"] = _make_tone(500.0, 1250.0, 0.14, 0.18, "saw")
	_streams["shoes_equip"] = _make_chord([392.0, 523.25], 0.12, 0.24)
	_streams["elevator_beep"] = _make_tone(1046.5, 1046.5, 0.08, 0.24, "sine")
	_streams["elevator_doors"] = _make_noise_perc(0.45, 0.15, 0.28)
	_streams["elevator_hum"] = _make_tone(92.0, 88.0, 1.0, 0.12, "triangle")
	_streams["elevator_ding"] = _make_chord([880.0, 1318.5, 1760.0], 0.55, 0.26)
	_streams["school_bell"] = _make_school_bell_sfx()
	_streams["store_bell"] = _make_store_bell_sfx()
	_streams["cash_register"] = _make_cash_register_sfx()
	_streams["disc_insert"] = _make_disc_insert_sfx()
	_streams["lightning_thunder"] = _make_lightning_thunder_sfx()
	_streams["electric_overload"] = _make_electric_overload_sfx()
	_streams["vortex_absorb"] = _make_vortex_absorb_sfx()
	_streams["sword_slash"] = _make_weapon_slash_sfx(true)
	_streams["bat_swing"] = _make_weapon_slash_sfx(false)
	_streams["teleport_warp"] = _make_teleport_warp_sfx()
	_streams["objective_complete"] = _make_chord([523.25, 659.25, 783.99, 1046.5], 0.42, 0.26)
	_streams["thunder_epic"] = _make_thunder_epic_sfx()
	_streams["alarm_loop"] = _make_alarm_loop()
	_streams["ambient_void"] = _make_ambient_pad([110.0, 164.81, 220.0, 329.63], 2.5, 0.11)
	_streams["ambient_morning"] = _make_ambient_pad([196.0, 246.94, 293.66], 2.5, 0.06)
	_streams["ambient_isla_wind"] = _make_ambient_pad([146.83, 220.0, 293.66, 440.0], 3.0, 0.08)
	_streams["ambient_ciudad_central"] = _make_ambient_pad([196.0, 246.94, 293.66, 392.0], 3.0, 0.08)
	_streams["ambient_core_hum"] = _make_ambient_pad([130.81, 196.0, 261.63, 523.25], 2.5, 0.10)


func _pcm_to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _make_tone(freq_start: float, freq_end: float, duration: float, amp: float, shape: String) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(float(count - 1), 1.0)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(t * 14.0, 1.0) * pow(1.0 - t, 1.3)
		var s: float = 0.0
		match shape:
			"triangle":
				s = asin(sin(phase)) * (2.0 / PI)
			"saw":
				s = 2.0 * (fmod(phase / TAU, 1.0)) - 1.0
			_:
				s = sin(phase)
		buf[i] = s * env * amp
	return _pcm_to_wav(buf)


func _make_chord(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var inv_n: float = 1.0 / maxf(float(freqs.size()), 1.0)
	for i in range(count):
		var t: float = float(i) / maxf(float(count - 1), 1.0)
		var env: float = minf(t * 18.0, 1.0) * pow(1.0 - t, 1.8)
		var sum: float = 0.0
		for f in freqs:
			sum += sin(TAU * float(f) * (float(i) / float(SAMPLE_RATE)))
		buf[i] = sum * inv_n * env * amp
	return _pcm_to_wav(buf)


func _make_noise_perc(duration: float, amp: float, brightness: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(float(count - 1), 1.0)
		var env: float = minf(t * 30.0, 1.0) * pow(1.0 - t, 2.2)
		var n: float = _rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, brightness)
		buf[i] = prev * env * amp
	return _pcm_to_wav(buf)


func _make_door_sfx() -> AudioStreamWAV:
	var duration: float = 0.22
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / maxf(float(count - 1), 1.0)
		var click: float = sin(TAU * 180.0 * (float(i) / float(SAMPLE_RATE))) * exp(-t * 28.0) * 0.4
		var creak: float = sin(TAU * lerpf(210.0, 150.0, t) * (float(i) / float(SAMPLE_RATE))) * pow(1.0 - t, 1.5) * 0.14
		var n: float = _rng.randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, 0.35)
		buf[i] = (click + creak + prev * exp(-t * 14.0) * 0.15) * 0.65
	return _pcm_to_wav(buf)


func _make_door_knock_sfx() -> AudioStreamWAV:
	var duration: float = 0.28
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var hit1: float = sin(TAU * 135.0 * sec) * exp(-sec * 34.0)
		var hit2: float = 0.0
		if sec > 0.11:
			var s2: float = sec - 0.11
			hit2 = sin(TAU * 145.0 * s2) * exp(-s2 * 30.0) * 0.85
		buf[i] = clampf((hit1 + hit2) * 0.55, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_gate_creak_sfx() -> AudioStreamWAV:
	# Intercom buzzer click + metallic pedestrian gate hinge creak!
	var duration: float = 0.55
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = sec / duration
		var buzz: float = 0.0
		if sec < 0.14:
			buzz = (1.0 if sin(TAU * 190.0 * sec) >= 0.0 else -1.0) * 0.16 * (1.0 - sec / 0.14)
		var creak_freq: float = lerpf(420.0, 610.0, sin(t * PI)) + sin(sec * 28.0) * 18.0
		phase += TAU * creak_freq / float(SAMPLE_RATE)
		var creak_env: float = smoothstep(0.10, 0.22, t) * (1.0 - smoothstep(0.70, 1.0, t))
		var creak: float = sin(phase) * 0.14 * creak_env
		buf[i] = clampf(buzz + creak, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_heavy_steps_slam_sfx() -> AudioStreamWAV:
	var duration: float = 0.72
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for t0 in [0.04, 0.20, 0.36]:
			if sec >= t0:
				var dt: float = sec - t0
				s += sin(TAU * 95.0 * dt) * exp(-dt * 26.0) * 0.48
		if sec >= 0.50:
			var dt: float = sec - 0.50
			var n: float = _rng.randf_range(-1.0, 1.0)
			s += (sin(TAU * 72.0 * dt) * 0.75 + n * 0.35) * exp(-dt * 14.0) * 0.85
		buf[i] = clampf(s, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_gunshot_wood_sfx() -> AudioStreamWAV:
	# Dramatic stylized gunshot blast + wood door splintering crack!
	var duration: float = 0.65
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var n: float = _rng.randf_range(-1.0, 1.0)
		var bang: float = n * exp(-sec * 16.0) * 0.95
		var sub: float = sin(TAU * lerpf(160.0, 42.0, minf(sec * 5.0, 1.0)) * sec) * exp(-sec * 11.0) * 0.85
		lp = lerpf(lp, n, 0.55)
		var splinter: float = 0.0
		if sec >= 0.04 and sec <= 0.36:
			splinter = lp * exp(-(sec - 0.04) * 14.0) * (0.5 + 0.5 * sin(sec * 180.0)) * 0.55
		buf[i] = clampf((bang + sub + splinter) * 0.78, -0.98, 0.98)
	return _pcm_to_wav(buf)


func _make_body_thud_sfx() -> AudioStreamWAV:
	var duration: float = 0.32
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var thud: float = sin(TAU * lerpf(92.0, 38.0, sec / duration) * sec) * exp(-sec * 16.0) * 0.85
		var n: float = _rng.randf_range(-1.0, 1.0) * exp(-sec * 24.0) * 0.25
		buf[i] = clampf(thud + n, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_arcane_swell() -> AudioStreamWAV:
	var duration: float = 1.15
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var freqs: Array[float] = [220.0, 329.63, 440.0, 659.25, 880.0]
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = float(i) / maxf(float(count - 1), 1.0)
		var env: float = sin(t * PI) * pow(1.0 - t * 0.35, 1.1)
		var sum: float = 0.0
		for idx in range(freqs.size()):
			var f: float = freqs[idx] * (1.0 + 0.015 * sin(sec * 5.0 + float(idx)))
			sum += sin(TAU * f * sec) / float(freqs.size())
		buf[i] = sum * env * 0.28
	return _pcm_to_wav(buf)


func _make_school_bell_sfx() -> AudioStreamWAV:
	# Authentic Spanish high school electric metal bell: rapid metallic striker rattle (21 Hz) + shimmering brass partials + ring-out tail
	var duration: float = 1.80
	var strike_end: float = 1.32
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var partials: Array[float] = [1180.0, 2485.0, 3710.0, 4960.0]
	var weights: Array[float] = [0.42, 0.30, 0.18, 0.10]
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var strike_env: float = 0.0
		if sec < strike_end:
			var attack: float = minf(sec / 0.025, 1.0)
			# Electric hammer hitting the bell dome ~21 times per second
			var hammer_phase: float = fmod(sec * 21.0, 1.0)
			var hammer_pulse: float = 0.42 + 0.58 * exp(-hammer_phase * 5.2)
			strike_env = attack * hammer_pulse
		else:
			var tail_t: float = sec - strike_end
			strike_env = exp(-tail_t * 7.2) * 0.72

		var bell: float = 0.0
		for p_idx in range(partials.size()):
			var f: float = partials[p_idx]
			bell += sin(TAU * f * sec + float(p_idx) * 0.7) * weights[p_idx]

		# Subtle metallic clapper transient during active ringing
		var clatter: float = 0.0
		if sec < strike_end:
			var hammer_phase: float = fmod(sec * 21.0, 1.0)
			if hammer_phase < 0.16:
				clatter = _rng.randf_range(-1.0, 1.0) * (1.0 - hammer_phase / 0.16) * 0.12
		buf[i] = clampf((bell + clatter) * strike_env * 0.46, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_store_bell_sfx() -> AudioStreamWAV:
	# Brass retro shopkeeper door bell hanging above the entrance door
	var duration: float = 0.78
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var ring1: float = (sin(TAU * 1567.98 * sec) * 0.55 + sin(TAU * 3135.96 * sec) * 0.28 + sin(TAU * 4760.0 * sec) * 0.17) * exp(-sec * 5.6)
		var ring2: float = 0.0
		if sec >= 0.14:
			var s2: float = sec - 0.14
			ring2 = (sin(TAU * 1760.0 * s2) * 0.52 + sin(TAU * 3520.0 * s2) * 0.30 + sin(TAU * 5290.0 * s2) * 0.18) * exp(-s2 * 5.2) * 0.88
		buf[i] = clampf((ring1 + ring2) * 0.36, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_cash_register_sfx() -> AudioStreamWAV:
	# Mechanical cash drawer click + vintage brass "cha-ching!" bell
	var duration: float = 0.68
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		if sec < 0.14:
			var n: float = _rng.randf_range(-1.0, 1.0)
			s += (n * 0.35 + sin(TAU * 280.0 * sec) * 0.35) * exp(-sec * 24.0)
		if sec >= 0.11:
			var s2: float = sec - 0.11
			var ching: float = (
				sin(TAU * 1975.5 * s2) * 0.45 +
				sin(TAU * 2637.0 * s2) * 0.35 +
				sin(TAU * 3951.0 * s2) * 0.20
			) * exp(-s2 * 5.0)
			s += ching * 0.52
		buf[i] = clampf(s, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_disc_insert_sfx() -> AudioStreamWAV:
	# Optical tray click + rising PC drive spin-up & chime
	var duration: float = 0.95
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var click: float = sin(TAU * 210.0 * sec) * exp(-sec * 32.0) * 0.38
		var freq: float = lerpf(110.0, 520.0, minf(sec / 0.72, 1.0))
		phase += TAU * freq / float(SAMPLE_RATE)
		var spin_env: float = smoothstep(0.08, 0.22, sec) * (1.0 - smoothstep(0.70, 0.95, sec))
		var spin: float = (sin(phase) * 0.5 + sin(phase * 2.0) * 0.25) * 0.18 * spin_env
		var boot_chime: float = 0.0
		if sec >= 0.54:
			var sc: float = sec - 0.54
			boot_chime = (sin(TAU * 659.25 * sc) + sin(TAU * 987.77 * sc) + sin(TAU * 1318.5 * sc)) * 0.14 * exp(-sc * 6.5)
		buf[i] = clampf(click + spin + boot_chime, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_lightning_thunder_sfx() -> AudioStreamWAV:
	# Instant blinding electrical snap + deep booming rolling thunder!
	var duration: float = 2.15
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var n: float = _rng.randf_range(-1.0, 1.0)
		var crack: float = n * exp(-sec * 16.0) * 0.95
		var zap: float = sin(TAU * lerpf(1600.0, 180.0, minf(sec * 7.0, 1.0)) * sec) * exp(-sec * 14.0) * 0.55
		lp1 = lerpf(lp1, n, 0.06)
		lp2 = lerpf(lp2, lp1, 0.08)
		var rumble_mod: float = 0.65 + 0.35 * sin(sec * 11.0) * sin(sec * 4.3)
		var rumble: float = (lp2 * 2.8 + sin(TAU * 48.0 * sec) * 0.45) * exp(-sec * 1.15) * rumble_mod
		buf[i] = clampf((crack + zap + rumble) * 0.82, -0.98, 0.98)
	return _pcm_to_wav(buf)


func _make_electric_overload_sfx() -> AudioStreamWAV:
	# Rising high-voltage transformer hum + violent electric short-circuit crackles
	var duration: float = 1.85
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = sec / duration
		var freq: float = lerpf(120.0, 680.0, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var hum: float = (sin(phase) * 0.45 + (1.0 if sin(phase * 1.5) >= 0.0 else -1.0) * 0.25) * (0.20 + 0.35 * t)
		var burst: float = 1.0 if sin(sec * 34.0) * cos(sec * 19.0) > 0.42 else 0.15
		var crackle: float = _rng.randf_range(-1.0, 1.0) * burst * (0.22 + 0.36 * t)
		var fade_out: float = 1.0 - smoothstep(0.88, 1.0, t)
		buf[i] = clampf((hum + crackle) * fade_out * 0.72, -0.96, 0.96)
	return _pcm_to_wav(buf)


func _make_vortex_absorb_sfx() -> AudioStreamWAV:
	# Ethereal resonant spiral suction sweep culminating in an incandescent implosion flash!
	var duration: float = 1.75
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	var lp: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = sec / duration
		var f1: float = lerpf(140.0, 1320.0, pow(t, 2.2))
		var f2: float = f1 * 1.5 + sin(sec * 18.0) * 28.0
		p1 += TAU * f1 / float(SAMPLE_RATE)
		p2 += TAU * f2 / float(SAMPLE_RATE)
		var whoosh: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, whoosh, 0.08 + 0.24 * t)
		var rise: float = sin(minf(t / 0.84, 1.0) * PI * 0.5)
		var cut: float = 1.0 - smoothstep(0.84, 1.0, t)
		var implosion: float = 0.0
		if sec >= 1.38:
			var si: float = sec - 1.38
			implosion = (sin(TAU * 880.0 * si) * 0.45 + sin(TAU * 1318.5 * si) * 0.35 + whoosh * 0.40) * exp(-si * 7.5)
		buf[i] = clampf(((sin(p1) * 0.38 + sin(p2) * 0.24 + lp * 0.45) * rise * cut + implosion) * 0.72, -0.96, 0.96)
	return _pcm_to_wav(buf)


func _make_weapon_slash_sfx(is_sword: bool) -> AudioStreamWAV:
	var duration: float = 0.24
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = sec / duration
		var n: float = _rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.45 if is_sword else 0.22)
		var whoosh: float = lp * sin(t * PI) * 0.42
		var ring: float = 0.0
		if is_sword:
			ring = (sin(TAU * lerpf(1680.0, 920.0, t) * sec) * 0.22 + sin(TAU * 2450.0 * sec) * 0.10) * exp(-t * 4.5)
		else:
			ring = sin(TAU * lerpf(420.0, 180.0, t) * sec) * 0.24 * exp(-t * 5.0)
		buf[i] = clampf(whoosh + ring, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_teleport_warp_sfx() -> AudioStreamWAV:
	var duration: float = 0.92
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var t: float = sec / duration
		var f: float = lerpf(320.0, 1480.0, pow(t, 1.6))
		phase += TAU * f / float(SAMPLE_RATE)
		var shimmer: float = sin(phase) * 0.35 + sin(phase * 1.5) * 0.24 + sin(TAU * 880.0 * sec) * 0.18
		var env: float = sin(t * PI) * pow(1.0 - t * 0.25, 1.2)
		buf[i] = clampf(shimmer * env * 0.52, -0.95, 0.95)
	return _pcm_to_wav(buf)


func _make_thunder_epic_sfx() -> AudioStreamWAV:
	# Multi-crack high-voltage strike + extended deep rolling canyon thunder (~3.1s)
	var duration: float = 3.10
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var n: float = _rng.randf_range(-1.0, 1.0)
		var crack1: float = n * exp(-sec * 15.0) * 0.95
		var crack2: float = (n * exp(-(sec - 0.13) * 18.0) * 0.72) if sec >= 0.13 else 0.0
		var crack3: float = (n * exp(-(sec - 0.25) * 20.0) * 0.55) if sec >= 0.25 else 0.0
		lp1 = lerpf(lp1, n, 0.05)
		lp2 = lerpf(lp2, lp1, 0.07)
		var mod: float = 0.62 + 0.38 * sin(sec * 8.5) * cos(sec * 3.7)
		var rumble: float = (lp2 * 3.2 + sin(TAU * 44.0 * sec) * 0.50) * exp(-sec * 0.85) * mod
		buf[i] = clampf((crack1 + crack2 + crack3 + rumble) * 0.80, -0.98, 0.98)
	return _pcm_to_wav(buf)


func _make_alarm_loop() -> AudioStreamWAV:
	# Authentic digital bedside alarm: 4 sharp beeps + brief pause (1.0s loop)
	var duration: float = 1.0
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var beep_on: bool = (
			(sec >= 0.02 and sec < 0.11) or
			(sec >= 0.15 and sec < 0.24) or
			(sec >= 0.28 and sec < 0.37) or
			(sec >= 0.41 and sec < 0.50)
		)
		if beep_on:
			var sq: float = 1.0 if sin(TAU * 1760.0 * sec) >= 0.0 else -1.0
			var tone: float = sin(TAU * 1760.0 * sec) * 0.65 + sq * 0.35
			buf[i] = tone * 0.22
		else:
			buf[i] = 0.0
	return _pcm_to_wav(buf, true)


func _make_ambient_pad(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var sum: float = 0.0
		for f in freqs:
			# Snap frequency to loop period for seamless zero-click loop
			var cycles: float = round(float(f) * duration)
			var exact_f: float = cycles / duration
			sum += sin(TAU * exact_f * sec)
		buf[i] = (sum / maxf(float(freqs.size()), 1.0)) * amp
	return _pcm_to_wav(buf, true)


func _volume_db_offset(linear_val: float) -> float:
	if linear_val <= 0.001:
		return -80.0
	return linear_to_db(clampf(linear_val, 0.001, 1.5))


func apply_volume_settings(master_vol: float, sfx_vol: float, music_vol: float) -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var clamped_m: float = clampf(master_vol, 0.0, 1.0)
		AudioServer.set_bus_mute(master_idx, clamped_m <= 0.001)
		AudioServer.set_bus_volume_db(master_idx, -80.0 if clamped_m <= 0.001 else linear_to_db(clamped_m))
	set_sfx_volume(sfx_vol)
	set_music_volume(music_vol)


func set_sfx_volume(sfx_vol: float) -> void:
	_sfx_volume_linear = clampf(sfx_vol, 0.0, 1.0)
	if _alarm_player != null:
		_alarm_player.volume_db = -9.0 + _volume_db_offset(_sfx_volume_linear)


func set_music_volume(music_vol: float) -> void:
	_music_volume_linear = clampf(music_vol, 0.0, 1.0)
	if _ambient_player != null:
		_ambient_player.volume_db = _ambient_base_db + _volume_db_offset(_music_volume_linear)


func _play_sfx(key: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(key) or _sfx_volume_linear <= 0.001:
		return
	var scaled_db: float = volume_db + _volume_db_offset(_sfx_volume_linear)
	for p in _sfx_pool:
		if not p.playing:
			p.stream = _streams[key]
			p.volume_db = scaled_db
			p.pitch_scale = pitch_scale
			p.play()
			return
	# Fallback reuse first player
	var first: AudioStreamPlayer = _sfx_pool[0]
	first.stream = _streams[key]
	first.volume_db = scaled_db
	first.pitch_scale = pitch_scale
	first.play()


func play_ui_hover() -> void:
	_play_sfx("ui_hover", -10.0, _rng.randf_range(0.97, 1.03))


func play_ui_confirm() -> void:
	_play_sfx("ui_confirm", -6.0, 1.0)


func play_ui_cancel() -> void:
	_play_sfx("ui_cancel", -7.0, 1.0)


func play_arcane_swell() -> void:
	_play_sfx("arcane_swell", -3.0, 1.0)


func play_voice_blip(voice_type: String = "player") -> void:
	match voice_type:
		"spectral":
			_play_sfx("voice_spectral", -10.0, _rng.randf_range(0.92, 1.08))
		"npc":
			_play_sfx("voice_npc", -9.0, _rng.randf_range(0.94, 1.06))
		"shout":
			_play_sfx("voice_shout", -6.0, _rng.randf_range(0.95, 1.12))
		_:
			_play_sfx("voice_player", -10.0, _rng.randf_range(0.95, 1.07))


func play_door_knock() -> void:
	_play_sfx("door_knock", -2.0, _rng.randf_range(0.96, 1.04))


func play_gate_creak() -> void:
	_play_sfx("gate_creak", -3.0, _rng.randf_range(0.97, 1.03))


func play_heavy_steps_slam() -> void:
	_play_sfx("heavy_steps_slam", -1.0, 1.0)


func play_gunshot_wood() -> void:
	_play_sfx("gunshot_wood", 0.0, 1.0)


func play_body_thud() -> void:
	_play_sfx("body_thud", -2.0, 1.0)


func play_game_over_sting() -> void:
	_play_sfx("game_over_sting", -3.0, 1.0)


func play_footstep(surface: String = "wood") -> void:
	var key: String = "step_wood"
	match surface:
		"tile":
			key = "step_tile"
		"stone":
			key = "step_stone"
		"grass":
			key = "step_grass"
		"sand":
			key = "step_sand"
		_:
			key = "step_wood"
	_play_sfx(key, -11.0, _rng.randf_range(0.88, 1.14))


func play_door_open() -> void:
	_play_sfx("door_open", -4.0, _rng.randf_range(0.95, 1.05))


func play_cloth_rustle() -> void:
	_play_sfx("cloth_rustle", -5.0, 1.0)


func play_backpack_zip() -> void:
	_play_sfx("backpack_zip", -6.0, 1.0)


func play_shoes_equip() -> void:
	_play_sfx("shoes_equip", -5.0, 1.0)


func play_elevator_beep() -> void:
	_play_sfx("elevator_beep", -6.0, 1.0)


func play_elevator_doors() -> void:
	_play_sfx("elevator_doors", -7.0, 1.0)


func play_elevator_hum() -> void:
	_play_sfx("elevator_hum", -9.0, 1.0)


func play_elevator_ding() -> void:
	_play_sfx("elevator_ding", -4.0, 1.0)


func play_school_bell() -> void:
	_play_sfx("school_bell", -2.5, 1.0)


func play_store_bell() -> void:
	_play_sfx("store_bell", -4.0, _rng.randf_range(0.98, 1.02))


func play_cash_register() -> void:
	_play_sfx("cash_register", -3.0, 1.0)


func play_disc_insert() -> void:
	_play_sfx("disc_insert", -3.5, 1.0)


func play_lightning_thunder() -> void:
	_play_sfx("lightning_thunder", 0.0, 1.0)


func play_electric_overload() -> void:
	_play_sfx("electric_overload", -2.0, 1.0)


func play_vortex_absorb() -> void:
	_play_sfx("vortex_absorb", -1.5, 1.0)


func play_sword_slash() -> void:
	_play_sfx("sword_slash", -3.0, _rng.randf_range(0.95, 1.06))


func play_bat_swing() -> void:
	_play_sfx("bat_swing", -3.0, _rng.randf_range(0.94, 1.06))


func play_teleport_warp() -> void:
	_play_sfx("teleport_warp", -2.5, 1.0)


func play_objective_complete() -> void:
	_play_sfx("objective_complete", -4.0, 1.0)


func play_thunder_epic() -> void:
	_play_sfx("thunder_epic", 0.0, 1.0)


func start_alarm_loop() -> void:
	if _alarm_player == null or not _streams.has("alarm_loop"):
		return
	if _alarm_player.playing:
		return
	_alarm_player.stream = _streams["alarm_loop"]
	_alarm_player.volume_db = -9.0 + _volume_db_offset(_sfx_volume_linear)
	_alarm_player.play()


func stop_alarm_loop() -> void:
	if _alarm_player != null and _alarm_player.playing:
		_alarm_player.stop()


func set_ambient(mode: String) -> void:
	if mode == _current_ambient:
		return
	_current_ambient = mode
	if mode == "none" or mode.is_empty():
		_ambient_player.stop()
		return
	var key: String = "ambient_morning"
	match mode:
		"void":
			key = "ambient_void"
		"isla_wind":
			key = "ambient_isla_wind"
		"ciudad_central":
			key = "ambient_ciudad_central"
		"core_hum":
			key = "ambient_core_hum"
		_:
			key = "ambient_morning"
	if _streams.has(key):
		_ambient_player.stream = _streams[key]
		_ambient_base_db = -17.0 if mode in ["void", "core_hum"] else -21.0
		_ambient_player.volume_db = _ambient_base_db + _volume_db_offset(_music_volume_linear)
		_ambient_player.play()
