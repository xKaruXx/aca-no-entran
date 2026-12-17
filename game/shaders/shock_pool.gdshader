shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// Reloj del charco, carga, segundos desde el golpe (-1 en reposo) y humedad.
instance uniform vec4 state = vec4(0.0, 0.0, -1.0, 1.0);
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float ring(vec2 p, float t) {
	float delta = abs(length(p) - 0.25 * t);
	return (1.0 - smoothstep(0.002, 0.012 + fwidth(delta), delta)) * (1.0 - t);
}

float stroke(vec2 p, vec2 a, vec2 b, float wa, float wb) {
	vec2 v = b - a;
	float u = clamp(dot(p - a, v) / dot(v, v), 0.0, 1.0);
	return length(p - a - u * v) - mix(wa, wb, u);
}

// Siete rayos quebrados, dibujados sobre el piso en una sola pasada.
float bolts(vec2 p, float angle, float t) {
	float spoke = round(angle * 7.0 / TAU);
	float a = spoke * TAU / 7.0;
	float jitter = sin(spoke * 2.7);
	vec2 q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * p;
	q.x += 0.085 * jitter;
	q.y *= sign(cos(spoke * 2.1));
	q.y += 0.035 * sin(t * 25.0 + a);
	vec2 b = vec2(0.48, -0.067);
	vec2 c = vec2(0.41, 0.068);
	float d = stroke(q, vec2(0.10, 0.0), b, 0.005, 0.034);
	d = min(d, stroke(q, b, c, 0.034, 0.026));
	return min(d, stroke(q, c, vec2(0.74, -0.036), 0.026, 0.0));
}

void fragment() {
	float time = state.x;
	float charge = state.y;
	float hit = state.z;
	vec2 p = ground / mix(0.65, 1.0, state.w);
	float angle = atan(p.y, p.x + 0.00001);
	float radius = length(p);
	float edge = length(p * vec2(1.0, 1.11)) - 0.64;
	edge += 0.067 * sin(3.0 * angle) + 0.052 * cos(5.0 * angle) + 0.03 * sin(9.0 * angle);
	edge = min(edge, length(p - vec2(0.53, -0.48)) - 0.063);
	edge = min(edge, length(p - vec2(-0.73, 0.12)) - 0.046);
	float aa = clamp(fwidth(edge), 0.009, 0.045);
	float water = 1.0 - smoothstep(-aa, aa, edge);
	float rim = 1.0 - smoothstep(0.008, 0.025 + aa, abs(edge + 0.022));
	float shine = smoothstep(0.43, 0.98, sin(angle * 4.0 + 0.27 * time));
	float waves = ring(p - vec2(-0.24, -0.13), fract(time * 0.76));
	waves += ring(p - vec2(0.19, 0.17), fract(time * 0.67 + 0.48));
	float stripe = dot(p, vec2(0.86, 0.5)) + 0.014 * sin(p.y * 30.0 + 3.0 * time);
	float gleam = smoothstep(0.9, 1.0, cos(stripe * 39.0)) * shine;
	float glints = rim * (0.22 + shine * 0.66) + waves + gleam * 0.33;
	vec3 ice = vec3(0.32, 0.75, 1.0);
	vec3 gold = vec3(1.0, 0.64, 0.09);
	float ripple = fract(time * 0.87);
	float pulse = charge * (1.0 - ripple) * (1.0 - smoothstep(0.012, 0.047, abs(radius - ripple * 0.84)));
	vec3 accent = mix(ice, gold, charge);
	ALBEDO = vec3(0.019, 0.087, 0.16) + ice * glints * 0.55;
	ROUGHNESS = 0.17;
	SPECULAR = 0.73;
	EMISSION = ice * (0.055 + 0.55 * glints) + accent * (pulse + charge * rim * 0.55);
	float alpha = water * (0.45 + glints * 0.54 + pulse * 0.55);
	if (hit >= 0.0 && hit < 0.54) {
		float d = bolts(p, angle, hit);
		float energy = (1.0 - smoothstep(0.19, 0.54, hit)) * (0.79 + 0.21 * cos(hit * 28.0));
		float stroke_width = 1.0 - smoothstep(0.001, 0.016, d);
		float spread = 1.0 - smoothstep(0.02, 0.095, d);
		float surge = 1.0 - smoothstep(0.011, 0.054, abs(radius - hit * 2.6));
		float spark = energy * max(spread, surge * water);
		EMISSION += energy * stroke_width * vec3(1.5, 1.8, 2.2) + spark * gold;
		alpha = max(alpha, spark);
	}
	ALPHA = min(1.0, alpha) * state.w * (1.0 - smoothstep(0.81, 0.83, radius));
}
