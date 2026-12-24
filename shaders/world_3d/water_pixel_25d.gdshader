shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx;

// Stylized HD-2D Pixel-Art Ocean & River Water Shader for Isla A1 (NEX).
// Matches Ref #1 & Ref #2: crisp 20.0 texels/m pixel water, turquoise-cerulean
// depth bands, sharp animated shoreline foam rings, and sunlit pixel sparkles.

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

uniform float world_uv_scale = 0.3125; // 20.0 texels/m / 64 px
uniform float texels_per_meter = 20.0;

uniform vec4 shallow_color : source_color = vec4(0.28, 0.80, 0.84, 0.84);
uniform vec4 mid_color : source_color = vec4(0.13, 0.56, 0.70, 0.92);
uniform vec4 deep_color : source_color = vec4(0.07, 0.30, 0.48, 0.97);
uniform vec4 foam_color : source_color = vec4(0.93, 0.99, 1.0, 1.0);
uniform vec4 sparkle_color : source_color = vec4(0.98, 1.0, 0.92, 1.0);

uniform float shallow_depth = 1.6;
uniform float deep_depth = 6.5;
uniform float foam_width = 0.85;
uniform float foam_ripple_width = 2.4;
uniform float scroll_speed = 0.24;
uniform float wave_amplitude = 0.055;
uniform float wave_frequency = 0.45;
uniform float sparkle_density : hint_range(0.0, 1.0) = 0.42;
uniform float pixel_step_fps = 10.0;

varying vec3 v_world_pos;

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

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// Gentle coherent surface bob that stays subtle along beaches
	float bob = sin(wp.x * wave_frequency + TIME * 1.65) * 0.55
		+ cos(wp.z * wave_frequency * 1.15 - TIME * 1.25) * 0.45;
	VERTEX.y += bob * wave_amplitude;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Discrete 20.0 texels/m world-space pixel grid (ZERO blurry mixels!)
	vec2 texel_xz = floor(v_world_pos.xz * texels_per_meter);
	vec2 snapped_xz = texel_xz / texels_per_meter;
	float bayer_val = bayer4x4(texel_xz);

	// Stepped retro animation cadence for crisp pixel-art water motion
	float t_step = floor(TIME * pixel_step_fps) / pixel_step_fps;
	float t_smooth = TIME;

	// Dual counter-scrolling nearest-neighbor water tile layers
	vec2 uv_a = snapped_xz * world_uv_scale + vec2(t_step * scroll_speed * 0.32, t_step * scroll_speed * 0.14);
	vec2 uv_b = snapped_xz * world_uv_scale * 0.75 + vec2(-t_step * scroll_speed * 0.21, t_step * scroll_speed * 0.28);
	vec3 tex_a = texture(water_tex, uv_a).rgb;
	vec3 tex_b = texture(water_tex, uv_b).rgb;

	// Combine tile layers cleanly to keep crisp caustic patterns
	float caustic_lum = max(dot(tex_a, vec3(0.299, 0.587, 0.114)), dot(tex_b, vec3(0.299, 0.587, 0.114)));
	vec3 tile_mix = mix(tex_a, tex_b, 0.35);

	// Reconstruct exact physical vertical water depth from opaque scene depth buffer
	float raw_depth = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= max(view_pos.w, 0.0001);
	vec4 world_floor = INV_VIEW_MATRIX * vec4(view_pos.xyz, 1.0);
	float water_depth = max(0.0, v_world_pos.y - world_floor.y);

	// Bayer-dithered depth palette banding (shallow aqua -> coastal turquoise -> deep sapphire)
	float t_mid = clamp(water_depth / max(shallow_depth, 0.05), 0.0, 1.0);
	float t_deep = clamp((water_depth - shallow_depth) / max(deep_depth - shallow_depth, 0.1), 0.0, 1.0);
	vec4 water_band = (t_mid > bayer_val) ? mid_color : shallow_color;
	water_band = (t_deep > bayer_val) ? deep_color : water_band;

	// Tint pixel water texture by depth band while preserving crisp wave highlights
	vec3 base_rgb = mix(water_band.rgb, tile_mix * mix(vec3(1.14), vec3(0.76, 0.88, 1.05), t_deep), 0.58);
	float base_alpha = water_band.a;

	// Crisp animated shoreline foam bands (Ref #1 & Ref #2!)
	float shore_wobble = sin(snapped_xz.x * 1.4 + t_smooth * 2.1) * 0.16
		+ cos(snapped_xz.y * 1.7 - t_smooth * 1.7) * 0.14
		+ (caustic_lum - 0.5) * 0.22;
	float adj_depth = water_depth + shore_wobble;

	// Primary thick coastal foam edge
	float primary_foam = 1.0 - step(foam_width, adj_depth);
	// Secondary expanding surf wave ring parallel to the shoreline
	float surf_wave = sin(adj_depth * 5.2 - t_smooth * 2.8);
	float secondary_foam = step(0.68, surf_wave) * step(foam_width * 0.85, adj_depth) * (1.0 - step(foam_ripple_width, adj_depth));
	// Crisp pixel-dithered foam mask
	float foam_mask = clamp(primary_foam + secondary_foam * step(bayer_val, 0.72), 0.0, 1.0);

	// Sunlit dancing 1-texel sparkles on wave crests
	vec2 spark_cell = floor(texel_xz * 0.5);
	float spark_seed = hash21(spark_cell);
	float spark_phase = sin(t_step * 4.5 + spark_seed * 42.0);
	float sparkle = step(1.0 - sparkle_density * 0.09, spark_seed)
		* step(0.86, spark_phase)
		* step(0.56, caustic_lum)
		* (1.0 - foam_mask);

	vec3 final_rgb = mix(base_rgb, foam_color.rgb, foam_mask);
	final_rgb = mix(final_rgb, sparkle_color.rgb, sparkle);

	ALBEDO = final_rgb;
	ALPHA = clamp(mix(base_alpha, 0.98, foam_mask), 0.0, 1.0);
	METALLIC = 0.05;
	ROUGHNESS = mix(0.24, 0.82, foam_mask);
	SPECULAR = mix(0.62, 0.12, foam_mask);
	EMISSION = sparkle_color.rgb * sparkle * 0.65 + foam_color.rgb * foam_mask * 0.06;
}
