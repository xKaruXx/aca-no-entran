shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 wall_color : source_color = vec3(0.91, 0.863, 0.776);
uniform vec3 baseboard_color : source_color = vec3(0.431, 0.286, 0.188);
uniform vec3 trim_color : source_color = vec3(0.851, 0.804, 0.722);
uniform float baseboard_height = 0.24;
uniform float wall_top_y = 3.2;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.10;
uniform float roughness_val = 0.88;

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
	float plaster = smooth_noise((v_world_pos.xz + v_world_pos.xy) * 1.8);
	vec3 col = wall_color * mix(0.95, 1.03, plaster);

	float bb_mask = 1.0 - smoothstep(baseboard_height - 0.015, baseboard_height + 0.015, v_world_pos.y);
	float bb_lip = smoothstep(baseboard_height - 0.03, baseboard_height - 0.01, v_world_pos.y)
		* (1.0 - smoothstep(baseboard_height - 0.005, baseboard_height + 0.015, v_world_pos.y));
	vec3 bb = mix(baseboard_color, baseboard_color * 1.18, bb_lip);
	col = mix(col, bb, bb_mask);

	float y = v_world_pos.y;
	vec2 uv = vec2(v_world_pos.x+v_world_pos.z,y);
	vec2 tile = uv*vec2(2.38,2.03);
	tile.x += .5*mod(floor(tile.y),2.);
	vec2 petal = abs(fract(tile)-.5);
	float flower = length(vec2(petal.x-.099,petal.y-.091)*vec2(1.31,1.));
	float stamp = (1.-smoothstep(.062,.092,flower))+.55*(1.-smoothstep(.011,.024,abs(petal.x+petal.y-.307)));
	col *= 1.-stamp*.072*smoothstep(1.02,1.15,y);
	col *= .98+.039*smooth_noise(uv*39.);
	float trim = 1.-smoothstep(.009,.023,abs(y-.976));
	float molding = 1.-smoothstep(.033,.046,abs(y-.946));
	float groove = abs(fract((v_world_pos.x+v_world_pos.z)*4.)-.5);
	float inset = 1.-smoothstep(.007,.028,groove);
	vec3 wainscot = mix(col,baseboard_color,.18)*(.972-.16*inset+.026*sin(groove*6.28));
	col = mix(col,wainscot,step(.225,y)*step(y,.931));
	col = mix(col,mix(trim_color,baseboard_color,.39),molding);
	col = mix(col,trim_color,trim*.78);
	col *= .77+.23*smoothstep(0.,.64,y);
	float top_band = smoothstep(wall_top_y - 0.14, wall_top_y - 0.10, v_world_pos.y);
	col = mix(col, trim_color, top_band * 0.65);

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
