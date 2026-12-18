shader_type canvas_item;

uniform vec4 beam_color : source_color = vec4(1.0, 0.95, 0.78, 0.24);
uniform float angle : hint_range(-1.5, 1.5) = 0.58;
uniform float density : hint_range(2.0, 20.0) = 7.5;
uniform float speed : hint_range(0.0, 3.0) = 0.42;
uniform float softness : hint_range(0.1, 1.5) = 0.65;

void fragment() {
	vec2 uv = UV;
	float c = cos(angle);
	float s = sin(angle);
	vec2 rot = vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c);

	float ray1 = sin(rot.x * density * 3.14159 + TIME * speed) * 0.5 + 0.5;
	float ray2 = sin(rot.x * (density * 1.7) * 3.14159 - TIME * speed * 0.65 + 1.3) * 0.5 + 0.5;
	float rays = pow(ray1 * 0.65 + ray2 * 0.35, 1.6);

	// Fade gracefully across edges and length
	float fade_x = smoothstep(0.0, 0.15, uv.x) * smoothstep(1.0, 0.25, uv.x);
	float fade_y = smoothstep(0.0, 0.12, uv.y) * smoothstep(1.0, 0.20, uv.y);
	float intensity = rays * fade_x * fade_y * softness;

	COLOR = vec4(beam_color.rgb, beam_color.a * intensity);
}
