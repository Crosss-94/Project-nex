extends SceneTree

# Seamless 64x64 HD-2D Pixel-Art 3D World Texture Generator for Isla A1 (NEX).
# Run via: HOME=/tmp godot --headless --path . --script res://tools/generate_a1_textures.gd
#
# Unified Texel Density Contract (ISLA_A1_ARCHITECTURE.md):
#   TEXELS_PER_METER = 20.0
#   Tile Size        = 64 x 64 logical pixel-art texels (1 tile = 3.2 m x 3.2 m)
#   WORLD_UV_SCALE   = 20.0 / 64.0 = 0.3125
#
# Every generated texture is 100% seamlessly tileable (toroidal wrap in X and Y),
# uses ordered 4x4 Bayer dithering and curated hue-shifted 16/32-bit pixel-art ramps.

const SIZE: int = 64
const OUT_DIR: String = "res://assets/textures_a1"

const BAYER_4X4: Array[int] = [
	0,  8,  2, 10,
	12, 4, 14,  6,
	3, 11,  1,  9,
	15, 7, 13,  5,
]


func _init() -> void:
	print("[A1TexGen] Generating 13 seamless 64x64 pixel-art textures in %s..." % OUT_DIR)
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var grass_img: Image = _gen_grass(false)
	var dirt_img: Image = _gen_dirt_road()
	var sand_img: Image = _gen_sand_beach()
	var cliff_img: Image = _gen_cliff_rock()
	var high_mtn_img: Image = _gen_high_mountain_rock()
	var snow_img: Image = _gen_snow_peak()
	var river_peb_img: Image = _gen_riverbed_pebbles()
	var cobble_img: Image = _gen_cobblestone()

	var generated: Dictionary = {
		"grass.png": grass_img,
		"grass_meadow.png": grass_img,
		"grass_flower.png": _gen_grass(true),
		"dirt_road.png": dirt_img,
		"dirt_path.png": dirt_img,
		"cliff_rock.png": cliff_img,
		"high_mountain_rock.png": high_mtn_img,
		"sand_beach.png": sand_img,
		"coastal_sand.png": sand_img,
		"snow_peak.png": snow_img,
		"alpine_snow_peak.png": snow_img,
		"riverbed_pebbles.png": river_peb_img,
		"cobblestone.png": cobble_img,
		"city_cobblestone.png": cobble_img,
		"stone_wall.png": _gen_stone_wall(),
		"timber_wall.png": _gen_timber_wall(),
		"roof_terracotta.png": _gen_roof_shingles(true),
		"roof_slate.png": _gen_roof_shingles(false),
		"wood_plank.png": _gen_wood_plank(),
		"water_tile.png": _gen_water_tile(),
	}

	var count: int = 0
	for filename: String in generated.keys():
		var img: Image = generated[filename]
		var full_path: String = "%s/%s" % [OUT_DIR, filename]
		var err: Error = img.save_png(ProjectSettings.globalize_path(full_path))
		if err != OK:
			push_error("[A1TexGen] Failed to save %s (err=%d)" % [full_path, err])
			quit(1)
			return
		count += 1
		print("  -> Saved %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])

	print("[A1TexGen] Done! Generated %d seamless 64x64 pixel-art tiles." % count)
	quit(0)


# ==============================================================================
# TOROIDAL / PIXEL-ART PRIMITIVES & SEAMLESS NOISE
# ==============================================================================
func _new_img() -> Image:
	var img: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	return img


func _wrap(v: int) -> int:
	var m: int = v % SIZE
	return m + SIZE if m < 0 else m


func _px(img: Image, x: int, y: int, col: Color) -> void:
	img.set_pixel(_wrap(x), _wrap(y), col)


func _bayer(x: int, y: int) -> float:
	var bx: int = _wrap(x) & 3
	var by: int = _wrap(y) & 3
	return (float(BAYER_4X4[by * 4 + bx]) + 0.5) / 16.0


func _pick_dithered(palette: Array[Color], value_01: float, x: int, y: int, spread: float = 0.72) -> Color:
	var n: int = palette.size()
	if n <= 1:
		return palette[0]
	var scaled: float = clampf(value_01, 0.0, 1.0) * float(n - 1)
	var lo: int = clampi(int(floor(scaled)), 0, n - 1)
	var hi: int = mini(lo + 1, n - 1)
	var frac: float = scaled - float(lo)
	var threshold: float = 0.5 + (_bayer(x, y) - 0.5) * spread
	return palette[hi] if frac > threshold else palette[lo]


func _hash2i(ix: int, iy: int, seed_val: int) -> float:
	var h: int = (ix * 374761393 + iy * 668265263 + seed_val * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0x00ffffff) / 16777215.0


func _smoothstep_t(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


# Truly periodic 2D value noise over a [period x period] grid wrapping cleanly at SIZE
func _tile_noise(x: float, y: float, period_x: int, period_y: int, seed_val: int) -> float:
	var gx: float = x * float(period_x) / float(SIZE)
	var gy: float = y * float(period_y) / float(SIZE)
	var x0: int = int(floor(gx))
	var y0: int = int(floor(gy))
	var fx: float = _smoothstep_t(gx - float(x0))
	var fy: float = _smoothstep_t(gy - float(y0))

	var px0: int = ((x0 % period_x) + period_x) % period_x
	var py0: int = ((y0 % period_y) + period_y) % period_y
	var px1: int = (px0 + 1) % period_x
	var py1: int = (py0 + 1) % period_y

	var v00: float = _hash2i(px0, py0, seed_val)
	var v10: float = _hash2i(px1, py0, seed_val)
	var v01: float = _hash2i(px0, py1, seed_val)
	var v11: float = _hash2i(px1, py1, seed_val)

	var a: float = lerpf(v00, v10, fx)
	var b: float = lerpf(v01, v11, fx)
	return lerpf(a, b, fy)


func _tile_fbm(x: float, y: float, base_px: int, base_py: int, seed_val: int) -> float:
	var sum: float = 0.0
	var amp: float = 0.56
	var total_amp: float = 0.0
	var px_i: int = base_px
	var py_i: int = base_py
	for octave in range(3):
		sum += _tile_noise(x, y, px_i, py_i, seed_val + octave * 97) * amp
		total_amp += amp
		px_i *= 2
		py_i *= 2
		amp *= 0.48
	return sum / total_amp


# ==============================================================================
# 1 & 2. GRASS & WILDFLOWER GRASS (Ref #2 & #3 vibrant emerald-jade meadow)
# ==============================================================================
func _gen_grass(with_flowers: bool) -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#215238"), # deep cool shadow green
		Color("#2f6f41"), # lush moss green
		Color("#468f48"), # vibrant meadow midtone
		Color("#63af4d"), # sunlit grass green
		Color("#8acf58"), # golden-green warm tip
		Color("#b4e272"), # sunlit dew highlight
	]

	# Base Bayer-dithered organic undulating meadow patches
	for y in range(SIZE):
		for x in range(SIZE):
			var n_broad: float = _tile_fbm(float(x), float(y), 4, 4, 101)
			var n_fine: float = _tile_noise(float(x), float(y), 16, 16, 137)
			var val: float = clampf(n_broad * 0.72 + n_fine * 0.28, 0.0, 1.0)
			# Keep base mostly in mid tones (indices 1..3) so tufts pop cleanly
			var mapped: float = 0.14 + val * 0.58
			_px(img, x, y, _pick_dithered(ramp, mapped, x, y, 0.78))

	# Crisp hand-crafted pixel grass blade tufts (toroidally placed)
	var tuft_positions: Array[Vector2i] = [
		Vector2i(5, 7),   Vector2i(19, 4),  Vector2i(34, 9),  Vector2i(51, 6),
		Vector2i(11, 18), Vector2i(27, 21), Vector2i(44, 17), Vector2i(59, 22),
		Vector2i(3, 33),  Vector2i(17, 36), Vector2i(31, 31), Vector2i(48, 35),
		Vector2i(9, 49),  Vector2i(24, 52), Vector2i(39, 46), Vector2i(56, 50),
		Vector2i(14, 60), Vector2i(42, 61), Vector2i(61, 11), Vector2i(29, 14),
		Vector2i(6, 25),  Vector2i(36, 24), Vector2i(53, 29), Vector2i(21, 43),
		Vector2i(47, 42), Vector2i(1, 56),  Vector2i(33, 57), Vector2i(58, 60),
	]

	for i in range(tuft_positions.size()):
		var p: Vector2i = tuft_positions[i]
		var variant: int = i % 4
		var c_base: Color = ramp[0]
		var c_mid: Color = ramp[3] if (i % 2 == 0) else ramp[2]
		var c_tip: Color = ramp[5] if (i % 3 == 0) else ramp[4]

		if variant == 0:
			# 3-blade classic RPG tuft
			_px(img, p.x, p.y, c_base)
			_px(img, p.x + 1, p.y, c_base)
			_px(img, p.x - 1, p.y - 1, c_mid)
			_px(img, p.x, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 1, c_mid)
			_px(img, p.x + 2, p.y - 1, c_tip)
			_px(img, p.x - 1, p.y - 2, c_tip)
			_px(img, p.x + 1, p.y - 2, c_tip)
		elif variant == 1:
			# Compact V-blade sprig
			_px(img, p.x, p.y, c_base)
			_px(img, p.x - 1, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 1, c_mid)
			_px(img, p.x, p.y - 2, c_tip)
			_px(img, p.x + 2, p.y - 2, c_tip)
		elif variant == 2:
			# Broad sunlit clover / sprout
			_px(img, p.x, p.y, c_base)
			_px(img, p.x + 1, p.y, c_base)
			_px(img, p.x + 2, p.y, c_base)
			_px(img, p.x, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 1, c_tip)
			_px(img, p.x + 2, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 2, ramp[5])
		else:
			# Swaying double blade
			_px(img, p.x, p.y, c_base)
			_px(img, p.x, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 1, c_mid)
			_px(img, p.x + 1, p.y - 2, c_tip)
			_px(img, p.x + 2, p.y - 3, ramp[5])

	if with_flowers:
		# Crisp 3x3 & 4x4 sunlit wildflowers (daisies, buttercups, sky-blossoms, coral buds)
		var flowers: Array[Dictionary] = [
			{"pos": Vector2i(10, 12), "petal": Color("#fff8e6"), "shade": Color("#d8d9c8"), "core": Color("#f2b63d"), "big": true},
			{"pos": Vector2i(41, 14), "petal": Color("#ffe361"), "shade": Color("#d99c2b"), "core": Color("#a85819"), "big": true},
			{"pos": Vector2i(24, 28), "petal": Color("#fff8e6"), "shade": Color("#d8d9c8"), "core": Color("#f2b63d"), "big": false},
			{"pos": Vector2i(54, 33), "petal": Color("#9ce2ff"), "shade": Color("#5aa8d6"), "core": Color("#fff5b8"), "big": true},
			{"pos": Vector2i(15, 44), "petal": Color("#f5a6d0"), "shade": Color("#c96b9d"), "core": Color("#ffe77a"), "big": false},
			{"pos": Vector2i(35, 51), "petal": Color("#fff8e6"), "shade": Color("#d8d9c8"), "core": Color("#f2b63d"), "big": true},
			{"pos": Vector2i(58, 56), "petal": Color("#ffe361"), "shade": Color("#d99c2b"), "core": Color("#a85819"), "big": false},
			{"pos": Vector2i(7, 58),  "petal": Color("#9ce2ff"), "shade": Color("#5aa8d6"), "core": Color("#fff5b8"), "big": false},
			{"pos": Vector2i(48, 25), "petal": Color("#fff8e6"), "shade": Color("#d8d9c8"), "core": Color("#f2b63d"), "big": false},
			{"pos": Vector2i(28, 7),  "petal": Color("#f5a6d0"), "shade": Color("#c96b9d"), "core": Color("#ffe77a"), "big": false},
		]
		for f: Dictionary in flowers:
			var fp: Vector2i = f["pos"]
			var petal: Color = f["petal"]
			var shade: Color = f["shade"]
			var core: Color = f["core"]
			var is_big: bool = f["big"]
			# Dark leaf cushion beneath flower
			_px(img, fp.x - 1, fp.y + 1, ramp[0])
			_px(img, fp.x, fp.y + 1, ramp[0])
			_px(img, fp.x + 1, fp.y + 1, ramp[0])
			_px(img, fp.x, fp.y + 2, ramp[1])
			if is_big:
				_px(img, fp.x, fp.y - 1, petal)
				_px(img, fp.x - 1, fp.y, petal)
				_px(img, fp.x + 1, fp.y, petal)
				_px(img, fp.x, fp.y + 1, shade)
				_px(img, fp.x - 1, fp.y - 1, shade)
				_px(img, fp.x + 1, fp.y - 1, petal)
				_px(img, fp.x, fp.y, core)
			else:
				_px(img, fp.x, fp.y - 1, petal)
				_px(img, fp.x - 1, fp.y, shade)
				_px(img, fp.x + 1, fp.y, petal)
				_px(img, fp.x, fp.y, core)

	return img


# ==============================================================================
# 3. DIRT ROAD (Ref #1 & #3 warm packed ochre earth + pebbles)
# ==============================================================================
func _gen_dirt_road() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#593c2b"), # deep cool umber crevice
		Color("#7d563c"), # roasted sienna
		Color("#a47751"), # warm packed ochre
		Color("#c4976b"), # sunlit country dirt
		Color("#debe91"), # dry dusty highlight
		Color("#eed7b2"), # bright sunbaked grain
	]

	for y in range(SIZE):
		for x in range(SIZE):
			var n1: float = _tile_fbm(float(x), float(y), 4, 4, 211)
			var n2: float = _tile_noise(float(x), float(y), 16, 16, 239)
			var streak: float = sin((float(x) + float(y) * 0.5) * TAU / float(SIZE) * 2.0 + n1 * 3.0) * 0.08
			var val: float = clampf(n1 * 0.68 + n2 * 0.32 + streak, 0.0, 1.0)
			_px(img, x, y, _pick_dithered(ramp, 0.16 + val * 0.68, x, y, 0.80))

	# Hand-crafted scattered pebbles & small earthen dimples
	var pebbles: Array[Vector3i] = [
		Vector3i(8, 10, 2),  Vector3i(24, 6, 1),  Vector3i(45, 13, 2), Vector3i(57, 8, 1),
		Vector3i(14, 24, 1), Vector3i(33, 21, 2), Vector3i(51, 28, 1), Vector3i(4, 38, 2),
		Vector3i(21, 41, 1), Vector3i(38, 36, 2), Vector3i(59, 44, 2), Vector3i(11, 54, 1),
		Vector3i(29, 57, 2), Vector3i(48, 53, 1), Vector3i(61, 20, 1), Vector3i(18, 14, 1),
	]
	var peb_dark: Color = Color("#575049")
	var peb_mid: Color = Color("#8c8378")
	var peb_hi: Color = Color("#c9bfb0")

	for p: Vector3i in pebbles:
		if p.z == 2:
			_px(img, p.x, p.y + 1, ramp[0])
			_px(img, p.x + 1, p.y + 1, ramp[0])
			_px(img, p.x, p.y, peb_hi)
			_px(img, p.x + 1, p.y, peb_mid)
			_px(img, p.x - 1, p.y, peb_dark)
		else:
			_px(img, p.x, p.y + 1, ramp[0])
			_px(img, p.x, p.y, peb_hi)
			_px(img, p.x + 1, p.y, peb_mid)

	# Subtle darker dirt cracks/dimples for tactile richness
	var dimples: Array[Vector2i] = [
		Vector2i(19, 17), Vector2i(41, 27), Vector2i(7, 47),
		Vector2i(52, 41), Vector2i(31, 49), Vector2i(13, 32),
	]
	for d: Vector2i in dimples:
		_px(img, d.x, d.y, ramp[0])
		_px(img, d.x + 1, d.y, ramp[1])
		_px(img, d.x + 1, d.y - 1, ramp[4])

	return img


