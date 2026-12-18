shader_type canvas_item;

// Real-time radial Radiomatic Energy Core pulse & distortion over Nano Banana title_core_bg.png
uniform vec2 core_center = vec2(0.5, 0.5);
uniform float pulse_speed : hint_range(0.2, 4.0) = 1.35;
uniform float wave_strength : hint_range(0.0, 0.02) = 0.0045;
uniform vec4 cyan_glow : source_color = vec4(0.32, 0.88, 1.0, 1.0);
uniform vec4 violet_glow : source_color = vec4(0.62, 0.36, 1.0, 1.0);

void fragment() {
	vec2 uv = UV;
	vec2 delta = uv - core_center;
	vec2 aspect_delta = vec2(delta.x * 1.7777, delta.y);
	float dist = length(aspect_delta);
	float angle = atan(aspect_delta.y, aspect_delta.x);

	// Expanding subtle energy shockwave ripples radiating from the core
	float ring_wave = sin(dist * 26.0 - TIME * pulse_speed * 2.4);
	float ring_env = smoothstep(0.05, 0.22, dist) * smoothstep(0.75, 0.18, dist);
	vec2 dir = dist > 0.0001 ? normalize(delta) : vec2(0.0);
	vec2 distorted_uv = clamp(uv + dir * ring_wave * wave_strength * ring_env, vec2(0.0), vec2(1.0));

	vec4 base = texture(TEXTURE, distorted_uv);

	// Breathing core luminosity + traveling radial plasma pulse
	float core_breathe = exp(-dist * 5.2) * (0.14 + 0.10 * sin(TIME * pulse_speed * 2.0));
	float travel_ring = pow(max(0.0, sin(dist * 14.0 - TIME * pulse_speed * 1.7)), 10.0) * ring_env * 0.22;
	float arc_shimmer = pow(max(0.0, sin(angle * 7.0 + TIME * 2.6 + dist * 12.0)), 6.0) * ring_env * 0.10;

	vec3 glow_tint = mix(violet_glow.rgb, cyan_glow.rgb, 0.5 + 0.5 * sin(angle * 3.0 - TIME * 1.2));
	vec3 final_rgb = base.rgb + glow_tint * (travel_ring + arc_shimmer) + vec3(0.78, 0.96, 1.0) * core_breathe;

	COLOR = vec4(final_rgb, base.a);
}
