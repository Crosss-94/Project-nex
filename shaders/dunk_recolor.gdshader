shader_type canvas_item;

// 4-zone live recolor shader for Nike Dunk sneakers (spritesheet, entryway floor pair, & UI showcase).
// Mask channel keys: Red = base leather, Green = overlay panels, Blue = Swoosh/laces, Yellow = midsole/outsole.
uniform vec4 base_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
uniform vec4 overlay_color : source_color = vec4(0.11, 0.12, 0.16, 1.0);
uniform vec4 swoosh_color : source_color = vec4(0.11, 0.12, 0.16, 1.0);
uniform vec4 sole_color : source_color = vec4(0.12, 0.13, 0.17, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 out_rgb = tex.rgb;
	// Yellow (R high & G high, B low) -> Sole
	if (tex.r > 0.7 && tex.g > 0.7 && tex.b < 0.3) {
		out_rgb = sole_color.rgb;
	// Red -> Base leather
	} else if (tex.r > 0.7 && tex.g < 0.3 && tex.b < 0.3) {
		out_rgb = base_color.rgb;
	// Green -> Overlay panels
	} else if (tex.g > 0.7 && tex.r < 0.3 && tex.b < 0.3) {
		out_rgb = overlay_color.rgb;
	// Blue -> Swoosh / Laces
	} else if (tex.b > 0.7 && tex.r < 0.3 && tex.g < 0.3) {
		out_rgb = swoosh_color.rgb;
	}
	// Subtle vertical shading so pixel leather & rubber feel dimensional
	float shade = mix(1.04, 0.92, fract(UV.y * 4.0));
	COLOR = vec4(out_rgb * shade, tex.a) * COLOR;
}