# ==============================================================================
# 4. CLIFF ROCK (Organic jagged stratified hillside/cliff rock — ZERO bricks!)
# ==============================================================================
func _gen_cliff_rock() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#252328"), # deep organic fissure shadow
		Color("#3d3b42"), # shaded rock face
		Color("#58555c"), # warm-grey mid granite
		Color("#747074"), # weathered mineral rock
		Color("#928d8c"), # sunlit jagged ridge
		Color("#b5afa7"), # crisp sunlit mineral crest
	]
	var warm_ochre: Color = Color("#7d6b58")
	var lichen_dark: Color = Color("#345238")
	var lichen_lit: Color = Color("#597d4b")

	# Multi-octave organic domain-warped ridge & strata noise (completely natural crags, NO blocks!)
	var hfield: PackedFloat32Array = PackedFloat32Array()
	hfield.resize(SIZE * SIZE)
	for y in range(SIZE):
		for x in range(SIZE):
			var wx: float = float(x) + (_tile_fbm(float(x), float(y), 4, 4, 311) - 0.5) * 14.0
			var wy: float = float(y) + (_tile_fbm(float(x), float(y), 4, 4, 337) - 0.5) * 10.0
			# Diagonal geological strata folds + sharp ridgelines
			var strata: float = absf(sin((wy * 2.0 + wx * 1.0) * TAU / float(SIZE) + _tile_fbm(wx, wy, 4, 4, 353) * 3.6))
			var crag: float = 1.0 - absf(_tile_fbm(wx, wy, 6, 6, 379) * 2.0 - 1.0)
			var grit: float = _tile_noise(float(x), float(y), 24, 24, 397)
			hfield[y * SIZE + x] = clampf(crag * 0.54 + strata * 0.30 + grit * 0.16, 0.0, 1.0)

	# Directional sunlight slope shading across organic rock crags
	for y in range(SIZE):
		for x in range(SIZE):
			var hc: float = hfield[y * SIZE + x]
			var hl: float = hfield[y * SIZE + _wrap(x - 1)]
			var hr: float = hfield[y * SIZE + _wrap(x + 1)]
			var hu: float = hfield[_wrap(y - 1) * SIZE + x]
			var hd: float = hfield[_wrap(y + 1) * SIZE + x]
			# Top-left directional relief highlights & bottom-right fissure shadows
			var dx: float = (hl - hr)
			var dy: float = (hu - hd)
			var shade: float = hc * 0.62 + 0.24 + (dx * 0.55 + dy * 0.85) * 1.45
			# Carve crisp dark geological cracks along deep troughs
			if hc < 0.22:
				shade *= 0.45
			var col: Color = _pick_dithered(ramp, clampf(shade, 0.0, 1.0), x, y, 0.78)
			# Subtle earthy ochre mineral veins
			var ochre_n: float = _tile_fbm(float(x), float(y), 4, 4, 409)
			if ochre_n > 0.60 and hc > 0.30:
				col = col.lerp(warm_ochre, (ochre_n - 0.60) * 0.85)
			# Rare organic cliff lichen specks on sunlit shelves
			var lich_n: float = _tile_noise(float(x), float(y), 8, 8, 421)
			if lich_n > 0.82 and dy < -0.04 and hc > 0.48:
				col = lichen_lit if ((x + y) & 1) == 0 else lichen_dark
			_px(img, x, y, col)

	return img


