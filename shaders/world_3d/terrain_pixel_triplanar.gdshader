shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// HD-2D World-Space Nearest-Neighbor Triplanar Terrain Shader for Isla A1 (NEX).
// EthrA-inspired altitude + slope + macro-noise + riverbed pixel-art shading (ZERO bricks on mountains!):
//   TEXELS_PER_METER = 16.0  ->  WORLD_UV_SCALE = 16.0 / 64.0 = 0.25 (exact binary texel density!)
//
// Vertex Attributes:
//   COLOR.r = Sand / Beach weight
//   COLOR.g = Grass / Meadow weight (auto-dithers grass_meadow & wildflowers)
//   COLOR.b = Dirt Road / Path weight
//   COLOR.a = Snow / Alpine Peak weight
//   UV2.x   = Carved Riverbed / Wet Bank weight [0..1] -> blends riverbed_pebbles.png

uniform float world_uv_scale = 0.25;
uniform float cliff_uv_scale = 0.25;
uniform float texels_per_meter = 16.0;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_flower_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D road_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D high_mountain_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D riverbed_tex : source_color, filter_nearest, repeat_enable;

uniform bool use_vertex_splat = true;
uniform float cliff_slope_threshold : hint_range(0.2, 0.95) = 0.74;
uniform float cliff_slope_softness : hint_range(0.01, 0.35) = 0.14;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.85;
uniform float flower_patch_density : hint_range(0.0, 1.0) = 0.34;

// World-Y altitude bands calibrated for real 6.25x7.5 km Isla A1 (VISUAL_HEIGHT_SCALE = 0.38 + gentle >600m compression):
//   755 m real -> 281 m world Y | 1320 m real -> 474 m world Y
uniform float sand_max_height = 5.5;
uniform float high_rock_min_height = 280.0;
uniform float snow_min_height = 475.0;
uniform float height_blend_range = 36.0;

