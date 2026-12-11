shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 color_a : source_color = vec3(0.62, 0.435, 0.278);
uniform vec3 color_b : source_color = vec3(0.522, 0.353, 0.212);
uniform vec3 grout_color : source_color = vec3(0.29, 0.192, 0.118);
uniform float plank_length = 1.6;
uniform float plank_width = 0.26;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.14;
uniform float roughness_val = 0.72;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float row = floor(v_world_pos.z / plank_width);
	float row_offset = fract(sin(row * 17.31) * 43758.5453) * 0.65;
	float px = (v_world_pos.x / plank_length) + row_offset;
	float pz = v_world_pos.z / plank_width;

	vec2 cell_id = vec2(floor(px), row);
	vec2 f = fract(vec2(px, pz));

	float tone = hash21(cell_id);
	vec3 base_col = mix(color_a, color_b, tone);

	float grain = sin(v_world_pos.x * 12.0 + sin(v_world_pos.z * 28.0 + tone * 6.28) * 1.4) * 0.5 + 0.5;
	base_col *= mix(0.93, 1.06, grain);

	float seam_x = smoothstep(0.0, 0.018, f.x) * (1.0 - smoothstep(0.982, 1.0, f.x));
	float seam_z = smoothstep(0.0, 0.055, f.y) * (1.0 - smoothstep(0.945, 1.0, f.y));
	float plank_mask = seam_x * seam_z;

	ALBEDO = mix(grout_color, base_col, plank_mask);
	ROUGHNESS = roughness_val;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float scaled = ndl * toon_bands;
	float band_idx = floor(scaled);
	float band_frac = smoothstep(0.35, 0.65, fract(scaled));
	float banded = (band_idx + band_frac) / toon_bands;
	float cel = mix(banded, ndl, 0.40);

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.15, 0.65, ndl) * rim_strength;

	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (cel + rim);
}