# ==============================================================================
# 4B. HIGH MOUNTAIN ROCK (Cold dark alpine granite / volcanic scree 1000-1500m)
# ==============================================================================
func _gen_high_mountain_rock() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#191e29"), # deep obsidian crevice
		Color("#2a3242"), # cold basalt shadow
		Color("#3f4b5e"), # dark alpine granite
		Color("#58667a"), # cool slate mid
		Color("#77879c"), # wind-scoured granite facet
		Color("#9fb0c4"), # frost-dusted ridge highlight
	]

	var hfield: PackedFloat32Array = PackedFloat32Array()
	hfield.resize(SIZE * SIZE)
	for y in range(SIZE):
		for x in range(SIZE):
			var wx: float = float(x) + (_tile_fbm(float(x), float(y), 4, 4, 443) - 0.5) * 12.0
			var wy: float = float(y) + (_tile_fbm(float(x), float(y), 4, 4, 461) - 0.5) * 12.0
			# Sharp alpine ridge fractures & scree facets
			var ridge1: float = 1.0 - absf(_tile_fbm(wx, wy, 5, 5, 479) * 2.0 - 1.0)
			var ridge2: float = 1.0 - absf(_tile_noise(wx, wy, 12, 12, 491) * 2.0 - 1.0)
			var scree: float = _tile_noise(float(x), float(y), 32, 32, 503)
			hfield[y * SIZE + x] = clampf(ridge1 * 0.55 + ridge2 * 0.28 + scree * 0.17, 0.0, 1.0)

	for y in range(SIZE):
		for x in range(SIZE):
			var hc: float = hfield[y * SIZE + x]
			var hl: float = hfield[y * SIZE + _wrap(x - 1)]
			var hr: float = hfield[y * SIZE + _wrap(x + 1)]
			var hu: float = hfield[_wrap(y - 1) * SIZE + x]
			var hd: float = hfield[_wrap(y + 1) * SIZE + x]
			var relief: float = (hl - hr) * 0.65 + (hu - hd) * 0.85
			var val: float = clampf(hc * 0.60 + 0.20 + relief * 1.65, 0.0, 1.0)
			if hc < 0.20:
				val *= 0.40
			_px(img, x, y, _pick_dithered(ramp, val, x, y, 0.76))

	return img


