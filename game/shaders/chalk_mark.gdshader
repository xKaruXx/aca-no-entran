shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(.97,.66,.22);
uniform int kind = 0;
uniform float opacity = 1.;

void fragment(){
	vec2 p = UV * 2. - 1.;
	float radius = length(p);
	float angle = atan(p.y,p.x+.0001);
	float aa = clamp(fwidth(radius)*.68,.013,.115);
	float jitter = .013*sin(angle*9.+1.)+.009*sin(16.*angle);
	float d = abs(radius-.786+jitter);
	float stroke = 1.-smoothstep(.025,.035+aa,d);
	float alpha = .0;
	vec3 ink = mix(tint,vec3(1.),.135);
	if(kind==0){
		float arc = smoothstep(.06,.26,abs(p.x));
		float shadow = (1.-smoothstep(.03,.78,radius))*.51;
		alpha = max(shadow,stroke*arc*.91);
		ink = mix(vec3(.013,.006,.012),ink,stroke);
	} else if(kind==1){
		float dots = smoothstep(.1,.52,cos(10.*angle));
		float crosshair = 1.-smoothstep(.017,.026+aa,min(abs(p.x),abs(p.y)));
		alpha = max(.72*stroke*dots, crosshair*(1.-smoothstep(.154,.245,radius))*.85);
	} else {
		vec2 q = abs(p);
		float chevron = abs(p.y-.7*q.x+.47);
		float arrow = min(chevron,abs(p.y-.7*q.x+.113));
		alpha = (1.-smoothstep(.055,.081+aa,arrow))*(1.-smoothstep(.44,.61,q.x));
	}
	ALBEDO = ink;
	ALPHA = opacity*alpha;
}
