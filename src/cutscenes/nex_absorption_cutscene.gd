class_name NexAbsorptionCutscene
extends Node

# Modular cinematic controller for the real-world prologue climax inside either Marcos's or Hector's bedroom:
#   Phase 1: Insert NEX into PC -> NEX Banner illuminates monitor(s) + crisp monitor showcase -> fast cut to building_exterior lightning
#   Phase 3: Return to bedroom -> Protagonist shock (! + jump + shout) -> PC & monitor violent electric overload sparks ->
#            pc_vortex.gdshader opens -> Temporary visual clone sucked completely into monitor (0 px outside!) ->
#            White-cyan flash -> Clean "NEX — Fin de esta parte — Continuará" modal with full GameState reset!

const NEX_BANNER_TEX: Texture2D = preload("res://assets/sprites/ui/nex_banner.png")
const ELECTRIC_SPARKS_TEX: Texture2D = preload("res://assets/sprites/vfx/electric_sparks_sheet.png")
const RADIAL_LIGHT_TEX: Texture2D = preload("res://assets/lights/radial_light.png")
const CONTACT_SHADOW_TEX: Texture2D = preload("res://assets/sprites/props/contact_shadow.png")
const PC_VORTEX_SHADER: Shader = preload("res://shaders/pc_vortex.gdshader")
const PLAYER_ABSORB_SHADER: Shader = preload("res://shaders/player_absorption.gdshader")

var _room: PrologueRoom = null
var _is_hector: bool = false
var _player_stand_pos: Vector2 = Vector2(948.0, 636.0)
var _monitor_rect: Rect2 = Rect2(640.0, 160.0, 282.0, 148.0)
var _secondary_quad: PackedVector2Array = PackedVector2Array()
var _pc_tower_pos: Vector2 = Vector2(1130.0, 330.0)

var _fx_root: Node2D = null
var _monitor_banner: Sprite2D = null
var _secondary_glow: Polygon2D = null
var _monitor_light: PointLight2D = null
var _vortex_rect: ColorRect = null
var _vortex_mat: ShaderMaterial = null
var _sparks_sprites: Array[Sprite2D] = []
var _sparks_timer: float = 0.0
var _sparks_active: bool = false


func setup(room: PrologueRoom, is_hector_room: bool) -> void:
	_room = room
	_is_hector = is_hector_room
	if _is_hector:
		_player_stand_pos = Vector2(860.0, 686.0)
		_monitor_rect = Rect2(852.0, 376.0, 188.0, 102.0)
		_secondary_quad = PackedVector2Array()
		_pc_tower_pos = Vector2(1145.0, 475.0)
	else:
		_player_stand_pos = Vector2(948.0, 636.0)
		_monitor_rect = Rect2(640.0, 160.0, 282.0, 148.0)
		_secondary_quad = PackedVector2Array([
			Vector2(426.0, 276.0), Vector2(598.0, 214.0),
			Vector2(624.0, 304.0), Vector2(452.0, 368.0)
		])
		_pc_tower_pos = Vector2(1130.0, 330.0)

	_fx_root = Node2D.new()
	_fx_root.name = "NexCutsceneFX"
	_fx_root.z_index = 22
	_room.add_child(_fx_root)


func _process(delta: float) -> void:
	if not _sparks_active:
		return
	_sparks_timer += delta
	var frame_idx: int = int(floor(_sparks_timer * 18.0)) % 4
	for i in range(_sparks_sprites.size()):
		var sp: Sprite2D = _sparks_sprites[i]
		if sp != null and is_instance_valid(sp):
			sp.frame = (frame_idx + i * 2) % 4
			sp.rotation = sin(_sparks_timer * 24.0 + float(i) * 1.9) * 0.25


func _mount_monitor_banner() -> void:
	if _monitor_banner != null:
		return

	# Fit NEX cover cleanly inside exact monitor LCD screen bounds (cropped horizontally to center emblem & title)
	_monitor_banner = Sprite2D.new()
	_monitor_banner.name = "NexMonitorBanner"
	_monitor_banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_monitor_banner.texture = NEX_BANNER_TEX
	_monitor_banner.region_enabled = true
	# Crop the iconic center-top logo + glowing energy core region (750x420) for sharp widescreen monitor readability!
	_monitor_banner.region_rect = Rect2(0.0, 48.0, 750.0, 560.0)
	_monitor_banner.centered = true
	_monitor_banner.position = _monitor_rect.get_center()
	_monitor_banner.scale = Vector2(_monitor_rect.size.x / 750.0, _monitor_rect.size.y / 560.0)
	_monitor_banner.modulate = Color(1.18, 1.24, 1.35, 1.0)
	_fx_root.add_child(_monitor_banner)

	if not _secondary_quad.is_empty():
		_secondary_glow = Polygon2D.new()
		_secondary_glow.name = "SecondaryMonitorGlow"
		_secondary_glow.polygon = _secondary_quad
		_secondary_glow.color = Color(0.18, 0.72, 1.0, 0.78)
		_fx_root.add_child(_secondary_glow)

	_monitor_light = PointLight2D.new()
	_monitor_light.name = "NexMonitorGlowLight"
	_monitor_light.texture = RADIAL_LIGHT_TEX
	_monitor_light.position = _monitor_rect.get_center()
	_monitor_light.color = Color(0.32, 0.88, 1.0, 1.0)
	_monitor_light.energy = 1.05
	_monitor_light.texture_scale = 5.2
	_fx_root.add_child(_monitor_light)


