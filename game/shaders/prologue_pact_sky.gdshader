shader_type spatial;
render_mode unshaded, fog_disabled;

void fragment() {
	vec2 p = (UV-vec2(.5,.54))*vec2(6.,4.);
	float r = length(p);
	float theta = atan(p.y,p.x);
	float rays = pow(max(0.,cos(23.*theta+4.*sin(8.*theta))),14.);
	vec3 sky = mix(vec3(.043,.136,.329), vec3(.006,.011,.047),smoothstep(.12,1.31,r));
	sky += vec3(.088,.134,.217)*rays*smoothstep(.23,.57,r)*(1.-smoothstep(.58,1.35,r));
	ALBEDO = sky+vec3(.97,.436,.113)*exp(-r*r*4.1);
}
