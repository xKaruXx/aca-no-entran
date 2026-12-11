shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 brick_a : source_color = vec3(0.553, 0.302, 0.235);
uniform vec3 brick_b : source_color = vec3(0.451, 0.235, 0.180);
uniform vec3 mortar_color : source_color = vec3(0.722, 0.663, 0.596);
uniform float brick_width = 0.42;
uniform float brick_height = 0.18;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.12;
uniform float roughness_val = 0.90;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_world_normal);
	float horiz = (an.z >= an.x) ? v_world_pos.x : v_world_pos.z;
	if (an.y > 0.7) {
		horiz = v_world_pos.x + v_world_pos.z * 0.5;
	}

	float row = floor(v_world_pos.y / brick_height);
	float stagger = mod(row, 2.0) * 0.5;
	float bx = (horiz / brick_width) + stagger;
	float by = v_world_pos.y / brick_height;

	vec2 brick_id = vec2(floor(bx), row);
	vec2 f = fract(vec2(bx, by));

	float mortar_x = smoothstep(0.0, 0.055, f.x) * (1.0 - smoothstep(0.945, 1.0, f.x));
	float mortar_y = smoothstep(0.0, 0.09, f.y) * (1.0 - smoothstep(0.91, 1.0, f.y));
	float brick_mask = mortar_x * mortar_y;

	float tone = hash21(brick_id);
	vec3 col = mix(brick_a, brick_b, tone);
	ALBEDO = mix(mortar_color, col, brick_mask);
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
