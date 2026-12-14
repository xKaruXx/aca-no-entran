shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 albedo_color : source_color = vec3(0.8, 0.8, 0.8);
uniform float roughness_val = 0.78;
uniform float variation_strength = 0.05;
uniform vec3 emission_color : source_color = vec3(1.0, 0.82, 0.48);
uniform float emission_strength = 0.0;
uniform float toon_bands = 3.0;
uniform float rim_strength = 0.14;

varying vec3 v_world_pos;
varying vec3 local_pos;
varying vec3 local_normal;
uniform int finish = 0;
instance uniform float breeze = 0.0;
instance uniform vec4 cushion = vec4(0.);
instance uniform bool stairwell = false;
instance uniform int wind_mode = 0;
uniform float textile = 0.0;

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
	local_pos = VERTEX;
	local_normal = NORMAL;
	if (finish == 2 && cushion.w > .0001) {
		vec2 offset = VERTEX.xz-cushion.xy;
		float pressure = cushion.w*(1.-smoothstep(.02,cushion.z,length(offset)));
		float pad = smoothstep(.20,.42,VERTEX.y);
		VERTEX.y -= pressure*pad;
		VERTEX.xz += offset*pressure*pad*.69;
		NORMAL = normalize(NORMAL-vec3(offset.x,0.,offset.y)*pressure*8.*pad*max(0.,NORMAL.y));
	}
	if (wind_mode != 0) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
		float gust = .61*sin(1.83*TIME+world.x*.88+world.z*.41)+.27*sin(TIME*3.7+world.x*1.8)+.12*sin(TIME*5.2+world.z);
		if (wind_mode == 1 && finish == 2) {
			float hem = 1.-smoothstep(.95,1.71,VERTEX.y);
			VERTEX.z += .149*hem*gust;
			VERTEX.y += .027*hem*gust*gust;
		} else if (wind_mode == 2 && finish == 2) {
			float drop = 1.94+.31*pow(abs(VERTEX.x)/1.5,2.)-VERTEX.y;
			VERTEX.z += .18*gust*max(drop,0.);
		} else if (wind_mode == 3 && finish == 3) {
			VERTEX.x += .023*gust*smoothstep(.41,1.8,VERTEX.y);
		}
	}
	if (breeze > .001) {
		// La barra y las anillas quedan fijas. Los pliegues se abren desde abajo.
		float hem = 1.-smoothstep(.51,2.5,VERTEX.y);
		float phase = 2.9*TIME + 3.1*VERTEX.y + VERTEX.x;
		float wave = breeze * hem * (.64+.28*sin(phase)+.08*sin(phase*2.+11.*VERTEX.x));
		VERTEX.z += wave*.32;
		VERTEX.y += wave*wave*.077;
		VERTEX.x += sign(VERTEX.x)*wave*.108;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = smooth_noise((local_pos.xz + local_pos.xy) * 2.5);
	vec3 axis = abs(local_normal);
	vec2 p = axis.y > .6 ? local_pos.xz : vec2(local_pos.x+local_pos.z,local_pos.y);
	float shade = mix(1.0 - variation_strength, 1.0 + variation_strength, n);
	float tooth = smooth_noise(p * 42.);
	float relief = 0.;
	if(finish == 1){
		float warp = smooth_noise(p*vec2(2.,5.)+n*.6);
		float grain = smooth_noise(vec2(p.x*1.7,p.y*32.+warp*2.));
		float cut = sin(p.y*101.+warp*16.+n*5.);
		float pore = smooth_noise(vec2(p.x*6.,p.y*152.+grain*3.));
		relief = .0013*grain + .00041*cut;
		shade *= .78+.31*grain+.12*tooth+(.092*cut+.20*(pore-.5))*(1.-smoothstep(.012,.047,fwidth(p.y)));
	} else if(finish == 2){
		float weave = sin(p.x*132.)*sin(p.y*116.);
		float close = 1.-smoothstep(.007,.028,length(fwidth(p)));
		relief = (.00083*weave+.0011*tooth)*close;
		shade *= .86+.23*tooth+.072*weave*close+.035*n;
		if (textile>.5) {
			vec2 line = abs(fract(vec2(p.x+p.y,p.x-p.y)*4.75)-.5);
			float plaid = (1.-smoothstep(.025,.08,min(line.x,line.y)));
			shade *= 1.+plaid*.25;
		}
	} else if(finish == 3){
		float leaf = smooth_noise(p*21.+n*5.);
		shade *= (.74+.43*leaf+.14*tooth)*(.92+.24*local_normal.y);
	} else {
		shade *= .91+tooth*.18;
	}
	if (finish == 1 || finish == 2) {
		// Relieve en el espacio de vista, sin exigir UV en las piezas de Blender.
		vec3 a = dFdx(VERTEX);
		vec3 b = dFdy(VERTEX);
		vec3 x = cross(b,NORMAL);
		vec3 y = cross(NORMAL,a);
		float det = dot(a,x);
		vec3 grad = (x*dFdx(relief)+y*dFdy(relief))*sign(det)/max(.0000001,abs(det));
		NORMAL = normalize(NORMAL-clamp(grad,vec3(-.15),vec3(.15)));
	}
	float ink = 1.0 - 0.24*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO = albedo_color * shade * ink;
	if (finish==2) {
		float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		ALBEDO = mix(ALBEDO,vec3(.91,.76,.61),edge*.13);
	}
	if (stairwell) {
		// La luz del descanso va desapareciendo a medida que baja el tramo.
		ALBEDO *= mix(.17,1.,smoothstep(-1.23,-.07,v_world_pos.y));
	}
	ROUGHNESS = roughness_val;
	EMISSION = emission_color * emission_strength;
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

	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (cel + rim) * .87;
	float highlight = pow(max(dot(NORMAL,normalize(LIGHT+VIEW)),0.),24.);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * highlight * (1.-roughness_val) * .12;
}
