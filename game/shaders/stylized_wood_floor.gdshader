shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 color_a : source_color = vec3(0.62, 0.435, 0.278);
uniform vec3 color_b : source_color = vec3(0.522, 0.353, 0.212);
uniform vec3 grout_color : source_color = vec3(0.29, 0.192, 0.118);
uniform bool parquet = false;
uniform float plank_length = 1.6;
uniform float plank_width = 0.26;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.14;
uniform float roughness_val = 0.72;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wood = v_world_pos.xz;
	// Damero de roble de cuatro tablillas alternadas por bloque.
	vec2 block = floor(wood/.884);
	bool sideways = parquet && mod(block.x+block.y,2.)>.5;
	if(sideways) wood = wood.yx;
	float row = floor(wood.y / (parquet ? .221 : plank_width));
	float row_offset = fract(sin(row * 17.31) * 43758.5453) * 0.65;
	float px = parquet ? wood.x/.884 : (wood.x/plank_length)+row_offset;
	float pz = wood.y/(parquet ? .221 : plank_width);

	vec2 cell_id = vec2(floor(px), row);
	vec2 f = fract(vec2(px, pz));

	float tone = hash21(cell_id);
	vec3 base_col = mix(color_a, color_b, .16+.68*tone);

	float grain = sin(wood.x * 12.0 + sin(wood.y * 28.0 + tone * 6.28) * 1.4) * 0.5 + 0.5;
	float fiber = sin(wood.y*141.+grain*4.+tone*6.+sin(wood.x*2.5)*1.35);
	base_col *= mix(.94,1.04,grain)+.038*fiber*(1.-smoothstep(.008,.034,fwidth(wood.y)));

	// Las vetas rodean el nudo en una posición diferente por tablón.
	vec2 knot = vec2((f.x-.18-.64*tone)*5.1,f.y-.47+.14*sin(tone*63.));
	float radius = length(knot);
	float curl = sin(38.*radius+grain*2.+tone*4.);
	float fine = 1.-smoothstep(.02,.09,fwidth(radius));
	base_col *= 1.-(.058+.074*curl)*fine*(1.-smoothstep(.05,.37,radius));
	base_col *= 1.-.28*(1.-smoothstep(.022,.073,radius));
	float seam_x = smoothstep(0.0, 0.018, f.x) * (1.0 - smoothstep(0.982, 1.0, f.x));
	float seam_z = smoothstep(0.0, 0.055, f.y) * (1.0 - smoothstep(0.945, 1.0, f.y));
	float plank_mask = seam_x * seam_z;
	vec2 bevel = sign(f-.5)*(1.-vec2(seam_x,seam_z));
	if (sideways) bevel = bevel.yx;
	float detail = 1.-smoothstep(.009,.036,length(fwidth(v_world_pos.xz)));
	NORMAL = normalize(NORMAL+(mat3(VIEW_MATRIX)*vec3(bevel.x,0.,bevel.y))*.21*detail);

	ALBEDO = mix(mix(grout_color,base_col,.52), base_col, plank_mask);
	ROUGHNESS = clamp(roughness_val+.065*(tone-.5)+.14*(1.-plank_mask),.1,1.);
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
	float varnish = pow(max(0.,dot(normalize(LIGHT+VIEW),NORMAL)),19.);
	SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*.025*varnish;
}
