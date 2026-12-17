shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// 0 = silueta, 1 = huesos, 2 = calavera. El pequeño adelanto en espacio
// de cámara mantiene el dibujo sobre el abrigo sin ignorar el resto de la casa.
uniform int layer = 0;
instance uniform float grin = 0.0;

void vertex() {
	if (layer != 0) {
		vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
		if (layer == 2) {
			// Al alinear la cara con la cámara, conservar las dimensiones de cada rig.
			vec2 size = vec2(length(MODELVIEW_MATRIX[0].xyz), length(MODELVIEW_MATRIX[1].xyz));
			view = MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy * size, 0.);
		}
		view.z += layer == 1 ? .47 : .57;
		POSITION = PROJECTION_MATRIX * vec4(view, 1.);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	}
}

float oval(vec2 p, vec2 radius) {
	return length(p / radius) - 1.;
}

void fragment() {
	vec3 ink = vec3(.009,.012,.042);
	vec3 bone = vec3(.92,.99,1.);
	float edge = abs(dot(NORMAL, VIEW));
	if (layer == 0) {
		ALBEDO = mix(ink,vec3(.08,.4,.64),1.-smoothstep(.06,.27,edge));
	} else if (layer == 1) {
		ALBEDO = mix(vec3(.21,.77,1.), bone, smoothstep(.02,.55,edge));
	} else {
		vec2 p = UV * 2. - 1.;
		p.x += p.y * (grin - .5) * .22;
		p.x = abs(p.x);
		float head = oval(p-vec2(0.,-.19),vec2(.81,.68));
		float cheek = oval(p-vec2(.35,.18),vec2(.32,.26));
		float jaw = oval(p-vec2(0.,.5+grin*.08),vec2(.49,.30));
		float face = min(min(head,cheek),jaw);
		if (face>.10) discard;
		float socket = oval(p-vec2(.32,-.09),vec2(.224,.27-.06*grin));
		float nose = oval(p-vec2(.055,.21),vec2(.065,.094));
		float mouth = abs(p.y-.54-grin*.05+.44*p.x*p.x)-.025;
		float teeth = abs(mod(p.x+.11,.22)-.11)-.019;
		bool cut = min(nose,socket)<0. || (p.x<.414 && mouth<.0)
			|| (teeth<0. && p.y>.41 && p.y<.71+grin*.06);
		ALBEDO = (cut || face>.0) ? ink : mix(bone,vec3(.15,.77,.94),smoothstep(-.20,.01,face));
	}
}
