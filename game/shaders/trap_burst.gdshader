shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform bool cloud = false;
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform float glow = 0.;
instance uniform float phase = 0.;

void vertex() {
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.),
		vec4(0.,0.,1.,0.), MODELVIEW_MATRIX[3]);
}

float density(float frame, vec2 uv) {
	vec2 cell = vec2(mod(frame,6.),floor(frame/6.));
	return texture(sheet,(cell+clamp(uv,vec2(.002),vec2(.998)))/6.).a;
}

void fragment() {
	// El atlas premultiplica el color en los bordes. Solo necesitamos la densidad.
	float t = 35.*phase;
	float d = mix(density(floor(t), UV),density(ceil(t), UV),fract(t));
	ALBEDO = mix(low,high,cloud ? smoothstep(.05,.72,d) : smoothstep(.44,.94,d));
	ALPHA = (cloud ? min(.85,1.46*d) : d) * (1.-smoothstep(.90,1.,phase));
	EMISSION = glow*ALBEDO;
}

void light() {
	// Difusión a través de la harina. Sin emisión durante el apagón.
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.39+.16*max(0.,dot(LIGHT,VIEW)));
}
