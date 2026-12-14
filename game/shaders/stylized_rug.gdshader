shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 rug_base : source_color = vec3(0.847, 0.800, 0.706);
uniform vec3 rug_border : source_color = vec3(0.620, 0.553, 0.455);
uniform vec3 rug_accent : source_color = vec3(0.922, 0.878, 0.792);
uniform float border_width = 0.08;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.08;
uniform float roughness_val = 0.95;

uniform vec2 rug_size = vec2(1.0);
uniform float folds[33];
uniform bool flexible = false;
varying vec2 rug_pos;

void vertex() {
	rug_pos = VERTEX.xz;
	if(flexible){
		float t = clamp((VERTEX.z/rug_size.y+.5)*32.0 + .37*sin(VERTEX.x*3.1),0.,31.999);
		int i = int(t);
		float h = mix(folds[i],folds[i+1],fract(t));
		float slope = (folds[min(32,i+1)]-folds[max(0,i-1)])*16./rug_size.y;
		VERTEX.y += .009+h*(.69+.22*cos(VERTEX.x*1.48)+.071*sin(VERTEX.x*4.7));
		NORMAL = normalize(vec3(.28*h*sin(VERTEX.x*1.48),1.,-slope));
	}
}

void fragment() {
	// El UV de BoxMesh reparte las seis caras en un atlas.
	vec2 d = rug_size * 0.5 - abs(rug_pos);
	float edge = min(d.x, d.y) / min(rug_size.x, rug_size.y);

	float weave = sin(rug_pos.x * 118.0) * sin(rug_pos.y * 122.0) * 0.009;
	vec3 col = rug_base + vec3(weave);

	float outer_border = 1.0 - smoothstep(border_width - 0.008, border_width + 0.008, edge);
	float inner_stripe = smoothstep(border_width + 0.012, border_width + 0.018, edge)
		* (1.0 - smoothstep(border_width + 0.032, border_width + 0.038, edge));

	col = mix(col, rug_border, outer_border);
	vec2 tile = abs(fract(rug_pos / (border_width * min(rug_size.x, rug_size.y)) + 0.5) - 0.5);
	float diamonds = 1.0 - smoothstep(0.21, 0.29, tile.x + tile.y);
	col = mix(col, rug_accent, diamonds * outer_border * 0.55);
	col = mix(col, rug_accent, inner_stripe * 0.85);

	vec2 q = rug_pos / rug_size;
	vec2 knot = abs(fract(q*vec2(7.,5.)+.5)-.5);
	float medallion = 1.-smoothstep(.20,.233,knot.x+knot.y);
	float inlay = 1.-smoothstep(.107,.13,knot.x+knot.y);
	float border = 1.-smoothstep(.017,.024,abs(edge-.148));
	float motif = (medallion-inlay)*smoothstep(.145,.16,edge);
	col = mix(col,rug_border,motif*.22+border*.29);
	// Rosetón tejido y guardas escalonadas. Se deforman junto al paño.
	if (flexible || min(rug_size.x,rug_size.y) > 1.35) {
		vec2 u = flexible ? q*vec2(1.14,1.) : rug_pos/min(rug_size.x,rug_size.y);
		float a = atan(u.y,u.x+.0001);
		float radius = length(u);
		float crest = radius + .017*cos(8.*a)+.005*cos(16.*a);
		vec3 thread = vec3(.078,.165,.164);
		float central = 1.-smoothstep(.202,.207,crest);
		float petal = 1.-smoothstep(.021,.028,abs(radius-.105-.042*cos(8.*a)));
		vec3 med = mix(rug_border,thread,1.-smoothstep(.159,.166,crest));
		med = mix(med,rug_accent,petal*.58+.38*(1.-smoothstep(.005,.011,abs(crest-.183))));
		med = mix(med,rug_base,1.-smoothstep(.026,.035,radius));
		col = mix(col,med,central*.70);
		float hem = 1.-smoothstep(.005,.011,abs(edge-.10));
		col = mix(col,thread,hem*.73);
		float fray = sin(rug_pos.y*198.+sin(39.*rug_pos.y));
		if (d.x < .065 && d.y > .033) {
			if (d.x < .024+.014*fray) discard;
			col = rug_accent*(.71+.18*fray);
		}
	}
	float close = 1.-smoothstep(.004,.023,length(fwidth(rug_pos)));
	float nap = sin(rug_pos.y*179.+.44*sin(rug_pos.x*94.));
	float tuft = fract(sin(dot(floor(rug_pos*89.),vec2(75.2,117.4)))*14156.);
	col *= .985+.026*sin(rug_pos.x*19.+rug_pos.y*13.)+close*(.095*(tuft-.5)+.049*nap);
	col += rug_accent*.074*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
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