# ==============================================================================
# 4C. RIVERBED PEBBLES (Wet dark river stones & damp gravel under rivers/banks)
# ==============================================================================
func _gen_riverbed_pebbles() -> Image:
	var img: Image = _new_img()
	var silt_dark: Color = Color("#1d2b30")
	var silt_mid: Color = Color("#2a3e44")
	var wet_moss: Color = Color("#2b4f3e")

	for y in range(SIZE):
		for x in range(SIZE):
			var n: float = _tile_fbm(float(x), float(y), 8, 8, 563)
			_px(img, x, y, silt_dark if n < 0.52 else silt_mid)

	var stone_pals: Array[Array] = [
		[Color("#24333a"), Color("#3c5059"), Color("#5a717a"), Color("#869ea6")],
		[Color("#2c2f36"), Color("#474d57"), Color("#67707c"), Color("#949fab")],
		[Color("#332f2b"), Color("#524a42"), Color("#756b5e"), Color("#a19585")],
	]

	# Place 42 smooth rounded river stones wrapping toroidally across 64x64
	for si in range(42):
		var cx: int = int(floor(_hash2i(si, 1, 577) * float(SIZE)))
		var cy: int = int(floor(_hash2i(si, 2, 577) * float(SIZE)))
		var rx: float = 2.2 + _hash2i(si, 3, 577) * 3.0
		var ry: float = 1.8 + _hash2i(si, 4, 577) * 2.4
		var pal_raw: Array = stone_pals[si % stone_pals.size()]
		var pal: Array[Color] = []
		for c: Color in pal_raw:
			pal.append(c)

		var irx: int = int(ceil(rx)) + 1
		var iry: int = int(ceil(ry)) + 1
		for dy in range(-iry, iry + 1):
			for dx in range(-irx, irx + 1):
				var nx: float = float(dx) / rx
				var ny: float = float(dy) / ry
				var d2: float = nx * nx + ny * ny
				if d2 > 1.0:
					continue
				var col: Color
				if d2 > 0.78 and (dx > 0 or dy > 0):
					col = pal[0]
				elif dx <= 0 and dy <= 0 and d2 < 0.42:
					col = pal[3]
				elif dy <= 0:
					col = pal[2]
				else:
					col = pal[1]
				_px(img, cx + dx, cy + dy, col)
		if si % 5 == 0:
			_px(img, cx - irx + 1, cy, wet_moss)

	return img