func run_phase_1_insert_and_banner() -> void:
	if _room == null or _room.player == null:
		return

	_room.player.controls_locked = true
	if _room.objective_hint != null:
		_room.objective_hint.visible = false
	var pc_prop: Interactable = _room.get_node_or_null("YSort/PCDeskProp") as Interactable
	if pc_prop != null:
		pc_prop.set_highlighted(false)
		pc_prop.enabled = false

	# 1. Step smoothly in front of the PC desk facing upward
	_room.player.set_facing_direction("up")
	var tw_move: Tween = create_tween()
	tw_move.tween_property(_room.player, "global_position", _player_stand_pos, 0.34).set_trans(Tween.TRANS_SINE)
	await tw_move.finished
	_room.player.apply_scale_immediately()

	# 2. Insert NEX disc / launch game
	AudioManager.play_disc_insert()
	await get_tree().create_timer(0.48).timeout

	# 3. Light up the in-world PC monitor(s) with NEX banner + gentle desk zoom
	_mount_monitor_banner()
	if _monitor_banner != null:
		_monitor_banner.modulate.a = 0.0
		var tw_mon: Tween = create_tween().set_parallel(true)
		tw_mon.tween_property(_monitor_banner, "modulate:a", 1.0, 0.38)
		if _room.camera != null:
			tw_mon.tween_property(_room.camera, "zoom", Vector2(1.16, 1.16), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw_mon.finished

	# 4. Crisp framed monitor showcase overlay so the player appreciates the full NEX cover art!
	var showcase: CanvasLayer = _build_banner_showcase_overlay()
	_room.add_child(showcase)
	var card: Control = showcase.get_node("Center/MonitorBezel") as Control
	card.modulate.a = 0.0
	card.scale = Vector2(0.86, 0.86)
	var tw_show: Tween = create_tween().set_parallel(true)
	tw_show.tween_property(card, "modulate:a", 1.0, 0.32)
	tw_show.tween_property(card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw_show.finished

	await get_tree().create_timer(0.55).timeout
	await DialogueManager.play_and_wait("bedroom_nex_banner_react")

	var tw_hide: Tween = create_tween()
	tw_hide.tween_property(card, "modulate:a", 0.0, 0.24)
	await tw_hide.finished
	showcase.queue_free()

	# 5. Fast dramatic cut to building_exterior.tscn for the rooftop lightning strike!
	GameState.pending_lightning_cutscene = true
	SceneManager.change_scene(
		"res://scenes/prologue/building_exterior.tscn",
		"from_portal",
		SceneManager.TransitionStyle.FADE
	)


func run_phase_3_shock_sparks_absorption() -> void:
	if _room == null or _room.player == null:
		return

	GameState.returning_from_lightning_cutscene = false
	_room.player.controls_locked = true
	_room.player.global_position = _player_stand_pos
	_room.player.set_facing_direction("up")
	_room.player.apply_scale_immediately()
	if _room.objective_hint != null:
		_room.objective_hint.visible = false
	var pc_prop: Interactable = _room.get_node_or_null("YSort/PCDeskProp") as Interactable
	if pc_prop != null:
		pc_prop.enabled = false
		pc_prop.set_highlighted(false)

	# Stormy electrically dimmed room with blazing NEX monitor light
	var room_mod: CanvasModulate = _room.get_node_or_null("CanvasModulate") as CanvasModulate
	if room_mod != null:
		room_mod.color = Color(0.52, 0.58, 0.76, 1.0)
	_mount_monitor_banner()
	if _monitor_light != null:
		_monitor_light.energy = 1.65
		_monitor_light.texture_scale = 6.8

	# Wait briefly for fade-in to clear, then jolt the room & shock the protagonist!
	await get_tree().create_timer(0.32).timeout
	AudioManager.play_electric_overload()
	_room.shake_camera(11.0, 0.40)

	# 1. Shock reaction: "¡!" badge + micro jump + quick step back (without modifying spritesheet!)
	var alert_lbl: Label = Label.new()
	alert_lbl.text = "¡!"
	alert_lbl.add_theme_font_size_override("font_size", 54)
	alert_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.24, 1.0))
	alert_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.04, 1.0))
	alert_lbl.add_theme_constant_override("outline_size", 8)
	alert_lbl.position = _room.player.global_position + Vector2(-18.0, -340.0)
	alert_lbl.z_index = 40
	_fx_root.add_child(alert_lbl)

	var start_pos: Vector2 = _room.player.global_position
	var tw_shock: Tween = create_tween()
	tw_shock.tween_property(_room.player, "global_position", start_pos + Vector2(0.0, -24.0), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_shock.tween_property(_room.player, "global_position", start_pos + Vector2(0.0, 34.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw_shock.finished
	_room.player.apply_scale_immediately()

	await DialogueManager.play_and_wait("bedroom_lightning_shock")
	alert_lbl.queue_free()

	# 2. Violent short-circuit sparks bursting from BOTH monitor & PC tower + vortex opening!
	_spawn_overload_sparks_and_vortex()
	AudioManager.play_electric_overload()
	_room.shake_camera(15.0, 1.35)

	var tw_vortex: Tween = create_tween().set_parallel(true)
	tw_vortex.tween_method(
		func(v: float) -> void:
			if _vortex_mat != null:
				_vortex_mat.set_shader_parameter("progress", v),
		0.0, 1.0, 0.95
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _monitor_light != null:
		tw_vortex.tween_property(_monitor_light, "energy", 3.0, 0.95)
		tw_vortex.tween_property(_monitor_light, "texture_scale", 11.5, 0.95)
	if room_mod != null:
		tw_vortex.tween_property(room_mod, "color", Color(0.32, 0.42, 0.68, 1.0), 0.90)
	if _room.camera != null:
		tw_vortex.tween_property(_room.camera, "zoom", Vector2(1.14, 1.14), 0.95)
	await tw_vortex.finished

	# 3. Full dramatic absorption of protagonist inside the monitor using a clean temporary clone!
	await _run_player_absorption_animation()

	# 4. Blinding cyan-white flash -> clean Finale Overlay ("NEX — Fin de esta parte — Continuará")
	AudioManager.play_arcane_swell()
	var flash_layer: CanvasLayer = CanvasLayer.new()
	flash_layer.layer = 75
	_room.add_child(flash_layer)
	var flash_rect: ColorRect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.75, 0.97, 1.0, 0.0)
	flash_layer.add_child(flash_rect)

	var tw_flash: Tween = create_tween()
	tw_flash.tween_property(flash_rect, "color:a", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_flash.finished

	_sparks_active = false
	GameState.set_flag("absorption_cutscene_done", true)
	GameState.set_flag("vertical_slice_completed", true)

	var finale_layer: CanvasLayer = _build_finale_overlay()
	_room.add_child(finale_layer)

	var tw_clear: Tween = create_tween()
	tw_clear.tween_property(flash_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
	await tw_clear.finished
	flash_layer.queue_free()


func _spawn_overload_sparks_and_vortex() -> void:
	var mon_center: Vector2 = _monitor_rect.get_center()

	# Spiraling cyan-white-violet energy portal opening directly out of the monitor!
	_vortex_rect = ColorRect.new()
	_vortex_rect.name = "PCVortexPortal"
	_vortex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v_size: Vector2 = Vector2(360.0, 360.0)
	_vortex_rect.position = mon_center - v_size * 0.5
	_vortex_rect.size = v_size
	_vortex_rect.z_index = 25
	_vortex_mat = ShaderMaterial.new()
	_vortex_mat.shader = PC_VORTEX_SHADER
	_vortex_mat.set_shader_parameter("progress", 0.0)
	_vortex_rect.material = _vortex_mat
	_fx_root.add_child(_vortex_rect)

	# Nano Banana 3 pixel-art short-circuit spark bursts over monitor & PC tower!
	var spark_positions: Array[Vector2] = [mon_center, _pc_tower_pos, mon_center + Vector2(-95.0, 26.0)]
	for i in range(spark_positions.size()):
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "ElectricSparks_%d" % i
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.texture = ELECTRIC_SPARKS_TEX
		sp.hframes = 4
		sp.vframes = 1
		sp.frame = i % 4
		sp.position = spark_positions[i]
		sp.scale = Vector2(1.08, 1.08) if i == 0 else Vector2(0.88, 0.88)
		sp.z_index = 27
		_fx_root.add_child(sp)
		_sparks_sprites.append(sp)
	_sparks_active = true

	# High-energy GPU electric sparks flying out of monitor & PC tower
	for origin in [mon_center, _pc_tower_pos]:
		var pts: GPUParticles2D = GPUParticles2D.new()
		pts.position = origin
		pts.z_index = 28
		pts.amount = 34
		pts.lifetime = 0.65
		var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		mat.emission_sphere_radius = 28.0
		mat.direction = Vector3(0.0, 0.0, 0.0)
		mat.spread = 180.0
		mat.initial_velocity_min = 90.0
		mat.initial_velocity_max = 290.0
		mat.gravity = Vector3(0.0, 180.0, 0.0)
		mat.scale_min = 3.0
		mat.scale_max = 6.0
		mat.color = Color(0.55, 0.96, 1.0, 1.0)
		pts.process_material = mat
		_fx_root.add_child(pts)


func _run_player_absorption_animation() -> void:
	var p: Player = _room.player
	var mon_center: Vector2 = _monitor_rect.get_center()
	var start_pos: Vector2 = p.global_position
	var start_scale: Vector2 = p.scale

	# Extract the EXACT single 128x160 current frame of BodySprite into a standalone ImageTexture
	# so player_absorption.gdshader's UV spiral twist & rim glow apply strictly to this single frame
	# and the real Player node is NEVER left with distorted scale, rotation, or shader!
	var tex_to_clone: Texture2D = null
	var body_sp: Sprite2D = p.visual.get_node_or_null("BodySprite") as Sprite2D
	if body_sp != null and body_sp.texture != null:
		var sheet_img: Image = body_sp.texture.get_image()
		if sheet_img != null:
			var cols: int = maxi(1, body_sp.hframes)
			var rows: int = maxi(1, body_sp.vframes)
			var cw: int = sheet_img.get_width() / cols
			var ch: int = sheet_img.get_height() / rows
			var col: int = body_sp.frame % cols
			var row: int = body_sp.frame / cols
			var frame_img: Image = sheet_img.get_region(Rect2i(col * cw, row * ch, cw, ch))
			tex_to_clone = ImageTexture.create_from_image(frame_img)

	# Hide real player cleanly (zero residual artifacts!)
	p.visible = false

	# Temporary contact shadow shrinking on the floor as the protagonist lifts off the ground
	var floor_shadow: Sprite2D = Sprite2D.new()
	floor_shadow.texture = CONTACT_SHADOW_TEX
	floor_shadow.position = start_pos + Vector2(0.0, -4.0)
	floor_shadow.scale = start_scale * Vector2(1.4, 1.25)
	floor_shadow.modulate.a = 0.80
	floor_shadow.z_index = 24
	_fx_root.add_child(floor_shadow)

	# Temporary absorption sprite with directional cyan-white rim & spiral dissolve shader!
	var clone: Sprite2D = Sprite2D.new()
	clone.name = "AbsorptionPlayerClone"
	clone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clone.texture = tex_to_clone
	clone.centered = true
	clone.position = start_pos + Vector2(0.0, -72.0 * start_scale.y)
	clone.scale = start_scale
	clone.z_index = 32
	var absorb_mat: ShaderMaterial = ShaderMaterial.new()
	absorb_mat.shader = PLAYER_ABSORB_SHADER
	absorb_mat.set_shader_parameter("absorb_progress", 0.0)
	clone.material = absorb_mat
	_fx_root.add_child(clone)

	# Converging cyan-white energy filaments streaming from protagonist into the monitor!
	var filaments: GPUParticles2D = GPUParticles2D.new()
	filaments.position = clone.position
	filaments.z_index = 31
	filaments.amount = 48
	filaments.lifetime = 0.72
	var fmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	fmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fmat.emission_sphere_radius = 68.0
	var pull_dir: Vector2 = (mon_center - clone.position).normalized()
	fmat.direction = Vector3(pull_dir.x, pull_dir.y, 0.0)
	fmat.spread = 22.0
	fmat.initial_velocity_min = 180.0
	fmat.initial_velocity_max = 340.0
	fmat.gravity = Vector3(pull_dir.x * 260.0, pull_dir.y * 260.0, 0.0)
	fmat.scale_min = 3.0
	fmat.scale_max = 6.5
	fmat.color = Color(0.45, 0.96, 1.0, 0.95)
	filaments.process_material = fmat
	_fx_root.add_child(filaments)

	AudioManager.play_vortex_absorb()
	_room.shake_camera(18.0, 1.50)

	# Step 1 (0.0 -> 0.45s): Lift off floor, shadow vanishes, energy rim ignites!
	var lift_pos: Vector2 = clone.position.lerp(mon_center, 0.24) + Vector2(0.0, -34.0)
	var tw_lift: Tween = create_tween().set_parallel(true)
	tw_lift.tween_property(clone, "position", lift_pos, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_lift.tween_property(floor_shadow, "scale", Vector2(0.15, 0.15), 0.42)
	tw_lift.tween_property(floor_shadow, "modulate:a", 0.0, 0.42)
	tw_lift.tween_method(
		func(v: float) -> void: absorb_mat.set_shader_parameter("absorb_progress", v),
		0.0, 0.28, 0.44
	)
	await tw_lift.finished
	floor_shadow.queue_free()

	# Step 2 (0.45 -> 1.55s): Violent spiral pull + directional stretch straight into monitor center -> 0 px remaining!
	var tw_suck: Tween = create_tween().set_parallel(true)
	tw_suck.tween_property(clone, "position", mon_center, 1.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(clone, "scale", Vector2(0.02, 0.02), 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(clone, "rotation_degrees", 540.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_property(filaments, "position", mon_center, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_suck.tween_method(
		func(v: float) -> void: absorb_mat.set_shader_parameter("absorb_progress", v),
		0.28, 1.0, 1.05
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_suck.finished

	clone.visible = false
	clone.queue_free()
	filaments.emitting = false


func _build_banner_showcase_overlay() -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 48

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -180.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var bezel: PanelContainer = PanelContainer.new()
	bezel.name = "MonitorBezel"
	bezel.pivot_offset = Vector2(215.0, 280.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.10, 0.96)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(0.32, 0.90, 1.0, 0.96)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18.0
	style.content_margin_top = 18.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 18.0
	bezel.add_theme_stylebox_override("panel", style)
	center.add_child(bezel)

	var tex_rect: TextureRect = TextureRect.new()
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.texture = NEX_BANNER_TEX
	tex_rect.custom_minimum_size = Vector2(390.0, 520.0)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bezel.add_child(tex_rect)

	return layer


func _build_finale_overlay() -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "AbsorptionFinaleOverlay"
	layer.layer = 80

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.94)
	layer.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(980.0, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.12, 0.96)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.34, 0.90, 1.0, 0.95)
	style.set_corner_radius_all(12)
	style.content_margin_left = 54.0
	style.content_margin_top = 46.0
	style.content_margin_right = 54.0
	style.content_margin_bottom = 46.0
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	card.add_child(vbox)

	var logo: Label = Label.new()
	logo.text = "NEX"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 68)
	logo.add_theme_color_override("font_color", Color(0.56, 0.95, 1.0, 1.0))
	vbox.add_child(logo)

	var title: Label = Label.new()
	title.name = "Title"
	title.text = "Fin de esta parte — Continuará"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	vbox.add_child(title)

	var body: Label = Label.new()
	body.text = "Un rayo ha partido la antena del edificio y el portal del monitor ha absorbido por completo a %s dentro del mundo de NEX.\n\nPróximamente: el despertar en Isla A1 y el viaje alrededor del Núcleo Radiomanático." % GameState.player_name
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 24)
	body.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94, 1.0))
	vbox.add_child(body)

	var btns: HBoxContainer = HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	vbox.add_child(btns)

	var btn_title: Button = Button.new()
	btn_title.name = "BtnTitle"
	btn_title.text = "Volver al título"
	btn_title.custom_minimum_size = Vector2(320.0, 58.0)
	btn_title.add_theme_font_size_override("font_size", 22)
	btn_title.pressed.connect(func() -> void:
		AudioManager.play_ui_confirm()
		GameState.reset_state()
		SceneManager.change_scene("res://scenes/title/title_screen.tscn", "default", SceneManager.TransitionStyle.ARCANE)
	)
	btns.add_child(btn_title)

	var btn_restart: Button = Button.new()
	btn_restart.name = "BtnRestart"
	btn_restart.text = "Reiniciar"
	btn_restart.custom_minimum_size = Vector2(320.0, 58.0)
	btn_restart.add_theme_font_size_override("font_size", 22)
	btn_restart.pressed.connect(func() -> void:
		AudioManager.play_ui_confirm()
		GameState.reset_state()
		SceneManager.change_scene("res://scenes/character_creation/spectral_creation.tscn", "default", SceneManager.TransitionStyle.ARCANE)
	)
	btns.add_child(btn_restart)

	btn_title.call_deferred("grab_focus")
	return layer
