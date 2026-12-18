shader_type canvas_item;

uniform float wave_amplitude : hint_range(0.0, 0.04) = 0.012;
uniform float wave_speed : hint_range(0.0, 6.0) = 2.4;
uniform vec4 aura_cyan : source_color = vec4(0.38, 0.88, 1.0, 1.0);
uniform vec4 aura_violet : source_color = vec4(0.66, 0.42, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.85;

void fragment() {
	vec2 uv = UV;
	float lower_factor = smoothstep(0.32, 0.95, uv.y);
	uv.x += sin(uv.y * 18.0 - TIME * wave_speed) * wave_amplitude * lower_factor;

	vec4 base = texture(TEXTURE, uv);
	// Subtle chromatic rim on ethereal silhouette
	vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
	float r_chan = texture(TEXTURE, uv + vec2(px.x, 0.0)).a;
	float b_chan = texture(TEXTURE, uv - vec2(px.x, 0.0)).a;
	float u_chan = texture(TEXTURE, uv + vec2(0.0, px.y)).a;
	float d_chan = texture(TEXTURE, uv - vec2(0.0, px.y)).a;

	float edge = clamp((r_chan + b_chan + u_chan + d_chan) * 0.25 - base.a, 0.0, 1.0);
	float pulse = 0.72 + 0.28 * sin(TIME * 2.6 + uv.y * 6.0);
	vec3 rim_col = mix(aura_violet.rgb, aura_cyan.rgb, 0.5 + 0.5 * sin(TIME * 1.8 + uv.y * 4.0));

	// Rising internal arcane shimmer
	float shimmer = smoothstep(0.75, 1.0, sin((uv.y * 24.0 + TIME * 3.5) + sin(uv.x * 16.0))) * base.a * 0.22;

	vec3 final_rgb = base.rgb + rim_col * (shimmer + (1.0 - base.a) * edge * rim_strength * pulse);
	// Subtle chromatic shift on inner edge
	final_rgb.r += max(0.0, r_chan - base.a) * 0.25 * aura_violet.r;
	final_rgb.b += max(0.0, b_chan - base.a) * 0.35 * aura_cyan.b;

	float final_a = clamp(base.a + edge * 0.75 * pulse, 0.0, 1.0);
	COLOR = vec4(final_rgb, final_a) * COLOR;
}
