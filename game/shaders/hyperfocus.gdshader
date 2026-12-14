shader_type canvas_item;
render_mode unshaded;
uniform vec2 center = vec2(0.5);
uniform float aspect = 1.78;
uniform float strength = 0.0;

void fragment() {
	float d = length((UV - center) * vec2(aspect, 1.0));
	COLOR = vec4(0.012, 0.02, 0.05, smoothstep(0.10, 0.44, d) * strength);
}
