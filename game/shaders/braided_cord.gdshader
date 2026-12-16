shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 flax : source_color = vec3(0.91, 0.64, 0.28);
uniform vec2 near_side = vec2(0., -1.);
uniform float unwind = 0.;
varying vec2 radial;

void vertex() {
	radial = normalize(VERTEX.xz);
}

void fragment() {
	// El cabo se suelta por detrás. La última sección queda entre las manos.
	if (unwind > 0. && dot(normalize(radial), near_side) < -cos(PI * unwind)) {
		discard;
	}
	float twist = TAU * (UV.x * 36.0 + UV.y * 3.0);
	float strength = 1.0 - smoothstep(1.1, 3.1, fwidth(twist));
	float groove = pow(0.5 + 0.5 * cos(twist), 3.0) * strength;
	ALBEDO = flax * (1.0 - 0.43 * groove);
	ROUGHNESS = 0.87;
	NORMAL_MAP = vec3(0.5 + 0.21 * sin(twist) * strength, 0.5 - 0.1 * sin(twist) * strength, 1.);
}
