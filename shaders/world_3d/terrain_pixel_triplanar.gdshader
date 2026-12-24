shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// HD-2D World-Space Nearest-Neighbor Triplanar Terrain Shader for Isla A1 (NEX).
// Strict Unified Texel Density Contract (ISLA_A1_ARCHITECTURE.md):
//   TEXELS_PER_METER = 20.0
//   Texture Size     = 64 x 64 px
//   WORLD_UV_SCALE   = 20.0 / 64.0 = 0.3125  (1 tile = 3.2 m x 3.2 m)
//
// Vertex Color Biome Splat Convention (when mesh carries painted vertex colors):
//   COLOR.r = Sand / Beach weight
//   COLOR.g = Grass / Meadow weight (auto-dithers grass_tex & grass_flower_tex)
//   COLOR.b = Dirt Road / Path weight
//   COLOR.a = Snow / Alpine Peak weight
// If a mesh has default white vertex colors (r+g+b+a > 3.92) or use_vertex_splat=false,
// biomes automatically derive from world altitude (v_world_pos.y) + slope normal!

uniform float world_uv_scale = 0.3125;
uniform float cliff_uv_scale = 0.3125;
uniform float texels_per_meter = 20.0;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_flower_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D road_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_nearest, repeat_enable;

uniform bool use_vertex_splat = true;
uniform float cliff_slope_threshold : hint_range(0.2, 0.95) = 0.72;
uniform float cliff_slope_softness : hint_range(0.01, 0.35) = 0.14;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.85;
uniform float flower_patch_density : hint_range(0.0, 1.0) = 0.36;

// Fallback altitude thresholds (Godot meters) when vertex colors are unpainted white
uniform float sand_max_height = 2.6;
uniform float snow_min_height = 58.0;
uniform float height_blend_range = 3.5;

// Subtle macro world tinting to break up large overworld chunks without losing crisp texels
uniform float macro_variation : hint_range(0.0, 0.25) = 0.07;
uniform vec3 warm_sun_tint : source_color = vec3(1.04, 1.02, 0.94);
uniform vec3 cool_shade_tint : source_color = vec3(0.92, 0.96, 1.04);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_splat;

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

