shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Posición y fase individuales. La misma lluvia se ve desde los dos jugadores
// y desde el ventanal, sin depender del tiempo del renderer durante una pausa.
uniform vec3 weather = vec3(0.0);
uniform float rainfall = 1.0;
uniform vec4 shelter[16]; // x, z, x final, z final de cada zona bajo techo
uniform int shelter_count = 0;
varying float opacity;

// En vista isométrica una gota del patio puede dibujarse sobre la cocina.
// Intersectar la recta de visión con cada volumen cubierto. Los intervalos
// están en altura y se extienden medio trazo a cada lado de los 2,70 m.
float exposure_at(vec3 center, vec3 axis) {
	vec2 direction = step(vec2(0.0), axis.xz) * 2.0 - 1.0;
	vec2 rise = axis.y * direction / max(abs(axis.xz), vec2(0.0001));
	float visibility = 1.0;
	for (int i = 0; i < shelter_count; i++) {
		vec4 heights = center.y + (shelter[i] - center.xzxz) * rise.xyxy;
		vec2 lo = min(heights.xy, heights.zw);
		vec2 hi = max(heights.xy, heights.zw);
		float entry = max(-0.18, max(lo.x, lo.y));
		float exit_at = min(2.88, min(hi.x, hi.y));
		visibility = min(visibility, smoothstep(0.0, 0.24, entry - exit_at));
	}
	return visibility;
}

void vertex() {
	float phase = fract(weather.x * (0.93 + 0.31 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x);
	vec3 center = MODEL_MATRIX[3].xyz;
	float speed = 0.095 + 0.13 * clamp(weather.y, 0.0, 1.0);
	center += vec3(speed * 7.5 * (phase - 0.5), 7.5 * (1.0 - phase), 0.0);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	float dist = length(eye - center);
	// Orientar el ancho de la gota hacia cada cámara, sin cambiar la trayectoria.
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	vec3 world = center + across * VERTEX.x * clamp(dist * 0.0018, 0.008, 0.035);
	world += vec3(-speed, 1.0, 0.0) * VERTEX.y * (0.15 + 0.20 * INSTANCE_CUSTOM.z);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	opacity = (0.21 + 0.28 * INSTANCE_CUSTOM.y + weather.z * 0.21)
		* smoothstep(0.6, 2.0, dist) * (1.0 - smoothstep(13.0, 26.0, dist))
		* smoothstep(0.0, 0.08, phase) * (1.0 - smoothstep(0.98, 1.0, phase));
	// Cada cámara calcula la silueta propia. El ventanal mira hacia la
	// calle en perspectiva, sin el corte de techo de la vista superior.
	if (PROJECTION_MATRIX[3].w > 0.5) {
		opacity *= exposure_at(center, INV_VIEW_MATRIX[2].xyz);
	}
}

void fragment() {
	ALBEDO = vec3(0.46, 0.66, 0.93) + weather.z * vec3(0.34, 0.27, 0.07);
	ALPHA = rainfall * opacity * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.65, UV.y);
}
