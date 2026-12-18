shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D cutout : filter_linear, repeat_disable;
uniform vec3 state = vec3(0.0); // cierre, luz, reloj
uniform vec4 joints = vec4(0.0); // cuello, codo, muñeca, torso
uniform vec3 origin = vec3(0.0,1.4,1.0);
instance uniform float side = 1.0;
varying vec2 sheet;
varying float pleat;

void vertex() {
	float v = UV.y;
	// El dobladillo sigue al tirador con algo de retraso. La tela se
	// recoge detrás de los dos cortinados del modelo del living.
	float pull = state.x - v * 0.13 * sin(PI * state.x);
	float start = mix(1.295, -0.012, pull);
	float x = mix(start, 1.35, UV.x);
	float breeze = state.y * v * sin(3.4 * state.z + 4.0 * v + 1.3 * side);
	pleat = TAU * 5.0 * UV.x + 0.56 * v + 0.33 * breeze;
	float fold = sin(pleat) + 0.14 * cos(2.0 * pleat);
	float y = 2.526 - 1.908 * v - 0.023 * sin(PI * UV.x) + 0.014 * fold * v;
	float z = mix(0.291,0.155,smoothstep(0.95,1.28,x));
	z += (0.016 + 0.019*smoothstep(0.32,1.08,x)) * fold + 0.042*breeze;
	z += side * 0.009;
	VERTEX = vec3(x * side,y,z);
	sheet = VERTEX.xy;
}

vec2 local_point(vec2 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(c*p.x + s*p.y,c*p.y - s*p.x);
}

float ink(vec2 p) {
	vec4 texel = texture(cutout,p/768.0);
	return texel.r * texel.a;
}

// Pequeña penumbra que preserva el recorte de los lentes y los puños.
float puppet(vec2 p, vec4 bounds, float blur) {
	vec2 uv = clamp(p,bounds.xy,bounds.zw);
	vec2 d = vec2(blur,0.0);
	return ink(uv)*0.36 + 0.16*(ink(uv-d.xy)+ink(uv+d.xy)+ink(uv-d.yx)+ink(uv+d.yx));
}

float projection(vec2 pos) {
	vec2 p = local_point((pos - origin.xy)*vec2(295.0,-317.0)/origin.z,joints.w);
	float blur = clamp(0.36*fwidth(p.y),2.2,4.0);
	float mask = puppet(p+vec2(340.0,355.0),vec4(7.0,305.0,755.0,761.0),blur);
	vec2 face = local_point(p-vec2(0.0,-47.0),joints.x);
	mask = max(mask,puppet(face+vec2(150.0,265.0),vec4(7.0,6.0,290.0,294.0),blur));
	vec2 arm = local_point(p-vec2(252.0,111.0),joints.y);
	mask = max(mask,puppet(arm+vec2(375.0,238.0),vec4(310.0,8.0,435.0,289.0),blur));
	vec2 hand = local_point(arm+vec2(0.0,188.0),joints.z);
	return max(mask,puppet(hand+vec2(559.0,218.0),vec4(460.0,6.0,642.0,269.0),blur));
}

void fragment() {
	float hem = min(abs(UV.y-0.94),abs(UV.y-0.97));
	float trim = 1.0-smoothstep(0.003,0.009,hem);
	float crease = 0.92 + 0.095*sin(pleat) - 0.12*cos(pleat) + 0.024*cos(pleat*2.0);
	float seam = mix(0.82,1.0,smoothstep(0.0,0.016,UV.x));
	float weave = 0.97 + 0.03*cos(TAU*UV.x*35.0)*sin(TAU*UV.y*46.0);
	vec3 cloth = mix(vec3(0.054,0.048,0.063),vec3(0.11,0.064,0.024),trim);
	if (state.y > 0.0) {
		// La luz decae hacia las esquinas, el contorno conserva una
		// franja de color al pasar por cada pliegue.
		vec2 offset = (sheet - vec2(-0.03,1.65))*vec2(0.8,1.0);
		float radius = length(offset);
		float falloff = 1.0 - smoothstep(0.42,1.51,radius);
		vec3 tint = mix(vec3(0.92,0.20,0.055),vec3(1.27,0.81,0.36),falloff);
		float shade = projection(sheet+offset*0.013*sin(pleat));
		vec3 beam = tint * (1.0 - 0.34*trim) * (0.14 + 0.86*falloff);
		cloth += state.y * mix(beam,vec3(0.006,0.001,0.009),shade);
	}
	ALBEDO = cloth * crease * seam * weave;
}
