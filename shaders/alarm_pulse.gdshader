shader_type canvas_item;

uniform bool active = true;
uniform float pulse_speed : hint_range(1.0, 20.0) = 11.0;
uniform float shake_amount : hint_range(0.0, 3.0) = 1.1;
uniform vec4 pulse_color : source_color = vec4(1.0, 0.28, 0.12, 1.0);

void vertex() {
	if (active) {
		float burst = step(0.35, sin(TIME * 7.0) * 0.5 + 0.5);
		VERTEX.x += sin(TIME * 52.0) * shake_amount * burst;
		VERTEX.y += cos(TIME * 47.0) * (shake_amount * 0.5) * burst;
	}
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (active && tex.a > 0.05) {
		float pulse = (sin(TIME * pulse_speed) * 0.5 + 0.5);
		vec3 glow = mix(tex.rgb, pulse_color.rgb, pulse * 0.55);
		COLOR = vec4(glow, tex.a);
	} else {
		COLOR = tex;
	}
}
