shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform vec3 weather = vec3(0.0);
uniform float rainfall = 1.0;
varying vec2 floor_pos;

vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(91.7, 26.8)), dot(p, vec2(231.9, 71.1)))) * 4343.32);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell).x, hash(cell + vec2(1,0)).x, u.x),
		mix(hash(cell + vec2(0,1)).x, hash(cell + 1.0).x, u.x), u.y);
}

void vertex(){
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = floor_pos * vec2(0.76, 1.9);
	float pool = smoothstep(0.42, 0.54, noise(p) * 0.72 + noise(p * 3.8) * 0.28);
	vec2 tile = floor_pos * 1.74;
	vec2 seed = hash(floor(tile));
	float cycle = weather.x * (0.75 + seed.x * 0.86) + seed.y;
	vec2 origin = hash(floor(tile) + floor(cycle) * vec2(1.26, 3.13));
	float t = min(1.0, fract(cycle) * 1.48);
	float d = length(fract(tile) - 0.5 + (origin - 0.5) * 0.43);
	float rim = (1.0 - smoothstep(0.006, 0.022 + fwidth(d), abs(d - t * 0.27))) * (1.0 - t);
	rim *= (0.28 + 0.72 * pool) * rainfall;
	float edge = smoothstep(0.0, 0.03, min(min(UV.x, UV.y), min(1.0 - UV.x, 1.0 - UV.y)));
	float reflection = 1.0 - abs(dot(VIEW, NORMAL));
	ALBEDO = vec3(0.016, 0.04, 0.08);
	ROUGHNESS = mix(0.14, 0.35, rim);
	SPECULAR = 0.75;
	EMISSION = vec3(0.13, 0.21, 0.38) * (0.08 + reflection * 0.39 + rim + weather.z * 0.72);
	ALPHA = edge * (pool * 0.57 + rim * 0.34);
}
