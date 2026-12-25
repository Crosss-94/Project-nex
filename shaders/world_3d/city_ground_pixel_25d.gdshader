shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Unified Single-Mesh Pixel-Art Pavement Shader for Ciudad Central (Isla A1).
// Eliminates 100% of coplanar Z-fighting by rendering base cobbles, Plaza del Núcleo,
// inlaid luminous cyan runic circles, 4 cardinal boulevards, 4 diagonal promenades,
// concentric ring roads, and stone curb trims analytically on ONE flat surface!

uniform sampler2D cobble_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D trim_stone_tex : source_color, filter_nearest, repeat_enable;

uniform float world_uv_scale = 0.25; // Unified 16.0 texels/m / 64 px
uniform float texels_per_meter = 16.0;

uniform float city_radius = 625.0;
uniform float plaza_radius = 110.0;
uniform float ring1_inner = 248.0;
uniform float ring1_outer = 272.0;
uniform float ring2_inner = 438.0;
uniform float ring2_outer = 460.0;
uniform float wall_walk_inner = 594.0;
uniform float cardinal_half_w = 11.0;
uniform float diagonal_half_w = 7.5;
uniform float curb_width = 0.75;

uniform float rune_r1 = 36.0;
uniform float rune_r2 = 76.0;
uniform float rune_r3 = 109.2;
uniform float rune_width = 0.55;

uniform vec3 base_tint : source_color = vec3(0.90, 0.89, 0.86);
uniform vec3 plaza_tint : source_color = vec3(1.06, 1.04, 0.98);
uniform vec3 avenue_tint : source_color = vec3(1.02, 0.99, 0.93);
uniform vec3 diag_tint : source_color = vec3(0.96, 0.94, 0.89);
uniform vec3 wall_walk_tint : source_color = vec3(0.84, 0.83, 0.81);
uniform vec3 curb_tint : source_color = vec3(0.74, 0.72, 0.69);
uniform vec3 rune_cyan : source_color = vec3(0.24, 0.92, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Snap evaluation cleanly onto the 16.0 texels/m logical pixel grid
	vec2 snapped_xz = floor(v_world_pos.xz * texels_per_meter) / texels_per_meter;
	vec2 uv = snapped_xz * world_uv_scale;

	vec3 cobble = texture(cobble_tex, uv).rgb;
	vec3 trim = texture(trim_stone_tex, uv * 1.0).rgb;

	float r = length(snapped_xz);
	float ax = abs(snapped_xz.x);
	float az = abs(snapped_xz.y);

	// Rotated coordinates for the 4 diagonal promenades (45 deg)
	float d1 = abs(snapped_xz.x - snapped_xz.y) * 0.70710678;
	float d2 = abs(snapped_xz.x + snapped_xz.y) * 0.70710678;
	float diag_dist = min(d1, d2);
	float card_dist = min(ax, az);

	bool in_plaza = r <= plaza_radius;
	bool in_cardinal = card_dist <= cardinal_half_w && r > plaza_radius;
	bool in_ring1 = r >= ring1_inner && r <= ring1_outer;
	bool in_ring2 = r >= ring2_inner && r <= ring2_outer;
	bool in_wall_walk = r >= wall_walk_inner;
	bool in_diag = diag_dist <= diagonal_half_w && r > plaza_radius && r < wall_walk_inner;

	// Non-overlapping clean curb border strips (only drawn where a road borders non-road cobbles!)
	bool is_road = in_plaza || in_cardinal || in_ring1 || in_ring2 || in_wall_walk;
	bool on_card_curb = !in_plaza && !in_ring1 && !in_ring2 && !in_wall_walk
		&& card_dist > (cardinal_half_w - curb_width) && card_dist <= cardinal_half_w;
	bool on_ring1_curb = !in_cardinal && (abs(r - ring1_inner) <= curb_width || abs(r - ring1_outer) <= curb_width);
	bool on_ring2_curb = !in_cardinal && (abs(r - ring2_inner) <= curb_width || abs(r - ring2_outer) <= curb_width);
	bool on_plaza_curb = abs(r - rune_r3) <= curb_width && !in_cardinal;

	// Luminous inlaid arcane runic rings inside Plaza del Núcleo
	bool on_rune = (abs(r - rune_r1) <= rune_width) || (abs(r - rune_r2) <= rune_width);
	float rune_pulse = 0.78 + 0.22 * sin(TIME * 2.1 - r * 0.08);

	// Priority layer composition — ZERO overlapping surfaces, ZERO Z-fighting!
	vec3 col = cobble * base_tint;
	vec3 emissive = vec3(0.0);
	float rough = 0.90;

	if (in_wall_walk) {
		col = cobble * wall_walk_tint;
	}
	if (in_diag && !is_road) {
		col = cobble * diag_tint;
	}
	if (in_ring1 || in_ring2 || in_cardinal) {
		col = cobble * avenue_tint;
		rough = 0.86;
	}
	if (in_plaza) {
		col = cobble * plaza_tint;
		rough = 0.84;
	}
	if (on_card_curb || on_ring1_curb || on_ring2_curb || on_plaza_curb) {
		col = trim * curb_tint;
		rough = 0.88;
	}
	if (on_rune) {
		col = mix(trim * 0.55, rune_cyan, 0.72);
		emissive = rune_cyan * 1.45 * rune_pulse;
		rough = 0.35;
	}

	// Subtle macro stone weathering so 1.25 km city plaza feels handcrafted, not tiled
	float macro_n = value_noise(snapped_xz * 0.025);
	col *= mix(0.94, 1.05, macro_n);

	ALBEDO = col;
	EMISSION = emissive;
	METALLIC = 0.02;
	ROUGHNESS = rough;
	SPECULAR = 0.14;
}
