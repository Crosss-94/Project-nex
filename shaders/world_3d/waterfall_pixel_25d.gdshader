shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

// Stylized Stepped Pixel-Art Waterfall Shader for Isla A1 (NEX) — Ref #2 inspired!
// Features scrolling vertical pixel-art foam streaks, jagged stepped cascade ledges,
// luminous splash mist plume at the foot, and crisp nearest-neighbor texel locking.

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;

uniform vec2 pixel_grid_size = vec2(64.0, 128.0);
uniform float fall_speed = 1.65;
uniform float pixel_step_fps = 14.0;
uniform float cascade_steps = 3.0;

uniform vec4 deep_stream_color : source_color = vec4(0.18, 0.64, 0.80, 0.90);
uniform vec4 bright_stream_color : source_color = vec4(0.46, 0.89, 0.95, 0.94);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform vec4 splash_glow_color : source_color = vec4(0.74, 0.97, 1.0, 1.0);

uniform float side_foam_width : hint_range(0.02, 0.35) = 0.14;
uniform float splash_height : hint_range(0.05, 0.35) = 0.18;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.75;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	// Subtle forward billow at the bottom impact splash zone
	float bottom_billow = smoothstep(0.75, 1.0, UV.y);
	float pulse = sin(TIME * 6.5 + UV.x * 18.0) * 0.04 * bottom_billow;
	VERTEX += NORMAL * pulse;
}

void fragment() {
	// Lock all waterfall shading to a crisp pixel-art grid
	vec2 px = floor(UV * pixel_grid_size);
	vec2 uv_q = px / pixel_grid_size;
	float t_step = floor(TIME * pixel_step_fps) / pixel_step_fps;

	// Organic scalloped left & right edges so rectangular planes blend naturally into cliffs
	float edge_dist = min(uv_q.x, 1.0 - uv_q.x);
	float edge_jitter = (sin(uv_q.y * 26.0 - t_step * 9.0) * 0.5 + 0.5) * 0.045;
	if (edge_dist < edge_jitter) {
		discard;
	}

	// Fast downward scrolling nearest-neighbor pixel water texture (dual-speed layers)
	vec2 scroll_uv1 = vec2(uv_q.x * 1.4, uv_q.y * 2.2 - t_step * fall_speed);
	vec2 scroll_uv2 = vec2(uv_q.x * 2.2 + 0.37, uv_q.y * 3.4 - t_step * fall_speed * 1.38);
	vec3 tex1 = texture(water_tex, scroll_uv1).rgb;
	vec3 tex2 = texture(water_tex, scroll_uv2).rgb;
	float tex_lum = max(dot(tex1, vec3(0.3, 0.59, 0.11)), dot(tex2, vec3(0.3, 0.59, 0.11)));

	// Crisp vertical falling white-cyan foam ribbons (Ref #2 vertical streaks!)
	float col_seed = hash11(px.x);
	float streak_wave = sin(uv_q.y * 14.0 - t_step * fall_speed * 6.5 + col_seed * 25.0);
	float streak_mask = step(0.58, streak_wave * 0.5 + 0.5 + (col_seed - 0.5) * 0.55)
		* step(0.45, hash11(px.x * 1.37 + 9.0));

	// Jagged pixel-art horizontal cascade step crests (Ref #2 terraced white zig-zag foam!)
	float step_phase = fract(uv_q.y * cascade_steps);
	float zig_zag = abs(fract(px.x * 0.16 + sin(t_step * 5.0 + floor(uv_q.y * cascade_steps) * 2.0) * 0.15) * 2.0 - 1.0);
	float crest_band = 0.08 + zig_zag * 0.13;
	float step_foam = (1.0 - step(crest_band, step_phase)) * step(0.05, uv_q.y);

	// Top spillover white-water lip
	float top_zig = 0.06 + zig_zag * 0.08;
	float top_lip_foam = 1.0 - step(top_zig, uv_q.y);

	// Frothy side-spray foam margins
	float side_foam = (1.0 - step(side_foam_width + edge_jitter, edge_dist))
		* step(0.35, hash21(vec2(px.x, floor(px.y - t_step * 24.0))));

	// Billowing sunlit splash plume at the foot of the waterfall (Ref #2 glowing cyan-white foot!)
	float bottom_t = smoothstep(1.0 - splash_height, 1.0, uv_q.y);
	float plume_wave = sin(px.x * 0.45 + t_step * 8.0) * 0.25 + sin(px.x * 0.9 - t_step * 11.0) * 0.20;
	float bottom_foam = step(0.45, bottom_t + plume_wave * bottom_t);

	// Compose stepped pixel-art color bands
	float body_t = step(0.46, tex_lum * 0.7 + streak_mask * 0.35);
	vec3 water_col = mix(deep_stream_color.rgb, bright_stream_color.rgb, body_t);
	// Slight tint from sampled water texture for unity with ocean/rivers
	water_col = mix(water_col, tex1 * 1.15, 0.25);

	float total_foam = clamp(
		max(max(top_lip_foam, step_foam), max(bottom_foam, max(side_foam, streak_mask * 0.85))),
		0.0,
		1.0
	);
	vec3 final_rgb = mix(water_col, foam_color.rgb, total_foam);

	// Luminous sunlit splash glow on white foam crests & bottom mist
	float glow_mask = clamp(bottom_t * 0.9 + step_foam * 0.35 + top_lip_foam * 0.3, 0.0, 1.0);

	ALBEDO = final_rgb;
	ALPHA = mix(deep_stream_color.a, 0.98, clamp(total_foam + bottom_t * 0.5, 0.0, 1.0));
	ROUGHNESS = mix(0.28, 0.75, total_foam);
	SPECULAR = 0.45;
	EMISSION = mix(splash_glow_color.rgb, foam_color.rgb, total_foam) * glow_mask * glow_strength;
}
