shader_type spatial;
render_mode depth_draw_never;

uniform float wet;
uniform float height;
varying float level;

void vertex() {
	level = (MODEL_MATRIX * vec4(VERTEX, 1.)).y / max(.1, height);
}

void fragment() {
	// La tela mojada se oscurece en los hombros y refleja las linternas.
	float edge = .42 + .06 * sin(UV.x * 140.) * cos(UV.y * 93.);
	ALBEDO = vec3(.013, .056, .11);
	ROUGHNESS = .16;
	SPECULAR = .85;
	ALPHA = .33 * wet * smoothstep(edge - .12, edge + .27, level);
}
