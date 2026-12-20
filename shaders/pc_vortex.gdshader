shader_type canvas_item;

// Animated spiraling radiant cyan-white-violet energy vortex opening inside the PC monitor!
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float time_speed : hint_range(0.5, 8.0) = 3.2;
uniform vec4 core_color : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.18, 0.85, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.42, 0.20, 0.92, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);
	float angle = atan(uv.y, uv.x);

	float t = TIME * time_speed;
	float swirl = angle + (1.0 / max(dist + 0.08, 0.08)) * (0.45 + progress * 1.15) - t * 2.2;
	float arms = sin(swirl * 5.0) * 0.5 + 0.5;
	float rings = sin(dist * 34.0 - t * 6.5) * 0.5 + 0.5;
	float arcs = pow(abs(sin(swirl * 3.0 + rings * 2.2)), 4.0);

	float radius = mix(0.06, 0.56, progress);
	float mask = smoothstep(radius + 0.08, radius * 0.12, dist);
	float core = smoothstep(radius * 0.42, 0.0, dist);

	vec3 col = mix(outer_color.rgb, mid_color.rgb, clamp(arms * 0.7 + rings * 0.45, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(core + arcs * 0.55, 0.0, 1.0));

	// Subtle CRT electric scanlines
	float scan = 0.90 + 0.10 * sin(UV.y * 120.0 + TIME * 22.0);
	float alpha = clamp(mask * (0.65 + 0.35 * arms + core) * progress * 1.45, 0.0, 1.0);
	COLOR = vec4(col * scan * (1.2 + progress * 0.8), alpha);
}
