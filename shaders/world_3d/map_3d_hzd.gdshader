shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Simplified Crisp Pixel-Art 3D Topographic Map Shader for Isla A1 ([M]).
// Combines Horizon Zero Dawn obsidian Fog of War with razor-sharp pixel-art cartography:
//   - Nearest-neighbor quantized 250x300 island pixel grid (ZERO blur, ZERO HDR white blowout)
//   - Exact world-space v_world_normal hillshade & slope (fixes view-space NORMAL.y bug)
//   - Exact a1_biome_splatmap.png channel decode: R=rock, G=grass, B=sand/coast, A=road
//   - Exact HEIGHT_BAND_BYTES real altitude decode: ocean < 0m, plains, rock > 520m, snow > 1360m only
//   - Ciudad Central circular cobblestone plaza, concentric rings, 4 avenues & 4 golden cardinal gates (N/S/E/O)

uniform sampler2D heightmap_tex : filter_nearest, repeat_disable;
uniform sampler2D splatmap_tex : filter_nearest, repeat_disable;
uniform sampler2D rivers_tex : filter_nearest, repeat_disable;
uniform sampler2D fog_mask_tex : filter_linear, repeat_disable;

uniform float u_time = 0.0;
uniform vec2 u_city_uv = vec2(0.5, 0.5);
uniform vec2 u_city_radius_uv = vec2(0.10, 0.083333);
uniform vec2 u_crosshair_uv = vec2(0.5, 0.5);
uniform float u_crosshair_active = 1.0;

varying vec3 v_world_normal;
varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