# ==============================================================================
# 5. SAND BEACH (Ref #1 & #2 warm coastal sand with gentle wind ripples)
# ==============================================================================
func _gen_sand_beach() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#ab9063"), # wet dune shadow
		Color("#cbb381"), # warm golden sand
		Color("#e0d09f"), # sunlit coastal sand
		Color("#f0e5bc"), # bright cream sand
		Color("#faf4dd"), # specular shell-sand glint
	]

	for y in range(SIZE):
		for x in range(SIZE):
			var n: float = _tile_fbm(float(x), float(y), 4, 4, 419)
			# Gentle seamless diagonal sand ripples
			var phase: float = (float(y) * 3.0 + float(x) * 1.0) * TAU / float(SIZE) + n * 2.2
			var ripple: float = 0.5 + 0.5 * sin(phase)
			var grain: float = _tile_noise(float(x), float(y), 32, 32, 433)
			var val: float = clampf(ripple * 0.55 + n * 0.30 + grain * 0.15, 0.0, 1.0)
			_px(img, x, y, _pick_dithered(ramp, 0.12 + val * 0.78, x, y, 0.85))

	# Tiny seashells & smooth warm coastal stones
	var shells: Array[Vector2i] = [
		Vector2i(12, 16), Vector2i(46, 11), Vector2i(28, 39), Vector2i(54, 48), Vector2i(7, 55),
	]
	for i in range(shells.size()):
		var s: Vector2i = shells[i]
		var tint: Color = Color("#f7d6c8") if (i % 2 == 0) else Color("#fffaf0")
		_px(img, s.x, s.y + 1, ramp[0])
		_px(img, s.x + 1, s.y + 1, ramp[0])
		_px(img, s.x, s.y, tint)
		_px(img, s.x + 1, s.y, ramp[4])

	return img


# ==============================================================================
# 6. SNOW PEAK (Cordillera Norte & Oriental >1500m crisp alpine snow)
# ==============================================================================
func _gen_snow_peak() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#6888b4"), # deep alpine blue shadow
		Color("#8daed6"), # cool snow drift shadow
		Color("#b4cfe9"), # soft sky-lit snow
		Color("#d8eaf8"), # bright snow
		Color("#eff7fd"), # sunlit crisp snow
		Color("#ffffff"), # crystalline snow glint
	]

	for y in range(SIZE):
		for x in range(SIZE):
			var n: float = _tile_fbm(float(x), float(y), 4, 4, 521)
			var drift: float = 0.5 + 0.5 * sin((float(x) * 1.0 - float(y) * 1.0) * TAU / float(SIZE) + n * 3.8)
			var fine: float = _tile_noise(float(x), float(y), 16, 16, 547)
			var val: float = clampf(n * 0.58 + drift * 0.28 + fine * 0.14, 0.0, 1.0)
			_px(img, x, y, _pick_dithered(ramp, 0.20 + val * 0.78, x, y, 0.82))

	# Crisp crystalline sparkle pixels & rare wind-swept slate rock flecks
	var glints: Array[Vector2i] = [
		Vector2i(9, 11), Vector2i(26, 5), Vector2i(43, 18), Vector2i(58, 9),
		Vector2i(16, 33), Vector2i(37, 29), Vector2i(52, 41), Vector2i(6, 51),
		Vector2i(29, 57), Vector2i(48, 59),
	]
	for g: Vector2i in glints:
		_px(img, g.x, g.y, ramp[5])
		_px(img, g.x + 1, g.y, ramp[4])
		_px(img, g.x, g.y + 1, ramp[2])

	var rocks: Array[Vector2i] = [Vector2i(21, 23), Vector2i(49, 34), Vector2i(13, 47)]
	for r: Vector2i in rocks:
		_px(img, r.x, r.y, Color("#49586e"))
		_px(img, r.x + 1, r.y, Color("#6e7f96"))
		_px(img, r.x, r.y + 1, ramp[0])

	return img


