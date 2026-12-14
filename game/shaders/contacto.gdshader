shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float intensity = .46;
void fragment(){
    vec2 p = abs(UV*2.0-1.0);
    float d = length(max(vec2(0.),p-vec2(.34)));
    ALBEDO = vec3(.004,.002,.003);
    ALPHA = (1.-smoothstep(.0,.65,d))*intensity;
}
