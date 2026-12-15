shader_type spatial;
render_mode depth_draw_never, blend_mix;

uniform vec2 weather;
uniform float lifetime = 7.5;
varying vec2 sole;
varying float amount;
varying float shoe;

void vertex() {
	shoe = INSTANCE_CUSTOM.z;
	sole = VERTEX.xz * 2.0;
	float age = (weather.x - INSTANCE_CUSTOM.x) / lifetime;
	amount = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.18, 1.0, age));
	if (amount <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

float oval(vec2 p, vec2 size) {
	return length(p / size) - 1.0;
}

float join_shapes(float a, float b) {
	float f = max(0.32 - abs(a - b), 0.0);
	return min(a, b) - f * f * 0.78125;
}

void fragment() {
	vec2 p = sole;
	float tread = 1.0;
	float d;
	if (abs(shoe) < 0.5) {
		// Almohadilla central y cuatro dedos.
		p.x = abs(p.x);
		d = oval(p - vec2(0.13, -0.35), vec2(0.42, 0.36));
		d = min(d, oval(p - vec2(0.255, 0.54), vec2(0.191, 0.289)));
		d = min(d, oval(p - vec2(0.69, 0.243), vec2(0.172, 0.249)));
	} else {
		p.x *= shoe;
		float heel = oval(p - vec2(0.06, -0.53), vec2(0.56, 0.39));
		float toe = oval(p - vec2(-0.055, 0.34), vec2(0.72, 0.58));
		float arch = oval(p - vec2(0.26, -0.12), vec2(0.39, 0.47));
		d = join_shapes(join_shapes(heel, arch), toe);
		// El dibujo de la suela se pierde a distancia para evitar el parpadeo.
		float cut = fract((p.y - abs(p.x) * 0.16) * 4.7);
		tread -= (1.0 - smoothstep(0.035, 0.15, fwidth(p.y))) *
			(1.0 - smoothstep(0.0, 0.16, abs(cut - 0.5))) * 0.77;
	}
	float blur = clamp(fwidth(d) * 0.52, 0.038, 0.5);
	float edge = smoothstep(-0.32 - blur, 0.0, d);
	float shine = edge * (0.39 + 0.38 * p.y) + 0.44 * weather.y;
	ALBEDO = vec3(0.012, 0.031, 0.053);
	EMISSION = vec3(0.105, 0.216, 0.31) * (0.19 + shine);
	ROUGHNESS = 0.16;
	SPECULAR = 0.7;
	ALPHA = (1.0 - smoothstep(-blur, blur + 0.09, d)) * amount * tread * 0.82;
}
