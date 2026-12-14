shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform float tint : hint_range(0.0, 0.5) = 0.08;

void fragment() {
	// Reflejo del cielo de la cuadra en espacio mundo, con mayor intensidad de perfil.
	vec3 n = normalize(NORMAL);
	vec3 ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,n),0.0)).xyz;
	float grazing = pow(1.0-clamp(abs(dot(n,VIEW)),0.0,1.0),3.0);
	float skyline = 0.12 + 0.09*sin(ray.x*9.0) + 0.05*sin(ray.z*17.0);
	float sky = smoothstep(skyline-0.06,skyline+0.06,ray.y);
	float cloud = abs(ray.y + 0.26*ray.x - 0.72);
	float glint = 1.0-smoothstep(0.015,0.095,cloud);
	ALBEDO = mix(vec3(0.018,0.043,0.092),vec3(0.16,0.32,0.52),sky) + vec3(0.29,0.34,0.4)*glint;
	ALPHA = tint + 0.23*grazing + 0.047*glint;
}
