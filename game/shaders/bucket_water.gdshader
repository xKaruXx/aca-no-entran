shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// UV.y guarda la salida del agua del balde. El reflejo viaja con la misma
// porción de agua, incluso si se abre el cuaderno a mitad de la caída.
void fragment() {
	float edge = pow(max(0.0, 1.0 - abs(dot(VIEW, NORMAL))), 2.3);
	float wave = UV.x * 3.0 + 2.2 * sin(17.0 * UV.y) + UV.y * 31.0;
	float streak = smoothstep(0.89, 0.99, cos(wave)) * smoothstep(-0.5, 0.9, sin(UV.x + 53.0 * UV.y));
	float foam = clamp(0.75 * streak + 0.69 * edge + 0.64 * COLOR.r, 0.0, 1.0);
	vec3 water = mix(vec3(0.018, 0.37, 0.69), vec3(0.68, 0.96, 1.0), foam);
	ALBEDO = water;
	EMISSION = water * (0.28 + foam * 0.63);
	ROUGHNESS = 0.16;
	SPECULAR = 0.38;
	ALPHA = (0.31 + foam * 0.65) * (FRONT_FACING ? 1.0 : 0.49);
}
