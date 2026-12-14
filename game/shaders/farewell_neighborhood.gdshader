shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float power = 1.;

float hash(float x) {
	return fract(sin(x*32.13)*735.2);
}

void fragment() {
	vec2 p = (UV-.5)*vec2(10.,-8.);
	vec3 sky = mix(vec3(.088,.153,.26),vec3(.008,.022,.085),smoothstep(-.5,3.2,p.y));
	vec2 star = p*2.55;
	float spark = step(.81,hash(floor(star.x)+39.*floor(star.y)));
	sky += vec3(.39,.49,.66)*spark*(1.-smoothstep(.012,.048,length(fract(star)-.5)));
	vec2 q = p-vec2(-.24,1.93);
	float moon = (1.-smoothstep(.296,.318,length(q)))*smoothstep(.253,.274,length(q-vec2(.121,.094)));
	sky += vec3(.75,.74,.57)*moon + vec3(.047,.085,.12)*exp(-length(q)*2.8);
	for (int i=0; i<2; i++) {
		float x = p.x/(1.26+float(i)*.82) + .36+float(i)*.89;
		float u = fract(x);
		float eaves = hash(floor(x)+float(i)*5.)*.36-.24-float(i)*.44;
		float roof = eaves+.79*(.5-abs(u-.5));
		roof = max(roof,eaves+.35*step(.7,u)*step(u,.779));
		vec3 facade = i==0 ? vec3(.027,.071,.155) : vec3(.014,.033,.083);
		float lit = step(.44,hash(floor(x*3.)+float(i)*13.+17.*floor(p.y*1.7)));
		vec2 pane = abs(fract(vec2(x*3.,(p.y-eaves)*1.7))-.5);
		float window = step(.026,pane.x)*step(pane.x,.207)*step(.036,pane.y)*step(pane.y,.247);
		facade += vec3(.55,.238,.067)*power*lit*window*step(p.y,eaves)*step(eaves-1.06,p.y);
		sky = mix(facade,sky,smoothstep(roof-.014,roof+.014,p.y));
	}
	ALBEDO = sky;
}
