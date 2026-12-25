shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Stylized HD-2D Pixel-Art Ocean & River Water Shader for Isla A1 (NEX) — Godot 4 Forward+.
// Fixes solid-white river quads:
//   - Proper Forward+ depth reconstruction (safe abs(view_pos.w) + clamping)
//   - Vertex COLOR fallback: COLOR.r = bank/channel depth hint [0..1], COLOR.g = is_river [0 or 1]
//   - Crisp thin animated pixel-art shoreline foam (< 0.48 m ocean, < 0.24 bank edge on rivers)
//   - Never saturates river centers to white!

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

uniform float world_uv_scale = 0.25; // Unified 16.0 texels/m / 64 px
uniform float texels_per_meter = 16.0;

uniform vec4 shallow_color : source_color = vec4(0.20, 0.72, 0.80, 0.86);
uniform vec4 mid_color : source_color = vec4(0.11, 0.48, 0.68, 0.93);
uniform vec4 deep_color : source_color = vec4(0.05, 0.24, 0.44, 0.98);
uniform vec4 river_color : source_color = vec4(0.14, 0.58, 0.74, 0.90);
uniform vec4 foam_color : source_color = vec4(0.90, 0.97, 1.0, 1.0);
uniform vec4 sparkle_color : source_color = vec4(0.98, 1.0, 0.90, 1.0);

uniform float shallow_depth = 2.4;
uniform float deep_depth = 14.0;
uniform float foam_width = 0.46;
uniform float foam_ripple_width = 1.65;
uniform float scroll_speed = 0.26;
uniform float wave_amplitude = 0.045;
uniform float wave_frequency = 0.35;
uniform float sparkle_density : hint_range(0.0, 1.0) = 0.36;
uniform float pixel_step_fps = 10.0;

varying vec3 v_world_pos;
varying vec4 v_water_meta;