# ==============================================================================
# 7. COBBLESTONE (Ciudad Central plazas & grand avenues)
# ==============================================================================
func _gen_cobblestone() -> Image:
	var img: Image = _new_img()
	var mortar_dark: Color = Color("#313642")
	var mortar_mid: Color = Color("#464d5c")
	var moss: Color = Color("#477a47")

	# Fill seamless mortar bed
	for y in range(SIZE):
		for x in range(SIZE):
			var m: float = _tile_noise(float(x), float(y), 16, 16, 601)
			_px(img, x, y, mortar_dark if m < 0.55 else mortar_mid)

	# 4 interlocked rows of rounded hand-laid cobblestones (exact 64x64 wrap)
	var rows: Array[Dictionary] = [
		{"y": 0,  "h": 16, "widths": [16, 14, 18, 16], "offset": 0},
		{"y": 16, "h": 16, "widths": [18, 16, 14, 16], "offset": 8},
		{"y": 32, "h": 16, "widths": [14, 18, 16, 16], "offset": 3},
		{"y": 48, "h": 16, "widths": [16, 16, 18, 14], "offset": 11},
	]

	# Slightly varied warm limestone & cool river-slate stone palettes
	var palettes: Array[Array] = [
		[Color("#565c69"), Color("#757c8a"), Color("#979da8"), Color("#b8bcc2"), Color("#d4d3cf")],
		[Color("#615c59"), Color("#827a73"), Color("#a39a90"), Color("#c4baad"), Color("#ded5c8")],
		[Color("#4e5968"), Color("#6b7788"), Color("#8b97a8"), Color("#aeb9c7"), Color("#cdd6e0")],
		[Color("#5c5a57"), Color("#7a7670"), Color("#99948c"), Color("#b8b2a8"), Color("#d4cec4")],
	]

	for ri in range(rows.size()):
		var row: Dictionary = rows[ri]
		var ry: int = row["y"]
		var rh: int = row["h"]
		var widths: Array = row["widths"]
		var cur_x: int = row["offset"]
		for si in range(widths.size()):
			var sw: int = widths[si]
			var pal_raw: Array = palettes[(ri * 3 + si * 5) % palettes.size()]
			var pal: Array[Color] = []
			for c: Color in pal_raw:
				pal.append(c)

			var seed_s: int = 640 + ri * 31 + si * 17
			for ly in range(1, rh - 1):
				for lx in range(1, sw - 1):
					# Round the 4 stone corners cleanly for authentic cobble silhouettes
					var at_corner: bool = (
						(lx == 1 or lx == sw - 2) and (ly == 1 or ly == rh - 2)
					)
					if at_corner:
						continue
					var wx: int = cur_x + lx
					var wy: int = ry + ly

					# Beveled sunlit top-left, shaded bottom-right
					var col: Color
					if ly == 1 or (lx == 1 and ly < rh - 3):
						col = pal[4] if (lx < sw - 3) else pal[3]
					elif ly == 2 and lx < sw - 3:
						col = pal[3]
					elif ly == rh - 2 or lx == sw - 2:
						col = pal[0]
					elif ly == rh - 3 or lx == sw - 3:
						col = pal[1]
					else:
						var n: float = _tile_noise(float(wx), float(wy), 32, 32, seed_s)
						col = _pick_dithered(pal, 0.35 + n * 0.40, wx, wy, 0.65)
					_px(img, wx, wy, col)

			# Occasional tiny moss speck in cobble joints
			if (ri + si) % 3 == 0:
				_px(img, cur_x, ry, moss)
				_px(img, cur_x + 1, ry, moss)

			cur_x += sw

	return img


# ==============================================================================
# 8. STONE WALL (Ciudad Central circular curtain wall & grand masonry)
# ==============================================================================
func _gen_stone_wall() -> Image:
	var img: Image = _new_img()
	var mortar: Color = Color("#2a2f3a")
	img.fill(mortar)

	var ramp: Array[Color] = [
		Color("#494f5c"), # deep stone shadow
		Color("#676e7b"), # weathered mid-dark
		Color("#868c96"), # limestone mid
		Color("#a8acb2"), # sunlit dressed stone
		Color("#cbc9c2"), # warm top bevel glint
	]
	var warm_tint: Color = Color("#b8ab98")
	var moss: Color = Color("#3e6e44")

	# 4 crisp ashlar courses (16px each) with varied block widths summing to 64
	var courses: Array[Dictionary] = [
		{"y": 0,  "h": 16, "widths": [22, 18, 24], "offset": 0},
		{"y": 16, "h": 16, "widths": [20, 24, 20], "offset": 11},
		{"y": 32, "h": 16, "widths": [24, 16, 24], "offset": 5},
		{"y": 48, "h": 16, "widths": [18, 26, 20], "offset": 14},
	]

	for ci in range(courses.size()):
		var course: Dictionary = courses[ci]
		var cy: int = course["y"]
		var ch: int = course["h"]
		var widths: Array = course["widths"]
		var cur_x: int = course["offset"]
		for bi in range(widths.size()):
			var bw: int = widths[bi]
			var tone_shift: float = (_hash2i(ci, bi, 709) - 0.5) * 0.20
			var is_warm: bool = ((ci + bi) % 3 == 1)

			for ly in range(1, ch):
				for lx in range(1, bw):
					var wx: int = cur_x + lx
					var wy: int = cy + ly
					var n: float = _tile_fbm(float(wx), float(wy), 8, 8, 727 + ci * 19 + bi)
					var val: float = clampf(0.52 + tone_shift + (n - 0.5) * 0.34, 0.12, 0.88)

					var col: Color
					if ly == 1:
						col = ramp[4] if (lx > 1 and lx < bw - 1) else ramp[3]
					elif ly == 2:
						col = ramp[3]
					elif ly == ch - 1:
						col = ramp[0]
					elif lx == 1:
						col = ramp[3]
					elif lx == bw - 1:
						col = ramp[0]
					else:
						col = _pick_dithered(ramp, val, wx, wy, 0.72)

					if is_warm and ly > 1 and ly < ch - 1:
						col = col.lerp(warm_tint, 0.16)
					_px(img, wx, wy, col)

			# Weathering hairline crack on select blocks
			if (ci == 1 and bi == 1) or (ci == 3 and bi == 0):
				var cx: int = cur_x + bw / 2
				_px(img, cx, cy + 2, mortar)
				_px(img, cx, cy + 3, mortar)
				_px(img, cx + 1, cy + 4, mortar)
				_px(img, cx + 1, cy + 5, ramp[0])
				_px(img, cx + 2, cy + 6, ramp[0])

			# Subtle mortar moss
			if (ci == 0 and bi == 2) or (ci == 2 and bi == 0):
				_px(img, cur_x + 2, cy, moss)
				_px(img, cur_x + 3, cy, moss)
				_px(img, cur_x + 3, cy + 1, moss)

			cur_x += bw

	return img


