shader_type spatial;
varying vec3 local;
void vertex() {
	local = VERTEX;
}

float hash(vec3 p) {
	p = fract(p*.1031);
	p += dot(p,p.zxy+33.33);
	return fract((p.x+p.y)*p.z);
}

float noise3(vec3 x) {
	vec3 p = floor(x);
	vec3 f = smoothstep(vec3(0.),vec3(1.),fract(x));
	vec3 i = vec3(1.,0.,0.);
	return mix(mix(mix(hash(p),hash(p+i.xyy),f.x),
		mix(hash(p+i.yxy),hash(p+i.xxy),f.x),f.y),
		mix(mix(hash(p+i.yyx),hash(p+i.xyx),f.x),
		mix(hash(p+i.yxx),hash(p+vec3(1.)),f.x),f.y),f.z);
}

void fragment() {
	float dirt = noise3(local*5.)*.7 + noise3(local*22.)*.2 + noise3(local*131.)*.1;
	float scuff = dirt+.19*(1.-smoothstep(.42,1.06,local.y));
	vec3 body = mix(vec3(.049,.079,.137),vec3(.15,.193,.24),dirt);
	float rust = smoothstep(.778,.802,scuff);
	ALBEDO = mix(body,vec3(.158,.059,.027),rust);
	ROUGHNESS = .44 + .42*rust;
	METALLIC = .23*(1.-rust);
}
