shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// HD-2D Gentle Wind-Sway Foliage & 2.5D Billboard Shader for Isla A1 (NEX).
// Matches Ref #2 & Ref #3: razor-sharp nearest-neighbor pixel-art grass tufts,
// wildflowers, bushes & trees with root-anchored wind gusts and crisp alpha-scissor shadows.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform bool billboard_y = true;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;

uniform float wind_strength : hint_range(0.0, 0.6) = 0.14;
uniform float wind_speed : hint_range(0.0, 8.0) = 2.1;
uniform float wind_wave_scale : hint_range(0.05, 2.0) = 0.32;
uniform float flutter_strength : hint_range(0.0, 0.2) = 0.035;
uniform vec2 wind_direction = vec2(0.85, 0.52);

uniform float sun_translucency : hint_range(0.0, 0.4) = 0.12;
uniform vec3 translucency_tint : source_color = vec3(0.82, 0.98, 0.48);

varying vec4 v_color;
varying float v_sway_mask;

void vertex() {
	v_color = COLOR;

	// Root-anchored sway mask: UV.y = 1.0 at bottom roots (0 sway), UV.y = 0.0 at crown (max sway)
	float height_t = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway_mask = pow(height_t, 1.65);
	v_sway_mask = sway_mask;

	vec3 world_origin = MODEL_MATRIX[3].xyz;
	vec2 wind_dir = normalize(wind_direction + vec2(0.0001, 0.0));
	float gust_phase = dot(world_origin.xz, wind_dir) * wind_wave_scale + TIME * wind_speed;

	// Coherent traveling breeze wave + subtle high-frequency leaf flutter
	float gust = sin(gust_phase) * 0.65 + sin(gust_phase * 1.9 + 1.3) * 0.35;
	float flutter = sin(TIME * wind_speed * 2.6 + world_origin.x * 2.1 + VERTEX.x * 5.0) * flutter_strength;
	float sway_offset = (gust * wind_strength + flutter) * sway_mask;

	// Slight vertical dip as stem bends so foliage preserves silhouette length
	VERTEX.x += sway_offset;
	VERTEX.y -= abs(sway_offset) * 0.14;

	if (billboard_y) {
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);

		vec3 cam_right = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
		float cr_len = length(cam_right);
		cam_right = (cr_len > 0.0001) ? (cam_right / cr_len) : vec3(1.0, 0.0, 0.0);
		vec3 up_vec = vec3(0.0, 1.0, 0.0);
		vec3 forward_vec = normalize(cross(cam_right, up_vec));

		mat4 billboard_mat = mat4(
			vec4(cam_right * sx, 0.0),
			vec4(up_vec * sy, 0.0),
			vec4(forward_vec * sz, 0.0),
			vec4(world_origin, 1.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * billboard_mat;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
		// Soft upward-tilted stylized normal so 2.5D trees & grass catch warm sunlight evenly
		NORMAL = normalize(vec3(0.0, 0.68, 0.73));
	}
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec4 tinted = tex * albedo_tint * v_color;

	// Crisp pixel-art alpha cutout for razor-sharp shadows & zero alpha-sorting artifacts
	ALBEDO = tinted.rgb;
	ALPHA = tinted.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;

	// Subtle warm sunlit tip glow on foliage crowns (Ref #3 dappled sunlight feel)
	EMISSION = tinted.rgb * translucency_tint * sun_translucency * v_sway_mask;
	METALLIC = 0.0;
	ROUGHNESS = 0.88;
	SPECULAR = 0.10;
}
