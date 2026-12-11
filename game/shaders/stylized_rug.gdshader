shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 rug_base : source_color = vec3(0.847, 0.800, 0.706);
uniform vec3 rug_border : source_color = vec3(0.620, 0.553, 0.455);
uniform vec3 rug_accent : source_color = vec3(0.922, 0.878, 0.792);
uniform float border_width = 0.08;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.08;
uniform float roughness_val = 0.95;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = min(UV, 1.0 - UV);
	float edge = min(d.x, d.y);

	float weave = sin(v_world_pos.x * 46.0) * sin(v_world_pos.z * 46.0) * 0.025;
	vec3 col = rug_base + vec3(weave);

	float outer_border = 1.0 - smoothstep(border_width - 0.008, border_width + 0.008, edge);
	float inner_stripe = smoothstep(border_width + 0.012, border_width + 0.018, edge)
		* (1.0 - smoothstep(border_width + 0.032, border_width + 0.038, edge));

	col = mix(col, rug_border, outer_border);
	col = mix(col, rug_accent, inner_stripe * 0.85);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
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