// Crisp Bayer-dithered pixel-art transition between two colors (avoids blurry mixels!)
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
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 abs_n = abs(wn);

	// Exact 20.0 texels/m world-space coordinates for crisp nearest sampling & Bayer grid
	vec2 uv_top = v_world_pos.xz * world_uv_scale;
	vec2 texel_xz = v_world_pos.xz * texels_per_meter;
	float bayer_top = bayer4x4(texel_xz);

	// Sample top-projected pixel-art biome tiles (ALL filter_nearest, repeat_enable)
	vec3 col_grass = texture(grass_tex, uv_top).rgb;
	vec3 col_flower = texture(grass_flower_tex, uv_top).rgb;
	vec3 col_sand = texture(sand_tex, uv_top).rgb;
	vec3 col_road = texture(road_tex, uv_top).rgb;
	vec3 col_snow = texture(snow_tex, uv_top).rgb;

	// Natural wildflower patches inside grassy meadows (dithered cleanly on pixel grid)
	float flower_n = value_noise(v_world_pos.xz * 0.055 + vec2(7.3, 13.1));
	float flower_weight = smoothstep(1.0 - flower_patch_density, 1.0 - flower_patch_density * 0.25, flower_n);
	vec3 meadow_col = dither_blend(col_grass, col_flower, flower_weight, bayer_top);

	// Determine biome splat weights (vertex colors OR altitude fallback for unpainted white meshes)
	float splat_sum = v_splat.r + v_splat.g + v_splat.b + v_splat.a;
	bool unpainted_white = (splat_sum > 3.92) || (splat_sum < 0.001) || !use_vertex_splat;

	float w_sand = 0.0;
	float w_grass = 1.0;
	float w_road = 0.0;
	float w_snow = 0.0;

	if (unpainted_white) {
		w_sand = 1.0 - smoothstep(sand_max_height - height_blend_range * 0.5, sand_max_height + height_blend_range * 0.5, v_world_pos.y);
		w_snow = smoothstep(snow_min_height - height_blend_range, snow_min_height + height_blend_range, v_world_pos.y);
		w_grass = max(0.0, 1.0 - w_sand - w_snow);
	} else {
		float inv_sum = 1.0 / max(splat_sum, 0.0001);
		w_sand = v_splat.r * inv_sum;
		w_grass = v_splat.g * inv_sum;
		w_road = v_splat.b * inv_sum;
		w_snow = v_splat.a * inv_sum;
	}

	// Sequential crisp pixel-dithered biome compositing
	vec3 ground_col = meadow_col;
	float sand_ratio = w_sand / max(w_grass + w_sand, 0.0001);
	ground_col = dither_blend(ground_col, col_sand, sand_ratio, bayer_top);

	float non_road = w_grass + w_sand;
	float road_ratio = w_road / max(non_road + w_road, 0.0001);
	ground_col = dither_blend(ground_col, col_road, road_ratio, bayer_top);

	ground_col = dither_blend(ground_col, col_snow, w_snow, bayer_top);

	// Crisp dominant-axis triplanar cliff sampling (flips Y so sunlit rock ledges face +Y!)
	vec2 uv_cliff_x = vec2(v_world_pos.z, -v_world_pos.y) * cliff_uv_scale;
	vec2 uv_cliff_z = vec2(v_world_pos.x, -v_world_pos.y) * cliff_uv_scale;
	vec2 cliff_texel = (abs_n.x >= abs_n.z)
		? vec2(v_world_pos.z, -v_world_pos.y) * texels_per_meter
		: vec2(v_world_pos.x, -v_world_pos.y) * texels_per_meter;
	float bayer_side = bayer4x4(cliff_texel);

	float side_axis_w = smoothstep(-0.18, 0.18, abs_n.x - abs_n.z);
	vec3 col_cliff_x = texture(cliff_tex, uv_cliff_x).rgb;
	vec3 col_cliff_z = texture(cliff_tex, uv_cliff_z).rgb;
	vec3 col_cliff = dither_blend(col_cliff_z, col_cliff_x, side_axis_w, bayer_side);

	// Subtle frost tint on sheer alpine rock cliffs above the snow line
	float alpine_cliff_frost = smoothstep(snow_min_height - 6.0, snow_min_height + 10.0, v_world_pos.y) * 0.32;
	col_cliff = mix(col_cliff, col_snow, alpine_cliff_frost);

	// Slope-driven stepped cliff transition (Ref #2 crisp basalt faces vs lush grassy plateaus)
	float slope_up = clamp(wn.y, 0.0, 1.0);
	float cliff_weight = 1.0 - smoothstep(
		cliff_slope_threshold - cliff_slope_softness,
		cliff_slope_threshold + cliff_slope_softness,
		slope_up
	);

	// Crisp grass-overhang micro-rim right at the plateau lip
	float lip_shadow = smoothstep(0.35, 0.72, cliff_weight) * (1.0 - smoothstep(0.72, 0.98, cliff_weight));
	col_cliff *= (1.0 - lip_shadow * 0.16);

	vec3 final_col = dither_blend(ground_col, col_cliff, cliff_weight, mix(bayer_top, bayer_side, cliff_weight));

	// Gentle low-frequency macro sunlight variation across large overworld plains
	float macro_n = value_noise(v_world_pos.xz * 0.018);
	vec3 macro_tint = mix(cool_shade_tint, warm_sun_tint, macro_n);
	final_col *= mix(vec3(1.0), macro_tint, macro_variation);

	// Subtle alpine snow shimmer vs matte pixel-art grass/dirt/rock
	float snow_surface = w_snow * (1.0 - cliff_weight);
	ALBEDO = final_col;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.92, 0.70, snow_surface);
	SPECULAR = mix(0.08, 0.34, snow_surface);
}
