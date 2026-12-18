shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform vec4 edge_cyan : source_color = vec4(0.32, 0.88, 1.0, 1.0);
uniform vec4 edge_violet : source_color = vec4(0.56, 0.34, 0.96, 1.0);
uniform vec4 fill_color : source_color = vec4(0.03, 0.04, 0.09, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 delta = uv - center;
	delta.x *= 1.7777;
	float dist = length(delta);
	float angle = atan(delta.y, delta.x);
	float wave = sin(angle * 8.0 + TIME * 4.0) * 0.035 + (noise(uv * 10.0 + TIME * 1.4) - 0.5) * 0.09;
	float radius = progress * 1.45;
	float d = dist + wave;

	float mask = smoothstep(radius + 0.03, radius - 0.03, d);
	float ring = smoothstep(radius + 0.10, radius, d) * smoothstep(radius - 0.14, radius - 0.01, d);
	float inner_white = smoothstep(radius + 0.035, radius, d) * smoothstep(radius - 0.045, radius, d);

	vec3 glow_col = mix(edge_violet.rgb, edge_cyan.rgb, 0.5 + 0.5 * sin(angle * 4.0 - TIME * 5.0));
	vec3 col = mix(fill_color.rgb, glow_col, ring * 0.95);
	col = mix(col, vec3(0.95, 0.99, 1.0), inner_white * 0.85);

	float alpha = clamp(mask + ring * 0.9, 0.0, 1.0);
	if (progress <= 0.001) {
		alpha = 0.0;
	} else if (progress >= 0.999) {
		col = fill_color.rgb;
		alpha = 1.0;
	}
	COLOR = vec4(col, alpha);
}
