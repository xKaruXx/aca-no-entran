shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Posición y fase individuales. La misma lluvia se ve desde los dos jugadores
// y desde el ventanal, sin depender del tiempo del renderer durante una pausa.
uniform vec3 weather = vec3(0.0);
varying float opacity;

void vertex() {
	float phase = fract(weather.x * (0.93 + 0.31 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x);
	vec3 center = MODEL_MATRIX[3].xyz;
	float speed = 0.095 + 0.13 * weather.y;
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
}

void fragment() {
	ALBEDO = vec3(0.46, 0.66, 0.93) + weather.z * vec3(0.34, 0.27, 0.07);
	ALPHA = opacity * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.65, UV.y);
}