float bayer4x4(vec2 texel_coord) {
	int x = int(mod(floor(texel_coord.x), 4.0));
	int y = int(mod(floor(texel_coord.y), 4.0));
	int idx = clamp(y * 4 + x, 0, 15);
	const float m[16] = float[16](
		0.0,  8.0,  2.0, 10.0,
		12.0, 4.0, 14.0,  6.0,
		3.0, 11.0,  1.0,  9.0,
		15.0, 7.0, 13.0,  5.0
	);
	return (m[idx] + 0.5) / 16.0;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float pixel_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_water_meta = COLOR;
	float is_river = step(0.5, COLOR.g);
	float amp = mix(wave_amplitude, wave_amplitude * 0.28, is_river);
	float bob = sin(wp.x * wave_frequency + TIME * 1.55) * 0.55
		+ cos(wp.z * wave_frequency * 1.12 - TIME * 1.20) * 0.45;
	VERTEX.y += bob * amp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Discrete world-space pixel grid (ZERO mixels)
	vec2 texel_xz = floor(v_world_pos.xz * texels_per_meter);
	vec2 snapped_xz = texel_xz / texels_per_meter;
	float bayer_val = bayer4x4(texel_xz);

	float t_step = floor(TIME * pixel_step_fps) / pixel_step_fps;
	float is_river = step(0.5, v_water_meta.g);
	float bank_depth_hint = clamp(v_water_meta.r, 0.0, 1.0);

	// Dual counter-scrolling nearest-neighbor water tile layers (faster current on rivers)
	float spd = scroll_speed * mix(1.0, 1.55, is_river);
	vec2 uv_a = snapped_xz * world_uv_scale + vec2(t_step * spd * 0.30, t_step * spd * 0.22);
	vec2 uv_b = snapped_xz * world_uv_scale * 0.78 + vec2(-t_step * spd * 0.19, t_step * spd * 0.34);
	vec3 tex_a = texture(water_tex, uv_a).rgb;
	vec3 tex_b = texture(water_tex, uv_b).rgb;
	float caustic_lum = max(dot(tex_a, vec3(0.299, 0.587, 0.114)), dot(tex_b, vec3(0.299, 0.587, 0.114)));
	vec3 tile_mix = mix(tex_a, tex_b, 0.38);

	// Forward+ Vulkan depth reconstruction with safe grazing-angle & w-guard fallback
	float raw_depth = texture(depth_texture, SCREEN_UV).x;
	float scene_depth_diff = 3.5;
	if (raw_depth > 0.00001 && raw_depth < 0.99999) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		if (abs(view_pos.w) > 0.0001) {
			view_pos.xyz /= view_pos.w;
			vec4 world_floor = INV_VIEW_MATRIX * vec4(view_pos.xyz, 1.0);
			float vert_diff = v_world_pos.y - world_floor.y;
			// Only trust positive physical floor depths; grazing sky rays fall back safely
			if (vert_diff > 0.0 && vert_diff < 250.0) {
				scene_depth_diff = vert_diff;
			}
		}
	}

	// Combine physical depth with vertex bank-depth fallback so rivers NEVER turn solid white
	float river_fallback_depth = mix(0.18, 2.8, bank_depth_hint);
	float water_depth = mix(scene_depth_diff, max(scene_depth_diff, river_fallback_depth), is_river);

	// Bayer-dithered depth color bands (shallow turquoise -> mid cerulean -> deep sapphire)
	float t_mid = clamp(water_depth / max(shallow_depth, 0.2), 0.0, 1.0);
	float t_deep = clamp((water_depth - shallow_depth) / max(deep_depth - shallow_depth, 0.5), 0.0, 1.0);
	vec4 ocean_band = (t_mid > bayer_val) ? mid_color : shallow_color;
	ocean_band = (t_deep > bayer_val) ? deep_color : ocean_band;

	vec4 river_band = (bank_depth_hint > bayer_val * 0.65) ? river_color : shallow_color;
	vec4 water_band = mix(ocean_band, river_band, is_river);

	vec3 base_rgb = mix(water_band.rgb, tile_mix * mix(vec3(1.06), vec3(0.74, 0.88, 1.04), t_deep), 0.48);
	float base_alpha = water_band.a;

	// Thin, pixel-noise-modulated shoreline foam ONLY right at the water edge (< 0.46 m)
	float n_foam = pixel_noise(snapped_xz * 0.45 + vec2(t_step * 0.35, -t_step * 0.28));
	float shore_wobble = (n_foam - 0.5) * 0.26 + (caustic_lum - 0.5) * 0.14;
	float adj_depth = water_depth + shore_wobble;

	// Ocean shoreline foam (narrow rim + subtle surf ripple)
	float ocean_rim = (1.0 - step(foam_width, adj_depth)) * step(bayer_val, 0.78);
	float surf_wave = sin(adj_depth * 4.2 - TIME * 2.4);
	float ocean_ripple = step(0.80, surf_wave)
		* step(foam_width * 1.15, adj_depth)
		* (1.0 - step(foam_ripple_width, adj_depth))
		* step(bayer_val, 0.55);
	float ocean_foam = clamp(ocean_rim + ocean_ripple, 0.0, 1.0);

	// River edge-only subtle foam streaks (strictly confined to outer bank_depth_hint < 0.24!)
	float river_bank_foam = (1.0 - smoothstep(0.06, 0.24, bank_depth_hint + (n_foam - 0.5) * 0.12))
		* step(bayer_val, 0.58) * 0.72;
	float river_current_streak = step(0.84, caustic_lum) * step(0.62, n_foam) * step(bayer_val, 0.42) * 0.35;
	float river_foam = clamp(river_bank_foam + river_current_streak, 0.0, 0.80);

	float foam_mask = mix(ocean_foam, river_foam, is_river);

	// Sunlit 1-texel dancing sparkles on crests
	vec2 spark_cell = floor(texel_xz * 0.5);
	float spark_seed = hash21(spark_cell);
	float spark_phase = sin(t_step * 4.2 + spark_seed * 42.0);
	float sparkle = step(1.0 - sparkle_density * 0.075, spark_seed)
		* step(0.88, spark_phase)
		* step(0.58, caustic_lum)
		* (1.0 - foam_mask);

	vec3 final_rgb = mix(base_rgb, foam_color.rgb, foam_mask);
	final_rgb = mix(final_rgb, sparkle_color.rgb, sparkle);

	// Soft bank feathering on rivers so edges blend smoothly into wet riverbed pebbles
	float edge_alpha = mix(1.0, smoothstep(0.0, 0.16, bank_depth_hint), is_river);

	ALBEDO = final_rgb;
	ALPHA = clamp(mix(base_alpha, 0.96, foam_mask) * edge_alpha, 0.0, 1.0);
	METALLIC = 0.04;
	ROUGHNESS = mix(0.22, 0.80, foam_mask);
	SPECULAR = mix(0.60, 0.12, foam_mask);
	EMISSION = sparkle_color.rgb * sparkle * 0.55;
}
