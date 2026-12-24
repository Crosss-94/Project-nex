shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Towering Spiraling Radiant Core Beam ("El Núcleo") for Ciudad Central & Isla A1 (NEX).
// Visible as a soaring landmark across the entire 1000 x 1200 m island.
// Features volumetric Fresnel column falloff, twin counter-rotating arcane helices,
// ascending pixel-quantized energy rings, and HDR glow triggering HD-2D bloom.

uniform sampler2D detail_tex : source_color, filter_nearest, repeat_enable, hint_default_white;

uniform vec4 core_white_color : source_color = vec4(0.90, 0.99, 1.0, 1.0);
uniform vec4 primary_cyan_color : source_color = vec4(0.20, 0.88, 1.0, 1.0);
uniform vec4 arcane_violet_color : source_color = vec4(0.56, 0.34, 1.0, 1.0);

uniform float emission_intensity : hint_range(0.5, 8.0) = 3.2;
uniform float beam_pulse_speed = 1.8;
uniform float helix_speed = 2.4;
uniform float helix_turns = 5.0;
uniform float ring_count = 14.0;
uniform float ring_speed = 0.85;
uniform float fresnel_power : hint_range(0.5, 5.0) = 1.75;
uniform vec2 pixel_grid = vec2(96.0, 256.0);
uniform float bottom_fade : hint_range(0.0, 0.25) = 0.04;
uniform float top_fade : hint_range(0.05, 0.65) = 0.28;
uniform float overall_alpha : hint_range(0.0, 1.0) = 0.92;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void vertex() {
	// Subtle harmonic breathing expansion along the radiant column
	float breathe = 1.0 + 0.035 * sin(TIME * beam_pulse_speed * 1.4 - UV.y * 8.0);
	VERTEX.x *= breathe;
	VERTEX.z *= breathe;
}

void fragment() {
	// Crisp pixel-art UV quantization so arcane rings & sparks harmonize with 20 texels/m HD-2D
	vec2 uv_q = floor(UV * pixel_grid) / pixel_grid;

	// Cylindrical volumetric edge softening via view-normal alignment (looks truly 3D from all angles!)
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core_column = pow(clamp(facing, 0.0, 1.0), fresnel_power);
	float inner_beam = pow(clamp(facing, 0.0, 1.0), fresnel_power * 2.6);

	// Smooth vertical envelope at ground anchor and high sky terminus
	float env_bottom = smoothstep(0.0, max(bottom_fade, 0.001), UV.y);
	float env_top = 1.0 - smoothstep(1.0 - max(top_fade, 0.01), 1.0, UV.y);
	float vertical_env = env_bottom * env_top;

	// Twin counter-rotating spiraling plasma helices
	float angle_a = uv_q.x * TAU * 2.0 + uv_q.y * TAU * helix_turns - TIME * helix_speed;
	float angle_b = -uv_q.x * TAU * 3.0 + uv_q.y * TAU * (helix_turns * 0.75) - TIME * (helix_speed * 1.35);
	float helix_a = pow(max(0.0, sin(angle_a)), 5.0);
	float helix_b = pow(max(0.0, sin(angle_b)), 6.0);

	// Ascending pixel-quantized arcane energy rings surging upward into the sky
	float ring_phase = fract(uv_q.y * ring_count - TIME * ring_speed);
	float ring_band = (1.0 - step(0.11, ring_phase)) * (0.65 + 0.35 * sin(uv_q.x * TAU * 8.0 + TIME * 3.0));
	// Secondary thin harmonic pulse wave
	float shock_ring = pow(max(0.0, sin(uv_q.y * 18.0 - TIME * 4.2)), 14.0);

	// Rising quantized energy sparks inside the pillar
	vec2 spark_cell = vec2(floor(uv_q.x * 48.0), floor((uv_q.y - TIME * 0.42) * 96.0));
	float spark_rand = hash21(spark_cell);
	float sparks = step(0.955, spark_rand) * (0.5 + 0.5 * sin(TIME * 7.0 + spark_rand * 40.0));

	// Optional nearest-neighbor detail texture modulation (defaults safely to white)
	vec3 detail_sample = texture(detail_tex, vec2(uv_q.x * 2.0, uv_q.y * 6.0 - TIME * 0.65)).rgb;
	float detail_mod = mix(0.85, 1.15, dot(detail_sample, vec3(0.333)));

	// Breathing core luminosity
	float pulse = 0.88 + 0.14 * sin(TIME * beam_pulse_speed * 2.0 + UV.y * 4.0);

	// Blend radiant cyan-white core + electric cyan helix + harmonic violet counter-helix
	vec3 col = primary_cyan_color.rgb * (0.48 * core_column + 0.62 * helix_a)
		+ arcane_violet_color.rgb * (0.42 * helix_b + 0.18 * (1.0 - inner_beam) * core_column)
		+ core_white_color.rgb * (0.95 * inner_beam + 0.75 * ring_band + 0.65 * shock_ring + 0.90 * sparks);

	float intensity = vertical_env * pulse * detail_mod * emission_intensity;
	float alpha = clamp((core_column * 0.72 + helix_a * 0.45 + helix_b * 0.30 + ring_band * 0.55 + sparks * 0.5) * vertical_env * overall_alpha, 0.0, 1.0);

	ALBEDO = col * intensity;
	ALPHA = alpha;
}
