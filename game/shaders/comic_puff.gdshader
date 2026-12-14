shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float opacity = 0.0;
uniform vec3 tint : source_color = vec3(0.65, 0.87, 0.24);

void vertex() {
	// Quad de frente a la cámara, conservando su escala en el mundo.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(size,0.,0.,0.), vec4(0.,size,0.,0.),
			vec4(0.,0.,size,0.), MODELVIEW_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p - vec2(-0.08, -0.19)) - 0.51;
	d = min(d, length(p - vec2(-0.47, 0.13)) - 0.39);
	d = min(d, length(p - vec2(0.43, 0.08)) - 0.42);
	d = min(d, length(p - vec2(0.06, 0.28)) - 0.38);
	d = min(d, length(p - vec2(0.60, -0.58)) - 0.105);
	float aa = max(fwidth(d), 0.01);
	float inside = 1.0 - smoothstep(-0.09 - aa, -0.09 + aa, d);
	float highlight = 1.0 - smoothstep(-0.18, -0.04, p.y + length(p + vec2(0.12, 0.13)));
	ALBEDO = mix(tint * 0.20, tint * (0.74 - p.y * 0.38) + vec3(highlight * 0.44), inside);
	ALPHA = (1.0 - smoothstep(-aa, aa, d)) * opacity * (1.0 - 0.42 * inside);
}
