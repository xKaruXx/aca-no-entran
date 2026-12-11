shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec3 beam_color : source_color = vec3(1.0, 0.95, 0.81);
uniform float opacity = 0.14;
uniform float edge_softness = 2.4;
uniform float length_fade_power = 1.85;
uniform float depth_fade_dist = 0.55;
uniform float intensity_mult = 1.0;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float near_fade = smoothstep(0.0, 0.06, along);
	float far_fade = pow(1.0 - along, length_fade_power) * smoothstep(1.0, 0.78, along);

	float fresnel = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), edge_softness);

	float scene_depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth_raw, 1.0);
	scene_view.xyz /= scene_view.w;
	float depth_diff = VERTEX.z - scene_view.z;
	float soft_depth = smoothstep(0.0, depth_fade_dist, max(depth_diff, 0.0));

	float alpha = clamp(near_fade * far_fade * fresnel * soft_depth * opacity * intensity_mult, 0.0, 1.0);
	ALBEDO = beam_color * alpha;
	ALPHA = alpha;
}
