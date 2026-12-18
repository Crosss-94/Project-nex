shader_type canvas_item;

// transition_type: 0 = directional wipe, 1 = iris circle, 2 = warm-dark fade
uniform int transition_type = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 direction = vec2(1.0, 0.0);
uniform vec2 iris_center = vec2(0.5, 0.5);
uniform vec4 fill_color : source_color = vec4(0.05, 0.04, 0.08, 1.0);
uniform vec4 accent_edge : source_color = vec4(0.24, 0.19, 0.32, 1.0);

void fragment() {
	vec2 uv = UV;
	float alpha = 0.0;
	vec3 col = fill_color.rgb;

	if (progress <= 0.001) {
		COLOR = vec4(0.0);
	} else if (progress >= 0.999) {
		COLOR = vec4(fill_color.rgb, 1.0);
	} else if (transition_type == 0) {
		// Directional cinematic curtain wipe aligned with door direction
		vec2 dir = normalize(direction + vec2(0.0001, 0.0));
		float proj = dot(uv - vec2(0.5), dir) + 0.5;
		// Slight diagonal stylish slant
		float perp = dot(uv - vec2(0.5), vec2(-dir.y, dir.x)) * 0.08;
		float coord = clamp(proj + perp, 0.0, 1.0);
		float edge = progress * 1.16 - 0.08;
		alpha = smoothstep(edge + 0.08, edge - 0.02, coord);
		float rim = smoothstep(edge + 0.09, edge + 0.01, coord) * (1.0 - smoothstep(edge + 0.01, edge - 0.04, coord));
		col = mix(fill_color.rgb, accent_edge.rgb, rim * 0.75);
		COLOR = vec4(col, alpha);
	} else if (transition_type == 1) {
		// Iris closing around center
		vec2 d = uv - iris_center;
		d.x *= 1.7777;
		float dist = length(d);
		float radius = (1.0 - progress) * 1.15;
		alpha = smoothstep(radius - 0.03, radius + 0.03, dist);
		float rim = smoothstep(radius - 0.05, radius, dist) * (1.0 - smoothstep(radius, radius + 0.05, dist));
		col = mix(fill_color.rgb, accent_edge.rgb, rim * 0.65);
		COLOR = vec4(col, alpha);
	} else {
		// Warm-dark atmospheric fade
		alpha = smoothstep(0.0, 1.0, progress);
		COLOR = vec4(fill_color.rgb, alpha);
	}
}
