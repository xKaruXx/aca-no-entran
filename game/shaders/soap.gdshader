shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform float visibility = 1.0;
uniform float age = 9.;
uniform vec2 contact = vec2(0.);
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p-contact);
	float wave = dist-age*1.9;
	float ring = sin(29.*wave)*exp(-17.*wave*wave)*exp(-age*2.);
	p += ring*.066;
	float a = atan(p.y, p.x);
	float d = length(p) + 0.075*sin(5.*a) + 0.045*cos(9.*a) + 0.03*sin(13.*a+1.);
	float rim = smoothstep(.69,.74,d);
	float fleck = smoothstep(.92,.99, sin(p.x*19.+p.y*5.+sin(p.y*16.))) * smoothstep(.48,.7,d);
	ALBEDO = .083*ring+mix(vec3(.018,.24,.31),vec3(.59,.94,1.),rim*.7 + fleck*.24);
	ROUGHNESS = .14;
	SPECULAR = .9;
	ALPHA = (1.-smoothstep(.78,.81,d)) * (.39 + rim*.37 + fleck*.2) * visibility;
}
