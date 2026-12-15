shader_type sky;
render_mode disable_fog;

uniform vec2 storm = vec2(0.);

// Tejados en dos planos más allá del borde de la calle.
float hash(float id) {
	return fract(sin(id * 42.17) * 923.57);
}

float skyline(float x, float y) {
	float id = floor(x);
	float u = fract(x);
	float eaves = 0.08 + hash(id) * 0.09;
	float roof = eaves + (0.5 - abs(u - 0.5)) * 0.15;
	float chimney = step(0.68, u) * step(u, 0.76) * 0.036;
	return 1.0 - smoothstep(roof, roof + 0.006, y - chimney);
}

// Una franja de nubes finas deja ver la luna entre las copas.
float haze(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	float id = c.x + c.y*131.;
	return mix(mix(hash(id), hash(id+1.), f.x), mix(hash(id+131.), hash(id+132.), f.x), f.y);
}

void sky() {
	float x = atan(EYEDIR.x, -EYEDIR.z);
	float y = EYEDIR.y;
	vec3 color = mix(vec3(.13,.125,.23), vec3(.012,.033,.087), smoothstep(.03,.39,y));
	vec2 p = vec2(x, y)*vec2(6.,32.);
	float wisps = haze(p)*.68 + haze(p*2.8)*.32;
	color += vec3(.034,.034,.062)*smoothstep(.44,.71,wisps)*(1.-smoothstep(.25,.48,y));
	float stars = step(.972,hash(floor(x*80.)+floor(y*80.)*421.)) *
		(1.-smoothstep(.015,.15,length(fract(vec2(x,y)*80.)-.5))) * smoothstep(.08,.24,y);
	color += stars*vec3(.42,.5,.58);
	vec3 moon = normalize(vec3(-.18,.297,-1.));
	vec3 shadow = normalize(vec3(-.152,.312,-1.));
	float r = distance(EYEDIR,moon);
	float lit = (1.-smoothstep(.047,.051,r))*smoothstep(.04,.044,distance(EYEDIR,shadow));
	color += vec3(.75,.81,.73)*lit + vec3(.105,.169,.22)*exp(-r*13.);
	if (storm.x > 0.) {
		vec2 flow = vec2(storm.x*.14,0.);
		float veil = haze(p*.54-flow)*.65 + haze(p*1.72-flow*1.4)*.35;
		color = mix(color,vec3(.014,.032,.081)+vec3(.076,.097,.129)*veil,.87);
		color += vec3(.54,.68,.92)*storm.y*(.52+veil);
	}
	color = mix(color, vec3(.032,.045,.092), skyline(x*7.2, y+.088));
	color = mix(color, vec3(.012,.023,.053), skyline(x*4.35+.23, y+.113));
	COLOR = color;
}
