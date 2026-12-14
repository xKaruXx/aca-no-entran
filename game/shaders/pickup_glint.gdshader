shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.74, 0.23);
varying float pulse;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	pulse = smoothstep(0.05, 0.96, sin(2.3 * TIME + at.x + 2.0 * at.z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= 0.64 + 0.36 * pulse;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float star = 1.0 - smoothstep(0.82, 1.0, sqrt(p.x * 1.25) + sqrt(p.y));
	ALBEDO = mix(tint, vec3(1.0), 0.32 * star);
	ALPHA = (0.46 + 0.5 * pulse) * (star + 0.16 * exp(-6.0 * dot(p,p)));
}
