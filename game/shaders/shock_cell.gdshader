shader_type spatial;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Esmalte azul, costuras de latón y un relámpago estampado en el frente.
	vec3 blue = vec3(0.015, 0.21, 0.42);
	vec3 ink = vec3(0.006, 0.021, 0.086);
	vec3 brass = vec3(0.98, 0.46, 0.068);
	vec3 ivory = vec3(1.0, 0.89, 0.48);
	float x = local.x;
	vec3 paint = mix(blue, vec3(0.023, 0.58, 0.68), smoothstep(-0.08, 0.07, local.y));
	float border = abs(x + 0.016);
	paint = mix(paint, ink, smoothstep(0.078, 0.087, border));
	paint = mix(paint, brass, smoothstep(0.113, 0.12, border));
	paint = mix(paint, ivory, 1.0 - smoothstep(0.002, 0.007, abs(border - 0.101)));
	paint = mix(paint, vec3(0.98, 0.095, 0.034), smoothstep(0.144, 0.155, x));
	vec2 p = (local.xy + vec2(0.016, 0.0)) / 0.062;
	float skew = p.x - p.y * 0.67;
	float d = abs(skew + sign(p.y) * 0.26) - 0.30;
	d = min(d, max(abs(p.y) - 0.133, abs(skew) - 0.55));
	d = max(d, abs(p.y) - 1.0);
	float aa = clamp(fwidth(p.x) * 0.54, 0.03, 0.25);
	float mark = 1.0 - smoothstep(-aa, aa, d);
	paint = mix(paint, ink, 1.0 - smoothstep(0.105, 0.105 + aa, d));
	paint = mix(paint, ivory, mark);
	ALBEDO = paint;
	METALLIC = 0.48 * smoothstep(0.114, 0.12, border);
	ROUGHNESS = 0.27;
	EMISSION = paint * (0.42 + 0.75 * mark);
}