# ==============================================================================
# 9. TIMBER WALL (HD-2D Tudor plaster & dark-oak beams, Ref #1 / Octopath towns)
# ==============================================================================
func _gen_timber_wall() -> Image:
	var img: Image = _new_img()
	var plaster_ramp: Array[Color] = [
		Color("#b4a186"), # plaster shadow
		Color("#cfc0a4"), # warm stucco base
		Color("#e5d8bf"), # sunlit cream stucco
		Color("#f3ead6"), # bright plaster highlight
	]
	var wood_ramp: Array[Color] = [
		Color("#2a1b13"), # dark oak seam/outline
		Color("#472e20"), # deep oak
		Color("#66432e"), # mid walnut-oak
		Color("#835a3e"), # sunlit oak bevel
	]

	# Warm Bayer-dithered stucco plaster background
	for y in range(SIZE):
		for x in range(SIZE):
			var n: float = _tile_fbm(float(x), float(y), 6, 6, 811)
			var speck: float = _tile_noise(float(x), float(y), 32, 32, 829)
			var val: float = clampf(n * 0.72 + speck * 0.28, 0.0, 1.0)
			_px(img, x, y, _pick_dithered(plaster_ramp, 0.22 + val * 0.74, x, y, 0.78))

	# Evenly spaced horizontal beams (y=0..5 and y=32..37) so vertical tiling has uniform 26px bays!
	var h_beam_ys: Array[int] = [0, 32]
	var v_beam_xs: Array[int] = [0, 32]

	# Cast soft shadow directly below horizontal timber beams
	for hy: int in h_beam_ys:
		var shadow_y: int = hy + 6
		for x in range(SIZE):
			_px(img, x, shadow_y, plaster_ramp[0])
			if (x & 1) == 0:
				_px(img, x, shadow_y + 1, plaster_ramp[1])

	# Crisp Tudor diagonal braces inside all 4 bays (2x2 grid of 26x26 stucco panels)
	for by_idx in range(2):
		var bay_y0: int = by_idx * 32 + 6
		for bx_idx in range(2):
			var bay_x0: int = bx_idx * 32 + 6
			var flip_diag: bool = ((bx_idx + by_idx) % 2 == 1)
			for t in range(26):
				var tx: int = bay_x0 + (25 - t if flip_diag else t)
				var ty: int = bay_y0 + t
				for dx in range(-2, 3):
					var shade: Color = wood_ramp[0] if (dx == -2 or dx == 2) else (wood_ramp[3] if dx == -1 else wood_ramp[2])
					_px(img, tx + dx, ty, shade)

	# Vertical corner & center posts (at x=0..5 and x=32..37)
	for vx: int in v_beam_xs:
		for y in range(SIZE):
			for lx in range(6):
				var grain: float = _tile_noise(float(lx * 6), float(y), 8, 16, 853 + vx)
				var col: Color
				if lx == 0 or lx == 5:
					col = wood_ramp[0]
				elif lx == 1:
					col = wood_ramp[3]
				elif lx == 4:
					col = wood_ramp[1]
				else:
					col = wood_ramp[2] if grain > 0.42 else wood_ramp[1]
				_px(img, vx + lx, y, col)

	# Horizontal lintel & mid-rail beams (at y=0..5 and y=32..37)
	for hy: int in h_beam_ys:
		for ly in range(6):
			for x in range(SIZE):
				var grain: float = _tile_noise(float(x), float(ly * 6), 16, 8, 877 + hy)
				var col: Color
				if ly == 0 or ly == 5:
					col = wood_ramp[0]
				elif ly == 1:
					col = wood_ramp[3]
				elif ly == 4:
					col = wood_ramp[1]
				else:
					col = wood_ramp[2] if grain > 0.42 else wood_ramp[1]
				_px(img, x, hy + ly, col)

	# Crisp wooden dowels / pegs at beam intersections
	for hy: int in h_beam_ys:
		for vx: int in v_beam_xs:
			_px(img, vx + 2, hy + 2, wood_ramp[0])
			_px(img, vx + 3, hy + 2, wood_ramp[3])

	return img


# ==============================================================================
# 10 & 11. ROOF TERRACOTTA & ROOF SLATE (Overlapping scalloped pixel shingles)
# ==============================================================================
func _gen_roof_shingles(is_terracotta: bool) -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color]
	if is_terracotta:
		ramp = [
			Color("#4a1a15"), # deep under-tile shadow
			Color("#7a2c1e"), # shaded clay
			Color("#a84229"), # classic terracotta mid
			Color("#cd5c36"), # warm sunlit clay
			Color("#e57d4d"), # bright barrel crown
			Color("#f4a672"), # sunlit ridge glint
		]
	else:
		ramp = [
			Color("#192234"), # deep slate shadow
			Color("#2a3a54"), # dark blue-slate
			Color("#3f5675"), # noble slate mid
			Color("#577394"), # sunlit blue-slate
			Color("#7695b5"), # crisp shingle bevel
			Color("#9ec0db"), # bright slate highlight
		]

	img.fill(ramp[0])

	# 4 staggered rows of 8px-wide, 16px-tall overlapping shingles (8 x 4 = 32 tiles)
	const TILE_W: int = 8
	const TILE_H: int = 16
	const NUM_ROWS: int = 4
	const NUM_COLS: int = 8

	for row in range(NUM_ROWS):
		var base_y: int = row * TILE_H
		var x_offset: int = (TILE_W / 2) if (row % 2 == 1) else 0
		for col_i in range(NUM_COLS):
			var base_x: int = col_i * TILE_W + x_offset
			var tile_var: float = (_hash2i(col_i, row, 911 if is_terracotta else 947) - 0.5) * 0.24

			for ly in range(TILE_H):
				for lx in range(TILE_W):
					var wx: int = base_x + lx
					var wy: int = base_y + ly

					# Rounded barrel/scallop bottom lip
					var is_lip_cut: bool = (ly == TILE_H - 1 and (lx == 0 or lx == TILE_W - 1))
					if is_lip_cut:
						_px(img, wx, wy, ramp[0])
						continue

					# Curved horizontal barrel shading across tile width
					var u: float = (float(lx) + 0.5) / float(TILE_W)
					var arch: float = sin(u * PI) # 0 at sides, 1 at center crown
					var v_grad: float = float(ly) / float(TILE_H - 1)
					var shade: float = 0.22 + arch * 0.42 + v_grad * 0.24 + tile_var

					var c: Color
					if lx == 0:
						# Left mortar/overlap seam
						c = ramp[0]
					elif ly == 0:
						# Under-overlap cast shadow from upper shingle row
						c = ramp[0]
					elif ly == 1:
						c = ramp[1]
					elif ly == TILE_H - 1:
						# Crisp lower rim edge (brighter on terracotta lip, bevel on slate)
						c = ramp[1] if (lx == 1 or lx == TILE_W - 2) else ramp[2]
					elif ly == TILE_H - 2 and lx >= 2 and lx <= TILE_W - 3:
						# Sunlit shingle nose highlight!
						c = ramp[5] if (lx == 3 or lx == 4) else ramp[4]
					else:
						var grain: float = _tile_noise(float(wx), float(wy), 32, 32, 971)
						c = _pick_dithered(ramp, clampf(shade + (grain - 0.5) * 0.14, 0.10, 0.94), wx, wy, 0.68)

					_px(img, wx, wy, c)

	return img