// Exact piecewise altitude decoder matching IslaA1Terrain.HEIGHT_BAND_BYTES (returns real meters)
float decode_alt_m(float h_norm) {
	float b = clamp(h_norm * 255.0, 0.0, 255.0);
	if (b <= 28.0) {
		return mix(-120.0, -2.0, b / 28.0);
	} else if (b <= 32.0) {
		return mix(-2.0, 0.0, (b - 28.0) / 4.0);
	} else if (b <= 72.0) {
		return mix(0.0, 100.0, (b - 32.0) / 40.0);
	} else if (b <= 108.0) {
		return mix(100.0, 250.0, (b - 72.0) / 36.0);
	} else if (b <= 146.0) {
		return mix(250.0, 500.0, (b - 108.0) / 38.0);
	} else if (b <= 192.0) {
		return mix(500.0, 1000.0, (b - 146.0) / 46.0);
	} else if (b <= 232.0) {
		return mix(1000.0, 1500.0, (b - 192.0) / 40.0);
	}
	return mix(1500.0, 1650.0, (b - 232.0) / 23.0);
}

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	// Quantized pixel-art cartographic grid (matches 250x300 data rasters cleanly, crisp Nearest look!)
	vec2 pix_grid = vec2(250.0, 300.0);
	vec2 pix_cell = floor(uv * pix_grid);
	vec2 q_uv = (pix_cell + 0.5) / pix_grid;

	float h_raw = texture(heightmap_tex, q_uv).r;
	float alt_m = decode_alt_m(h_raw);
	vec4 splat = texture(splatmap_tex, q_uv);
	float river = texture(rivers_tex, q_uv).r;
	float fog_raw = texture(fog_mask_tex, uv).r;

	// World-space surface normal & slope (NEVER view-space NORMAL!)
	vec3 wn = normalize(v_world_normal);
	float world_slope = clamp(1.0 - clamp(wn.y, 0.0, 1.0), 0.0, 1.0);

	// 4-band pixel-art directional hillshade (sun from NW grazing the 3D mountain ridges)
	vec3 sun_dir = normalize(vec3(-0.55, 0.72, -0.42));
	float ndotl = clamp(dot(wn, sun_dir), 0.0, 1.0);
	float shade_step = floor(ndotl * 4.5 + 0.25) / 4.5;
	float hillshade = mix(0.62, 1.08, shade_step);

	// Organic Horizon Zero Dawn cloud/fog frontier warp
	float cloud_n = fbm(uv * 20.0 + vec2(u_time * 0.006, -u_time * 0.004));
	float fine_n = fbm(uv * 56.0 + vec2(4.2, 9.7));
	float fog_warped = fog_raw + (cloud_n - 0.5) * 0.22 + (fine_n - 0.5) * 0.06;
	float revealed = smoothstep(0.20, 0.52, fog_warped);

	// 1. UNEXPLORED: Deep obsidian relief silhouette (#030508) with subtle sculptural rim & tactical grid
	vec2 grid_f = abs(fract(uv * vec2(12.5, 15.0) - 0.5) - 0.5) / max(fwidth(uv * vec2(12.5, 15.0)), vec2(0.0005));
	float grid_line = 1.0 - min(min(grid_f.x, grid_f.y), 1.0);
	float unexp_ridge = smoothstep(0.10, 0.55, world_slope) * mix(0.35, 1.0, ndotl);
	vec3 obsidian = vec3(0.012, 0.020, 0.032)
		+ vec3(0.042, 0.062, 0.095) * unexp_ridge
		+ vec3(0.018, 0.034, 0.052) * grid_line * 0.45;

	// Subtle cool mist along the fog frontier edge
	float frontier_band = smoothstep(0.04, 0.34, revealed) * (1.0 - smoothstep(0.56, 0.94, revealed));
	vec3 frontier_mist = vec3(0.055, 0.095, 0.145) + vec3(0.035, 0.075, 0.115) * cloud_n;

	// 2. EXPLORED: Simplified crisp pixel-art cartographic terrain palette (exact splat R=rock, G=grass, B=sand, A=road)
	float w_rock = splat.r;
	float w_grass = splat.g;
	float w_sand = splat.b;
	float w_road = splat.a;

	float cell_hash = hash21(pix_cell);
	float forest_cluster = vnoise(pix_cell * 0.14 + vec2(11.3, 5.7));
	bool is_forest = (forest_cluster > 0.54) && (alt_m > 18.0) && (alt_m < 430.0) && (w_grass > 0.45) && (w_road < 0.25);

	// Vibrant, clean, low-glare pixel-art map colors
	vec3 col_ocean_deep = vec3(0.055, 0.175, 0.310);
	vec3 col_ocean_shallow = vec3(0.110, 0.375, 0.495);
	vec3 col_foam = vec3(0.380, 0.695, 0.780);
	vec3 col_sand = mix(vec3(0.680, 0.605, 0.405), vec3(0.765, 0.690, 0.470), step(0.5, cell_hash));
	vec3 col_plain = mix(vec3(0.220, 0.460, 0.235), vec3(0.275, 0.525, 0.270), step(0.45, cell_hash));
	vec3 col_forest = mix(vec3(0.125, 0.310, 0.165), vec3(0.165, 0.370, 0.195), step(0.5, cell_hash));
	vec3 col_road = vec3(0.640, 0.525, 0.340);
	vec3 col_rock_low = mix(vec3(0.365, 0.335, 0.310), vec3(0.430, 0.395, 0.365), step(0.5, cell_hash));
	vec3 col_rock_high = mix(vec3(0.465, 0.455, 0.475), vec3(0.545, 0.535, 0.560), step(0.5, cell_hash));
	vec3 col_snow = vec3(0.760, 0.825, 0.885); // Restrained cool-white cap ONLY on real alpine peaks!
	vec3 col_river = vec3(0.155, 0.555, 0.725);

	vec3 terrain_col = col_plain;
	if (alt_m <= 0.0) {
		// Ocean depth bands + crisp pixel coastline foam
		float depth_t = smoothstep(-95.0, -3.0, alt_m);
		float band_t = floor(depth_t * 3.0 + 0.5) / 3.0;
		terrain_col = mix(col_ocean_deep, col_ocean_shallow, band_t);
		if (alt_m > -9.0) {
			terrain_col = mix(terrain_col, col_foam, 0.62);
		}
		// Subtle animated pixel wave glints
		float wave_spark = step(0.955, hash21(pix_cell + floor(u_time * 1.4)));
		terrain_col += vec3(0.08, 0.14, 0.18) * wave_spark;
	} else {
		// Base land biome priority (grass/forest -> sand -> rock -> roads -> rivers -> snow caps)
		terrain_col = is_forest ? col_forest : col_plain;
		if (w_sand > 0.34 && alt_m < 48.0) {
			terrain_col = col_sand;
		}
		if (w_rock > 0.32 || alt_m > 440.0 || world_slope > 0.24) {
			float high_t = smoothstep(520.0, 1080.0, alt_m);
			terrain_col = mix(col_rock_low, col_rock_high, high_t);
		}
		// Snow strictly limited to real high peaks above 1340 m (Cordillera Norte / Oriental summits)
		if (alt_m > 1340.0 && world_slope < 0.46) {
			terrain_col = col_snow;
		}
		// Crisp cartographic dirt roads & main avenues
		if (w_road > 0.34 && alt_m > 2.0) {
			terrain_col = col_road;
		}
		// Crisp turquoise inland rivers
		if (river > 0.28 && alt_m > 0.5) {
			terrain_col = col_river;
		}
		// Apply stepped pixel-art 3D hillshade to land relief
		terrain_col *= hillshade;

		// Subtle topographic contour lines every 220 m of elevation (clean dark ink)
		float contour_f = abs(fract(alt_m / 220.0 + 0.5) - 0.5);
		float contour_line = (1.0 - smoothstep(0.015, 0.045, contour_f)) * step(60.0, alt_m);
		terrain_col = mix(terrain_col, terrain_col * 0.72, contour_line * 0.38);
	}

	// 3. CIUDAD CENTRAL: Pixel-art circular walled city, concentric rings, 4 cardinal avenues & 4 OPEN GATES (N/S/E/O)
	vec2 city_rel = (q_uv - u_city_uv) / u_city_radius_uv;
	float city_r = length(city_rel);
	if (city_r <= 1.12) {
		float in_disc = step(city_r, 0.94);
		float on_wall = step(0.92, city_r) * step(city_r, 1.06);
		float on_avenue = step(min(abs(city_rel.x), abs(city_rel.y)), 0.085);
		float on_ring1 = step(abs(city_r - 0.48), 0.045);
		float on_plaza = step(city_r, 0.22);

		if (in_disc > 0.5) {
			// Warm cobblestone wards + pixel rooftop speckles
			vec3 city_cobble = mix(vec3(0.45, 0.42, 0.38), vec3(0.56, 0.44, 0.34), step(0.62, cell_hash));
			terrain_col = city_cobble * mix(0.88, 1.04, shade_step);
			if (on_ring1 > 0.5 || on_avenue > 0.5) {
				terrain_col = vec3(0.68, 0.62, 0.50);
			}
			if (on_plaza > 0.5) {
				terrain_col = vec3(0.32, 0.50, 0.58);
			}
		}
		if (on_wall > 0.5) {
			// Golden stone curtain wall with 4 distinct open cardinal gate arches (N, S, E, O)!
			if (on_avenue > 0.5) {
				terrain_col = vec3(0.95, 0.80, 0.38); // Bright golden gate threshold opening
			} else {
				terrain_col = vec3(0.76, 0.64, 0.38); // Stone/gold curtain wall ring
			}
		}
		// Focused cyan Core Radiomanático gem at exact center (never blows out surrounding city!)
		float core_dot = 1.0 - smoothstep(0.04, 0.14, city_r);
		float core_pulse = 0.85 + 0.15 * sin(u_time * 3.0);
		terrain_col = mix(terrain_col, vec3(0.28, 0.92, 1.0) * core_pulse, core_dot);
	}

	// Subtle ground reticle scan ring at crosshair focus
	vec3 scan_add = vec3(0.0);
	if (u_crosshair_active > 0.5) {
		float ch_d = length((uv - u_crosshair_uv) * vec2(1.0, 1.2));
		float ch_ring = smoothstep(0.011, 0.013, ch_d) * (1.0 - smoothstep(0.013, 0.016, ch_d));
		scan_add = vec3(0.28, 0.84, 0.98) * ch_ring * 0.55;
	}

	// Blend explored pixel-art relief cleanly with obsidian Horizon Fog of War
	vec3 final_col = mix(obsidian, terrain_col, revealed);
	final_col = mix(final_col, frontier_mist, frontier_band * 0.52);
	final_col += scan_add;

	// Clamp cleanly below 1.0 so the map NEVER blows out to white!
	ALBEDO = clamp(final_col, vec3(0.0), vec3(0.96));
}
