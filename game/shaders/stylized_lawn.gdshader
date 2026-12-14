shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 color_a : source_color = vec3(0.145, 0.251, 0.165);
uniform vec3 color_b : source_color = vec3(0.110, 0.196, 0.125);
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.08;
uniform bool garden = false;
uniform float roughness_val = 0.94;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float patch_n = smooth_noise(v_world_pos.xz * 0.75);
	float blades = smooth_noise(v_world_pos.xz * 7.5);
	vec3 col = mix(color_a, color_b, patch_n) * mix(0.92, 1.08, blades);
	if(garden){
		vec2 p=v_world_pos.xz;
		col *= .84+.28*hash21(floor(p*83.))+.095*sin(4.*p.x);
		float drift = .17*sin(p.y*2.6);
		vec2 stones = vec2(p.x-4.5+drift,(p.y-16.)/.69);
		float n=hash21(vec2(floor(stones.y),.31));
		float d=length(vec2(stones.x*.84,fract(stones.y)-.5));
		float rough=blades*.058+.021*sin(17.*p.x);
		float path=(1.-smoothstep(.417,.446,d+rough))*(1.-smoothstep(19.85,20.,p.y));
		vec3 rock=mix(vec3(.26,.196,.15),vec3(.46,.37,.27),n);
		rock *= .82+.31*blades-.37*smoothstep(.294,.421,d+rough);
		col=mix(col,rock,path);
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float scaled = ndl * toon_bands;
	float band_idx = floor(scaled);
	float band_frac = smoothstep(0.35, 0.65, fract(scaled));
	float banded = (band_idx + band_frac) / toon_bands;
	float cel = mix(banded, ndl, 0.40);

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0) * smoothstep(0.15, 0.65, ndl) * rim_strength;

	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (cel + rim);
}
