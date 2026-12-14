shader_type spatial;
uniform float variant;
void fragment(){
	vec2 p = UV;
	vec3 sky = mix(vec3(.12,.32,.48), vec3(.86,.55,.26),p.y);
	vec3 col = mix(sky,vec3(1.,.83,.42),1.-smoothstep(.095,.112,length(p-vec2(.35+variant*.22,.32))));
	float ridge = .48+.12*sin(7.*p.x+variant)+.03*sin(23.*p.x);
	if(p.y>ridge) col=vec3(.15,.26,.29);
	if(p.y>.58+.08*sin(8.*p.x+1.)) col=vec3(.055,.14,.13);
	if(p.y>.69) col=mix(vec3(.06,.18,.25),vec3(.21,.33,.32),step(.7,fract(p.y*34.)));
	for(int i=0;i<6;i++){
		float x=.13+float(i)*.042;
		if(variant>.7)x=1.-x;
		float top=.33+.15*sin(float(i)*3.7);
		if(p.y>top && p.y<.91 && abs(p.x-x)<.095*(p.y-top))col=vec3(.034,.068,.051);
	}
	if(min(min(p.x,p.y),min(1.-p.x,1.-p.y))<.062)col=vec3(.82,.71,.5);
	ALBEDO=col;
	ROUGHNESS=.85;
}