// Multi-scale macro variation so 6.25x7.5 km plains never feel like repetitive tiles (EthrA style!)
uniform float macro_variation : hint_range(0.0, 0.35) = 0.14;
uniform vec3 warm_sun_tint : source_color = vec3(1.07, 1.03, 0.91);
uniform vec3 cool_shade_tint : source_color = vec3(0.86, 0.94, 1.02);
uniform vec3 dry_meadow_tint : source_color = vec3(1.06, 0.94, 0.76);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_splat;
varying float v_river_w;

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
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 dither_blend(vec3 a, vec3 b, float weight, float bayer_val) {
	float hard_mask = step(bayer_val, weight);
	float soft_mask = clamp(weight, 0.0, 1.0);
	return mix(a, b, mix(soft_mask, hard_mask, dither_strength));
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_splat = COLOR;
	v_river_w = UV2.x;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 abs_n = abs(wn);

	// Exact unified world-space pixel grid (ZERO mixels)
	vec2 uv_top = v_world_pos.xz * world_uv_scale;
	vec2 texel_xz = v_world_pos.xz * texels_per_meter;
	float bayer_top = bayer4x4(texel_xz);

	vec3 col_grass = texture(grass_tex, uv_top).rgb;
	vec3 col_flower = texture(grass_flower_tex, uv_top).rgb;
	vec3 col_sand = texture(sand_tex, uv_top).rgb;
	vec3 col_road = texture(road_tex, uv_top).rgb;
	vec3 col_snow = texture(snow_tex, uv_top).rgb;
	vec3 col_high_rock_top = texture(high_mountain_tex, uv_top).rgb;
	vec3 col_riverbed = texture(riverbed_tex, uv_top).rgb;

	// Natural meadow variation: lush green + golden-olive dry hillside patches + wildflowers
	float flower_n = value_noise(v_world_pos.xz * 0.032 + vec2(7.3, 13.1));
	float flower_weight = smoothstep(1.0 - flower_patch_density, 1.0 - flower_patch_density * 0.25, flower_n);
	vec3 meadow_col = dither_blend(col_grass, col_flower, flower_weight, bayer_top);

	float dry_n = value_noise(v_world_pos.xz * 0.0085 + vec2(41.2, 19.7));
	float dry_w = smoothstep(0.54, 0.84, dry_n) * 0.42;
	meadow_col = mix(meadow_col, meadow_col * dry_meadow_tint, dry_w);

	// Determine biome weights (vertex splat OR altitude fallback)
	float splat_sum = v_splat.r + v_splat.g + v_splat.b + v_splat.a;
	bool unpainted_white = (splat_sum > 3.92) || (splat_sum < 0.001) || !use_vertex_splat;

	float w_sand = 0.0;
	float w_grass = 1.0;
	float w_road = 0.0;
	float w_snow = 0.0;

	if (unpainted_white) {
		w_sand = 1.0 - smoothstep(sand_max_height - 2.0, sand_max_height + 2.0, v_world_pos.y);
		w_snow = smoothstep(snow_min_height - height_blend_range, snow_min_height + height_blend_range, v_world_pos.y);
		w_grass = max(0.0, 1.0 - w_sand - w_snow);
	} else {
		float inv_sum = 1.0 / max(splat_sum, 0.0001);
		w_sand = v_splat.r * inv_sum;
		w_grass = v_splat.g * inv_sum;
		w_road = v_splat.b * inv_sum;
		w_snow = v_splat.a * inv_sum;
	}

	// Altitude-driven high-mountain bare granite belt (between 340 m and snowline)
	float alt_jitter = (value_noise(v_world_pos.xz * 0.012) - 0.5) * 48.0;
	float high_rock_w = smoothstep(high_rock_min_height - height_blend_range, high_rock_min_height + height_blend_range, v_world_pos.y + alt_jitter);
	float snow_alt_w = smoothstep(snow_min_height - height_blend_range, snow_min_height + height_blend_range, v_world_pos.y + alt_jitter * 0.7);
	float total_snow_w = max(w_snow, snow_alt_w);

	vec3 ground_col = meadow_col;
	ground_col = dither_blend(ground_col, col_high_rock_top, high_rock_w * (1.0 - w_road), bayer_top);

	float sand_ratio = w_sand / max(w_grass + w_sand, 0.0001);
	ground_col = dither_blend(ground_col, col_sand, sand_ratio * (1.0 - high_rock_w), bayer_top);

	float non_road = w_grass + w_sand;
	float road_ratio = w_road / max(non_road + w_road, 0.0001);
	ground_col = dither_blend(ground_col, col_road, road_ratio, bayer_top);

	ground_col = dither_blend(ground_col, col_snow, total_snow_w, bayer_top);

	// Blend wet dark riverbed pebbles inside carved river channels & damp banks
	float river_w = clamp(v_river_w, 0.0, 1.0);
	ground_col = dither_blend(ground_col, col_riverbed, river_w, bayer_top);

	// Crisp world-triplanar organic cliff & high-mountain rock on steep faces (ZERO bricks, ZERO stretching!)
	vec2 uv_cliff_x = vec2(v_world_pos.z, -v_world_pos.y) * cliff_uv_scale;
	vec2 uv_cliff_z = vec2(v_world_pos.x, -v_world_pos.y) * cliff_uv_scale;
	vec2 cliff_texel = (abs_n.x >= abs_n.z)
		? vec2(v_world_pos.z, -v_world_pos.y) * texels_per_meter
		: vec2(v_world_pos.x, -v_world_pos.y) * texels_per_meter;
	float bayer_side = bayer4x4(cliff_texel);

	float side_axis_w = smoothstep(-0.18, 0.18, abs_n.x - abs_n.z);
	vec3 col_cliff_low = dither_blend(
		texture(cliff_tex, uv_cliff_z).rgb,
		texture(cliff_tex, uv_cliff_x).rgb,
		side_axis_w,
		bayer_side
	);
	vec3 col_cliff_high = dither_blend(
		texture(high_mountain_tex, uv_cliff_z).rgb,
		texture(high_mountain_tex, uv_cliff_x).rgb,
		side_axis_w,
		bayer_side
	);
	vec3 col_cliff = dither_blend(col_cliff_low, col_cliff_high, high_rock_w, bayer_side);

	// Crisp frost dusting on sheer alpine peaks above snowline
	float alpine_frost = smoothstep(snow_min_height - 30.0, snow_min_height + 55.0, v_world_pos.y) * 0.36;
	col_cliff = mix(col_cliff, col_snow, alpine_frost);

	float slope_up = clamp(wn.y, 0.0, 1.0);
	float cliff_weight = 1.0 - smoothstep(
		cliff_slope_threshold - cliff_slope_softness,
		cliff_slope_threshold + cliff_slope_softness,
		slope_up
	);
	// Never paint sheer cliffs over wet riverbed center
	cliff_weight *= (1.0 - river_w * 0.7);

	float lip_shadow = smoothstep(0.35, 0.72, cliff_weight) * (1.0 - smoothstep(0.72, 0.98, cliff_weight));
	col_cliff *= (1.0 - lip_shadow * 0.15);

	vec3 final_col = dither_blend(ground_col, col_cliff, cliff_weight, mix(bayer_top, bayer_side, cliff_weight));

	// Two-octave macro light/color modulation breaking up tiling across the full 6.25x7.5 km island
	float macro_a = value_noise(v_world_pos.xz * 0.0032);
	float macro_b = value_noise(v_world_pos.xz * 0.015 + vec2(17.4, 31.8));
	float macro_n = macro_a * 0.65 + macro_b * 0.35;
	vec3 macro_tint = mix(cool_shade_tint, warm_sun_tint, macro_n);
	final_col *= mix(vec3(1.0), macro_tint, macro_variation);

	float snow_surface = total_snow_w * (1.0 - cliff_weight);
	float wet_surface = river_w * (1.0 - cliff_weight);
	ALBEDO = final_col;
	METALLIC = 0.0;
	ROUGHNESS = mix(mix(0.92, 0.68, snow_surface), 0.38, wet_surface);
	SPECULAR = mix(mix(0.08, 0.34, snow_surface), 0.42, wet_surface);
}
