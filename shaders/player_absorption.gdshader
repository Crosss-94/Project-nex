shader_type canvas_item;

// Directional cyan-white rim energy & spiral dissolve shader for the player PC absorption cutscene!
uniform float absorb_progress : hint_range(0.0, 1.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 3.0) = 1.8;
uniform vec4 energy_color : source_color = vec4(0.32, 0.94, 1.0, 1.0);
uniform vec4 white_hot : source_color = vec4(0.96, 1.0, 1.0, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);
	float ang = atan(centered.y, centered.x);

	// Progressive energetic spiral twist & stretch toward center as absorb_progress ramps up
	float twist = absorb_progress * absorb_progress * 4.5 * (0.4 + dist);
	float ca = cos(twist);
	float sa = sin(twist);
	vec2 twisted = vec2(centered.x * ca - centered.y * sa, centered.x * sa + centered.y * ca);
	vec2 sample_uv = twisted + vec2(0.5);

	vec4 tex = texture(TEXTURE, sample_uv);
	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		tex = vec4(0.0);
	}

	// Neighbor alpha sampling for crisp glowing cyan rim outline around the pixel sprite
	vec2 px = TEXTURE_PIXEL_SIZE * 2.0;
	float edge_a = 0.0;
	edge_a += step(0.5, texture(TEXTURE, sample_uv + vec2(px.x, 0.0)).a);
	edge_a += step(0.5, texture(TEXTURE, sample_uv - vec2(px.x, 0.0)).a);
	edge_a += step(0.5, texture(TEXTURE, sample_uv + vec2(0.0, px.y)).a);
	edge_a += step(0.5, texture(TEXTURE, sample_uv - vec2(0.0, px.y)).a);
	float is_rim = clamp((4.0 - edge_a) * 0.45, 0.0, 1.0) * tex.a;

	float pulse = 0.8 + 0.2 * sin(TIME * 26.0 + ang * 4.0);
	vec3 energy_mix = mix(tex.rgb, energy_color.rgb, clamp(absorb_progress * 0.85, 0.0, 0.92));
	energy_mix = mix(energy_mix, white_hot.rgb, clamp(pow(absorb_progress, 2.0) * 1.15, 0.0, 1.0));
	energy_mix += energy_color.rgb * is_rim * rim_strength * (0.35 + absorb_progress * 1.2) * pulse;

	// Clean full disappearance at end of absorption (0 pixels remain outside!)
	float dissolve = 1.0 - smoothstep(0.72, 1.0, absorb_progress);
	COLOR = vec4(energy_mix, tex.a * dissolve);
}
