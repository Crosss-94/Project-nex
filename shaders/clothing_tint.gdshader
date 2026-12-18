shader_type canvas_item;

// High-precision Shade + ID-Mask shader for NEX character layers & sneakers.
// Guarantees 1:1 swatch accuracy: pure whites stay pure white, vibrant colors never muddy,
// dark outlines remain crisp, and 2D room lighting (CanvasModulate + PointLight2D) applies naturally.
uniform sampler2D mask_texture : filter_nearest;
uniform bool use_mask = false;

uniform vec4 color_primary : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 color_secondary : source_color = vec4(0.95, 0.96, 0.98, 1.0);
uniform vec4 color_accent : source_color = vec4(0.30, 0.85, 1.0, 1.0);
uniform vec4 color_sole : source_color = vec4(0.92, 0.92, 0.95, 1.0);

void fragment() {
	vec4 shade_tex = texture(TEXTURE, UV);
	if (shade_tex.a < 0.05) {
		discard;
	}

	float lum = dot(shade_tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 out_rgb = shade_tex.rgb;

	if (use_mask) {
		vec4 m = texture(mask_texture, UV);
		bool has_r = m.r > 0.5;
		bool has_g = m.g > 0.5;
		bool has_b = m.b > 0.5;

		vec3 zone_col = vec3(-1.0);
		if (has_r && has_g && !has_b) {
			zone_col = color_sole.rgb;
		} else if (has_r && !has_g && !has_b) {
			zone_col = color_primary.rgb;
		} else if (has_g && !has_r && !has_b) {
			zone_col = color_secondary.rgb;
		} else if (has_b && !has_r && !has_g) {
			zone_col = color_accent.rgb;
		}

		if (zone_col.r >= 0.0) {
			// Calibrated lighting curve: lum=0.88 -> exact 1.0x swatch color, lum=1.0 -> subtle specular lift,
			// lum=0.62 -> rich shadow without greying whites or crushing blacks.
			float factor = clamp(lum / 0.88, 0.42, 1.08);
			out_rgb = clamp(zone_col * factor, vec3(0.0), vec3(1.0));
			if (lum > 0.96) {
				out_rgb = mix(out_rgb, vec3(1.0), 0.18);
			}
		}
	} else {
		// Unmasked single-tone high-value shading (preserves dark outlines < 0.28!)
		if (lum > 0.28) {
			float factor = clamp(lum / 0.88, 0.48, 1.06);
			out_rgb = clamp(color_primary.rgb * factor, vec3(0.0), vec3(1.0));
		}
	}

	COLOR = vec4(out_rgb, shade_tex.a) * COLOR;
}
