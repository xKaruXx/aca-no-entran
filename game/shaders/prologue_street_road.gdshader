shader_type spatial;
uniform vec4 base : source_color;
uniform bool curb;
uniform float sill = 0.;
varying vec3 local;

void vertex() {
	// Pendiente del jardín hasta el borde inferior de la ventana.
	if (sill > 0.) {
		VERTEX.y -= .203*smoothstep(sill-3.,sill,VERTEX.z);
	}
	local = VERTEX;
}

void fragment() {
	vec2 p = local.xz * 68.;
	float grain = fract(sin(dot(floor(p),vec2(2.163,9.074)))*7438.);
	float line = curb ? smoothstep(.48,.5,abs(fract(local.z*.63)-.5)) : 0.;
	ALBEDO = base.rgb*(.8+grain*.37-line*.57);
	ROUGHNESS = .54 + grain*.18;
}