# ==============================================================================
# 12. WOOD PLANK (Docks, bridges, interiors — Ref #1 & #2)
# ==============================================================================
func _gen_wood_plank() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#2b1b12"), # deep plank seam
		Color("#4d311f"), # dark weathered oak
		Color("#70492c"), # warm honey-brown wood
		Color("#92623c"), # mid plank timber
		Color("#b48052"), # sunlit wood grain
		Color("#d3a470"), # bright timber highlight
	]
	var nail_dark: Color = Color("#2c303a")
	var nail_glint: Color = Color("#8c95a6")

	# 8 horizontal planks (8px tall each) with staggered butt-joints
	var joint_xs: Array[int] = [14, 42, 6, 30, 54, 20, 48, 36]
	for pi in range(8):
		var py: int = pi * 8
		var jx: int = joint_xs[pi]
		var plank_bias: float = (_hash2i(pi, 3, 1013) - 0.5) * 0.22

		for ly in range(8):
			for x in range(SIZE):
				var wy: int = py + ly
				if ly == 0:
					_px(img, x, wy, ramp[0])
					continue
				if x == jx:
					_px(img, x, wy, ramp[0])
					continue

				# Horizontal stretched wood grain noise
				var g_long: float = _tile_noise(float(x), float(wy * 3), 4, 32, 1031 + pi * 11)
				var g_fine: float = _tile_noise(float(x), float(wy * 2), 16, 32, 1061 + pi * 7)
				var seg_shift: float = 0.06 if (x < jx) else -0.05
				var val: float = clampf(0.46 + plank_bias + seg_shift + (g_long - 0.5) * 0.42 + (g_fine - 0.5) * 0.18, 0.14, 0.92)

				var col: Color
				if ly == 1:
					# Sunlit top bevel of each plank
					col = ramp[5] if g_long > 0.45 else ramp[4]
				elif ly == 7:
					col = ramp[1]
				elif x == _wrap(jx + 1):
					col = ramp[4]
				elif x == _wrap(jx - 1):
					col = ramp[1]
				else:
					col = _pick_dithered(ramp, val, x, wy, 0.72)

				_px(img, x, wy, col)

		# Iron nail heads near each plank's butt-joint
		for offset: int in [-3, 3]:
			var nx: int = jx + offset
			_px(img, nx, py + 2, nail_dark)
			_px(img, nx + 1, py + 2, nail_glint)
			_px(img, nx, py + 5, nail_dark)
			_px(img, nx + 1, py + 5, nail_glint)

	return img


# ==============================================================================
# 13. WATER TILE (Ref #1 & #2 luminous turquoise-cerulean stylized pixel water)
# ==============================================================================
func _gen_water_tile() -> Image:
	var img: Image = _new_img()
	var ramp: Array[Color] = [
		Color("#165575"), # deep ocean cerulean
		Color("#1d7396"), # coastal azure
		Color("#2a95b4"), # vibrant turquoise mid
		Color("#46b8cc"), # sunlit shallows cyan
		Color("#7adce3"), # bright caustic ripple
		Color("#ccf8f6"), # crisp sunlit wave glint
	]

	for y in range(SIZE):
		for x in range(SIZE):
			var u: float = float(x) * TAU / float(SIZE)
			var v: float = float(y) * TAU / float(SIZE)
			# Horizontal coastal wavelets + shimmering caustic cells (Ref #1 & #2)
			var w1: float = sin(v * 3.0 + sin(u * 2.0) * 1.15)
			var w2: float = sin(v * 2.0 - u * 2.0 + 1.2)
			var w3: float = cos(u * 3.0 + sin(v * 2.0) * 0.9)
			var caustic: float = abs(w1 * 0.48 + w2 * 0.30 + w3 * 0.22)
			var crest: float = pow(1.0 - clampf(caustic, 0.0, 1.0), 2.1)
			var base_n: float = _tile_fbm(float(x), float(y), 4, 4, 1117)
			var val: float = clampf(0.20 + base_n * 0.40 + crest * 0.44, 0.0, 1.0)
			_px(img, x, y, _pick_dithered(ramp, val, x, y, 0.72))

	# Hand-crafted crisp horizontal pixel wave-crest glints (classic 16-bit JRPG water)
	var crests: Array[Vector3i] = [
		Vector3i(6, 9, 5),   Vector3i(36, 7, 6),  Vector3i(20, 19, 5), Vector3i(50, 22, 4),
		Vector3i(10, 34, 6), Vector3i(40, 31, 5), Vector3i(26, 46, 6), Vector3i(56, 49, 4),
		Vector3i(14, 58, 5), Vector3i(46, 60, 5),
	]
	for cr: Vector3i in crests:
		for i in range(cr.z):
			var dy: int = -1 if (i == cr.z / 2) else 0
			var c: Color = ramp[5] if (i == cr.z / 2 or i == cr.z / 2 - 1) else ramp[4]
			_px(img, cr.x + i, cr.y + dy, c)
			_px(img, cr.x + i, cr.y + dy + 1, ramp[1])

	return img
