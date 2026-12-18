shader_type canvas_item;

// openness: 0.0 = fully closed eyes (black), 1.0 = fully awake
uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.01, 0.35) = 0.14;
uniform vec4 lid_color : source_color = vec4(0.02, 0.02, 0.04, 1.0);

void fragment() {
	vec2 uv = UV;
	// Gentle horizontal eye-arch curve so eyelids feel organic
	float dx = (uv.x - 0.5) * 2.0;
	float arch = (1.0 - dx * dx * 0.38);
	float half_gap = openness * 0.62 * arch;
	float dist_from_center = abs(uv.y - 0.5);

	float lid_mask = smoothstep(half_gap - softness * 0.5, half_gap + softness, dist_from_center);
	// Residual sleepiness darkness when nearly closed
	float dim = (1.0 - smoothstep(0.0, 0.45, openness)) * 0.55;
	float alpha = clamp(max(lid_mask, dim), 0.0, 1.0);
	if (openness >= 0.995) {
		alpha = 0.0;
	}
	COLOR = vec4(lid_color.rgb, alpha);
}
