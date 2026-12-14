shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float age;
uniform float fade = 1.;
void vertex(){
	vec3 front = normalize(vec3(INV_VIEW_MATRIX[2].x,0.,INV_VIEW_MATRIX[2].z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(front.z,0.,-front.x,0.),vec4(0.,1.,0.,0.),vec4(front,0.),MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p = vec2((UV.x-.5)*1.64, UV.y*2.);
	p.x += .054*sin(age*2.+p.y*2.) + .018*p.y*sin(17.*p.y+age*3.6);
	float cloak = length((p-vec2(0.,1.48))/vec2(.42+p.y*.055,.84));
	vec2 q = p-vec2(.035,.52);
	q.y += q.x*.16;
	float shape = min(cloak,length(q/vec2(.316,.345)));
	shape = min(shape,length((q+vec2(0.,.14))/vec2(.475,.064)));
	shape = min(shape,length((q+vec2(.02,.237))/vec2(.29,.21)));
	float haze = smoothstep(.47,1.83,p.y);
	float a = 1.-smoothstep(.88,1.26+.27*haze,shape);
	vec2 eyes = vec2(abs(q.x)-.112,q.y-.046);
	eyes.y += eyes.x*.28;
	float eye = 1.-smoothstep(.3,1.,length(eyes/vec2(.076,.046)));
	ALBEDO = mix(vec3(.006,.004,.015)+vec3(.039,.026,.102)*smoothstep(.76,1.21,shape),vec3(1.,.55,.13),eye);
	ALPHA = fade * smoothstep(0.,.17,age)*a*(1.-smoothstep(1.15,1.96,p.y))*.94;
}
