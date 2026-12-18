shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.04, 0.04, 0.09, 1.0);
uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.28;
uniform float vignette_softness : hint_range(0.1, 1.0) = 0.52;
uniform vec4 grade_tint : source_color = vec4(1.0, 0.98, 0.95, 0.06);
uniform float top_darkness : hint_range(0.0, 0.8) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 d = (uv - vec2(0.5)) * vec2(1.15, 1.0);
	float dist = length(d);
	float vig = smoothstep(0.45, 0.45 + vignette_softness, dist) * vignette_intensity;
	float top_fade = (1.0 - smoothstep(0.0, 0.42, uv.y)) * top_darkness;

	vec3 col = mix(grade_tint.rgb, vignette_color.rgb, clamp(vig + top_fade, 0.0, 1.0));
	float alpha = clamp(max(grade_tint.a, vig + top_fade), 0.0, 0.92);
	COLOR = vec4(col, alpha);
}
