shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;

// El reloj se detiene al abrir el cuaderno. La espuma se dibuja por encima
// del agua de lluvia y deja ver las ondas que hay debajo.
uniform int layer = 0;
instance uniform vec4 state = vec4(0.0);
varying vec2 ground;

void vertex() {
	if (layer == 0) {
		float t = mix(state.w, state.z, VERTEX.y + 0.5);
		float wave = sin(19.0 * t - 38.0 * state.x);
		float width = 0.032 + 0.042 * t + 0.094 * smoothstep(0.86, 1.0, t);
		VERTEX.xz *= width * (1.0 + 0.13 * wave + 0.1 * cos(3.0 * TAU * UV.x + wave));
		VERTEX.y = t * state.y;
		VERTEX.z += (0.32 + 0.4 * smoothstep(0.48, 0.97, state.x)) * t * (1.0 - t);
		UV.y = t;
	}
	ground = VERTEX.xz;
}

vec4 foam(vec2 point) {
	vec2 p = point / vec2(1.0, 1.18);
	float angle = atan(p.y, p.x + 0.00001);
	float edge = length(p) - 0.95 + 0.049 * sin(5.0 * angle) + 0.036 * cos(9.0 * angle);
	float aa = clamp(fwidth(edge), 0.008, 0.065);
	float body = 1.0 - smoothstep(-aa, aa, edge);
	float rim = 1.0 - smoothstep(0.012, 0.029 + aa, abs(edge + 0.033));
	float age = max(0.0, state.x);
	float d = length(point - state.zw) - age * 1.75;
	float ripple = exp(-9.0 * d * d - 2.6 * age) * smoothstep(0.0, 0.09, age);
	float stripe = p.y * 3.0 + p.x * 1.9 + 0.32 * sin(9.0 * p.x + age * 1.5);
	float glint = smoothstep(0.88, 1.0, sin(stripe * 8.0)) * smoothstep(0.0, 0.9, cos(stripe));

	// Pequeñas coronas de burbujas agrupadas en el borde.
	vec2 grid = p * vec2(10.0, 12.0) + 0.42 * sin(p.yx * 6.0);
	float seed = fract(sin(dot(floor(grid), vec2(29.9, 11.1))) * 4358.2);
	float radius = length(fract(grid) - 0.5);
	float bubbles = (1.0 - smoothstep(0.02, 0.24, abs(radius - seed * 0.36)))
		* smoothstep(-0.39, -0.12, edge) * (1.0 - smoothstep(-0.03, 0.045, edge));
	float shine = clamp(0.67 * rim + 0.92 * bubbles + 0.29 * glint + ripple * smoothstep(0.0, 1.0, cos(d * 32.0)), 0.0, 1.0);
	vec3 gel = mix(vec3(0.014, 0.29, 0.39), vec3(0.57, 1.0, 0.92), shine);
	return vec4(gel, max(bubbles, body * (0.49 + 0.48 * shine)) * state.y);
}

void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.1);
	vec4 tint;
	float glow;
	if (layer == 0) {
		float line = 4.0 * TAU * UV.x + sin(UV.y * 6.0 - state.x * 14.0);
		float streaks = smoothstep(0.62, 1.0, cos(line)) * smoothstep(-0.6, 0.9, sin(UV.y * 15.0 - state.x * 44.0));
		float white = clamp(edge + 0.74 * streaks + 0.77 * smoothstep(0.86, 1.0, UV.y), 0.0, 1.0);
		tint = vec4(mix(vec3(0.02, 0.53, 0.84), vec3(0.75, 1.0, 1.0), white), 0.5 + 0.48 * white);
		glow = 0.39 + white * 0.37;
	} else if (layer == 1) {
		tint = foam(ground);
		glow = 0.13 + 0.23 * tint.r;
	} else {
		float shine = 1.0 - smoothstep(0.13, 0.42, length(NORMAL.xy - vec2(-0.32, 0.45)));
		vec3 sheen = mix(vec3(0.12, 0.72, 0.97), vec3(0.9, 0.53, 0.89), 0.5 + 0.5 * NORMAL.y);
		vec3 bead = mix(vec3(0.06, 0.56, 0.94), sheen, COLOR.r);
		float bright = clamp(shine + edge + 0.35 * COLOR.g, 0.0, 1.0);
		tint = vec4(mix(bead, vec3(0.93, 1.0, 1.0), bright), mix(0.92, 0.14 + 0.8 * bright, COLOR.r));
		glow = 0.27 + 0.39 * bright;
	}
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * glow;
	ALPHA = tint.a * (FRONT_FACING ? 1.0 : 0.38);
}
